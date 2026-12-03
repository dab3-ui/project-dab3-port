# =====================================================================
#  LOACK GTA6 BY DAB3  -  v2 (الإصدار الموحد الأقوى)
#  يدمج مميزات كل المحاكيات الموجودة على الجهاز في قاذف واحد:
#
#   [sixmoon 1.1.7]  النواة الأساسية: ترجمة شيدرات Xbox Series v1.0.2.1
#                    الى Direct3D 12 + قفل 30Hz (Load/SimRate) + FSR 3 FG 2x
#                    + DLSS SR + MFG Unlocker + حارس الذاكرة + F3/F1/F8
#   [jaxe]           إيقاع فريمات مقفول (Locked 30 / 33.333ms) + FSR 3 PC
#                    + نسخة احتياطية عند تعثر sixmoon
#   [victory/CGBJ]   ضبط بيئة NVIDIA كاملة (relay, port guard, join copies)
#                    نسخة احتياطية ثانية
#   [darner]         نسخة احتياطية ثالثة (Old Nvidia-Victory)
#   [vesper]         مشغل بواجهة رسومية بروفايل 1440p-fast (نسخة احتياطية رابعة)
#   [AmericasLauncher] فكرة قائمة الـrunners مع بيئة مضبوطة لكل مشغل
#
#  الجديد في v2 عن v1:
#   - تخفيف ضغط الذاكرة يعمل فعلياً (كان ينقص في v1 بسبب ملف الإعدادات)
#     بعد ما سجل اليوم اظهر 3 pipelines فشلت بسبب 0x8007000E (نفاد ذاكرة)
#   - سلسلة بدائل موسعة: jaxe + vesper الى جانب victory و darner
#   - تقرير أداء تلقائي بعد كل جلسة (action: report) يقرأ السجل ويحكم
#     فعلياً: هل القفل 30 ثابت؟ هل FG مفعّل؟ كم فشل ذاكرة حدث؟
#   - نسخة احتياطية للحفظ (saves) قبل كل تشغيل تلقائياً
#   - فحص النظام قبل التشغيل (رام/كرت/برامج ثقيلة شغالة)
# =====================================================================
param(
    [Parameter(Position = 0)]
    [string]$Action = "play"   # play | preload | report | check | victory | darner | jaxe | vesper
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ---------- المسارات ----------
$sixmoonDir  = 'C:\Users\Admin\Desktop\New folder (5)'
$sixmoonExe  = Join-Path $sixmoonDir 'sixmoon.exe'
$jaxeDir     = 'C:\Users\Admin\Desktop\New folder (6)'
$jaxeExe     = Join-Path $jaxeDir 'jaxe.exe'
$vesperDir   = 'C:\Users\Admin\Desktop\vesper'
# اسم الواجهة موجود بنسختين (VesperLauncher.exe أو VesperLauncher (1).exe)
if (Test-Path (Join-Path $vesperDir 'VesperLauncher.exe')) { $vesperGui = Join-Path $vesperDir 'VesperLauncher.exe' }
elseif (Test-Path (Join-Path $vesperDir 'VesperLauncher (1).exe')) { $vesperGui = Join-Path $vesperDir 'VesperLauncher (1).exe' }
else { $vesperGui = Join-Path $vesperDir 'VesperLauncher.exe' }
$gameDir     = 'C:\gta6\GTA6.Xbox.v1.0.2.1-'
$gameExe     = Join-Path $gameDir 'game_scarlett_master.exe'
$victoryExe  = Join-Path $gameDir 'victory.exe'
$darnerExe   = Join-Path $gameDir 'darner.exe'
$sixmoonData = Join-Path $env:LOCALAPPDATA 'sixmoon'
$settingsTxt = Join-Path $sixmoonData 'sixmoon-settings.txt'
$logsDir     = Join-Path $sixmoonData 'logs'
$savesDir    = Join-Path $sixmoonData 'data\7952987A'
$backupsDir  = 'C:\gta6\.backups\loack-saves'
$rtLogDir    = 'C:\Users\Admin\Desktop\New folder (5)'

function Write-Head {
    Write-Host ''
    Write-Host '  ==========================================' -ForegroundColor Cyan
    Write-Host '     LOACK GTA6 BY DAB3  v2' -ForegroundColor Cyan
    Write-Host '     المحاكي الموحد الأقوى' -ForegroundColor Cyan
    Write-Host '     sixmoon + jaxe + victory + darner + vesper' -ForegroundColor Cyan
    Write-Host '     الهدف: 30 فريم ثابت - جيم بلاي/قتال/مهمات' -ForegroundColor Cyan
    Write-Host '  ==========================================' -ForegroundColor Cyan
    Write-Host ''
}

# ---------- التحقق من المتطلبات ----------
function Test-Prereqs {
    $ok = $true
    if (-not (Test-Path $sixmoonExe)) { Write-Host "  [X] sixmoon.exe not found: $sixmoonExe" -ForegroundColor Red; $ok = $false }
    if (-not (Test-Path $gameExe))    { Write-Host "  [X] Game dump not found: $gameExe" -ForegroundColor Red; $ok = $false }
    if (-not (Test-Path $victoryExe)) { Write-Host '  [!] victory.exe missing (fallback 2 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $darnerExe))  { Write-Host '  [!] darner.exe missing (fallback 3 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $jaxeExe))    { Write-Host '  [!] jaxe.exe missing (fallback 1 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $vesperGui))  { Write-Host '  [!] VesperLauncher.exe missing (fallback 4 disabled)' -ForegroundColor DarkYellow }
    return $ok
}

function Test-SixmoonRunning {
    return ($null -ne (Get-Process -Name 'sixmoon' -ErrorAction SilentlyContinue))
}

# ---------- بروفايل loack المطبق على sixmoon ----------
# المفاتيح الإجبارية تنكتب من جديد مع كل تشغيل (شغل تلقائي دائماً).
# باقي المفاتيح تنمل فقط لو ناقصة - عشان تغييراتك داخل F1 تبقى محفوظة.
# ملاحظة v2: TEXTURE_SOFT_MB / TEXTURE_ROOM_PERCENT ضُبطا هنا (بالملف)
# وليس فقط بالبيئة - لأن القيم الافتراضية للـperformance preset (5120/70)
# كانت تغلب قيم البيئة، وهذا سبب فشل 3 mesh pipelines بـ0x8007000E
# في جلسة اليوم (كرت 6GB). التخفيض الى 2560/45 يمنع نفاد الذاكرة.
function Set-LoackProfile {
    if (-not (Test-Path $settingsTxt)) {
        Write-Host "  [!] settings file not found ($settingsTxt); sixmoon will create defaults" -ForegroundColor Yellow
        return
    }
    $enforced = [ordered]@{
        'SIXMOON_MFG_UNLOCKER'        = '1'      # MFG Unlocker ON (جاهز بالخلفية مع FSR3)
        'SIXMOON_MENU_FRAMEGEN'       = '2'      # frame generation 2x
        'SIXMOON_MENU_FG_TYPE'        = 'fsr'    # FSR 3 (RTX 3050: DLSS-FG يحتاج RTX 40+)
        'SIXMOON_MENU_FPS'            = '30'     # قفل 30 فريم ثابت
        'SIXMOON_TEXTURE_SOFT_MB'     = '2560'   # v2: تخفيف ضغط الذاكرة (كان 5120)
        'SIXMOON_TEXTURE_ROOM_PERCENT'= '45'     # v2: نسبة ذاكرة الكرت للنصوص (كان 70)
    }
    $fillIfMissing = [ordered]@{
        'SIXMOON_PRESET'         = 'performance'   # Series S داخلي + DLSS Performance
        'SIXMOON_MNK'            = '1'
        'SIXMOON_FULLSCREEN'     = '1'
        'SIXMOON_FPS_LINE'       = '1'
        'SIXMOON_MENU_CONSOLE'   = 'series-s'
        'SIXMOON_MENU_DLSS'      = 'performance'
        'SIXMOON_LEAN'           = 'low'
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
    Write-Host '  [OK] loack v2 profile: 30fps cap | FSR3 FG 2x | MFG Unlocker | DLSS SR | LEAN low | VRAM staging 2560MB/45%' -ForegroundColor Green
}

# ---------- فحص النظام قبل التشغيل ----------
function Show-SystemBrief {
    Write-Host '  ------------------------------------------'
    Write-Host '   فحص النظام قبل التشغيل' -ForegroundColor Gray
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        $freeRamGb = [math]::Round($os.FreePhysicalMemory/1MB, 1)
        $totalRamGb = [math]::Round($os.TotalVisibleMemorySize/1MB, 1)
        Write-Host ("   RAM: {0} GB free / {1} GB" -f $freeRamGb, $totalRamGb) -ForegroundColor Gray
        if ($freeRamGb -lt 6.0) {
            Write-Host '   [!] الرام ضيقة - اغلق كروم وبرامج ثقيلة قبل التشغيل' -ForegroundColor Yellow
        }
        try {
            $pf = Get-CimInstance Win32_PageFileUsage | Select-Object -First 1
            Write-Host ("   Page file: {0} MB" -f $pf.AllocatedBaseSize) -ForegroundColor Gray
        } catch { }
        $nsmi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
        if ($nsmi) {
            $gpuLine = (& nvidia-smi --query-gpu=memory.free,name --format=csv,noheader) | Select-Object -First 1
            Write-Host ("   GPU: " + $gpuLine) -ForegroundColor Gray
        }
        $heavy = Get-Process | Where-Object { $_.ProcessName -match '^(chrome|msedge|firefox|Discord|obs64|steam)$' } | Group-Object ProcessName
        if ($heavy) {
            Write-Host '   [i] برامج ثقيلة شغالة حالياً (تستهلك رام/كرت):' -ForegroundColor DarkYellow
            foreach ($g in $heavy) {
                $mb = [math]::Round((($g.Group | Measure-Object WorkingSet64 -Sum).Sum)/1MB, 0)
                Write-Host ("       {0} x{1} ({2} MB)" -f $g.Name, $g.Count, $mb) -ForegroundColor DarkYellow
            }
        }
    } catch { }
    Write-Host '  ------------------------------------------'
}

# ---------- نسخة احتياطية للحفظ قبل كل تشغيل ----------
function Backup-Saves {
    try {
        if (-not (Test-Path $savesDir)) { return }
        if (-not (Test-Path $backupsDir)) { New-Item -ItemType Directory -Force -Path $backupsDir | Out-Null }
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $zip = Join-Path $backupsDir ("saves-" + $stamp + ".zip")
        Compress-Archive -Path (Join-Path $savesDir '*') -DestinationPath $zip -Force -ErrorAction Stop
        Write-Host ("  [OK] نسخة احتياطية للحفظ: " + $zip) -ForegroundColor Green
        $old = Get-ChildItem -Path $backupsDir -Filter 'saves-*.zip' | Sort-Object LastWriteTime -Descending | Select-Object -Skip 10
        foreach ($f in $old) { Remove-Item $f.FullName -Force -ErrorAction SilentlyContinue }
    } catch {
        Write-Host '  [!] ما قدرنا نعمل نسخة احتياطية للحفظ (مو خطير، اللعبة بتشتغل)' -ForegroundColor Yellow
    }
}

# ---------- شيدرات مجهزة مسبقاً ----------
function Test-Preloaded {
    $pre = Join-Path $sixmoonData 'preloaded'
    if ((Test-Path $pre) -and ((Get-ChildItem $pre -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0)) { return $true }
    return $false
}

# ---------- العثور على أحدث سجل ----------
function Get-NewestLog {
    $cand = @()
    $cand += (Get-ChildItem -Path $logsDir -Filter '*.log' -ErrorAction SilentlyContinue)
    $cand += (Get-ChildItem -Path $sixmoonDir -Filter 'RTXMFG-*.log' -ErrorAction SilentlyContinue)
    $cand += (Get-ChildItem -Path $rtLogDir -Filter 'RTXMFG-*.log' -ErrorAction SilentlyContinue)
    $l = $cand | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($l) { return $l.FullName }
    return $null
}

# ---------- تقرير الأداء (يقرأ السجل ويعطي حكم) ----------
function Show-Report {
    Write-Host ''
    Write-Host '  ==========================================' -ForegroundColor Cyan
    Write-Host '    تقرير الجلسة (loack v2 report)' -ForegroundColor Cyan
    Write-Host '  ==========================================' -ForegroundColor Cyan
    $log = Get-NewestLog
    if (-not $log) { Write-Host '  [X] ما في سجل نلاقيه' -ForegroundColor Red; return }
    Write-Host ("  Log: " + $log) -ForegroundColor Gray
    $content = Get-Content $log -ErrorAction SilentlyContinue
    if (-not $content) { Write-Host '  [X] السجل فاضي' -ForegroundColor Red; return }

    # 1) قفل الـ30Hz (نواة sixmoon تصلح مواقع محرك اللعبة)
    $lock30 = ($content | Select-String -SimpleMatch 'rate=30')
    if ($lock30.Count -ge 2) {
        Write-Host '  [OK] القفل الأصلي 30Hz فعّال (Load+SimRate rate=30) - أساس الثبات في الجيم بلاي والقتال والمهمات' -ForegroundColor Green
    } elseif ($lock30.Count -ge 1) {
        Write-Host '  [!] القفل 30 شغال بس ما تأكدنا من كل المواقع' -ForegroundColor Yellow
    } else {
        Write-Host '  [X] ما لقينا سطور قفل الفريمات في السجل' -ForegroundColor Red
    }

    # 2) توليد الفريمات FSR 3
    $fgCtx = ($content | Select-String -SimpleMatch 'its context was made')
    $fgOn  = ($content | Select-String -SimpleMatch 'switched on=true')
    if ($fgCtx.Count -ge 1 -or $fgOn.Count -ge 1) {
        $line = $fgCtx | Select-Object -First 1
        Write-Host '  [OK] FSR 3 Frame Generation (2x) مفعّل - يضاعف الإخراج فوق الـ30 ويلين الحركة' -ForegroundColor Green
        if ($line) { Write-Host ('       ' + ($line.Line -replace '^\s*INFO\s+', '')) -ForegroundColor DarkGray }
    } else {
        Write-Host '  [!] ما تأكدنا أن FG اشتغل (عادة يتفعل بمجرد دخول مشهد حقيقي - مش الجلوس بالقوائم)' -ForegroundColor Yellow
    }

    # 3) فشل الذاكرة
    $oomPipes = ($content | Select-String -SimpleMatch '0x8007000e')
    $oomText  = ($content | Select-String -SimpleMatch 'out of memory')
    $oomCount = $oomPipes.Count + $oomText.Count
    if ($oomCount -gt 0) {
        Write-Host ("  [!] أحداث نفاد ذاكرة بالسجل: " + $oomCount + " - لو تكررت بجلسة وحدة، اغلق كروم/دسكورد وخلي الرام فاضية") -ForegroundColor Yellow
    } else {
        Write-Host '  [OK] صفر أحداث نفاد ذاكرة بالجلسة' -ForegroundColor Green
    }

    # 4) حارس الذاكرة
    $guard = ($content | Select-String -SimpleMatch 'memory guard')
    if ($guard.Count -gt 0) {
        Write-Host ("  [i] حارس الذاكرة اشتغل " + $guard.Count + " مرة (بيمنع الانهيار بتخفيف الرسم مؤقتاً)") -ForegroundColor DarkGray
    }

    # 5) سبب النهاية
    $windowClosed = (($content | Select-String -SimpleMatch 'window closed').Count -gt 0)
    $suspended    = (($content | Select-String -SimpleMatch 'title suspended; ending the title').Count -gt 0)
    if ($windowClosed) {
        Write-Host '  [i] نهاية الجلسة: انغلق نافذة اللعبة (طبيعي)' -ForegroundColor Gray
    } elseif ($suspended) {
        Write-Host '  [!] نهاية الجلسة: اللعبة انتهت لحالها (غالباً نفاد ذاكرة) - جرّب runner بديل' -ForegroundColor Yellow
    } else {
        Write-Host '  [i] نهاية الجلسة: غير محددة بالسجل' -ForegroundColor Gray
    }
    Write-Host '  ==========================================' -ForegroundColor Cyan
}

# ---------- المشغل الأساسي: sixmoon ----------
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
    Show-SystemBrief
    Backup-Saves
    # تغطية مزدوجة: نفس القيم بالبيئة أيضاً (لو إصدار قديم يقرأ البيئة بس)
    $env:SIXMOON_TEXTURE_SOFT_MB = '2560'
    $env:SIXMOON_TEXTURE_ROOM_PERCENT = '45'
    Write-Host '  [..] Launching the game (fullscreen) ... كل إعدادات loack v2 تلقائية.' -ForegroundColor Yellow
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    & $sixmoonExe play
    $code = $LASTEXITCODE
    $sw.Stop()
    Write-Host ''
    Write-Host ("  [i] sixmoon exited. code=$code  time={0:hh\:mm\:ss}" -f $sw.Elapsed) -ForegroundColor Gray
    # التقرير التلقائي بعد كل جلسة
    Show-Report
    # لو انطفت لحالها أو فشلت بسرعة: نعرض سلسلة البدائل
    $selfEnded = $false
    $log = Get-NewestLog
    if ($log) {
        $tailLines = Get-Content $log -Tail 40 -ErrorAction SilentlyContinue
        $suspended = ($tailLines | Select-String -SimpleMatch 'title suspended; ending the title')
        $windowClosed = ($tailLines | Select-String -SimpleMatch 'window closed')
        if ($suspended -and -not $windowClosed) { $selfEnded = $true }
    }
    if ($selfEnded -or ($code -ne 0 -and $sw.Elapsed.TotalSeconds -lt 120)) {
        Write-Host ''
        Write-Host '  [!] اللعبة انتهت لحالها (نفاد ذاكرة على هذا الجهاز). جرب runner بديل الآن؟' -ForegroundColor Yellow
        Write-Host '      [1] jaxe    (إيقاع فريمات مقفول - الأقرب لـsixmoon)' -ForegroundColor Gray
        Write-Host '      [2] victory (بروفايل CGBJ NVIDIA)' -ForegroundColor Gray
        Write-Host '      [3] darner  (Old Nvidia-Victory)' -ForegroundColor Gray
        Write-Host '      [N] لا' -ForegroundColor Gray
        $a = Read-Host '      اختر رقم'
        switch -Wildcard ($a) {
            '1' { Start-Jaxe }
            '2' { Start-Victory }
            '3' { Start-Darner }
            default { }
        }
    }
}

# ---------- البديل 1: jaxe (إيقاع فريمات مقفول) ----------
# تُطبق نفس بيئة jaxe التي اشتغلت فعلياً يوم 2 ديسمبر (من لقطة إعداداته)
# مع ترك مسارات السجلات الجديدة تنعطل تلقائياً (عشان ما نبسط سجل قديم).
function Start-Jaxe {
    if (-not (Test-Path $jaxeExe)) { Write-Host '  [X] jaxe.exe not found' -ForegroundColor Red; return }
    Write-Host '  [..] Launching fallback runner: jaxe (locked 30 fps pacing, FSR 3) ...' -ForegroundColor Yellow
    $snap = Get-ChildItem -Path (Join-Path $jaxeDir 'logs') -Filter 'settings-*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($snap) {
        $lines = Get-Content $snap.FullName -ErrorAction SilentlyContinue
        foreach ($l in $lines) {
            $t = $l -replace "`r", ''
            if ($t -match '^(JAXE_[A-Z0-9_]+|MIMALLOC_[A-Z0-9_]+)=(.*)$') {
                $key = $matches[1]; $val = $matches[2]
                if ($key -eq 'JAXE_LOG_FILE' -or $key -eq 'JAXE_FRAME_TIMES_FILE') { continue }
                Set-Item -Path ("Env:\" + $key) -Value $val
            }
        }
        Write-Host ("  [OK] jaxe env applied from: " + $snap.Name) -ForegroundColor Green
    } else {
        Write-Host '  [!] ما لقينا لقطة إعدادات jaxe - بتشتغل بالإعدادات الافتراضية' -ForegroundColor Yellow
    }
    Set-Location $jaxeDir
    & $jaxeExe run --console series-s "$gameExe" --execute
    Write-Host ("  [i] jaxe exited. code=$LASTEXITCODE") -ForegroundColor Gray
    Write-Host ("  [i] jaxe logs: " + (Join-Path $jaxeDir 'logs')) -ForegroundColor Gray
}

# ---------- البديل 2: victory (بروفايل CGBJ NVIDIA) ----------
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

# ---------- البديل 3: darner (Old Nvidia-Victory) ----------
function Start-Darner {
    if (-not (Test-Path $darnerExe)) { Write-Host '  [X] darner.exe not found in the game folder' -ForegroundColor Red; return }
    Write-Host '  [..] Launching fallback runner: darner ...' -ForegroundColor Yellow
    Set-Location $gameDir
    & $darnerExe run "$gameExe" --execute
    Write-Host ("  [i] darner exited. code=$LASTEXITCODE") -ForegroundColor Gray
}

# ---------- البديل 4: vesper (واجهة رسومية، بروفايل 1440p-fast) ----------
function Start-Vesper {
    if (-not (Test-Path $vesperGui)) { Write-Host '  [X] VesperLauncher.exe not found' -ForegroundColor Red; return }
    Write-Host '  [..] Opening vesper launcher GUI (profile 1440p-fast is preselected) ...' -ForegroundColor Yellow
    Write-Host '       اضغط Play من نافذة vesper - البروفايل المختار جاهز من قبل.' -ForegroundColor Gray
    Start-Process -FilePath $vesperGui -WorkingDirectory $vesperDir
}

# ---------- فحص سريع بدون تشغيل اللعبة ----------
function Invoke-Check {
    Write-Host '  [i] شرح الأوامر:' -ForegroundColor Gray
    Write-Host '      play    التشغيل العادي (الافتراضي) - sixmoon مع كل إعدادات loack v2'
    Write-Host '      preload تجهيز/تحديث الشيدرات مسبقاً'
    Write-Host '      report  تقرير آخر جلسة (قفل 30؟ FG؟ نفاد ذاكرة؟)'
    Write-Host '      check   هذا الفحص'
    Write-Host '      jaxe / victory / darner / vesper  تشغيل البدائل مباشرة'
    Set-LoackProfile
    Show-SystemBrief
    Write-Host ("  [i] الشيدرات المجهزة: " + (Test-Preloaded)) -ForegroundColor Gray
    $log = Get-NewestLog
    if ($log) { Write-Host ("  [i] أحدث سجل: " + $log) -ForegroundColor Gray }
    Write-Host '  [OK] check done' -ForegroundColor Green
}

# ---------- التنفيذ ----------
Write-Head
if (-not (Test-Prereqs)) { exit 1 }
switch ($Action.ToLower()) {
    'play'    { Start-Sixmoon }
    'preload' { Set-Location $sixmoonDir; & $sixmoonExe preload; Write-Host '  [OK] preload action finished' -ForegroundColor Green }
    'report'  { Show-Report }
    'check'   { Invoke-Check }
    'victory' { Start-Victory }
    'darner'  { Start-Darner }
    'jaxe'    { Start-Jaxe }
    'vesper'  { Start-Vesper }
    default   { Write-Host "  Unknown action: '$Action'" -ForegroundColor Red; Write-Host '  use: play | preload | report | check | jaxe | victory | darner | vesper' -ForegroundColor Gray }
}
Write-Host ''
Write-Host '  loack gta6 by dab3 v2 - done.' -ForegroundColor Cyan
