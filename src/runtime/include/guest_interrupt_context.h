#pragma once

#include "abi_bridge.h"
#include "ppc_runtime.h"

#include <array>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <ostream>

// Last guest callbacks delivered as interrupts (deferred pumps, alarm handlers, VI and AI DMA
// callbacks), written into fatal logs: a crash right after one points at it, and the stack pointer
// it ran on shows whether it could have overwritten the interrupted function's frames.
namespace GuestInterruptTrace {
// Thread events share the ring so a crash log shows interrupts and switches in one order:
// kSwitchOut = a guest thread leaves for `target`, kResume = it runs again, kLoadContext =
// SelectThread loaded a fiberless thread's saved registers over the running one.
enum Kind : uint32_t { kInterrupt = 1, kAlarm = 2, kRetrace = 3, kAudioDma = 4, kSwitchOut = 5, kResume = 6, kLoadContext = 7 };
struct Entry {
    int64_t nanoseconds;
    uint32_t kind;
    uint32_t target; // callback address (0 for an interrupt entry)
    uint32_t r1;     // guest stack pointer the callback runs on
    uint32_t lr;     // interrupted guest LR
};
inline std::array<Entry, 64> g_entries{};
inline std::atomic<uint32_t> g_next{0};

inline void Record(uint32_t kind, uint32_t target, uint32_t r1, uint32_t lr) noexcept {
    const uint32_t index = g_next.fetch_add(1, std::memory_order_relaxed);
    const int64_t now = std::chrono::duration_cast<std::chrono::nanoseconds>(
        std::chrono::steady_clock::now().time_since_epoch()).count();
    g_entries[index % g_entries.size()] = Entry{now, kind, target, r1, lr};
}

inline void Dump(std::ostream& out) {
    const uint32_t end = g_next.load(std::memory_order_relaxed);
    const uint32_t count = end < g_entries.size() ? end : static_cast<uint32_t>(g_entries.size());
    if (count == 0) {
        return;
    }
    const int64_t now = std::chrono::duration_cast<std::chrono::nanoseconds>(
        std::chrono::steady_clock::now().time_since_epoch()).count();
    static const char* const kNames[] = {"?", "interrupt", "alarm", "retrace", "ai-dma", "switch-to", "resume", "load-ctx"};
    out << "[runtime] last " << count << " interrupt deliveries and thread switches (oldest first):" << std::endl;
    for (uint32_t i = end - count; i != end; ++i) {
        const Entry& e = g_entries[i % g_entries.size()];
        char line[160];
        std::snprintf(line, sizeof(line), "[runtime]   -%8.3f ms %-9s target=0x%08X r1=0x%08X lr=0x%08X",
                      static_cast<double>(now - e.nanoseconds) / 1e6, kNames[e.kind < 8 ? e.kind : 0], e.target,
                      e.r1, e.lr);
        out << line << std::endl;
    }
}
} // namespace GuestInterruptTrace

// Deferred HLE dispatch (VRetrace/alarm callbacks) runs mid-function on an arbitrary translated
// caller; using its live CpuContext would let callback exit state clobber resident locals (once
// wild-read a resident r29 via postVRetrace). This models hardware save/restore: callbacks run on
// a private copy seeded from the interrupted r1/r2/r13/FP mode, made ambient via CpuContextScope.
class GuestInterruptCallbackContext {
public:
    GuestInterruptCallbackContext()
        : registers_(InterruptedRegisters()), scope_(&registers_) {}

    GuestInterruptCallbackContext(const GuestInterruptCallbackContext&) = delete;
    GuestInterruptCallbackContext& operator=(const GuestInterruptCallbackContext&) = delete;

    CpuContext* get() noexcept { return &registers_; }

    // True while a callback delivered as an interrupt is running on this thread. Hardware runs
    // interrupt handlers with MSR[EE] clear, so no other interrupt can land inside one; the deferred
    // pumps use this to hold their deliveries until the outer handler returns.
    static bool Active() noexcept { return t_depth > 0; }

    // Guest threads are fibers on one host thread: the depth belongs to the fiber that entered the
    // handler. The fiber manager swaps it out across a switch, so a fiber resumed while another one
    // sits inside a (blocked) handler still gets its interrupts.
    static int ExchangeDepth(int depth) noexcept {
        const int previous = t_depth;
        t_depth = depth;
        return previous;
    }

private:
    static CpuContext InterruptedRegisters() {
        // The ambient context is the interrupted guest thread's file. Without
        // one (host frame loop between fibers) the persistent context is the
        // only meaningful seed for r1/r2/r13.
        const CpuContext* interrupted = TryGetCpuContext();
        const CpuContext& seed = interrupted != nullptr ? *interrupted : GetPersistentCpuContext();
        GuestInterruptTrace::Record(GuestInterruptTrace::kInterrupt, 0, seed.gpr[1], seed.lr);
        return seed;
    }

    struct DepthScope {
        DepthScope() noexcept { ++t_depth; }
        ~DepthScope() { --t_depth; }
        DepthScope(const DepthScope&) = delete;
        DepthScope& operator=(const DepthScope&) = delete;
    };
    static inline thread_local int t_depth = 0;

    DepthScope depth_;
    CpuContext registers_;
    CpuContextScope scope_;
};

