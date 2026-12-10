# PokéPark 2: Wonders Beyond (USA, S2LE01) — borrador

Estado: **en preparación, no jugable todavía.** Esta rama no cambia nada de PokéPark 1.

- `recomp.yml`: manifiesto del traductor (entrada `0x80004050`, r13 `0x804B3B00`, r2 `0x804B99A0`,
  SHA-256 de `sys/main.dol`). Vale igual con NKit o ISO: se comprueba el `main.dol` extraído, no la imagen.
- `MAP.txt`: inicios de función (solo direcciones; 17 435). Salen de las funciones emparejadas con PokéPark 1,
  destinos de `bl`, prólogos `stwu r1` tras `blr` y código tras relleno de ceros.
- Región `PokeParkU2` (id 5) en `guest_region.h` / `GuestAddressTable.cs`, y su columna en `guest_versions.inc`
  (415 direcciones del runtime traducidas a PokéPark 2; falta `VIGetNextField`).

Probado en la nube (sin compilar el ejecutable completo):

| Paso | Resultado |
|---|---|
| `translate-recursive` | 17 625 funciones, 1 entrada falsa del mapa descartada, 314 nativos enlazados |
| `generate-data-init` | 4,69 MB de secciones |
| `emit-build-shards` | 72 shards, región 5 |
| Comprobación de sintaxis (clang) | registro, dispatch, shards de muestra y runtime sin errores |

Falta: compilar y arrancar en Windows, revisar las direcciones de confianza media, y adaptar el lanzador
(`Build-PokePark.ps1` usa el id `R8AE01` y el proyecto `projects/pokepark`).
