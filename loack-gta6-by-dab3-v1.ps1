# ==============================================================
#  LOACK GTA6 BY DAB3
#  Unified launcher: sixmoon core (Xbox->PC shader translator)
#  + MFG Unlocker  +  FSR 3 Frame Generation  +  30 fps cap
#  Fallback runners built-in: victory / darner
# ==============================================================
param(
    [Parameter(Position = 0)]
    [string]$Action = "play"   # play | preload | victory | darner
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$sixmoonDir  = 'C:\Users\Admin\Desktop\New folder (5)'
$sixmoonExe  = Join-Path $sixmoonDir 'sixmoon.exe'
$gameDir     = 'C:\gta6\GTA6.Xbox.v1.0.2.1-'
$gameExe     = Join-Path $gameDir 'game_scarlett_master.exe'
$victoryExe  = Join-Path $gameDir 'victory.exe'
$darnerExe   = Join-Path $gameDir 'darner.exe'
$sixmoonData = Join-Path $env:LOCALAPPDATA 'sixmoon'
$settingsTxt = Join-Path $sixmoonData 'sixmoon-settings.txt'
$logsDir     = Join-Path $sixmoonData 'logs'

function Write-Head {
    Write-Host ''
    Write-Host '  ==========================================' -ForegroundColor Cyan
    Write-Host '       LOACK GTA6 BY DAB3' -ForegroundColor Cyan
    Write-Host '     المحاكي الموحد - Loock GTA6' -ForegroundColor Cyan
    Write-Host '     sixmoon + MFG Unlocker + FSR3 FG' -ForegroundColor Cyan
    Write-Host '     الهدف: 30 فريم ثابت' -ForegroundColor Cyan
    Write-Host '  ==========================================' -ForegroundColor Cyan
    Write-Host ''
}

function Test-Prereqs {
    $ok = $true
    if (-not (Test-Path $sixmoonExe)) { Write-Host "  [X] sixmoon.exe not found: $sixmoonExe" -ForegroundColor Red; $ok = $false }
    if (-not (Test-Path $gameExe))    { Write-Host "  [X] Game dump not found: $gameExe" -ForegroundColor Red; $ok = $false }
    return $ok
}

function Test-SixmoonRunning {
    return ($null -ne (Get-Process -Name 'sixmoon' -ErrorAction SilentlyContinue))
}

# Re-apply the loack automatic profile. Accelerator keys (MFG unlocker,
# FSR frame generation, 2x generation, 30 fps cap) are enforced every
# launch so the game always starts with them on. Other keys are only
# filled when missing, so whatever you change in the F1 menu is kept.
function Set-LoackProfile {
    if (-not (Test-Path $settingsTxt)) {
        Write-Host "  [!] settings file not found ($settingsTxt); sixmoon will create defaults" -ForegroundColor Yellow
        return
    }
    $enforced = [ordered]@{
        'SIXMOON_MFG_UNLOCKER'  = '1'      # MFG Unlocker ON
        'SIXMOON_MENU_FRAMEGEN' = '2'      # frame generation 2x
        'SIXMOON_MENU_FG_TYPE'  = 'fsr'    # FSR 3 frame generation (RTX 3050)
        'SIXMOON_MENU_FPS'      = '30'     # stable 30 fps output cap
    }
    $fillIfMissing = [ordered]@{
        'SIXMOON_PRESET'        = 'performance'
        'SIXMOON_MNK'           = '1'
        'SIXMOON_FULLSCREEN'    = '1'
        'SIXMOON_FPS_LINE'      = '1'
        'SIXMOON_MENU_CONSOLE'  = 'series-s'
        'SIXMOON_MENU_DLSS'     = 'performance'
        'SIXMOON_LEAN'          = 'low'
        'SIXMOON_MFG_UNLOCKER'  = '1'
        'SIXMOON_MENU_FRAMEGEN' = '2'
        'SIXMOON_MENU_FG_TYPE'  = 'fsr'
        'SIXMOON_MENU_FPS'      = '30'
    }
    $lines = [System.Collections.Generic.List[string]]([System.IO.File]::ReadAllLines($settingsTxt))
    foreach ($k in $enforced.Keys + $fillIfMissing.Keys) {
        $val = if ($enforced.Contains($k)) { $enforced[$k] } else { $fillIfMissing[$k] }
        $pattern = "^$k=.*"
        $found = $false
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match $pattern) {
                if ($enforced.Contains($k)) { $lines[$i] = "$k=$val" }
                $found = $true; break
            }
        }
        if (-not $found) { $lines.Add("$k=$val") }
    }
    [System.IO.File]::WriteAllLines($settingsTxt, $lines)
    Write-Host '  [OK] loack profile: MFG Unlocker ON | FSR3 frame gen 2x | cap 30 fps | memory saving for 6 GB card' -ForegroundColor Green
}

function Test-Preloaded {
    $pre = Join-Path $sixmoonData 'preloaded'
    if ((Test-Path $pre) -and ((Get-ChildItem $pre -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0)) { return $true }
    return $false
}

function Get-NewestLog {
    $cand = @()
    $cand += (Get-ChildItem -Path $logsDir -Filter '*.log' -ErrorAction SilentlyContinue)
    $cand += (Get-ChildItem -Path $sixmoonDir -Filter 'RTXMFG-*.log' -ErrorAction SilentlyContinue)
    $l = $cand | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($l) { return $l.FullName }
    return $null
}

function Start-Sixmoon {
    if (Test-SixmoonRunning) {
        Write-Host '  [!] sixmoon is already running - only one copy can play at a time.' -ForegroundColor Yellow
        return
    }
    Set-Location $sixmoonDir
    if (-not (Test-Preloaded)) {
        Write-Host '  [..] Shader preload missing - running it once (15-20 minutes, closes by itself) ...' -ForegroundColor Yellow
        & $sixmoonExe preload
        Write-Host '  [OK] Preload finished.' -ForegroundColor Green
    }
    Set-LoackProfile
    # loack memory tuning for 16 GB RAM / 6 GB VRAM: lighter texture staging
    # so the committed-memory spike that ends the title early does not happen.
    $env:SIXMOON_TEXTURE_SOFT_MB = '2560'
    $env:SIXMOON_TEXTURE_ROOM_PERCENT = '45'
    Write-Host '  [..] Launching the game (fullscreen) ... the loack settings are all automatic.' -ForegroundColor Yellow
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    & $sixmoonExe play
    $code = $LASTEXITCODE
    $sw.Stop()
    Write-Host ''
    Write-Host ("  [i] sixmoon exited. code=$code  time={0:hh\:mm\:ss}" -f $sw.Elapsed) -ForegroundColor Gray
    $log = Get-NewestLog
    if ($log) {
        Write-Host "  [i] Log: $log" -ForegroundColor Gray
        Get-Content $log -Tail 10 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "      $_" -ForegroundColor DarkGray }
    }
    # If the title ended by ITSELF (no window close), or sixmoon failed fast,
    # offer a fallback runner (all runners live inside this one launcher).
    $selfEnded = $false
    if ($log) {
        $tailLines = Get-Content $log -Tail 40 -ErrorAction SilentlyContinue
        $suspended = ($tailLines | Select-String -SimpleMatch 'title suspended; ending the title')
        $windowClosed = ($tailLines | Select-String -SimpleMatch 'window closed')
        if ($suspended -and -not $windowClosed) { $selfEnded = $true }
    }
    if ($selfEnded -or ($code -ne 0 -and $sw.Elapsed.TotalSeconds -lt 120)) {
        if (Test-Path $victoryExe) {
            Write-Host ''
            Write-Host '  [!] The game ended by itself (out of memory on this PC). Try the victory fallback runner now?' -ForegroundColor Yellow
            $a = Read-Host '      Y = yes / N = no'
            if ($a -match '^[yY]') { Start-Victory }
        }
    }
}

function Start-Victory {
    if (-not (Test-Path $victoryExe)) { Write-Host '  [X] victory.exe not found in the game folder' -ForegroundColor Red; return }
    Write-Host '  [..] Launching fallback runner: victory (CGBJ NVIDIA profile) ...' -ForegroundColor Yellow
    $env:VICTORY_AMBIENT_AIR = '1.5';   $env:VICTORY_TEXTURE_NO_WAIT = '1'
    $env:VICTORY_RELAY = '2';           $env:VICTORY_WIDE_BACK = '1'
    $env:VICTORY_CARD_REHASH_RUNS = '1'; $env:VICTORY_JOIN_COPIES = '1'
    $env:VICTORY_INDIRECT_WINDOW = '1'; $env:VICTORY_RELAY_COPY = '1'
    $env:VICTORY_CARD_STEPS = '2';      $env:VICTORY_INDIRECT_BATCH = '2'
    $env:VICTORY_MAP_THREADS = '1';     $env:VICTORY_CARD_AWAKE = '1'
    $env:VICTORY_SHOW_AFTER = '1';      $env:VICTORY_AMBIENT = 'constant:0.8'
    $env:VICTORY_TEXTURE_GUARD = '0';   $env:VICTORY_THIN = '0'
    $env:VICTORY_JOIN_PARTS = '0';      $env:VICTORY_PORT_GUARD = '1'
    $env:VICTORY_PORT_JOURNAL = '1';    $env:VICTORY_PORT_CONSTANTS = '0'
    $env:VICTORY_PORT_CBV = '0';        $env:VICTORY_LIBRARY_STORE_LATER = '1'
    $env:VICTORY_PIPELINE_WAIT_MS = '0'; $env:VICTORY_UPLOAD_AHEAD = '1'
    $env:VICTORY_LEVELS_ON_DEMAND = '1'; $env:VICTORY_CARD_BUFFERS_MIN_KB = '64'
    $env:VICTORY_LOG = 'warn'
    Set-Location $gameDir
    & $victoryExe run "$gameExe" --execute
    Write-Host ("  [i] victory exited. code=$LASTEXITCODE") -ForegroundColor Gray
}

function Start-Darner {
    if (-not (Test-Path $darnerExe)) { Write-Host '  [X] darner.exe not found in the game folder' -ForegroundColor Red; return }
    Write-Host '  [..] Launching fallback runner: darner ...' -ForegroundColor Yellow
    Set-Location $gameDir
    & $darnerExe run "$gameExe" --execute
    Write-Host ("  [i] darner exited. code=$LASTEXITCODE") -ForegroundColor Gray
}

Write-Head
if (-not (Test-Prereqs)) { exit 1 }
switch ($Action.ToLower()) {
    'play'    { Start-Sixmoon }
    'preload' { Set-Location $sixmoonDir; & $sixmoonExe preload; Write-Host '  [OK] preload action finished' -ForegroundColor Green }
    'victory' { Start-Victory }
    'darner'  { Start-Darner }
    default   { Write-Host "  Unknown action: '$Action'  (use: play | preload | victory | darner)" -ForegroundColor Red }
}
Write-Host ''
Write-Host '  loack gta6 by dab3 - done.' -ForegroundColor Cyan
