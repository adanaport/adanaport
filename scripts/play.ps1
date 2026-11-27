# Starts the title with the settings this fork is played with (README.md, "How to run it").
#   scripts\play.ps1 -Exe <path of your own copy's executable>
# -Safe         without the newer, faster ways (the first thing to try when something is wrong)
# -RayTracing   the title's own ray-traced indirect light: lit interiors, about a third slower
# -Build        target\diag (the default, the build all measurements are of) or target\release
# -More         other settings: -More @{VICTORY_PANEL='1'}
# -Console      series-s (the default, the profile all measurements are of) or series-x
# -Fps          30 (the title's own cap, the default) or 45: the cap lifted to 45 where the PC is faster than 30
#               (light views; in front of the cell window the CPU holds it at ~27 either way). Below 45 the game
#               clock keeps real time; effects the title counts per frame run faster in step with the frame
#               rate above 30 (1.5x at a real 45).
# -NoMouse      the mouse left alone. Without it the mouse is the right stick (the camera), its left button the right
#               trigger and its right button the left one; while the window is in front the cursor stays in it,
#               hidden (Alt+Tab lets it go). Slower or faster: -More @{VICTORY_MOUSE_SPEED='2000'} (counts a second
#               for a full turn of the stick, 3000 by default; less is faster).
# Run it from a normal window, not as administrator: the driver then keeps its shader cache elsewhere.
param(
    [Parameter(Mandatory)][string]$Exe,
    [switch]$Safe,
    [switch]$RayTracing,
    [ValidateSet('diag', 'release')][string]$Build = 'diag',
    [ValidateSet('series-s', 'series-x')][string]$Console = 'series-s',
    [ValidateSet('30', '45')][string]$Fps = '30',
    [switch]$NoMouse,
    [hashtable]$More = @{}
)
$settings = @{
    VICTORY_TEXTURE_NO_WAIT = '1'; VICTORY_RELAY = '2'; VICTORY_WIDE_BACK = '1'; VICTORY_CARD_REHASH_RUNS = '1'
    VICTORY_JOIN_COPIES = '1'; VICTORY_INDIRECT_WINDOW = '1'; VICTORY_RELAY_COPY = '1'; VICTORY_CARD_STEPS = '2'
    VICTORY_INDIRECT_BATCH = '2'; VICTORY_MAP_THREADS = '1'; VICTORY_TITLE_PRIORITIES = '0'; VICTORY_CARD_AWAKE = '1'
    VICTORY_SHOW_AFTER = '1'; VICTORY_AMBIENT = '0.8'; VICTORY_D3D12_DRED = 'light'
}
if ($Safe) {
    $settings.VICTORY_UNDER_WIDE = '0'; $settings.VICTORY_LAND_ECHO = '0'
} else {
    $settings.VICTORY_THIN = '1'; $settings.VICTORY_JOIN_PARTS = '8'; $settings.VICTORY_UPLOAD_AHEAD = '1'
}
# NVIDIA (this branch): no per-view byte copies without raw twins; no background shader recompiles (needs
# Developer Mode; with VICTORY_PORT_CBV_SLOT the first compile draws right); renderer ports 2, 5 (through the
# tables' own slots), 6 and 7. Run `shaders` and `warm --used` with the same VICTORY_PORT_CBV* values.
# -Safe keeps background compiling: without the slots the first compile draws hair too bright.
$settings.VICTORY_VIEW_BYTES_TWINLESS = '0'
if (-not $Safe) {
    $settings.VICTORY_D3D12_BACKGROUND = '0'
    $settings.VICTORY_PORT_DESCRIPTORS = '1'; $settings.VICTORY_PORT_CBV = '1'; $settings.VICTORY_PORT_CBV_SLOT = '1'
    $settings.VICTORY_PORT_GUARD = '1'; $settings.VICTORY_PORT_JOURNAL = '1'
    # The upscaler chain's three producers, refused in the exact forms, in the wave-wide one: without them
    # 8e614708143ef917 waits out its loop on flags nobody sets (~3 ms of the card a frame).
    $settings.VICTORY_WAVE_WIDE_ONLY = '8b437ab61d8008fe,477b52e73ddeb6f2,17af85f170e66f30'
    # Buffers only shaders use stay on the card (the upscaler chain's and three shaders fill, three more): 22.7 -> ~26.5 fps.
    $settings.VICTORY_LAND_NOT = '1412200,2d00000,5265c0,1cc000,3200000,c00000,2a3000'
}
if ($RayTracing) { $settings.VICTORY_BVH_BUILDER = '1' }
if ($Fps -eq '45') { $settings.VICTORY_FRAME_INTERVAL_MS = '22.222' }
# Fewer than 12 logical processors: every title thread at normal priority. The title's workers, at "highest"
# for a console's seven cores, took all of six while they waited for a load, and the load before the cell took
# 80 s instead of 20 (n-low-6c6t-b); at normal it did not, and on 8 and 12 it made no difference.
if ([Environment]::ProcessorCount -lt 12) { $settings.VICTORY_TITLE_PRIORITIES = 'flat' }
# 32 GB of RAM or less: the memory budgets (VICTORY_RESIDENCY, upstream's; off by default there). Lists that
# have run wait 16 submissions before they are used again instead of 64, and spare upload memory is kept short:
# 26.4 -> 24.1 GB private in the cell (2,180 -> 1,510 host lists alive), 26.9 -> 26.8 fps, the same pictures.
if ((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory -le 32GB) { $settings.VICTORY_RESIDENCY = '1' }
if (-not $NoMouse) { $settings.VICTORY_MOUSE = '1' }
foreach ($k in $More.Keys) { $settings[$k] = $More[$k] }

$victory = Join-Path $PSScriptRoot "..\target\$Build\victory.exe"
if (-not (Test-Path $victory)) { Write-Host "No $victory. Build it first (README.md)."; exit 1 }
if (-not (Test-Path $Exe)) { Write-Host "No $Exe."; exit 1 }
# (Other settings left over in this window go; where your files are stays.)
$paths = 'VICTORY_CONFIG', 'VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR'
$inherited = @(Get-ChildItem Env:VICTORY_* | Where-Object { $_.Name -notin $paths })
foreach ($entry in $inherited) { Remove-Item "Env:$($entry.Name)" }
foreach ($k in $settings.Keys) { Set-Item "Env:$k" $settings[$k] }
$discarded = $inherited | Where-Object {
    $_.Name -notin $More.Keys -and -not $_.Value.Equals([Environment]::GetEnvironmentVariable($_.Name))
} | Sort-Object Name
if ($discarded) {
    Write-Host "Discarded inherited values for $($discarded.Name -join ', '). Use -More to pass them explicitly."
}
$Exe = (Resolve-Path $Exe).Path
Push-Location (Join-Path $PSScriptRoot '..')   # victory.toml is looked for here
try { & $victory run $Exe --execute --console $Console } finally { Pop-Location }
