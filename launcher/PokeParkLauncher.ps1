# PokePort - launcher for the PokéPark Wii and PokéPark 2 PC ports (Windows PowerShell 5.1 + WPF, nothing to install).
# The look borrows the Wii Menu's grammar (channel grid, striped paper, round corner buttons, clock) with original
# artwork only: no Nintendo / Pokémon logos or characters are used or shipped.
param(
    # Set by the launcher itself after an update: rebuild the installed game automatically.
    [switch]$AfterUpdate
)
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Net.Http

$ErrorActionPreference = 'Stop'
$Root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$BuildScript = Join-Path $PSScriptRoot 'Build-PokePark.ps1'
$LogDir = Join-Path $Root '.build'
[IO.Directory]::CreateDirectory($LogDir) | Out-Null
$SettingsPath = Join-Path $LogDir 'launcher.json'

# --- Strings -----------------------------------------------------------------------------------------
$es = (Get-UICulture).TwoLetterISOLanguageName -eq 'es'
function T([string]$EsText, [string]$EnText) { if ($es) { $EsText } else { $EnText } }
$S = @{
    Title        = 'PokePort'
    DiscHeader   = T 'Tu disco' 'Your disc'
    DiscHint     = T 'ISO (también NKit), RVZ, WBFS, WIA, CISO o una carpeta ya extraída. El disco nunca sale de tu PC.' 'ISO (NKit too), RVZ, WBFS, WIA, CISO or an extracted folder. The disc never leaves your PC.'
    Browse       = T 'Elegir disco' 'Choose disc'
    BrowseDir    = T 'Carpeta' 'Folder'
    StepsHeader  = T 'Preparación' 'Setup'
    Install      = T 'Instalar' 'Install'
    Reinstall    = T 'Reinstalar' 'Rebuild'
    Play         = T 'Jugar' 'Play'
    Menu         = T 'Menú' 'Menu'
    OpenFolder   = T 'Abrir carpeta' 'Open folder'
    Shortcut     = T 'Acceso directo' 'Desktop shortcut'
    ShowLog      = T 'Registro' 'Log'
    Options      = T 'Opciones' 'Options'
    Widescreen   = T 'Mantener 16:9 (bandas negras)' 'Keep 16:9 (black bars)'
    Fullscreen   = T 'Pantalla completa' 'Fullscreen'
    Resolution   = T 'Resolución' 'Resolution'
    InGame       = T 'Dentro del juego, F10 abre los ajustes de controles, gráficos y sonido.' 'In game, F10 opens the controls, graphics and audio settings.'
    Legal        = T 'Proyecto de fans, no oficial, sin relación con Nintendo, The Pokémon Company, Creatures ni Game Freak. No incluye ningún archivo de los juegos: necesitas tu propia copia.' 'Unofficial fan project, not affiliated with Nintendo, The Pokémon Company, Creatures or Game Freak. No game files are included: you need your own copy.'
    Ready        = T 'Listo para jugar.' 'Ready to play.'
    NotInstalled = T 'Elige tu disco y pulsa Instalar. La primera vez tarda entre 15 y 40 minutos.' 'Choose your disc and press Install. The first build takes 15-40 minutes.'
    Working      = T 'Trabajando...' 'Working...'
    Failed       = T 'Algo falló' 'Something failed'
    NeedDisc     = T 'Primero elige tu disco de {0} (USA).' 'Choose your {0} (USA) disc first.'
    Done         = T '¡Instalación terminada!' 'Installation finished!'
    Steps = [ordered]@{
        toolchain = T 'Herramientas de compilación' 'Compiler toolchain'
        deps      = T 'Bibliotecas (SDL, Dawn...)' 'Libraries (SDL, Dawn...)'
        disc      = T 'Leer y verificar tu disco' 'Read and verify your disc'
        translate = T 'Traducir el código del juego' 'Translate the game code'
        build     = T 'Compilar el port' 'Compile the port'
        install   = T 'Preparar la carpeta del juego' 'Assemble the game folder'
    }
    ChipReady    = T 'Listo' 'Ready'
    ChipNew      = T 'Sin instalar' 'Not installed'
    ChipBusy     = T 'Instalando' 'Installing'
    ChipRebuild  = T 'Reinstalar' 'Rebuild'
    ChipTesting  = T 'En pruebas' 'Testing'
    PortTile     = T 'Actualizaciones' 'Updates'
    Messages     = T 'Mensajes' 'Messages'
    NoMessages   = T 'No hay mensajes nuevos. Tienes la versión {0}.' 'No new messages. You have version {0}.'
    Experimental = T 'PokéPark 2 está en desarrollo: puede que todavía no arranque o que falle. Instálalo para probarlo y cuéntanos qué pasa.' 'PokéPark 2 is in development: it may not start yet or may crash. Install it to try it and tell us what happens.'
    OtherBusy    = T 'Ahora se está instalando {0}. Puedes jugar a los otros juegos mientras tanto.' '{0} is being installed. You can play the other games meanwhile.'
}

$S.CheckUpdates  = T 'Buscar actualizaciones' 'Check for updates'
$S.Checking      = T 'Buscando...' 'Checking...'
$S.NewVersion    = T 'Hay una versión nueva: {0}' 'A new version is available: {0}'
$S.SeeNotes      = T 'Ver novedades' 'Release notes'
$S.UpdateNow     = T 'Actualizar' 'Update'
$S.Later         = T 'Ahora no' 'Not now'
$S.Skip          = T 'Omitir esta versión' 'Skip this version'
$S.UpToDate      = T 'Ya tienes la última versión ({0}).' 'You have the latest version ({0}).'
$S.CheckFailed   = T 'No se pudo consultar GitHub: {0}' 'Could not reach GitHub: {0}'
$S.Updating      = T 'Actualizando PokePort...' 'Updating PokePort...'
$S.UpdateDone    = T 'Actualización descargada. El lanzador se reiniciará y recompilará el juego (tus partidas y ajustes se conservan).' 'Update downloaded. The launcher will restart and rebuild the game (your saves and settings are kept).'
$S.UpdateFailed  = T 'La actualización falló' 'The update failed'
$S.CloseGame     = T 'Cierra el juego antes de continuar.' 'Close the game before continuing.'
$S.Busy          = T 'Espera a que termine la tarea en curso.' 'Wait for the current task to finish.'
$S.Rebuilding    = T 'Aplicando la actualización: recompilando solo lo que cambió...' 'Applying the update: rebuilding only what changed...'
$S.NotesTitle    = T 'Novedades de {0}' 'What is new in {0}'
$S.Close         = T 'Cerrar' 'Close'

$S.GraphicsApi   = T 'API gráfica' 'Graphics API'
$S.Diagnostic    = T 'Diagnóstico' 'Diagnostics'
$S.DiagStart     = T 'El juego se abrirá registrando el rendimiento. Juega normalmente unos minutos (pasa por donde notes tirones) y ciérralo: se mostrará un resumen y el archivo para enviarlo.' 'The game will open while recording performance. Play normally for a few minutes (go where you notice stutters) and close it: a summary and the file to share will be shown.'
$S.DiagTitle     = T 'Resumen del diagnóstico' 'Diagnostic summary'

$S.ShareShaders  = T 'Compartir shaders' 'Share shaders'
$S.ShareDone     = T 'Listo: {0}{1}{1}Envíalo al autor del port (o adjúntalo en un issue de GitHub). Solo contiene la lista de efectos gráficos que ya se prepararon en tu PC; nada de tus partidas ni del juego. Con estas listas el port compila los shaders al arrancar y nadie tiene tirones la primera vez.' 'Done: {0}{1}{1}Send it to the port author (or attach it to a GitHub issue). It only lists the graphics effects already prepared on your PC; no saves or game data. These lists let the port compile shaders at start so nobody stutters the first time.'
$S.ShareEmpty    = T 'Todavía no hay caché de shaders: juega un rato primero.' 'There is no shader cache yet: play for a while first.'

$S.CrashFound    = T 'La última vez {2} se cerró por un error ({0}).{1}{1}¿Creo en el Escritorio un ZIP con el informe del error para que se lo mandes al autor del port?' 'Last time {2} closed with an error ({0}).{1}{1}Create a ZIP with the error report on the Desktop to send to the port author?'
$S.CrashZipped   = T 'Listo: {0}{1}{1}Mándalo por Discord o WhatsApp al autor del port. Contiene el registro del juego y una copia de su memoria en el momento del error; no incluye tus partidas.' 'Done: {0}{1}{1}Send it to the port author. It contains the game log and a copy of its memory at the moment of the error; no saves.'

$S.NeedsRebuild  = T 'Hay archivos de la versión {0}: pulsa Reinstalar para aplicarla (unos minutos; tu partida se conserva). Mientras tanto puedes jugar con la versión anterior.' 'Files of version {0} are present: press Rebuild to apply it (a few minutes; your saves are kept). Until then you can keep playing the previous build.'

$S.FrameMode     = T 'Fotogramas' 'Frame rate'
$S.FrameModes    = [ordered]@{
    native60 = T '60 nativos (PC potente)' '60 native (strong PC)'
    interp60 = T '30 + interpolación a 60 (portátiles)' '30 + interpolated to 60 (laptops)'
    original = T '30 (como en Wii)' '30 (as on Wii)'
}

$RepoApi = 'https://api.github.com/repos/jossue4pc/PokePort/releases/latest'
$RepoWeb = 'https://github.com/jossue4pc/PokePort'
$RepoRaw = 'https://raw.githubusercontent.com/jossue4pc/PokePort'
# Test hooks: point the update check at other endpoints (e.g. a local server with a fake release).
if ($env:POKEPORT_UPDATE_API) { $RepoApi = $env:POKEPORT_UPDATE_API }
if ($env:POKEPORT_UPDATE_WEB) { $RepoWeb = $env:POKEPORT_UPDATE_WEB }
if ($env:POKEPORT_UPDATE_RAW) { $RepoRaw = $env:POKEPORT_UPDATE_RAW }
$VersionFile = Join-Path $Root 'VERSION'
$LocalVersion = $(if (Test-Path $VersionFile) { (Get-Content -LiteralPath $VersionFile -Raw).Trim() } else { '0.0.0' })
$UpdateScript = Join-Path $PSScriptRoot 'Update-PokePort.ps1'

# --- Games -------------------------------------------------------------------------------------------
# Folder layout must match Build-PokePark.ps1 -Game.
function New-GameDef([string]$Id, [string]$Title, [string]$Subtitle, [string]$Code, [string]$Folder, [string]$Exe,
                     [string]$StateDir, [string]$Shortcut, [bool]$Experimental, [bool]$Native60) {
    $install = Join-Path $Root $Folder
    [pscustomobject]@{
        Id = $Id; Title = $Title; Subtitle = $Subtitle; Code = $Code; Experimental = $Experimental; Native60 = $Native60
        InstallDir = $install; Exe = $Exe; GameExe = (Join-Path $install "$Exe.exe")
        ConfigPath = (Join-Path $install 'UserData\Config.toml'); StateDir = $StateDir; Shortcut = $Shortcut
    }
}
$Games = [ordered]@{
    pokepark  = New-GameDef 'pokepark' 'PokéPark Wii' "Pikachu's Adventure" 'R8AE01' 'PokePark' 'PokePark' `
                    (Join-Path $LogDir 'state') 'PokéPark Wii (PC).lnk' $false $true
    pokepark2 = New-GameDef 'pokepark2' 'PokéPark 2' 'Wonders Beyond' 'S2LE01' 'PokePark2' 'PokePark2' `
                    (Join-Path $LogDir 'pokepark2\state') 'PokéPark 2 (PC).lnk' $true $false
}
$script:game = $Games.pokepark
# What the channel screen shows for each game while (or after) a worker runs for it.
$script:model = @{}
foreach ($g in $Games.Values) { $script:model[$g.Id] = @{ Steps = @{}; Percent = 0; Status = '' } }

# --- Window ------------------------------------------------------------------------------------------
# Palette: paper #F3F4F6 with #E6E8EB stripes, frames #C8CCD2, ink #4A4F57 / #8A9099,
# focus cyan #2EC4F0 (deep #1593C6). Game accents: PokéPark Wii meadow/sun, PokéPark 2 dusk/portal.
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="PokePort" Width="1040" Height="728" ResizeMode="CanMinimize" UseLayoutRounding="True"
        WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" Background="#F3F4F6" Foreground="#4A4F57">
  <Window.Resources>
    <SolidColorBrush x:Key="Ink" Color="#4A4F57"/>
    <SolidColorBrush x:Key="SoftInk" Color="#8A9099"/>
    <SolidColorBrush x:Key="Frame" Color="#C8CCD2"/>
    <SolidColorBrush x:Key="Cyan" Color="#2EC4F0"/>
    <DropShadowEffect x:Key="Glow" ShadowDepth="0" BlurRadius="16" Color="#2EC4F0" Opacity="0.9"/>

    <!-- A channel tile: white rounded frame; the focus ring turns cyan and glows, as on the Wii Menu. -->
    <Style x:Key="Tile" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Focusable" Value="True"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border x:Name="ring" CornerRadius="17" BorderThickness="3" BorderBrush="#C8CCD2" Background="White"/>
              <Border CornerRadius="14" Margin="3" ClipToBounds="True" Background="White">
                <ContentPresenter/>
              </Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="ring" Property="BorderBrush" Value="#2EC4F0"/>
                <Setter TargetName="ring" Property="Effect" Value="{StaticResource Glow}"/>
              </Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="ring" Property="BorderBrush" Value="#2EC4F0"/>
                <Setter TargetName="ring" Property="Effect" Value="{StaticResource Glow}"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="ring" Property="BorderBrush" Value="#1593C6"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Channel-screen pill: white, grey frame, cyan glow when pointed at. -->
    <Style x:Key="Pill" TargetType="Button">
      <Setter Property="Foreground" Value="#4A4F57"/>
      <Setter Property="FontSize" Value="16"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="22,9"/>
      <Setter Property="MinWidth" Value="150"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="24" BorderThickness="3" BorderBrush="#C8CCD2" Padding="{TemplateBinding Padding}">
              <Border.Background>
                <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                  <GradientStop Color="#FFFFFF" Offset="0"/><GradientStop Color="#EEF0F3" Offset="1"/>
                </LinearGradientBrush>
              </Border.Background>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#2EC4F0"/>
                <Setter TargetName="b" Property="Effect" Value="{StaticResource Glow}"/>
              </Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True">
                <Setter TargetName="b" Property="BorderBrush" Value="#2EC4F0"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.45"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- The one filled button: Play. -->
    <Style x:Key="PlayPill" TargetType="Button" BasedOn="{StaticResource Pill}">
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontSize" Value="19"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="MinWidth" Value="190"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" CornerRadius="26" BorderThickness="3" BorderBrush="#1593C6" Padding="{TemplateBinding Padding}">
              <Border.Background>
                <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
                  <GradientStop Color="#5ED6F7" Offset="0"/><GradientStop Color="#1FA9DD" Offset="1"/>
                </LinearGradientBrush>
              </Border.Background>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Effect" Value="{StaticResource Glow}"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Small text actions under the panels. -->
    <Style x:Key="Link" TargetType="Button">
      <Setter Property="Foreground" Value="#1593C6"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,0,18,0"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <TextBlock x:Name="t" Text="{Binding Content, RelativeSource={RelativeSource TemplatedParent}}" Background="Transparent"/>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="t" Property="TextDecorations" Value="Underline"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="t" Property="Foreground" Value="#B4B9C0"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <!-- Round corner buttons of the footer. -->
    <Style x:Key="Round" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Width" Value="92"/>
      <Setter Property="Height" Value="92"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Ellipse x:Name="e" StrokeThickness="3" Stroke="#C8CCD2">
                <Ellipse.Fill>
                  <RadialGradientBrush GradientOrigin="0.4,0.3">
                    <GradientStop Color="#FFFFFF" Offset="0"/><GradientStop Color="#E9EBEE" Offset="1"/>
                  </RadialGradientBrush>
                </Ellipse.Fill>
              </Ellipse>
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="e" Property="Stroke" Value="#2EC4F0"/>
                <Setter TargetName="e" Property="Effect" Value="{StaticResource Glow}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Panel" TargetType="Border">
      <Setter Property="CornerRadius" Value="18"/>
      <Setter Property="Background" Value="White"/>
      <Setter Property="BorderBrush" Value="#D3D7DC"/>
      <Setter Property="BorderThickness" Value="2"/>
      <Setter Property="Padding" Value="20,16"/>
    </Style>
    <Style x:Key="Heading" TargetType="TextBlock">
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#4A4F57"/>
      <Setter Property="Margin" Value="0,0,0,8"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#4A4F57"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Margin" Value="0,4"/>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Height" Value="28"/>
    </Style>

    <!-- Original tile art. Meadow: sky, sun, two hills. -->
    <DrawingBrush x:Key="MeadowArt" Stretch="UniformToFill">
      <DrawingBrush.Drawing>
        <DrawingGroup>
          <GeometryDrawing><GeometryDrawing.Brush><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#58B9EE" Offset="0"/><GradientStop Color="#C6ECFF" Offset="0.8"/></LinearGradientBrush></GeometryDrawing.Brush>
            <GeometryDrawing.Geometry><RectangleGeometry Rect="0,0,216,120"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="#FFE27A"><GeometryDrawing.Geometry><EllipseGeometry Center="168,34" RadiusX="22" RadiusY="22"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="#FFCF3A"><GeometryDrawing.Geometry><EllipseGeometry Center="168,34" RadiusX="15" RadiusY="15"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="#F2FFFFFF"><GeometryDrawing.Geometry><EllipseGeometry Center="46,30" RadiusX="26" RadiusY="9"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="#F2FFFFFF"><GeometryDrawing.Geometry><EllipseGeometry Center="58,24" RadiusX="14" RadiusY="10"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="#8ED35F"><GeometryDrawing.Geometry><EllipseGeometry Center="40,122" RadiusX="120" RadiusY="44"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="#5FB33F"><GeometryDrawing.Geometry><EllipseGeometry Center="190,128" RadiusX="120" RadiusY="44"/></GeometryDrawing.Geometry></GeometryDrawing>
        </DrawingGroup>
      </DrawingBrush.Drawing>
    </DrawingBrush>
    <!-- Portal: dusk sky, glowing rings, a few stars. -->
    <DrawingBrush x:Key="PortalArt" Stretch="UniformToFill">
      <DrawingBrush.Drawing>
        <DrawingGroup>
          <GeometryDrawing><GeometryDrawing.Brush><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#2B2A5C" Offset="0"/><GradientStop Color="#6D5BD0" Offset="1"/></LinearGradientBrush></GeometryDrawing.Brush>
            <GeometryDrawing.Geometry><RectangleGeometry Rect="0,0,216,120"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing><GeometryDrawing.Brush><RadialGradientBrush><GradientStop Color="#C8FFF8" Offset="0"/><GradientStop Color="#46D6C8" Offset="0.45"/><GradientStop Color="#0046D6C8" Offset="1"/></RadialGradientBrush></GeometryDrawing.Brush>
            <GeometryDrawing.Geometry><EllipseGeometry Center="150,66" RadiusX="46" RadiusY="46"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing><GeometryDrawing.Pen><Pen Brush="#B9FFF6" Thickness="2.5"/></GeometryDrawing.Pen><GeometryDrawing.Geometry><EllipseGeometry Center="150,66" RadiusX="30" RadiusY="30"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing><GeometryDrawing.Pen><Pen Brush="#8046D6C8" Thickness="2"/></GeometryDrawing.Pen><GeometryDrawing.Geometry><EllipseGeometry Center="150,66" RadiusX="40" RadiusY="40"/></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="White"><GeometryDrawing.Geometry><GeometryGroup>
            <EllipseGeometry Center="22,22" RadiusX="1.6" RadiusY="1.6"/><EllipseGeometry Center="60,14" RadiusX="1.1" RadiusY="1.1"/>
            <EllipseGeometry Center="92,34" RadiusX="1.4" RadiusY="1.4"/><EllipseGeometry Center="30,60" RadiusX="1" RadiusY="1"/>
            <EllipseGeometry Center="200,18" RadiusX="1.3" RadiusY="1.3"/><EllipseGeometry Center="76,84" RadiusX="1.2" RadiusY="1.2"/>
          </GeometryGroup></GeometryDrawing.Geometry></GeometryDrawing>
          <GeometryDrawing Brush="#1C1B45"><GeometryDrawing.Geometry><EllipseGeometry Center="70,134" RadiusX="140" RadiusY="34"/></GeometryDrawing.Geometry></GeometryDrawing>
        </DrawingGroup>
      </DrawingBrush.Drawing>
    </DrawingBrush>
  </Window.Resources>

  <Grid>
    <!-- Striped paper (the Wii Menu's backdrop). -->
    <Rectangle>
      <Rectangle.Fill>
        <DrawingBrush TileMode="Tile" Viewport="0,0,6,6" ViewportUnits="Absolute">
          <DrawingBrush.Drawing>
            <DrawingGroup>
              <GeometryDrawing Brush="#F3F4F6"><GeometryDrawing.Geometry><RectangleGeometry Rect="0,0,6,6"/></GeometryDrawing.Geometry></GeometryDrawing>
              <GeometryDrawing Brush="#E8EAED"><GeometryDrawing.Geometry><RectangleGeometry Rect="0,0,6,2"/></GeometryDrawing.Geometry></GeometryDrawing>
            </DrawingGroup>
          </DrawingBrush.Drawing>
        </DrawingBrush>
      </Rectangle.Fill>
    </Rectangle>

    <!-- ============================ HOME: channel grid ============================ -->
    <Grid x:Name="HomeView">
      <Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="150"/></Grid.RowDefinitions>
      <UniformGrid x:Name="TileGrid" Grid.Row="0" Columns="4" Rows="3" Width="944" Height="420" Margin="0,22,0,0" VerticalAlignment="Center">
        <Button x:Name="TilePokePark" Style="{StaticResource Tile}" Margin="7">
          <Grid>
            <Rectangle Fill="{StaticResource MeadowArt}" RadiusX="14" RadiusY="14"/>
            <Border x:Name="CoverPokePark" Visibility="Collapsed" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,12,0" Width="70" Height="98" CornerRadius="5" BorderBrush="White" BorderThickness="2">
              <Border.Background><ImageBrush x:Name="CoverPokeParkImage" Stretch="UniformToFill"/></Border.Background>
              <Border.Effect><DropShadowEffect ShadowDepth="2" BlurRadius="8" Color="#000000" Opacity="0.35"/></Border.Effect>
            </Border>
            <Border x:Name="ChipPokePark" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="8" CornerRadius="9" Padding="8,1" Background="#E6FFFFFF">
              <TextBlock x:Name="ChipPokeParkText" FontSize="11" FontWeight="SemiBold" Foreground="#3F7A26"/>
            </Border>
            <StackPanel VerticalAlignment="Bottom" Margin="12,0,0,9">
              <TextBlock x:Name="TilePokeParkTitle" FontSize="19" FontWeight="Bold" Foreground="White">
                <TextBlock.Effect><DropShadowEffect ShadowDepth="1" BlurRadius="4" Color="#2C5A16" Opacity="0.85"/></TextBlock.Effect>
              </TextBlock>
              <TextBlock x:Name="TilePokeParkSub" FontSize="11.5" FontWeight="SemiBold" Foreground="#F4FFF0">
                <TextBlock.Effect><DropShadowEffect ShadowDepth="1" BlurRadius="3" Color="#2C5A16" Opacity="0.85"/></TextBlock.Effect>
              </TextBlock>
            </StackPanel>
          </Grid>
        </Button>
        <Button x:Name="TilePokePark2" Style="{StaticResource Tile}" Margin="7">
          <Grid>
            <Rectangle Fill="{StaticResource PortalArt}" RadiusX="14" RadiusY="14"/>
            <Border x:Name="CoverPokePark2" Visibility="Collapsed" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,12,0" Width="70" Height="98" CornerRadius="5" BorderBrush="White" BorderThickness="2">
              <Border.Background><ImageBrush x:Name="CoverPokePark2Image" Stretch="UniformToFill"/></Border.Background>
              <Border.Effect><DropShadowEffect ShadowDepth="2" BlurRadius="8" Color="#000000" Opacity="0.35"/></Border.Effect>
            </Border>
            <Border x:Name="ChipPokePark2" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="8" CornerRadius="9" Padding="8,1" Background="#E6FFFFFF">
              <TextBlock x:Name="ChipPokePark2Text" FontSize="11" FontWeight="SemiBold" Foreground="#5A48B8"/>
            </Border>
            <StackPanel VerticalAlignment="Bottom" Margin="12,0,0,9">
              <TextBlock x:Name="TilePokePark2Title" FontSize="19" FontWeight="Bold" Foreground="White"/>
              <TextBlock x:Name="TilePokePark2Sub" FontSize="11.5" FontWeight="SemiBold" Foreground="#C9F6F1"/>
            </StackPanel>
          </Grid>
        </Button>
        <Button x:Name="TilePort" Style="{StaticResource Tile}" Margin="7">
          <Grid>
            <Rectangle RadiusX="14" RadiusY="14">
              <Rectangle.Fill>
                <LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#FFFFFF" Offset="0"/><GradientStop Color="#E4E7EB" Offset="1"/></LinearGradientBrush>
              </Rectangle.Fill>
            </Rectangle>
            <Grid Margin="14,12">
              <TextBlock x:Name="TilePortVersion" FontSize="30" FontWeight="Light" Foreground="#8A9099" HorizontalAlignment="Right" VerticalAlignment="Top"/>
              <StackPanel VerticalAlignment="Bottom">
                <TextBlock Text="PokePort" FontSize="19" FontWeight="Bold" Foreground="#4A4F57"/>
                <TextBlock x:Name="TilePortSub" FontSize="11.5" FontWeight="SemiBold" Foreground="#8A9099"/>
              </StackPanel>
            </Grid>
          </Grid>
        </Button>
      </UniformGrid>

      <!-- Footer: grey band, clock, round corner buttons. -->
      <Grid Grid.Row="1">
        <Path Stretch="Fill" StrokeThickness="2" Stroke="#C3C7CD" VerticalAlignment="Bottom" Height="104"
              Data="M 0,40 L 120,40 C 160,40 170,0 210,0 L 830,0 C 870,0 880,40 920,40 L 1040,40 L 1040,104 L 0,104 Z">
          <Path.Fill>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#E9EBEE" Offset="0"/><GradientStop Color="#D2D5DA" Offset="1"/></LinearGradientBrush>
          </Path.Fill>
        </Path>
        <StackPanel HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,22">
          <TextBlock x:Name="ClockText" FontSize="50" FontWeight="Light" Foreground="#9AA0A8" HorizontalAlignment="Center"/>
          <TextBlock x:Name="DateText" FontSize="17" Foreground="#9AA0A8" HorizontalAlignment="Center" Margin="0,-6,0,0"/>
        </StackPanel>
        <Button x:Name="AboutButton" Style="{StaticResource Round}" HorizontalAlignment="Left" VerticalAlignment="Bottom" Margin="22,0,0,14">
          <StackPanel>
            <TextBlock Text="PokePort" FontSize="13" FontWeight="Bold" Foreground="#8A9099" HorizontalAlignment="Center"/>
            <TextBlock x:Name="VersionText" FontSize="11" Foreground="#A5ABB3" HorizontalAlignment="Center"/>
          </StackPanel>
        </Button>
        <Button x:Name="MailButton" Style="{StaticResource Round}" HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,22,14">
          <Grid Width="40" Height="28">
            <Rectangle x:Name="MailBody" RadiusX="3" RadiusY="3" StrokeThickness="2.5" Stroke="#9AA0A8" Fill="White"/>
            <Path x:Name="MailFlap" Data="M 2,3 L 20,16 L 38,3" StrokeThickness="2.5" Stroke="#9AA0A8" StrokeLineJoin="Round"/>
            <Ellipse x:Name="MailBadge" Width="13" Height="13" Fill="#2EC4F0" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,-7,-7,0" Visibility="Collapsed"/>
          </Grid>
        </Button>
      </Grid>
    </Grid>

    <!-- ============================ CHANNEL: one game ============================ -->
    <Grid x:Name="ChannelView" Visibility="Collapsed" Margin="26,20,26,18" RenderTransformOrigin="0.5,0.4">
      <Grid.RenderTransform><ScaleTransform x:Name="ChannelScale" ScaleX="1" ScaleY="1"/></Grid.RenderTransform>
      <Grid.RowDefinitions>
        <RowDefinition Height="214"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>

      <!-- Banner -->
      <Grid Grid.Row="0">
        <Border x:Name="BannerFrame" CornerRadius="22" BorderThickness="3" BorderBrush="#C8CCD2" Background="White"/>
        <Border x:Name="BannerClip" CornerRadius="19" Margin="3" ClipToBounds="True">
          <Grid x:Name="BannerArt" ClipToBounds="True">
            <!-- Meadow banner -->
            <Grid x:Name="MeadowBanner">
              <Rectangle><Rectangle.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#4FB2EC" Offset="0"/><GradientStop Color="#CDEFFF" Offset="0.85"/></LinearGradientBrush></Rectangle.Fill></Rectangle>
              <Canvas>
                <Ellipse Canvas.Left="790" Canvas.Top="22" Width="96" Height="96" Fill="#55FFE27A"/>
                <Ellipse Canvas.Left="806" Canvas.Top="38" Width="64" Height="64" Fill="#FFCF3A"/>
                <Canvas x:Name="Clouds">
                  <Canvas.RenderTransform><TranslateTransform x:Name="CloudShift" X="0"/></Canvas.RenderTransform>
                  <Ellipse Canvas.Left="60" Canvas.Top="44" Width="150" Height="40" Fill="#EEFFFFFF"/>
                  <Ellipse Canvas.Left="104" Canvas.Top="26" Width="78" Height="48" Fill="#EEFFFFFF"/>
                  <Ellipse Canvas.Left="460" Canvas.Top="70" Width="120" Height="32" Fill="#DDFFFFFF"/>
                  <Ellipse Canvas.Left="494" Canvas.Top="56" Width="60" Height="36" Fill="#DDFFFFFF"/>
                  <Ellipse Canvas.Left="1060" Canvas.Top="40" Width="150" Height="40" Fill="#EEFFFFFF"/>
                  <Ellipse Canvas.Left="1104" Canvas.Top="22" Width="78" Height="48" Fill="#EEFFFFFF"/>
                  <Ellipse Canvas.Left="1460" Canvas.Top="70" Width="120" Height="32" Fill="#DDFFFFFF"/>
                  <Ellipse Canvas.Left="1494" Canvas.Top="56" Width="60" Height="36" Fill="#DDFFFFFF"/>
                </Canvas>
                <Ellipse Canvas.Left="-120" Canvas.Top="138" Width="640" Height="190" Fill="#8ED35F"/>
                <Ellipse Canvas.Left="380" Canvas.Top="150" Width="720" Height="190" Fill="#5FB33F"/>
                <Ellipse Canvas.Left="610" Canvas.Top="168" Width="20" Height="20" Fill="#FFF3A6"/>
                <Ellipse Canvas.Left="660" Canvas.Top="178" Width="14" Height="14" Fill="#FFFFFF"/>
                <Ellipse Canvas.Left="250" Canvas.Top="168" Width="16" Height="16" Fill="#FFD1E8"/>
              </Canvas>
            </Grid>
            <!-- Portal banner -->
            <Grid x:Name="PortalBanner" Visibility="Collapsed">
              <Rectangle><Rectangle.Fill><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#25234F" Offset="0"/><GradientStop Color="#6D5BD0" Offset="1"/></LinearGradientBrush></Rectangle.Fill></Rectangle>
              <Canvas>
                <Ellipse Canvas.Left="80" Canvas.Top="30" Width="3" Height="3" Fill="White"/>
                <Ellipse Canvas.Left="220" Canvas.Top="18" Width="2" Height="2" Fill="White"/>
                <Ellipse Canvas.Left="330" Canvas.Top="58" Width="3" Height="3" Fill="#C9F6F1"/>
                <Ellipse Canvas.Left="470" Canvas.Top="22" Width="2" Height="2" Fill="White"/>
                <Ellipse Canvas.Left="560" Canvas.Top="80" Width="2" Height="2" Fill="White"/>
                <Ellipse Canvas.Left="610" Canvas.Top="30" Width="3" Height="3" Fill="White"/>
                <Ellipse Canvas.Left="40" Canvas.Top="110" Width="2" Height="2" Fill="#C9F6F1"/>
                <Ellipse Canvas.Left="690" Canvas.Top="-40" Width="300" Height="300">
                  <Ellipse.Fill><RadialGradientBrush><GradientStop Color="#D8FFFA" Offset="0"/><GradientStop Color="#46D6C8" Offset="0.38"/><GradientStop Color="#0046D6C8" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
                </Ellipse>
                <Canvas Canvas.Left="840" Canvas.Top="110">
                  <Canvas.RenderTransform><RotateTransform x:Name="PortalSpin" Angle="0"/></Canvas.RenderTransform>
                  <Ellipse Canvas.Left="-82" Canvas.Top="-82" Width="164" Height="164" Stroke="#B9FFF6" StrokeThickness="3" StrokeDashArray="6 4"/>
                  <Ellipse Canvas.Left="-112" Canvas.Top="-112" Width="224" Height="224" Stroke="#7046D6C8" StrokeThickness="2" StrokeDashArray="2 6"/>
                </Canvas>
                <Ellipse Canvas.Left="-100" Canvas.Top="170" Width="760" Height="140" Fill="#1C1B45"/>
              </Canvas>
            </Grid>
          </Grid>
        </Border>
        <Border x:Name="BannerCover" Visibility="Collapsed" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,44,0" Width="128" Height="178" CornerRadius="8" BorderBrush="White" BorderThickness="3">
              <Border.Background><ImageBrush x:Name="BannerCoverImage" Stretch="UniformToFill"/></Border.Background>
              <Border.Effect><DropShadowEffect ShadowDepth="2" BlurRadius="8" Color="#000000" Opacity="0.35"/></Border.Effect>
            </Border>
        <StackPanel Margin="34,0,0,24" VerticalAlignment="Bottom">
          <TextBlock x:Name="BannerTitle" FontSize="44" FontWeight="Bold" Foreground="White">
            <TextBlock.Effect><DropShadowEffect x:Name="BannerTitleShadow" ShadowDepth="2" BlurRadius="6" Color="#2C5A16" Opacity="0.8"/></TextBlock.Effect>
          </TextBlock>
          <TextBlock x:Name="BannerSub" FontSize="17" FontWeight="SemiBold" Foreground="White" Margin="2,-4,0,0">
            <TextBlock.Effect><DropShadowEffect ShadowDepth="1" BlurRadius="4" Color="#33000000" Opacity="0.9"/></TextBlock.Effect>
          </TextBlock>
        </StackPanel>
        <Border x:Name="BannerChip" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="30,22,0,0" CornerRadius="12" Padding="12,3" Background="#E6FFFFFF">
          <TextBlock x:Name="BannerChipText" FontSize="13" FontWeight="SemiBold"/>
        </Border>
      </Grid>

      <!-- Notice (PokéPark 2 in development, or another game installing) -->
      <Border x:Name="NoticeBar" Grid.Row="1" Visibility="Collapsed" Margin="0,12,0,0" CornerRadius="14" Padding="16,9" Background="#FFF6D9" BorderBrush="#F0D58A" BorderThickness="2">
        <TextBlock x:Name="NoticeText" FontSize="13" Foreground="#6B5410" TextWrapping="Wrap"/>
      </Border>

      <!-- Panels -->
      <Grid Grid.Row="2" Margin="0,12,0,0">
        <Grid.ColumnDefinitions><ColumnDefinition Width="1.45*"/><ColumnDefinition Width="14"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <Border Grid.Column="0" Style="{StaticResource Panel}">
          <StackPanel>
            <TextBlock x:Name="DiscHeader" Style="{StaticResource Heading}"/>
            <DockPanel>
              <Button x:Name="BrowseDirButton" DockPanel.Dock="Right" Style="{StaticResource Pill}" FontSize="13" MinWidth="0" Padding="14,4" Margin="6,0,0,0"/>
              <Button x:Name="BrowseButton" DockPanel.Dock="Right" Style="{StaticResource Pill}" FontSize="13" MinWidth="0" Padding="14,4" Margin="8,0,0,0"/>
              <Border CornerRadius="12" BorderThickness="2" BorderBrush="#D3D7DC" Background="#F7F8FA" Padding="8,0">
                <TextBox x:Name="DiscBox" FontSize="13" BorderThickness="0" Background="Transparent" VerticalContentAlignment="Center" Height="30"/>
              </Border>
            </DockPanel>
            <TextBlock x:Name="DiscHint" FontSize="11.5" Foreground="#8A9099" TextWrapping="Wrap" Margin="2,6,0,0"/>
            <TextBlock x:Name="StepsHeader" Style="{StaticResource Heading}" Margin="0,14,0,6"/>
            <UniformGrid x:Name="StepsPanel" Columns="2"/>
            <Grid Margin="0,12,0,0" Height="20">
              <Border CornerRadius="10" Background="#ECEEF1" BorderBrush="#D3D7DC" BorderThickness="1.5"/>
              <Border x:Name="ProgressFill" CornerRadius="10" HorizontalAlignment="Left" Width="0">
                <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="0,1"><GradientStop Color="#6ADAF8" Offset="0"/><GradientStop Color="#1FA9DD" Offset="1"/></LinearGradientBrush></Border.Background>
              </Border>
              <TextBlock x:Name="ProgressText" HorizontalAlignment="Center" VerticalAlignment="Center" FontWeight="SemiBold" Foreground="#4A4F57" FontSize="11.5"/>
            </Grid>
            <TextBlock x:Name="StatusText" Margin="2,8,0,0" FontSize="12.5" Foreground="#4A4F57" TextWrapping="Wrap"/>
          </StackPanel>
        </Border>
        <Border Grid.Column="2" Style="{StaticResource Panel}">
          <StackPanel>
            <TextBlock x:Name="OptionsHeader" Style="{StaticResource Heading}"/>
            <Grid>
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
              <Grid.RowDefinitions><RowDefinition/><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
              <TextBlock x:Name="FrameModeLabel" Grid.Row="0" VerticalAlignment="Center" Margin="0,0,10,6" FontSize="13"/>
              <ComboBox x:Name="FrameModeBox" Grid.Row="0" Grid.Column="1" Margin="0,0,0,6"/>
              <TextBlock x:Name="ResolutionLabel" Grid.Row="1" VerticalAlignment="Center" Margin="0,0,10,6" FontSize="13"/>
              <ComboBox x:Name="ResolutionBox" Grid.Row="1" Grid.Column="1" Margin="0,0,0,6"/>
              <TextBlock x:Name="ApiLabel" Grid.Row="2" VerticalAlignment="Center" Margin="0,0,10,6" FontSize="13"/>
              <ComboBox x:Name="ApiBox" Grid.Row="2" Grid.Column="1" Margin="0,0,0,6"/>
            </Grid>
            <CheckBox x:Name="WidescreenBox"/>
            <CheckBox x:Name="FullscreenBox"/>
            <TextBlock x:Name="InGameText" Margin="0,8,0,0" FontSize="11.5" Foreground="#8A9099" TextWrapping="Wrap"/>
          </StackPanel>
        </Border>
      </Grid>

      <!-- Secondary actions -->
      <StackPanel Grid.Row="3" Orientation="Horizontal" Margin="6,12,0,0">
        <Button x:Name="FolderButton" Style="{StaticResource Link}"/>
        <Button x:Name="ShortcutButton" Style="{StaticResource Link}"/>
        <Button x:Name="DiagButton" Style="{StaticResource Link}"/>
        <Button x:Name="ShareButton" Style="{StaticResource Link}"/>
        <Button x:Name="LogButton" Style="{StaticResource Link}"/>
      </StackPanel>

      <!-- Channel buttons, as on a Wii channel screen -->
      <Grid Grid.Row="4" Margin="0,12,0,0">
        <Button x:Name="MenuButton" Style="{StaticResource Pill}" HorizontalAlignment="Left"/>
        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
          <Button x:Name="InstallButton" Style="{StaticResource Pill}" Margin="0,0,14,0"/>
          <Button x:Name="PlayButton" Style="{StaticResource PlayPill}"/>
        </StackPanel>
      </Grid>
    </Grid>

    <!-- ============================ Overlay: messages / log ============================ -->
    <Grid x:Name="Overlay" Visibility="Collapsed" Background="#B3F3F4F6">
      <Border x:Name="MessagePanel" Width="620" VerticalAlignment="Center" HorizontalAlignment="Center" Style="{StaticResource Panel}" Padding="26,22">
        <StackPanel>
          <TextBlock x:Name="MessageTitle" FontSize="20" FontWeight="SemiBold" Foreground="#4A4F57"/>
          <TextBlock x:Name="MessageText" FontSize="14" Foreground="#4A4F57" TextWrapping="Wrap" Margin="0,10,0,18"/>
          <WrapPanel HorizontalAlignment="Right">
            <Button x:Name="SkipButton" Style="{StaticResource Link}" VerticalAlignment="Center"/>
            <Button x:Name="NotesButton" Style="{StaticResource Link}" VerticalAlignment="Center"/>
            <Button x:Name="CheckUpdatesButton" Style="{StaticResource Pill}" FontSize="14" MinWidth="0" Margin="0,0,10,0"/>
            <Button x:Name="LaterButton" Style="{StaticResource Pill}" FontSize="14" MinWidth="0" Margin="0,0,10,0"/>
            <Button x:Name="UpdateButton" Style="{StaticResource PlayPill}" FontSize="15" MinWidth="0"/>
          </WrapPanel>
          <TextBlock x:Name="LegalText" FontSize="11" Foreground="#8A9099" TextWrapping="Wrap" Margin="0,18,0,0"/>
        </StackPanel>
      </Border>
      <Border x:Name="LogPanel" Visibility="Collapsed" Margin="40,34" Style="{StaticResource Panel}">
        <DockPanel>
          <DockPanel DockPanel.Dock="Top" Margin="0,0,0,10">
            <Button x:Name="LogCloseButton" DockPanel.Dock="Right" Style="{StaticResource Pill}" FontSize="13" MinWidth="0" Padding="16,4"/>
            <TextBlock x:Name="LogTitle" FontSize="17" FontWeight="SemiBold" VerticalAlignment="Center"/>
          </DockPanel>
          <TextBox x:Name="LogBox" FontFamily="Consolas" FontSize="11" IsReadOnly="True" BorderThickness="0" Background="#F7F8FA"
                   VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"/>
        </DockPanel>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
$window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($node in $xaml.SelectNodes('//*[@*[local-name()="Name"]]')) {
    $name = $node.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml')
    if ($name) { $ui[$name] = $window.FindName($name) }
}
$iconPath = Join-Path $PSScriptRoot 'assets\icon.ico'
if (Test-Path $iconPath) {
    # Decode from memory: a file-backed BitmapFrame keeps icon.ico locked, and the updater must be able to replace it.
    $iconStream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($iconPath))
    $window.Icon = [Windows.Media.Imaging.BitmapFrame]::Create($iconStream, [Windows.Media.Imaging.BitmapCreateOptions]::None,
        [Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
}
$animate = [Windows.SystemParameters]::ClientAreaAnimation -and -not $env:POKEPARK_LAUNCHER_SNAPSHOT

# Rounded clip for the banner art (ClipToBounds only clips to the rectangle).
$ui.BannerClip.Add_SizeChanged({
    $rect = New-Object Windows.Rect(0, 0, $this.ActualWidth, $this.ActualHeight)
    $this.Clip = New-Object Windows.Media.RectangleGeometry($rect, 19, 19)
})
# The empty channel slots that complete the 4 x 3 grid.
for ($i = $ui.TileGrid.Children.Count; $i -lt 12; $i++) {
    $slot = New-Object Windows.Controls.Border
    $slot.Margin = '7'; $slot.CornerRadius = '17'; $slot.BorderThickness = '3'
    $slot.BorderBrush = '#DADDE1'; $slot.Background = '#F8F9FA'
    [void]$ui.TileGrid.Children.Add($slot)
}

$ui.TilePokeParkTitle.Text = $Games.pokepark.Title
$ui.TilePokeParkSub.Text = $Games.pokepark.Subtitle
$ui.TilePokePark2Title.Text = $Games.pokepark2.Title
$ui.TilePokePark2Sub.Text = $Games.pokepark2.Subtitle
$ui.TilePortVersion.Text = "v$LocalVersion"
$ui.TilePortSub.Text = $S.PortTile
$ui.VersionText.Text = "v$LocalVersion"
$ui.DiscHint.Text = $S.DiscHint
$ui.BrowseButton.Content = $S.Browse
$ui.BrowseDirButton.Content = $S.BrowseDir
$ui.StepsHeader.Text = $S.StepsHeader
$ui.PlayButton.Content = $S.Play
$ui.MenuButton.Content = $S.Menu
$ui.FolderButton.Content = $S.OpenFolder
$ui.ShortcutButton.Content = $S.Shortcut
$ui.DiagButton.Content = $S.Diagnostic
$ui.ShareButton.Content = $S.ShareShaders
$ui.LogButton.Content = $S.ShowLog
$ui.LogTitle.Text = $S.ShowLog
$ui.LogCloseButton.Content = $S.Close
$ui.OptionsHeader.Text = $S.Options
$ui.WidescreenBox.Content = $S.Widescreen
$ui.FullscreenBox.Content = $S.Fullscreen
$ui.ResolutionLabel.Text = $S.Resolution
$ui.ApiLabel.Text = $S.GraphicsApi
$ui.FrameModeLabel.Text = $S.FrameMode
$ui.InGameText.Text = $S.InGame
$ui.LegalText.Text = $S.Legal
$ui.CheckUpdatesButton.Content = $S.CheckUpdates
$ui.NotesButton.Content = $S.SeeNotes
$ui.UpdateButton.Content = $S.UpdateNow
$ui.LaterButton.Content = $S.Later
$ui.SkipButton.Content = $S.Skip

# --- Covers ------------------------------------------------------------------------------------------
# Box art is never shipped with the port. Like Dolphin, the launcher downloads each game's cover from GameTDB
# (by game ID) the first time it opens and keeps it in .build\covers; without internet the drawn art stays.
$CoverDir = Join-Path $LogDir 'covers'
$CoverUrls = @('https://art.gametdb.com/wii/coverHQ/US/{0}.png', 'https://art.gametdb.com/wii/coverM/US/{0}.png',
               'https://art.gametdb.com/wii/cover/US/{0}.png')
if ($env:POKEPORT_COVER_URL) { $CoverUrls = @($env:POKEPORT_COVER_URL) }
function Get-CoverPath($Game) { Join-Path $CoverDir "$($Game.Code).png" }
function Get-CoverImage($Game) {
    $path = Get-CoverPath $Game
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    try {
        # From memory, so the file is not kept locked.
        $stream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($path))
        $image = New-Object Windows.Media.Imaging.BitmapImage
        $image.BeginInit()
        $image.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $image.StreamSource = $stream
        $image.EndInit()
        $image.Freeze()
        return $image
    } catch {
        Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue   # damaged download: fetch again next time
        return $null
    }
}
function Show-Cover($Border, $Brush, $Image) {
    $Brush.ImageSource = $Image
    $Border.Visibility = $(if ($Image) { 'Visible' } else { 'Collapsed' })
}
function Update-Covers {
    Show-Cover $ui.CoverPokePark $ui.CoverPokeParkImage (Get-CoverImage $Games.pokepark)
    Show-Cover $ui.CoverPokePark2 $ui.CoverPokePark2Image (Get-CoverImage $Games.pokepark2)
    Show-Cover $ui.BannerCover $ui.BannerCoverImage (Get-CoverImage $script:game)
}

$script:coverQueue = New-Object Collections.Queue
$script:coverTask = $null
$script:coverJob = $null
$coverTimer = New-Object Windows.Threading.DispatcherTimer
$coverTimer.Interval = [TimeSpan]::FromMilliseconds(300)
function Start-NextCoverDownload {
    $script:coverTask = $null
    while ($script:coverQueue.Count -gt 0) {
        $job = $script:coverQueue.Dequeue()
        try {
            $client = New-UpdateClient $false
            $script:coverJob = $job
            $script:coverTask = $client.GetByteArrayAsync($job.Url)
            return
        } catch {}
    }
    $coverTimer.Stop()
}
$coverTimer.Add_Tick({
    $task = $script:coverTask
    if ($task -and -not $task.IsCompleted) { return }
    if ($task) {
        $job = $script:coverJob
        $bytes = $(if ($task.Status -eq 'RanToCompletion') { $task.Result } else { $null })
        # A real PNG (signature 89 50 4E 47) of a sensible size; anything else is an error page.
        if ($bytes -and $bytes.Length -gt 2000 -and $bytes[0] -eq 0x89 -and $bytes[1] -eq 0x50) {
            try {
                [IO.Directory]::CreateDirectory($CoverDir) | Out-Null
                [IO.File]::WriteAllBytes((Get-CoverPath $job.Game), $bytes)
                Update-Covers
            } catch {}
            # This game is done: drop its remaining (smaller) fallbacks.
            $rest = @($script:coverQueue.ToArray() | Where-Object { $_.Game.Id -ne $job.Game.Id })
            $script:coverQueue.Clear()
            foreach ($r in $rest) { $script:coverQueue.Enqueue($r) }
        }
    }
    Start-NextCoverDownload
})
function Start-CoverDownloads {
    foreach ($g in $Games.Values) {
        if (Test-Path -LiteralPath (Get-CoverPath $g)) { continue }
        foreach ($url in $CoverUrls) { $script:coverQueue.Enqueue([pscustomobject]@{ Game = $g; Url = ($url -f $g.Code) }) }
    }
    if ($script:coverQueue.Count -gt 0) { Start-NextCoverDownload; if ($script:coverTask) { $coverTimer.Start() } }
}

# --- Clock -------------------------------------------------------------------------------------------
function Update-Clock {
    $now = Get-Date
    $ui.ClockText.Text = $now.ToString('HH:mm')
    $day = $now.ToString('ddd').TrimEnd('.')
    $ui.DateText.Text = ($day.Substring(0, 1).ToUpper() + $day.Substring(1)) + ' ' + $now.ToString('d/M')
}
$clockTimer = New-Object Windows.Threading.DispatcherTimer
$clockTimer.Interval = [TimeSpan]::FromSeconds(10)
$clockTimer.Add_Tick({ Update-Clock })
Update-Clock
$clockTimer.Start()

# --- Steps list --------------------------------------------------------------------------------------
$stepRows = @{}
foreach ($id in $S.Steps.Keys) {
    $row = New-Object Windows.Controls.StackPanel
    $row.Orientation = 'Horizontal'
    $row.Margin = '0,2,0,2'
    $dot = New-Object Windows.Controls.TextBlock
    $dot.Width = 22; $dot.FontSize = 14; $dot.FontWeight = 'Bold'
    $label = New-Object Windows.Controls.TextBlock
    $label.FontSize = 12.5; $label.Text = $S.Steps[$id]; $label.Foreground = '#4A4F57'
    [void]$row.Children.Add($dot); [void]$row.Children.Add($label)
    [void]$ui.StepsPanel.Children.Add($row)
    $stepRows[$id] = $dot
}
function Show-StepDot([string]$Id, [string]$State) {
    $dot = $stepRows[$Id]
    if (-not $dot) { return }
    switch ($State) {
        'running' { $dot.Text = [char]0x25CF; $dot.Foreground = '#2EC4F0' }
        'done'    { $dot.Text = [char]0x2714; $dot.Foreground = '#4BA83A' }
        'error'   { $dot.Text = [char]0x2716; $dot.Foreground = '#D9433B' }
        default   { $dot.Text = [char]0x25CB; $dot.Foreground = '#B4B9C0' }
    }
}
function Show-Progress([int]$Percent) {
    $Percent = [Math]::Max(0, [Math]::Min(100, $Percent))
    $width = $ui.ProgressFill.Parent.ActualWidth
    if ($width -le 0) { $width = 540 }
    $ui.ProgressFill.Width = [Math]::Max(0, ($width * $Percent / 100.0))
    $ui.ProgressFill.Visibility = $(if ($Percent -le 0) { 'Hidden' } else { 'Visible' })
    $ui.ProgressText.Text = "$Percent %"
}
# Model setters: they always record the state for the game and repaint only when that game is on screen.
function Set-StepState([string]$GameId, [string]$Id, [string]$State) {
    $script:model[$GameId].Steps[$Id] = $State
    if ($script:game.Id -eq $GameId) { Show-StepDot $Id $State }
}
function Set-Progress([string]$GameId, [int]$Percent) {
    $script:model[$GameId].Percent = $Percent
    if ($script:game.Id -eq $GameId) { Show-Progress $Percent }
}
function Set-Status([string]$GameId, [string]$Text) {
    $script:model[$GameId].Status = $Text
    if ($script:game.Id -eq $GameId) { $ui.StatusText.Text = $Text }
}

# --- Settings (launcher + game config) ---------------------------------------------------------------
$script:skippedVersion = ''
$script:crashSeen = @{ pokepark = ''; pokepark2 = '' }
$script:discs = @{ pokepark = ''; pokepark2 = '' }
function Read-LauncherSettings {
    if (-not (Test-Path $SettingsPath)) { return }
    try {
        $loaded = Get-Content $SettingsPath -Raw | ConvertFrom-Json
        if ($loaded.PSObject.Properties['skip']) { $script:skippedVersion = [string]$loaded.skip }
        # 'disc' and 'crash' are PokéPark Wii's (the keys of launchers before PokéPark 2).
        if ($loaded.PSObject.Properties['disc']) { $script:discs.pokepark = [string]$loaded.disc }
        if ($loaded.PSObject.Properties['crash']) { $script:crashSeen.pokepark = [string]$loaded.crash }
        if ($loaded.PSObject.Properties['disc2']) { $script:discs.pokepark2 = [string]$loaded.disc2 }
        if ($loaded.PSObject.Properties['crash2']) { $script:crashSeen.pokepark2 = [string]$loaded.crash2 }
    } catch {}
}
function Save-LauncherSettings {
    [pscustomobject]@{
        disc = $script:discs.pokepark; disc2 = $script:discs.pokepark2; skip = $script:skippedVersion
        crash = $script:crashSeen.pokepark; crash2 = $script:crashSeen.pokepark2
    } | ConvertTo-Json | Set-Content $SettingsPath
}

function Get-ConfigText { $p = $script:game.ConfigPath; if (Test-Path $p) { ([IO.File]::ReadAllText($p)).TrimStart([char]0xFEFF) } else { '' } }
function Set-ConfigValue([string]$Section, [string]$Key, [string]$Value) {
    $path = $script:game.ConfigPath
    if (-not (Test-Path $path)) { return }
    $text = Get-ConfigText
    $pattern = "(?m)^$([regex]::Escape($Key))\s*=.*$"
    if ([regex]::IsMatch($text, $pattern)) {
        $text = [regex]::Replace($text, $pattern, "$Key = $Value")
    } elseif ([regex]::IsMatch($text, "(?m)^\[$Section\]\s*$")) {
        $text = [regex]::Replace($text, "(?m)^\[$Section\]\s*$", "[$Section]`r`n$Key = $Value", 1)
    } else {
        $text = $text.TrimEnd() + "`r`n`r`n[$Section]`r`n$Key = $Value`r`n"
    }
    [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding($false)))
}
function Get-ConfigValue([string]$Key) {
    $m = [regex]::Match((Get-ConfigText), "(?m)^$([regex]::Escape($Key))\s*=\s*(.+?)\s*$")
    if ($m.Success) { return $m.Groups[1].Value.Trim('"') }
    return $null
}

$resolutions = [ordered]@{ 'Auto' = '0'; '1x (Wii)' = '1'; '2x' = '2'; '3x' = '3'; '4x' = '4' }
$apis = [ordered]@{ 'Auto' = 'auto'; 'Direct3D 12' = 'd3d12'; 'Vulkan' = 'vulkan' }
foreach ($k in $apis.Keys) { [void]$ui.ApiBox.Items.Add($k) }
foreach ($k in $resolutions.Keys) { [void]$ui.ResolutionBox.Items.Add($k) }
$loadingOptions = $false
function Update-OptionsFromConfig {
    $script:loadingOptions = $true
    try {
        $installed = Test-Path $script:game.ConfigPath
        # Native 60 fps is a PokéPark Wii engine patch; the other games offer interpolation only.
        $ui.FrameModeBox.Items.Clear()
        foreach ($k in $S.FrameModes.Keys) {
            if ($k -eq 'native60' -and -not $script:game.Native60) { continue }
            [void]$ui.FrameModeBox.Items.Add($S.FrameModes[$k])
        }
        foreach ($c in @($ui.WidescreenBox, $ui.FullscreenBox, $ui.ResolutionBox, $ui.FrameModeBox, $ui.ApiBox)) { $c.IsEnabled = $installed }
        $ui.WidescreenBox.IsChecked = ((Get-ConfigValue 'force_aspect') -ne 'false')
        $ui.FullscreenBox.IsChecked = ((Get-ConfigValue 'display_mode') -eq 'borderless')
        $res = Get-ConfigValue 'resolution_multiplier'
        $selected = 'Auto'
        foreach ($k in $resolutions.Keys) { if ($res -and [double]$res -eq [double]$resolutions[$k]) { $selected = $k } }
        $ui.ResolutionBox.SelectedItem = $selected
        $native = $script:game.Native60 -and ((Get-ConfigValue 'native_60fps') -ne 'false')
        $interp = Get-ConfigValue 'frame_interpolation_fps'
        $mode = $(if ($native) { 'native60' } elseif ($interp -and [int]$interp -ge 60) { 'interp60' } else { 'original' })
        $ui.FrameModeBox.SelectedItem = $S.FrameModes[$mode]
        $api = Get-ConfigValue 'graphics_api'
        $apiSelected = 'Auto'
        foreach ($k in $apis.Keys) { if ($api -eq $apis[$k]) { $apiSelected = $k } }
        $ui.ApiBox.SelectedItem = $apiSelected
    } finally {
        $script:loadingOptions = $false
    }
}
$ui.WidescreenBox.Add_Click({ if (-not $loadingOptions) { Set-ConfigValue 'video' 'force_aspect' ($(if ($ui.WidescreenBox.IsChecked) { 'true' } else { 'false' })) } })
$ui.FullscreenBox.Add_Click({ if (-not $loadingOptions) { Set-ConfigValue 'video' 'display_mode' ($(if ($ui.FullscreenBox.IsChecked) { '"borderless"' } else { '"windowed"' })) } })
$ui.FrameModeBox.Add_SelectionChanged({
    if ($loadingOptions -or -not $ui.FrameModeBox.SelectedItem) { return }
    $label = [string]$ui.FrameModeBox.SelectedItem
    $mode = @($S.FrameModes.Keys | Where-Object { $S.FrameModes[$_] -eq $label })[0]
    switch ($mode) {
        'native60' { Set-ConfigValue 'video' 'native_60fps' 'true';  Set-ConfigValue 'video' 'frame_interpolation_fps' '0' }
        'interp60' { Set-ConfigValue 'video' 'native_60fps' 'false'; Set-ConfigValue 'video' 'frame_interpolation_fps' '60' }
        'original' { Set-ConfigValue 'video' 'native_60fps' 'false'; Set-ConfigValue 'video' 'frame_interpolation_fps' '0' }
    }
})
$ui.ApiBox.Add_SelectionChanged({
    if (-not $loadingOptions -and $ui.ApiBox.SelectedItem) {
        Set-ConfigValue 'video' 'graphics_api' ('"' + $apis[[string]$ui.ApiBox.SelectedItem] + '"')
    }
})
$ui.ResolutionBox.Add_SelectionChanged({
    if (-not $loadingOptions -and $ui.ResolutionBox.SelectedItem) {
        Set-ConfigValue 'video' 'resolution_multiplier' $resolutions[[string]$ui.ResolutionBox.SelectedItem]
    }
})

# --- Workers and game processes ----------------------------------------------------------------------
$script:process = $null
$script:workerGame = $null      # game id of a running build, $null for an update
$script:gameProcess = $null
$script:gameProcessId = $null

function Test-WorkerRunning { return [bool]($script:process -and -not $script:process.HasExited) }

function Test-GameRunning($Game) {
    $running = Get-Process -Name $Game.Exe -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith($Game.InstallDir, [StringComparison]::OrdinalIgnoreCase) }
    return [bool]$running
}
function Test-AnyGameRunning { foreach ($g in $Games.Values) { if (Test-GameRunning $g) { return $true } }; return $false }

function Get-BuiltVersion($Game) {
    $file = Join-Path $Game.StateDir 'built_version.txt'
    if (Test-Path $file) { return (Get-Content -LiteralPath $file -Raw).Trim() }
    return ''
}

# Chip on each tile and on the banner.
function Get-GameChip($Game) {
    if ((Test-WorkerRunning) -and $script:workerGame -eq $Game.Id) { return @{ Text = $S.ChipBusy; Color = '#1593C6' } }
    if (Test-Path $Game.GameExe) {
        if ((Get-BuiltVersion $Game) -ne $LocalVersion) { return @{ Text = $S.ChipRebuild; Color = '#B7791F' } }
        return @{ Text = $S.ChipReady; Color = '#3F7A26' }
    }
    if ($Game.Experimental) { return @{ Text = $S.ChipTesting; Color = '#5A48B8' } }
    return @{ Text = $S.ChipNew; Color = '#7A8089' }
}
function Update-Tiles {
    $chip = Get-GameChip $Games.pokepark
    $ui.ChipPokeParkText.Text = $chip.Text; $ui.ChipPokeParkText.Foreground = $chip.Color
    $chip = Get-GameChip $Games.pokepark2
    $ui.ChipPokePark2Text.Text = $chip.Text; $ui.ChipPokePark2Text.Foreground = $chip.Color
    $chip = Get-GameChip $script:game
    $ui.BannerChipText.Text = $chip.Text; $ui.BannerChipText.Foreground = $chip.Color
}

# Fills the model from what is on disk, unless a build for that game is running (its log owns the model).
function Update-GameModel($Game) {
    if ((Test-WorkerRunning) -and $script:workerGame -eq $Game.Id) { return }
    $m = $script:model[$Game.Id]
    if (Test-Path $Game.GameExe) {
        foreach ($id in $S.Steps.Keys) { $m.Steps[$id] = 'done' }
        $m.Percent = 100
        $m.Status = $S.Ready
        # The game was built from another version (e.g. new files copied by hand): ask for a rebuild.
        if ((Get-BuiltVersion $Game) -ne $LocalVersion) {
            foreach ($id in @('translate', 'build', 'install')) { $m.Steps[$id] = 'pending' }
            $m.Status = $S.NeedsRebuild -f "v$LocalVersion"
        }
    } elseif (-not $m.Failed) {
        foreach ($id in $S.Steps.Keys) {
            $done = Test-Path -LiteralPath (Join-Path $(if ($id -eq 'toolchain' -or $id -eq 'deps') { Join-Path $LogDir 'state' } else { $Game.StateDir }) "$id.ok")
            $m.Steps[$id] = $(if ($done) { 'done' } else { 'pending' })
        }
        $m.Percent = 0
        $m.Status = $S.NotInstalled
    }
}

function Update-Buttons {
    $g = $script:game
    $installed = Test-Path $g.GameExe
    $worker = Test-WorkerRunning
    $buildingThis = $worker -and $script:workerGame -eq $g.Id
    $updating = $worker -and -not $script:workerGame
    $ui.PlayButton.IsEnabled = $installed -and -not $buildingThis -and -not $updating -and -not $script:diagProcess
    $ui.InstallButton.IsEnabled = -not $worker
    $ui.InstallButton.Content = $(if ($installed) { $S.Reinstall } else { $S.Install })
    $ui.BrowseButton.IsEnabled = -not $buildingThis
    $ui.BrowseDirButton.IsEnabled = -not $buildingThis
    foreach ($b in @($ui.FolderButton, $ui.ShortcutButton, $ui.DiagButton, $ui.ShareButton)) { $b.IsEnabled = $installed }
    $ui.CheckUpdatesButton.IsEnabled = -not $worker
    $ui.UpdateButton.IsEnabled = -not $worker
    # Notice: development warning, or another game's build running.
    $notice = ''
    if ($worker -and $script:workerGame -and $script:workerGame -ne $g.Id) { $notice = $S.OtherBusy -f $Games[$script:workerGame].Title }
    elseif ($g.Experimental) { $notice = $S.Experimental }
    $ui.NoticeText.Text = $notice
    $ui.NoticeBar.Visibility = $(if ($notice) { 'Visible' } else { 'Collapsed' })
    Update-Tiles
}

function Show-GameState {
    $g = $script:game
    Update-GameModel $g
    $m = $script:model[$g.Id]
    foreach ($id in $S.Steps.Keys) { Show-StepDot $id ([string]$m.Steps[$id]) }
    Show-Progress $m.Percent
    $ui.StatusText.Text = $m.Status
    Update-OptionsFromConfig
    Update-Buttons
}

# --- Navigation --------------------------------------------------------------------------------------
$script:banner = $null
function Start-BannerMotion {
    if (-not $animate) { return }
    $ui.CloudShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $null)
    $ui.PortalSpin.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
    if ($script:game.Id -eq 'pokepark') {
        $a = New-Object Windows.Media.Animation.DoubleAnimation(0, -1000, [Windows.Duration][TimeSpan]::FromSeconds(90))
        $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $ui.CloudShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $a)
    } else {
        $a = New-Object Windows.Media.Animation.DoubleAnimation(0, 360, [Windows.Duration][TimeSpan]::FromSeconds(40))
        $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $ui.PortalSpin.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $a)
    }
}
function Stop-BannerMotion {
    $ui.CloudShift.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, $null)
    $ui.PortalSpin.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
}

function Show-Channel($Game) {
    $script:game = $Game
    $isMeadow = $Game.Id -eq 'pokepark'
    $ui.MeadowBanner.Visibility = $(if ($isMeadow) { 'Visible' } else { 'Collapsed' })
    $ui.PortalBanner.Visibility = $(if ($isMeadow) { 'Collapsed' } else { 'Visible' })
    $ui.BannerTitle.Text = $Game.Title
    $ui.BannerSub.Text = $Game.Subtitle
    $ui.BannerTitleShadow.Color = [Windows.Media.ColorConverter]::ConvertFromString($(if ($isMeadow) { '#2C5A16' } else { '#120F38' }))
    $ui.DiscHeader.Text = (T 'Tu disco de {0} (USA, {1})' 'Your {0} disc (USA, {1})') -f $Game.Title, $Game.Code
    $ui.DiscBox.Text = $script:discs[$Game.Id]
    Show-Cover $ui.BannerCover $ui.BannerCoverImage (Get-CoverImage $Game)
    Show-GameState
    $ui.HomeView.Visibility = 'Collapsed'
    $ui.ChannelView.Visibility = 'Visible'
    if ($animate) {
        # The one transition: the channel opens from the grid, as a Wii channel does.
        $d = [TimeSpan]::FromMilliseconds(220)
        $ease = New-Object Windows.Media.Animation.CubicEase
        $ease.EasingMode = 'EaseOut'
        foreach ($p in @([Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty)) {
            $a = New-Object Windows.Media.Animation.DoubleAnimation(0.9, 1.0, [Windows.Duration]$d)
            $a.EasingFunction = $ease
            $ui.ChannelScale.BeginAnimation($p, $a)
        }
        $f = New-Object Windows.Media.Animation.DoubleAnimation(0.0, 1.0, [Windows.Duration]$d)
        $ui.ChannelView.BeginAnimation([Windows.UIElement]::OpacityProperty, $f)
    }
    Start-BannerMotion
}
function Show-Home {
    Stop-BannerMotion
    $ui.ChannelView.Visibility = 'Collapsed'
    $ui.HomeView.Visibility = 'Visible'
    Update-Tiles
    if ($animate) {
        $f = New-Object Windows.Media.Animation.DoubleAnimation(0.0, 1.0, [Windows.Duration][TimeSpan]::FromMilliseconds(180))
        $ui.HomeView.BeginAnimation([Windows.UIElement]::OpacityProperty, $f)
    }
}
$ui.TilePokePark.Add_Click({ Show-Channel $Games.pokepark })
$ui.TilePokePark2.Add_Click({ Show-Channel $Games.pokepark2 })
$ui.MenuButton.Add_Click({ Show-Home })
$window.Add_KeyDown({
    if ($_.Key -eq 'Escape') {
        if ($ui.Overlay.Visibility -eq 'Visible') { Hide-Overlay } elseif ($ui.ChannelView.Visibility -eq 'Visible') { Show-Home }
    }
})

# --- Overlay (messages, log) -------------------------------------------------------------------------
function Hide-Overlay { $ui.Overlay.Visibility = 'Collapsed' }
function Show-Messages {
    $ui.LogPanel.Visibility = 'Collapsed'
    $ui.MessagePanel.Visibility = 'Visible'
    $release = $script:latestRelease
    $isNewer = $release -and ((ConvertTo-VersionObject $release.Tag) -gt (ConvertTo-VersionObject $LocalVersion))
    $ui.MessageTitle.Text = $S.Messages
    if ($isNewer) {
        $ui.MessageText.Text = $S.NewVersion -f $release.Tag
        foreach ($b in @($ui.NotesButton, $ui.UpdateButton, $ui.LaterButton, $ui.SkipButton)) { $b.Visibility = 'Visible' }
        $ui.CheckUpdatesButton.Visibility = 'Collapsed'
    } else {
        $ui.MessageText.Text = $S.NoMessages -f "v$LocalVersion"
        foreach ($b in @($ui.NotesButton, $ui.UpdateButton, $ui.SkipButton)) { $b.Visibility = 'Collapsed' }
        $ui.LaterButton.Visibility = 'Visible'
        $ui.LaterButton.Content = $S.Close
        $ui.CheckUpdatesButton.Visibility = 'Visible'
    }
    if ($isNewer) { $ui.LaterButton.Content = $S.Later }
    $ui.Overlay.Visibility = 'Visible'
}
function Show-LogPanel {
    $ui.MessagePanel.Visibility = 'Collapsed'
    $ui.LogPanel.Visibility = 'Visible'
    $ui.Overlay.Visibility = 'Visible'
    $ui.LogBox.ScrollToEnd()
}
$ui.MailButton.Add_Click({ Show-Messages })
$ui.TilePort.Add_Click({ Show-Messages })
$ui.AboutButton.Add_Click({ Show-Messages })
$ui.LogButton.Add_Click({ Show-LogPanel })
$ui.LogCloseButton.Add_Click({ Hide-Overlay })
$ui.Overlay.Add_MouseLeftButtonDown({ if ($_.OriginalSource -eq $ui.Overlay) { Hide-Overlay } })

function Set-MailState([bool]$HasMail) {
    $ui.MailBadge.Visibility = $(if ($HasMail) { 'Visible' } else { 'Collapsed' })
    $color = $(if ($HasMail) { '#1FA9DD' } else { '#9AA0A8' })
    $ui.MailBody.Stroke = $color
    $ui.MailFlap.Stroke = $color
    $ui.TilePortSub.Text = $(if ($HasMail) { $S.NewVersion -f $script:latestRelease.Tag } else { $S.PortTile })
    $ui.TilePortSub.Foreground = $(if ($HasMail) { '#1593C6' } else { '#8A9099' })
    if ($animate) {
        if ($HasMail) {
            # A slow pulse, the way the Wii Menu's envelope blinks for new mail.
            $a = New-Object Windows.Media.Animation.DoubleAnimation(1.0, 0.25, [Windows.Duration][TimeSpan]::FromSeconds(1.1))
            $a.AutoReverse = $true
            $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
            $ui.MailBadge.BeginAnimation([Windows.UIElement]::OpacityProperty, $a)
        } else {
            $ui.MailBadge.BeginAnimation([Windows.UIElement]::OpacityProperty, $null)
        }
    }
}

# --- Disc choice -------------------------------------------------------------------------------------
Read-LauncherSettings
$ui.DiscBox.Add_TextChanged({ $script:discs[$script:game.Id] = $ui.DiscBox.Text })
$ui.BrowseButton.Add_Click({
    $dialog = New-Object Microsoft.Win32.OpenFileDialog
    $dialog.Filter = (T 'Imagen de disco de Wii' 'Wii disc image') + ' (*.iso;*.rvz;*.wbfs;*.wia;*.ciso;*.gcz;*.nfs)|*.iso;*.rvz;*.wbfs;*.wia;*.ciso;*.gcz;*.nfs|' + (T 'Todos los archivos' 'All files') + ' (*.*)|*.*'
    if ($dialog.ShowDialog($window)) { $ui.DiscBox.Text = $dialog.FileName; Save-LauncherSettings }
})
$ui.BrowseDirButton.Add_Click({
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = T 'Carpeta con sys\main.dol y files\ (extraída con Dolphin)' 'Folder with sys\main.dol and files\ (extracted with Dolphin)'
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $ui.DiscBox.Text = $dialog.SelectedPath; Save-LauncherSettings }
})

# --- Build process (output polled from a log file) ----------------------------------------------------
$script:logPath = $null
$script:logOffset = 0
$script:currentStep = $null
$script:failed = $false
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(250)

function Add-Log([string]$Line) {
    $ui.LogBox.AppendText($Line + "`r`n")
    $ui.LogBox.ScrollToEnd()
}

# Build lines belong to the game being built; update lines to whatever game is on screen.
function Get-WorkerGameId { if ($script:workerGame) { return $script:workerGame } else { return $script:game.Id } }

function Read-NewLogLines {
    if (-not $script:logPath -or -not (Test-Path $script:logPath)) { return }
    $gid = Get-WorkerGameId
    $stream = [IO.File]::Open($script:logPath, 'Open', 'Read', 'ReadWrite')
    try {
        if ($stream.Length -le $script:logOffset) { return }
        [void]$stream.Seek($script:logOffset, 'Begin')
        $reader = New-Object IO.StreamReader($stream)
        $chunk = $reader.ReadToEnd()
        # Keep a trailing partial line for the next tick.
        $last = $chunk.LastIndexOf("`n")
        if ($last -lt 0) { return }
        $complete = $chunk.Substring(0, $last + 1)
        $script:logOffset += [Text.Encoding]::UTF8.GetByteCount($complete)
        foreach ($raw in $complete -split "`r?`n") {
            if ($raw -eq '') { continue }
            if ($raw.StartsWith('##STEP ')) {
                $parts = $raw.Substring(7).Split(' ', 2)
                $script:currentStep = $parts[0]
                Set-StepState $gid $parts[0] 'running'
                $label = $(if ($S.Steps.Contains($parts[0])) { $S.Steps[$parts[0]] } elseif ($parts.Count -gt 1) { $parts[1] } else { $parts[0] })
                Set-Status $gid ($label + '...')
            } elseif ($raw.StartsWith('##DONE ')) {
                Set-StepState $gid $raw.Substring(7).Trim() 'done'
            } elseif ($raw.StartsWith('##PROGRESS ')) {
                Set-Progress $gid ([int]$raw.Substring(11))
            } elseif ($raw.StartsWith('##ERROR ')) {
                $script:failed = $true
                if ($script:currentStep) { Set-StepState $gid $script:currentStep 'error' }
                $message = $raw.Substring(8)
                Set-Status $gid "$($S.Failed): $message"
                Add-Log "ERROR: $message"
            } elseif ($raw -eq '##FINISHED') {
                $script:finished = $true
                Set-Status $gid $S.Done
            } else {
                Add-Log $raw
            }
        }
    } finally {
        $stream.Dispose()
    }
}

$timer.Add_Tick({
    Read-NewLogLines
    if ($script:process -and $script:process.HasExited) {
        Read-NewLogLines
        $timer.Stop()
        $gid = Get-WorkerGameId
        $builtGame = $script:workerGame
        $script:exitCode = $script:process.ExitCode
        $script:process = $null
        $script:workerGame = $null
        if (-not $script:failed -and -not $script:finished) {
            # The installer stopped without reporting success or a specific error.
            $script:failed = $true
            $code = $(try { $script:exitCode } catch { '?' })
            Set-Status $gid ((T 'El instalador se detuvo sin terminar' 'The installer stopped before finishing') + " (exit $code). " + (T 'Mira el registro.' 'See the log.'))
            if ($script:currentStep) { Set-StepState $gid $script:currentStep 'error' }
        }
        if ($script:mode -eq 'update') {
            if (-not $script:failed) {
                [Windows.MessageBox]::Show($window, $S.UpdateDone, $S.Title) | Out-Null
                # The launcher's own files were replaced: start the new one and let it rebuild.
                Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList @(
                    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden',
                    '-File', (Format-Arg (Join-Path $Root 'launcher\PokeParkLauncher.ps1')), '-AfterUpdate')
                $script:restarting = $true
                $window.Close()
                return
            }
            Set-Status $gid ("$($S.UpdateFailed): " + $script:model[$gid].Status)
            Update-Buttons
            Show-LogPanel
            return
        }
        $script:model[$builtGame].Failed = $script:failed
        if (-not $script:failed) {
            if ($script:game.Id -eq $builtGame) { Show-GameState } else { Update-GameModel $Games[$builtGame]; Update-Buttons }
            Set-Status $builtGame $S.Done
            [Windows.MessageBox]::Show($window, $S.Done + "`r`n" + $Games[$builtGame].Title, $S.Title) | Out-Null
        } else {
            Update-Buttons
            if ($script:game.Id -eq $builtGame) { Show-LogPanel }
        }
    }
})

# Command-line quoting for a Windows path (paths cannot contain '"'; a trailing '\' would escape the quote).
function Format-Arg([string]$Value) { '"' + $Value.TrimEnd('\') + '"' }

# Runs a PowerShell script hidden; its "##" lines are followed through -LogFile by the timer.
function Start-Worker([string]$Mode, [string]$GameId, [string]$ScriptFile, [string]$Arguments) {
    $script:mode = $Mode
    $script:workerGame = $GameId
    $script:logPath = Join-Path $LogDir ("{0}_{1:yyyyMMdd_HHmmss}.log" -f $(if ($GameId) { "$Mode-$GameId" } else { $Mode }), (Get-Date))
    $script:logOffset = 0
    $script:finished = $false
    $script:failed = $false
    $script:currentStep = $null
    $ui.LogBox.Clear()
    $startInfo = New-Object Diagnostics.ProcessStartInfo 'powershell.exe'
    # -File passes each value verbatim (no PowerShell re-parsing), so spaces and apostrophes in names are safe.
    $startInfo.Arguments = '-NoProfile -ExecutionPolicy Bypass -File ' + (Format-Arg $ScriptFile) + ' ' + $Arguments + ' -LogFile ' + (Format-Arg $script:logPath)
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    try {
        $script:process = [Diagnostics.Process]::Start($startInfo)
    } catch {
        $script:process = $null
        $script:workerGame = $null
        $script:failed = $true
        Set-Status $script:game.Id "$($S.Failed): $($_.Exception.Message)"
        Update-Buttons
        return $false
    }
    Update-Buttons
    $timer.Start()
    return $true
}

function Start-Build($Game) {
    if (Test-WorkerRunning) { [Windows.MessageBox]::Show($window, $S.Busy, $S.Title) | Out-Null; return }
    if (Test-GameRunning $Game) { [Windows.MessageBox]::Show($window, $S.CloseGame, $S.Title) | Out-Null; return }
    $disc = ([string]$script:discs[$Game.Id]).Trim()
    if (-not $disc) { [Windows.MessageBox]::Show($window, ($S.NeedDisc -f $Game.Title), $S.Title) | Out-Null; return }
    Save-LauncherSettings
    $script:model[$Game.Id].Failed = $false
    foreach ($id in $S.Steps.Keys) { Set-StepState $Game.Id $id 'pending' }
    Set-Progress $Game.Id 0
    Set-Status $Game.Id $S.Working
    $discArg = $(if (Test-Path -LiteralPath $disc -PathType Container) { '-ExtractedDir ' + (Format-Arg $disc) } else { '-Disc ' + (Format-Arg $disc) })
    [void](Start-Worker 'build' $Game.Id $BuildScript ("-Game $($Game.Id) " + $discArg))
}

$ui.InstallButton.Add_Click({ Start-Build $script:game })

# --- Updates (GitHub releases) ------------------------------------------------------------------------
function ConvertTo-VersionObject([string]$Text) {
    $clean = ($Text -replace '^[vV]', '') -replace '[^0-9.].*$', ''
    try { return [version]$clean } catch { return [version]'0.0' }
}

function ConvertFrom-ReleaseNotes([string]$Markdown) {
    # Plain text for the notes window: drop the markdown that would only add noise.
    $text = $Markdown -replace '\*\*', '' -replace '`', '' -replace '(?m)^#+\s*', '' -replace '\[([^\]]+)\]\([^)]+\)', '$1'
    return $text.Trim()
}

$script:latestRelease = $null
$script:updateTask = $null
$script:updateManual = $false
$script:updateStage = ''
$script:updateApiError = ''
$script:updateTag = ''
$script:updateExtras = $null
$updateTimer = New-Object Windows.Threading.DispatcherTimer
$updateTimer.Interval = [TimeSpan]::FromMilliseconds(200)

function New-UpdateClient([bool]$Json) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $client = New-Object Net.Http.HttpClient
    $client.Timeout = [TimeSpan]::FromSeconds(15)
    $client.DefaultRequestHeaders.UserAgent.ParseAdd('PokePort-launcher/' + $LocalVersion)
    if ($Json) { $client.DefaultRequestHeaders.Accept.ParseAdd('application/vnd.github+json') }
    return $client
}

function Get-TaskError($Task) {
    if ($Task.Exception) { return $Task.Exception.GetBaseException().Message }
    return 'timeout'
}

function Start-UpdateCheck([bool]$Manual) {
    if ($script:updateTask) { return }
    $script:updateManual = $Manual
    if ($Manual) { $ui.CheckUpdatesButton.Content = $S.Checking; $ui.CheckUpdatesButton.IsEnabled = $false }
    try {
        $script:updateStage = 'api'
        $script:updateTask = (New-UpdateClient $true).GetStringAsync($RepoApi)
        $updateTimer.Start()
    } catch {
        Complete-UpdateCheck $null $_.Exception.Message
    }
}

# The GitHub API allows 60 requests an hour per IP address without an account, and players behind a shared
# address (many home connections share one) hit "403 rate limit exceeded". When the API fails, the release
# is found on the website instead, which has no such limit: /releases/latest redirects to /releases/tag/<tag>;
# the ZIP, its .sha256 and the notes have fixed addresses.
function Start-WebFallback([string]$ApiError) {
    $script:updateApiError = $ApiError
    try {
        $script:updateStage = 'web'
        $script:updateTask = (New-UpdateClient $false).GetAsync("$RepoWeb/releases/latest", [Net.Http.HttpCompletionOption]::ResponseHeadersRead)
    } catch {
        Complete-UpdateCheck $null "$ApiError / $($_.Exception.Message)"
    }
}

function Receive-WebFallback($Response) {
    $path = $Response.RequestMessage.RequestUri.AbsolutePath
    $Response.Dispose()
    if ($path -match '/releases/tag/(v?[0-9][^/]*)$') {
        $tag = [Uri]::UnescapeDataString($Matches[1])
    } else {
        # No release published yet: /releases/latest stays on the releases list.
        Complete-UpdateCheck $null $script:updateApiError
        return
    }
    $script:updateTag = $tag
    $client = New-UpdateClient $false
    $script:updateExtras = @(
        $client.GetStringAsync("$RepoRaw/$tag/docs/release-notes/$tag.md"),
        $client.GetStringAsync("$RepoWeb/releases/download/$tag/PokePort-$tag.zip.sha256")
    )
    $script:updateStage = 'extras'
    $script:updateTask = [Threading.Tasks.Task]::WhenAll([Threading.Tasks.Task[]]$script:updateExtras)
}

function Complete-WebFallback {
    $tag = $script:updateTag
    $notes, $shaFile = $script:updateExtras
    $body = $(if ($notes.Status -eq 'RanToCompletion') { $notes.Result } else { "PokePort $tag" })
    $sha = ''
    if ($shaFile.Status -eq 'RanToCompletion' -and $shaFile.Result -match '^\s*([0-9a-fA-F]{64})') { $sha = $Matches[1].ToLowerInvariant() }
    $release = [pscustomobject]@{
        Tag = $tag; Body = $body; Url = "$RepoWeb/releases/download/$tag/PokePort-$tag.zip"; Sha256 = $sha
    }
    Complete-UpdateCheck $null $null $release
}

function Complete-UpdateCheck($Json, [string]$ErrorText, $Release = $null) {
    $updateTimer.Stop()
    $script:updateTask = $null
    $script:updateStage = ''
    $script:updateExtras = $null
    if ($env:POKEPARK_LAUNCHER_SNAPSHOT) {
        try { Complete-UpdateCheckCore $Json $ErrorText $Release } finally { Save-Snapshot }
        return
    }
    Complete-UpdateCheckCore $Json $ErrorText $Release
}

function Complete-UpdateCheckCore($Json, [string]$ErrorText, $Release) {
    $ui.CheckUpdatesButton.Content = $S.CheckUpdates
    $ui.CheckUpdatesButton.IsEnabled = -not (Test-WorkerRunning)
    if ($ErrorText) {
        if ($script:updateManual) { [Windows.MessageBox]::Show($window, ($S.CheckFailed -f $ErrorText), $S.Title) | Out-Null }
        return
    }
    if (-not $Release) {
        try { $data = $Json | ConvertFrom-Json } catch { if ($script:updateManual) { [Windows.MessageBox]::Show($window, ($S.CheckFailed -f 'JSON'), $S.Title) | Out-Null }; return }
        $asset = @($data.assets | Where-Object { $_.name -like 'PokePort-*.zip' }) | Select-Object -First 1
        if (-not $asset) { if ($script:updateManual) { [Windows.MessageBox]::Show($window, ($S.UpToDate -f "v$LocalVersion"), $S.Title) | Out-Null }; return }
        $sha = ''
        if ($asset.PSObject.Properties['digest'] -and $asset.digest -like 'sha256:*') { $sha = $asset.digest.Substring(7) }
        $Release = [pscustomobject]@{
            Tag = [string]$data.tag_name; Body = [string]$data.body; Url = [string]$asset.browser_download_url; Sha256 = $sha
        }
    }
    $script:latestRelease = $Release
    $isNewer = (ConvertTo-VersionObject $Release.Tag) -gt (ConvertTo-VersionObject $LocalVersion)
    if ($isNewer -and ($script:updateManual -or $script:skippedVersion -ne $Release.Tag)) {
        Set-MailState $true
        # Shown at once, like a message the Wii Menu opens for you; "Not now" keeps the envelope lit.
        Show-Messages
    } elseif ($script:updateManual) {
        Set-MailState $false
        Show-Messages
        $ui.MessageText.Text = $S.UpToDate -f "v$LocalVersion"
    }
}

$updateTimer.Add_Tick({
    $task = $script:updateTask
    if (-not $task -or -not $task.IsCompleted) { return }
    $failed = $task.IsFaulted -or $task.IsCanceled
    switch ($script:updateStage) {
        'api' {
            if ($failed) { Start-WebFallback (Get-TaskError $task) } else { Complete-UpdateCheck $task.Result $null }
        }
        'web' {
            if ($failed) {
                Complete-UpdateCheck $null "$($script:updateApiError) / $(Get-TaskError $task)"
            } elseif (-not $task.Result.IsSuccessStatusCode) {
                $code = [int]$task.Result.StatusCode
                $task.Result.Dispose()
                Complete-UpdateCheck $null "$($script:updateApiError) / HTTP $code"
            } else {
                Receive-WebFallback $task.Result
            }
        }
        # Notes and checksum are optional: a failed one does not stop the update.
        'extras' { Complete-WebFallback }
        default { Complete-UpdateCheck $null 'internal' }
    }
})

function Show-ReleaseNotes {
    $release = $script:latestRelease
    if (-not $release) { return }
    $notes = New-Object Windows.Window
    $notes.Title = $S.NotesTitle -f $release.Tag
    $notes.Width = 660; $notes.Height = 540; $notes.Owner = $window; $notes.WindowStartupLocation = 'CenterOwner'
    $notes.Background = '#F3F4F6'; $notes.FontFamily = 'Segoe UI'
    $panel = New-Object Windows.Controls.DockPanel
    $panel.Margin = '18'
    $buttons = New-Object Windows.Controls.StackPanel
    $buttons.Orientation = 'Horizontal'; $buttons.HorizontalAlignment = 'Right'; $buttons.Margin = '0,14,0,0'
    [Windows.Controls.DockPanel]::SetDock($buttons, 'Bottom')
    $close = New-Object Windows.Controls.Button
    $close.Content = $S.Close; $close.Style = $window.FindResource('Pill'); $close.Margin = '0,0,12,0'
    $updateNow = New-Object Windows.Controls.Button
    $updateNow.Content = $S.UpdateNow; $updateNow.Style = $window.FindResource('PlayPill')
    $updateNow.IsEnabled = -not (Test-WorkerRunning)
    [void]$buttons.Children.Add($close); [void]$buttons.Children.Add($updateNow)
    $frame = New-Object Windows.Controls.Border
    $frame.Style = $window.FindResource('Panel')
    $box = New-Object Windows.Controls.TextBox
    $box.Text = ConvertFrom-ReleaseNotes $release.Body
    $box.IsReadOnly = $true; $box.TextWrapping = 'Wrap'; $box.VerticalScrollBarVisibility = 'Auto'; $box.FontSize = 13.5
    $box.BorderThickness = '0'; $box.Foreground = '#4A4F57'
    $frame.Child = $box
    [void]$panel.Children.Add($buttons); [void]$panel.Children.Add($frame)
    $notes.Content = $panel
    $close.Add_Click({ $notes.Close() })
    $updateNow.Add_Click({ $notes.Close(); Start-Update })
    [void]$notes.ShowDialog()
}

function Start-Update {
    $release = $script:latestRelease
    if (-not $release) { return }
    if (Test-WorkerRunning) { [Windows.MessageBox]::Show($window, $S.Busy, $S.Title) | Out-Null; return }
    if (Test-AnyGameRunning) { [Windows.MessageBox]::Show($window, $S.CloseGame, $S.Title) | Out-Null; return }
    # Run a copy of the updater: the original is one of the files being replaced.
    $runDir = Join-Path $LogDir 'updates\run'
    [IO.Directory]::CreateDirectory($runDir) | Out-Null
    $runner = Join-Path $runDir 'Update-PokePort.ps1'
    Copy-Item -LiteralPath $UpdateScript -Destination $runner -Force
    Hide-Overlay
    # Progress is shown on a channel screen: open the game the player uses (PokéPark Wii unless only PokéPark 2 is installed).
    if ($ui.ChannelView.Visibility -ne 'Visible') {
        $target = $(if (-not (Test-Path $Games.pokepark.GameExe) -and (Test-Path $Games.pokepark2.GameExe)) { $Games.pokepark2 } else { $Games.pokepark })
        Show-Channel $target
    }
    Set-Status $script:game.Id $S.Updating
    Set-Progress $script:game.Id 0
    $arguments = '-Root ' + (Format-Arg $Root) + ' -Tag ' + (Format-Arg $release.Tag) + ' -AssetUrl ' + (Format-Arg $release.Url)
    if ($release.Sha256) { $arguments += ' -Sha256 ' + $release.Sha256 }
    [void](Start-Worker 'update' $null $runner $arguments)
}

$ui.CheckUpdatesButton.Add_Click({ Start-UpdateCheck $true })
$ui.NotesButton.Add_Click({ Show-ReleaseNotes })
$ui.UpdateButton.Add_Click({ Start-Update })
$ui.LaterButton.Add_Click({ Hide-Overlay })
$ui.SkipButton.Add_Click({
    if ($script:latestRelease) { $script:skippedVersion = $script:latestRelease.Tag; Save-LauncherSettings }
    Set-MailState $false
    Hide-Overlay
})

# --- Diagnostic mode ----------------------------------------------------------------------------------
$script:diagProcess = $null
$script:diagLog = $null
$diagTimer = New-Object Windows.Threading.DispatcherTimer
$diagTimer.Interval = [TimeSpan]::FromSeconds(1)

function Get-DiagnosticSummary([string]$LogPath) {
    $lines = Get-Content -LiteralPath $LogPath -ErrorAction SilentlyContinue
    $cpu = ($lines | Where-Object { $_ -match 'CPU model: (.+)$' } | Select-Object -First 1) -replace '.*CPU model: ', ''
    $gpus = @($lines | Where-Object { $_ -match 'Device: (.+)$' } | ForEach-Object { ($_ -replace '.*Device: ', '').Trim() }) | Select-Object -Unique
    # The backend actually used ("[runtime] graphics backend: X"), not the one requested.
    $api = ($lines | Where-Object { $_ -match '^\s+API: (.+)$' } | Select-Object -First 1) -replace '^\s+API: ', ''
    $presentMode = ($lines | Where-Object { $_ -match 'present mode (\S+)' } | Select-Object -First 1) -replace '.*present mode ', ''
    if ($presentMode) { $api += ", present $presentMode" }
    if ($lines | Where-Object { $_ -match 'Requested graphics backend (\S+) is unavailable' }) { $api += (T ' (la API elegida no está disponible)' ' (the chosen API is unavailable)') }
    $frames = 0
    foreach ($l in $lines) { if ($l -match 'presented frames=(\d+)') { $frames = [int]$Matches[1] } }
    $busy = @(); foreach ($l in $lines) { if ($l -match 'busy ms/frame over \d+ frames: avg ([\d.]+)') { $busy += [double]$Matches[1] } }
    $hitches = @(); $shader = 0; $render = 0; $game = 0; $worst = 0.0
    foreach ($l in $lines) {
        if ($l -notmatch '\[hitch\] ([\d.]+) ms: guest ([\d.]+).*endFrame ([\d.]+) \| pipelines \+(\d+)') { continue }
        $ms = [double]$Matches[1]; $end = [double]$Matches[3]; $pipes = [int]$Matches[4]
        if ($ms -lt 25) { continue }   # a 50 fps scene is slow, not a stutter
        $hitches += $ms
        if ($ms -gt $worst) { $worst = $ms }
        if ($pipes -gt 0) { $shader++ } elseif ($end -gt 8) { $render++ } else { $game++ }
    }
    $avgBusy = $(if ($busy.Count) { [Math]::Round(($busy | Measure-Object -Average).Average, 1) } else { 'n/d' })
    $text = @()
    $text += (T 'Procesador: ' 'CPU: ') + $cpu
    $text += (T 'Tarjeta gráfica: ' 'GPU: ') + ($gpus -join ', ') + "  ($api)"
    $retraces = 0
    foreach ($l in $lines) { if ($l -match 'presented frames=\d+ retrace=(\d+)') { $retraces = [int]$Matches[1] } }
    $fps = $(if ($retraces -gt 0) { [Math]::Round(59.94 * $frames / $retraces, 1) } else { 'n/d' })
    $text += (T 'Fotogramas mostrados: ' 'Frames presented: ') + $frames + (T '  (media ~' '  (average ~') + $fps + ' fps)'
    $text += (T 'Trabajo de CPU por fotograma (media): ' 'CPU work per frame (average): ') + "$avgBusy ms " + (T '(16,7 ms = límite para 60 fps)' '(16.7 ms = budget for 60 fps)')
    $text += (T 'Tirones de más de 25 ms: ' 'Stutters over 25 ms: ') + $hitches.Count + (T '  (peor: ' '  (worst: ') + [Math]::Round($worst, 1) + ' ms)'
    $text += (T '  - por compilación de shaders: ' '  - shader compilation: ') + $shader
    $text += (T '  - por la GPU / dibujado: ' '  - GPU / rendering: ') + $render
    $text += (T '  - por el juego (CPU, cargas): ' '  - game work (CPU, loading): ') + $game
    $text += ''
    $text += (T 'Envía este archivo para analizarlo: ' 'Send this file for analysis: ') + $LogPath
    return ($text -join "`r`n")
}

$diagTimer.Add_Tick({
    if (-not $script:diagProcess -or -not $script:diagProcess.HasExited) { return }
    $diagTimer.Stop()
    $script:diagProcess = $null
    Update-Buttons
    $summary = Get-DiagnosticSummary $script:diagLog
    Set-Content -LiteralPath ($script:diagLog -replace '\.log$', '_resumen.txt') -Value $summary -Encoding UTF8
    $answer = [Windows.MessageBox]::Show($window, $summary + "`r`n`r`n" + (T '¿Abrir la carpeta del registro?' 'Open the log folder?'), $S.DiagTitle, 'YesNo')
    if ($answer -eq 'Yes') { Start-Process explorer.exe ('/select,"' + $script:diagLog + '"') }
})

$ui.DiagButton.Add_Click({
    $g = $script:game
    if (-not (Test-Path $g.GameExe)) { return }
    if ($script:diagProcess -or ((Test-WorkerRunning) -and ($script:workerGame -eq $g.Id -or -not $script:workerGame))) { [Windows.MessageBox]::Show($window, $S.Busy, $S.Title) | Out-Null; return }
    if (Test-GameRunning $g) { [Windows.MessageBox]::Show($window, $S.CloseGame, $S.Title) | Out-Null; return }
    if ([Windows.MessageBox]::Show($window, $S.DiagStart, $S.Diagnostic, 'OKCancel') -ne 'OK') { return }
    $diagDir = Join-Path $LogDir 'diagnostics'
    [IO.Directory]::CreateDirectory($diagDir) | Out-Null
    $script:diagLog = Join-Path $diagDir ("diagnostico_{0}_{1:yyyyMMdd_HHmmss}.log" -f $g.Id, (Get-Date))
    $startInfo = New-Object Diagnostics.ProcessStartInfo 'cmd.exe'
    $startInfo.Arguments = '/d /c ""' + $g.GameExe + '" > "' + $script:diagLog + '" 2>&1"'
    $startInfo.WorkingDirectory = $g.InstallDir
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.EnvironmentVariables['MKW_HITCHLOG'] = '1'
    $startInfo.EnvironmentVariables['MKW_PERF_STATS'] = '1'
    $script:diagProcess = [Diagnostics.Process]::Start($startInfo)
    Update-Buttons
    $diagTimer.Start()
})

# --- Share the shader cache ---------------------------------------------------------------------------
$ui.ShareButton.Add_Click({
    $g = $script:game
    if (Test-GameRunning $g) { [Windows.MessageBox]::Show($window, $S.CloseGame, $S.Title) | Out-Null; return }
    $cacheDir = Join-Path $g.InstallDir 'UserData\Cache'
    $db = Join-Path $cacheDir 'pipeline_cache.db'
    if (-not (Test-Path -LiteralPath $db)) { [Windows.MessageBox]::Show($window, $S.ShareEmpty, $S.Title) | Out-Null; return }
    $stage = Join-Path $LogDir ('share_' + [Guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($stage) | Out-Null
    try {
        # The -wal file holds the most recent entries until SQLite checkpoints it: ship all three.
        Get-ChildItem -LiteralPath $cacheDir -Filter 'pipeline_cache.db*' | Copy-Item -Destination $stage -Force
        $info = @("PokePort v$LocalVersion", "Game: $($g.Code)", "Date: $(Get-Date -Format o)", "CPU threads: $([Environment]::ProcessorCount)") -join "`r`n"
        Set-Content -LiteralPath (Join-Path $stage 'info.txt') -Value $info -Encoding UTF8
        $zip = Join-Path ([Environment]::GetFolderPath('Desktop')) ("PokePort-{0}-shaders-{1:yyyyMMdd_HHmm}.zip" -f $g.Exe, (Get-Date))
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
        Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
        $answer = [Windows.MessageBox]::Show($window, ($S.ShareDone -f $zip, "`r`n") + "`r`n`r`n" + (T '¿Abrir la carpeta?' 'Open the folder?'), $S.ShareShaders, 'YesNo')
        if ($answer -eq 'Yes') { Start-Process explorer.exe ('/select,"' + $zip + '"') }
    } catch {
        [Windows.MessageBox]::Show($window, "$($S.Failed): $($_.Exception.Message)", $S.Title) | Out-Null
    } finally {
        Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
})

# --- Crash reports ------------------------------------------------------------------------------------
# The runtime writes each run's transcript and, on a fatal error, crash_*.txt and mem1.bin into
# <game>\UserData\Logs\base_<time>_pid<pid>\ (kept 4 days). After a crash the launcher offers to zip
# that folder to the Desktop, so a player can send it without hunting for it.
function Find-UnreportedCrash($Game) {
    $root = Join-Path $Game.InstallDir 'UserData\Logs'
    if (-not (Test-Path -LiteralPath $root)) { return $null }
    $run = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
        Where-Object { Get-ChildItem -LiteralPath $_.FullName -Filter 'crash_*.txt' -File -ErrorAction SilentlyContinue | Select-Object -First 1 } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $run -or $run.Name -eq $script:crashSeen[$Game.Id]) { return $null }
    return $run
}

function Show-CrashReportOffer($Game) {
    if ($env:POKEPARK_LAUNCHER_SNAPSHOT) { return }
    $run = Find-UnreportedCrash $Game
    if (-not $run) { return }
    $script:crashSeen[$Game.Id] = $run.Name
    Save-LauncherSettings
    $when = $run.LastWriteTime.ToString('g')
    if ([Windows.MessageBox]::Show($window, ($S.CrashFound -f $when, "`r`n", $Game.Title), $S.Title, 'YesNo') -ne 'Yes') { return }
    try {
        $zip = Join-Path ([Environment]::GetFolderPath('Desktop')) ("PokePort-{0}-error-{1:yyyyMMdd_HHmm}.zip" -f $Game.Exe, $run.LastWriteTime)
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
        $info = Join-Path $run.FullName 'pokeport_version.txt'
        Set-Content -LiteralPath $info -Value "PokePort v$LocalVersion`r`nGame: $($Game.Code)`r`nWindows $([Environment]::OSVersion.Version)`r`nCPU threads: $([Environment]::ProcessorCount)" -Encoding UTF8
        Compress-Archive -Path (Join-Path $run.FullName '*') -DestinationPath $zip
        $answer = [Windows.MessageBox]::Show($window, ($S.CrashZipped -f $zip, "`r`n") + "`r`n`r`n" + (T '¿Abrir la carpeta?' 'Open the folder?'), $S.Title, 'YesNo')
        if ($answer -eq 'Yes') { Start-Process explorer.exe ('/select,"' + $zip + '"') }
    } catch {
        [Windows.MessageBox]::Show($window, "$($S.Failed): $($_.Exception.Message)", $S.Title) | Out-Null
    }
}

$script:playedGame = $null
$gameTimer = New-Object Windows.Threading.DispatcherTimer
$gameTimer.Interval = [TimeSpan]::FromSeconds(2)
$gameTimer.Add_Tick({
    if ($script:gameProcess -and -not $script:gameProcess.HasExited) { return }
    $gameTimer.Stop()
    $script:gameProcess = $null
    if ($script:playedGame) { Show-CrashReportOffer $script:playedGame }
})

$ui.PlayButton.Add_Click({
    $g = $script:game
    if (-not (Test-Path $g.GameExe)) { return }
    $script:playedGame = $g
    $script:gameProcess = Start-Process -FilePath $g.GameExe -WorkingDirectory $g.InstallDir -PassThru
    if ($script:gameProcess) { $gameTimer.Start() }
})
$ui.FolderButton.Add_Click({ if (Test-Path $script:game.InstallDir) { Start-Process explorer.exe $script:game.InstallDir } })
$ui.ShortcutButton.Add_Click({
    $g = $script:game
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) $g.Shortcut))
    $link.TargetPath = $g.GameExe
    $link.WorkingDirectory = $g.InstallDir
    if (Test-Path $iconPath) { $link.IconLocation = $iconPath }
    $link.Save()
    [Windows.MessageBox]::Show($window, (T 'Acceso directo creado en el escritorio.' 'Shortcut created on the desktop.'), $S.Title) | Out-Null
})

# --- Snapshot (tests / screenshots) --------------------------------------------------------------------
function Save-Snapshot {
    # POKEPARK_LAUNCHER_SNAPSHOT=<file.png>: render the window to an image and close.
    # POKEPARK_LAUNCHER_VIEW=home|pokepark|pokepark2|messages picks the screen (default home).
    $window.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::ContextIdle)
    $content = $window.Content
    $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$content.ActualWidth), ([int]$content.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($content)
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [IO.File]::Create($env:POKEPARK_LAUNCHER_SNAPSHOT)
    $encoder.Save($stream); $stream.Dispose()
    $window.Close()
}

$window.Add_ContentRendered({
    Update-Tiles
    Update-Covers
    if ($env:POKEPARK_LAUNCHER_SNAPSHOT) {
        switch ($env:POKEPARK_LAUNCHER_VIEW) {
            'pokepark'  { Show-Channel $Games.pokepark }
            'pokepark2' { Show-Channel $Games.pokepark2 }
            'messages'  { Show-Messages }
        }
        # With a test endpoint the snapshot waits for the update check (to show the message).
        if ($env:POKEPORT_UPDATE_API) { Start-UpdateCheck $false } else { Save-Snapshot }
        return
    }
    if ($AfterUpdate) {
        # Rebuild with the new sources; the disc is already extracted and is not read again.
        # The first installed game is rebuilt now; any other one shows "Rebuild" on its tile.
        $target = @($Games.Values | Where-Object { (Test-Path $_.GameExe) -and ([string]$script:discs[$_.Id]).Trim() }) | Select-Object -First 1
        if ($target) {
            Show-Channel $target
            Start-Build $target
            Set-Status $target.Id $S.Rebuilding
            Start-CoverDownloads
            return
        }
    }
    Start-UpdateCheck $false
    Start-CoverDownloads
    foreach ($g in $Games.Values) { Show-CrashReportOffer $g }
})
$window.Add_Closing({
    if (-not $script:restarting -and (Test-WorkerRunning)) {
        $answer = [Windows.MessageBox]::Show($window, (T 'La instalación sigue en marcha. Cerrar la detendrá. ¿Cerrar igualmente?' 'The installation is still running. Closing stops it. Close anyway?'), $S.Title, 'YesNo')
        if ($answer -ne 'Yes') { $_.Cancel = $true; return }
        try { Stop-Process -Id $script:process.Id -Force } catch {}
    }
})
[void]$window.ShowDialog()
