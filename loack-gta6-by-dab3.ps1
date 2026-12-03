# =====================================================================
#  LOACK GTA6 BY DAB3  -  v3 (الإصدار الموحد الأقوى)
#  يدمج كل المشغلات (المحاكيات) الموجودة على الجهاز في قاذف واحد:
#
#   [sixmoon 1.1.7]      النواة الأساسية (المجرّبة): قفل 30Hz + FSR3 FG 2x
#                        + DLSS SR + MFG Unlocker + حارس ذاكرة + F1/F3/F8
#   [jaxe]               بديل 1: إيقاع فريمات مقفول 30 + FSR 3 PC
#   [victory / CGBJ]     بديل 2: بروفايل NVIDIA الكامل (نسخة مجلد اللعبة)
#   [revictory v0.2.0]   بديل 3 (جديد): بنية NVIDIA من ReVIctory-main
#                        (--no-rt + AMBIENT_FALLBACK + بدون FSR4)
#   [foxhound v0.8.2]    بديل 4 (جديد): victory.exe ببيئة pareto-residency
#                        + تزويد Agility SDK (D3D12Core 1.620) لويندوز 10
#   [darner]             بديل 5: Old Nvidia-Victory
#   [kelvaroq 0.2.0]     بديل 6 (جديد، تجريبي جداً): play series-s
#                        + experimental-render (مشروع قيد التطوير)
#   [vesper]             واجهة رسومية ببروفايل 1440p-fast
#   [americas]           واجهة إدارة runners (AmericasLauncher 2.1.1)
#   [Xbox2Windows]       فحص قدرات D3D12 للكرت (أمر gpucheck)
#
#  الجديد في v3 عن v2:
#   - علاج نفاد الذاكرة من جذره: جلسة 3 ديسمبر 13:21 سجلت 87,488 حدث
#     0x8007000E لأن حد الالتزام (Commit Limit) 25.8GB فقط
#     (رام 16GB + ملف صفحة ~10GB) واللعبة تطلب ~30GB.
#     v3 يضبط ملف الصفحة (أمر fixpagefile) ويخفض طوابير النصوص تلقائياً
#     على 4 مستويات حسب سجل آخر جلسة.
#   - دمج المشغلات الجديدة: revictory + foxhound (+Agility) + kelvaroq
#   - فحص قدرات الكرت عبر Xbox2Windows (أمر gpucheck)
#   - أمر runners يعرض حالة كل المشغلات المدموجة
# =====================================================================
param(
    [Parameter(Position = 0)]
    [string]$Action = "play"   # play | preload | report | check | gpucheck | runners | fixpagefile | jaxe | victory | revictory | foxhound | darner | kelvaroq | vesper | americas
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# ---------- المسارات ----------
$scriptDir   = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$sixmoonDir  = 'C:\Users\Admin\Desktop\New folder (5)'
$sixmoonExe  = Join-Path $sixmoonDir 'sixmoon.exe'
$jaxeDir     = 'C:\Users\Admin\Desktop\New folder (6)'
$jaxeExe     = Join-Path $jaxeDir 'jaxe.exe'
$vesperDir   = 'C:\Users\Admin\Desktop\vesper'
$revictoryDir = 'C:\Users\Admin\Desktop\ReVIctory-main'
$revictoryExe = Join-Path $revictoryDir 'victory (1).exe'
$foxhoundDir  = 'C:\Users\Admin\Desktop\foxhound-main'
$foxhoundVictoryExe = Join-Path $foxhoundDir 'victory.exe'
$kelvaroqDir  = 'C:\Users\Admin\Desktop\kelvaroq-main'
$kelvaroqCli  = Join-Path $kelvaroqDir 'kelvaroq-cli.exe'
$x2wDir       = 'C:\Users\Admin\Desktop\Xbox2Windows-main'
$x2wRunner    = Join-Path $x2wDir 'Run-GpuCheck.ps1'
$americasExe  = 'C:\Users\Admin\Desktop\New folder (7)\AmericasLauncher.exe'
# اسم واجهة vesper موجود بنسختين (VesperLauncher.exe أو VesperLauncher (1).exe)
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
$tierFile    = Join-Path $scriptDir 'loack-mem-tier.txt'
$rtLogDir    = 'C:\Users\Admin\Desktop\New folder (5)'

# ---------- طوابير ذاكرة الكرت (تخفيف تلقائي عند نفاد الذاكرة) ----------
# t0 = قيم v2 المجرّبة، كل مستوى أقل يقلل ضغط الذاكرة على كرت 6GB
$script:memTiers = @(
    @{ Soft = 2560; Room = 45 },
    @{ Soft = 2048; Room = 40 },
    @{ Soft = 1664; Room = 35 },
    @{ Soft = 1280; Room = 30 }
)

function Get-MemTier {
    if (Test-Path $tierFile) {
        $t = Get-Content $tierFile -ErrorAction SilentlyContinue | Select-Object -First 1
        $n = 0
        if ([int]::TryParse([string]$t, [ref]$n)) {
            if ($n -ge 0 -and $n -lt $script:memTiers.Count) { return $n }
        }
    }
    return 0
}

function Set-MemTier {
    param([int]$Tier)
    try { Set-Content -Path $tierFile -Value ([string]$Tier) -Encoding ASCII } catch { }
}

function Get-LastLogOomCount {
    $log = Get-NewestLog
    if (-not $log) { return -1 }
    $c = (Select-String -Path $log -SimpleMatch '0x8007000E' -ErrorAction SilentlyContinue | Measure-Object).Count
    return $c
}

function Write-Head {
    Write-Host ''
    Write-Host '  ==========================================' -ForegroundColor Cyan
    Write-Host '     LOACK GTA6 BY DAB3  v3' -ForegroundColor Cyan
    Write-Host '     المحاكي الموحد الأقوى' -ForegroundColor Cyan
    Write-Host '     sixmoon + jaxe + victory + revictory' -ForegroundColor Cyan
    Write-Host '     + foxhound + darner + kelvaroq + vesper' -ForegroundColor Cyan
    Write-Host '     الهدف: 30 فريم ثابت - جيم بلاي/قتال/مهمات' -ForegroundColor Cyan
    Write-Host '  ==========================================' -ForegroundColor Cyan
    Write-Host ''
}

# ---------- التحقق من المتطلبات ----------
function Test-Prereqs {
    $ok = $true
    if (-not (Test-Path $sixmoonExe)) { Write-Host "  [X] sixmoon.exe not found: $sixmoonExe" -ForegroundColor Red; $ok = $false }
    if (-not (Test-Path $gameExe))    { Write-Host "  [X] Game dump not found: $gameExe" -ForegroundColor Red; $ok = $false }
    if (-not (Test-Path $jaxeExe))          { Write-Host '  [!] jaxe.exe missing (fallback 1 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $victoryExe))       { Write-Host '  [!] victory.exe missing (fallback 2 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $revictoryExe))     { Write-Host '  [!] revictory exe missing (fallback 3 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $foxhoundVictoryExe)) { Write-Host '  [!] foxhound victory.exe missing (fallback 4 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $darnerExe))        { Write-Host '  [!] darner.exe missing (fallback 5 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $kelvaroqCli))      { Write-Host '  [!] kelvaroq-cli.exe missing (fallback 6 disabled)' -ForegroundColor DarkYellow }
    if (-not (Test-Path $vesperGui))        { Write-Host '  [!] VesperLauncher.exe missing (GUI disabled)' -ForegroundColor DarkYellow }
    return $ok
}

function Test-SixmoonRunning {
    return ($null -ne (Get-Process -Name 'sixmoon' -ErrorAction SilentlyContinue))
}

function Test-RunnerRunning {
    # نسخة قديمة من أي مشغل تستهلك ~30GB ذاكرة التزام - لازم تنغلق قبل تشغيل جديدة
    $names = 'sixmoon', 'victory', 'darner', 'jaxe', 'kelvaroq', 'kelvaroq-cli', 'kelvaroq-desktop'
    $found = Get-Process -Name $names -ErrorAction SilentlyContinue
    return $found
}

# ---------- بروفايل loack المطبق على sixmoon ----------
# المفاتيح الإجبارية تنكتب من جديد مع كل تشغيل (شغل تلقائي دائماً).
# باقي المفاتيح تنمل فقط لو ناقصة - عشان تغييراتك داخل F1 تبقى محفوظة.
# v3: قيم طوابير النصوص تنحدر تلقائياً (مستوى 0..3) حسب نفاد الذاكرة بآخر جلسة.
function Set-LoackProfile {
    param([int]$Tier = 0)
    if (-not (Test-Path $settingsTxt)) {
        Write-Host "  [!] settings file not found ($settingsTxt); sixmoon will create defaults" -ForegroundColor Yellow
        return
    }
    $idx = $Tier
    if ($idx -lt 0) { $idx = 0 }
    if ($idx -ge $script:memTiers.Count) { $idx = $script:memTiers.Count - 1 }
    $tierCfg = $script:memTiers[$idx]
    $enforced = [ordered]@{
        'SIXMOON_MFG_UNLOCKER'        = '1'            # MFG Unlocker ON (جاهز بالخلفية مع FSR3)
        'SIXMOON_MENU_FRAMEGEN'       = '2'            # frame generation 2x
        'SIXMOON_MENU_FG_TYPE'        = 'fsr'          # FSR 3 (RTX 3050: DLSS-FG يحتاج RTX 40+)
        'SIXMOON_MENU_FPS'            = '30'           # قفل 30 فريم ثابت
        'SIXMOON_TEXTURE_SOFT_MB'     = [string]$tierCfg.Soft   # طابور النصوص (ينحدر مع المستويات)
        'SIXMOON_TEXTURE_ROOM_PERCENT'= [string]$tierCfg.Room   # نسبة ذاكرة الكرت للنصوص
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
    Write-Host ("  [OK] loack v3 profile: 30fps cap | FSR3 FG 2x | MFG Unlocker | DLSS SR | LEAN low | VRAM staging {0}MB/{1}% (مستوى ذاكرة {2})" -f $tierCfg.Soft, $tierCfg.Room, $idx) -ForegroundColor Green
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
        # v3: حد الالتزام - السبب الحقيقي لنفاد الذاكرة على هذا الجهاز
        $commitLimitGb = [math]::Round($os.TotalVirtualMemorySize/1MB, 1)
        $commitFreeGb  = [math]::Round($os.FreeVirtualMemory/1MB, 1)
        Write-Host ("   Commit: {0} GB free / {1} GB limit (اللعبة تطلب ~30GB)" -f $commitFreeGb, $commitLimitGb) -ForegroundColor Gray
        if ($commitLimitGb -lt 30.0) {
            Write-Host '   [!] حد الالتزام أقل من طلب اللعبة - نفّذ مرة وحدة: loack-gta6-by-dab3.ps1 fixpagefile' -ForegroundColor Yellow
        }
        try {
            $pf = Get-CimInstance Win32_PageFileUsage | Select-Object -First 1
            if ($pf) { Write-Host ("   Page file: {0} MB (peak {1} MB)" -f $pf.AllocatedBaseSize, $pf.PeakUsage) -ForegroundColor Gray }
        } catch { }
        $nsmi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
        if ($nsmi) {
            $gpuLine = (& nvidia-smi --query-gpu=memory.free,memory.total,name --format=csv,noheader) | Select-Object -First 1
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
    Write-Host '    تقرير الجلسة (loack v3 report)' -ForegroundColor Cyan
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

    # 3) فشل الذاكرة (v3: مع التوصية حسب العدد)
    $oomPipes = ($content | Select-String -SimpleMatch '0x8007000e')
    $oomText  = ($content | Select-String -SimpleMatch 'out of memory')
    $oomCount = $oomPipes.Count + $oomText.Count
    if ($oomCount -ge 1000) {
        Write-Host ("  [X] أحداث نفاد ذاكرة بالجلسة: " + $oomCount + " (كثير جداً) - الجلسة نزفت ذاكرة") -ForegroundColor Red
        Write-Host '       الحل الأساسي: نفّذ fixpagefile (ملف الصفحة) واعِد التشغيل، وبعدها شغّل play (بينزل طوابير النصوص تلقائياً)' -ForegroundColor Yellow
    } elseif ($oomCount -gt 0) {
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
    Write-Host ("  [i] مستوى طوابير النصوص الحالي: " + (Get-MemTier) + " (0=2560MB/45% ... 3=1280MB/30%)") -ForegroundColor DarkGray
    Write-Host '  ==========================================' -ForegroundColor Cyan
}

# ---------- المشغل الأساسي: sixmoon ----------
function Start-Sixmoon {
    if (Test-SixmoonRunning) {
        Write-Host '  [!] sixmoon is already running - only one copy can play at a time.' -ForegroundColor Yellow
        return
    }
    $dup = Test-RunnerRunning
    if ($dup) {
        Write-Host '  [!] في مشغلات ثانية شغالة حالياً (كل نسخة تلتزم ~30GB ذاكرة):' -ForegroundColor Yellow
        foreach ($p in $dup) { Write-Host ("      - " + $p.ProcessName + " (pid " + $p.Id + ")") -ForegroundColor DarkYellow }
        Write-Host '      اغلقهم يدوياً (مدير المهام) قبل التشغيل عشان ما ينفد الالتزام.' -ForegroundColor Yellow
    }
    Set-Location $sixmoonDir
    if (-not (Test-Preloaded)) {
        Write-Host '  [..] Shader preload missing - running it once (15-20 minutes, closes by itself) ...' -ForegroundColor Yellow
        & $sixmoonExe preload
        Write-Host '  [OK] Preload finished.' -ForegroundColor Green
    }
    # v3: نزول تلقائي بطوابير النصوص لو آخر جلسة نزفت ذاكرة
    $oom = Get-LastLogOomCount
    $tier = Get-MemTier
    if ($oom -ge 1000) {
        if ($tier -lt ($script:memTiers.Count - 1)) {
            $tier = $tier + 1
            Set-MemTier $tier
            Write-Host ("  [!] آخر جلسة سجّلت " + $oom + " حدث نفاد ذاكرة - نزّلت طوابير النصوص للمستوى " + $tier + " تلقائياً") -ForegroundColor Yellow
        } else {
            Write-Host '  [!] آخر جلسة نزفت ذاكرة وأنت على أدنى مستوى (3) - الحل الأساسي: fixpagefile ثم أعِد تشغيل ويندوز' -ForegroundColor Yellow
        }
    } elseif ($oom -ge 1) {
        Write-Host ("  [i] آخر جلسة: " + $oom + " حدث نفاد ذاكرة (بسيط) - المستوى " + $tier + " ثابت") -ForegroundColor DarkGray
    }
    Set-LoackProfile -Tier $tier
    Show-SystemBrief
    Backup-Saves
    # تغطية مزدوجة: نفس القيم بالبيئة أيضاً (لو إصدار قديم يقرأ البيئة بس)
    $t = $script:memTiers[$tier]
    $env:SIXMOON_TEXTURE_SOFT_MB = [string]$t.Soft
    $env:SIXMOON_TEXTURE_ROOM_PERCENT = [string]$t.Room
    Write-Host '  [..] Launching the game (fullscreen) ... كل إعدادات loack v3 تلقائية.' -ForegroundColor Yellow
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
        Write-Host '      [1] jaxe       (إيقاع فريمات مقفول - الأقرب لـsixmoon)' -ForegroundColor Gray
        Write-Host '      [2] victory    (بروفايل CGBJ NVIDIA)' -ForegroundColor Gray
        Write-Host '      [3] revictory  (بنية NVIDIA من ReVIctory v0.2.0)' -ForegroundColor Gray
        Write-Host '      [4] foxhound   (pareto-residency + Agility لويندوز 10)' -ForegroundColor Gray
        Write-Host '      [5] darner     (Old Nvidia-Victory)' -ForegroundColor Gray
        Write-Host '      [6] kelvaroq   (تجريبي جداً - بطيء على هذا الجهاز)' -ForegroundColor Gray
        Write-Host '      [N] لا' -ForegroundColor Gray
        $a = Read-Host '      اختر رقم'
        switch -Wildcard ($a) {
            '1' { Start-Jaxe }
            '2' { Start-Victory }
            '3' { Start-Revictory }
            '4' { Start-Foxhound }
            '5' { Start-Darner }
            '6' { Start-Kelvaroq }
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

# ---------- البديل 3: revictory (بنية NVIDIA من ReVIctory v0.2.0) ----------
# بروفايل "DexNom Experimental NVIDIA": بدون RT + تعبئة إضاءة بيئية + بدون FSR4
function Start-Revictory {
    if (-not (Test-Path $revictoryExe)) { Write-Host '  [X] revictory exe not found' -ForegroundColor Red; return }
    Write-Host '  [..] Launching fallback runner: revictory v0.2.0 (NVIDIA: --no-rt + ambient fallback) ...' -ForegroundColor Yellow
    Write-Host '       المشروع اختبر على رام 32GB - على 16GB ممكن يبطئ، بس بديل مقبول.' -ForegroundColor DarkYellow
    $env:VICTORY_FSR_4K = '0'            # PC FSR 4 مال AMD - مقفول على NVIDIA
    $env:VICTORY_AMBIENT_FALLBACK = '1'  # إضاءة بيئية بدل الـRT حتى ما تكون الداخليات سودا
    $env:VICTORY_LOG = 'warn'
    Set-Location $revictoryDir
    & $revictoryExe run "$gameExe" --no-rt --execute
    Write-Host ("  [i] revictory exited. code=$LASTEXITCODE") -ForegroundColor Gray
    Write-Host '  [i] revictory logs: %LOCALAPPDATA%\revictory\logs' -ForegroundColor Gray
}

# ---------- البديل 4: foxhound (pareto-residency + Agility SDK لويندوز 10) ----------
function Start-Foxhound {
    if (-not (Test-Path $foxhoundVictoryExe)) { Write-Host '  [X] foxhound victory.exe not found' -ForegroundColor Red; return }
    # تزويد Agility SDK (SM 6.6) لويندوز 10 - مشروع foxhound يتطلب ويندوز 11 افتراضياً
    $fx = Join-Path $foxhoundDir 'D3D12'
    if (-not (Test-Path (Join-Path $fx 'D3D12Core.dll'))) {
        $src = Join-Path $jaxeDir 'D3D12\D3D12Core.dll'
        if (Test-Path $src) {
            New-Item -ItemType Directory -Force -Path $fx | Out-Null
            Copy-Item $src (Join-Path $fx 'D3D12Core.dll') -Force
            $lic = Join-Path $sixmoonDir 'D3D12\microsoft-d3d12-license.txt'
            if (Test-Path $lic) { Copy-Item $lic (Join-Path $fx 'microsoft-d3d12-license.txt') -Force }
            Write-Host '  [OK] زوّدت Foxhound بـAgility SDK (D3D12Core 1.620) لدعم ويندوز 10' -ForegroundColor Green
        } else {
            Write-Host '  [!] ما لقيت D3D12Core.dll لتزويد Foxhound - ممكن يرفض التشغيل على ويندوز 10' -ForegroundColor Yellow
        }
    }
    Write-Host '  [..] Launching fallback runner: foxhound victory (pareto-residency env) ...' -ForegroundColor Yellow
    Write-Host '       المشروع موجه لويندوز 11 ورام 32GB - على جهازك يعتبر تجريبي.' -ForegroundColor DarkYellow
    $env:VICTORY_GAME_DIR = $gameDir
    $env:VICTORY_CACHE_DIR = (Join-Path $env:LOCALAPPDATA 'VIctory\cache-pareto')
    $env:VICTORY_AMBIENT_AIR = '1.5';    $env:VICTORY_TEXTURE_NO_WAIT = '1'
    $env:VICTORY_RELAY = '2';            $env:VICTORY_WIDE_BACK = '1'
    $env:VICTORY_CARD_REHASH_RUNS = '1'; $env:VICTORY_JOIN_COPIES = '1'
    $env:VICTORY_INDIRECT_WINDOW = '1';  $env:VICTORY_RELAY_COPY = '1'
    $env:VICTORY_CARD_STEPS = '2';       $env:VICTORY_INDIRECT_BATCH = '2'
    $env:VICTORY_MAP_THREADS = '1';      $env:VICTORY_CARD_AWAKE = '1'
    $env:VICTORY_SHOW_AFTER = '1';       $env:VICTORY_AMBIENT = '0.8'
    $env:VICTORY_THIN = '1';             $env:VICTORY_JOIN_PARTS = '8'
    $env:VICTORY_UPLOAD_AHEAD = '1';     $env:VICTORY_LEVELS_ON_DEMAND = '1'
    $env:VICTORY_CARD_BUFFERS_MIN_KB = '64'; $env:VICTORY_LOG = 'warn'
    Set-Location $foxhoundDir
    & $foxhoundVictoryExe run "$gameDir" --console series-s --execute
    Write-Host ("  [i] foxhound victory exited. code=$LASTEXITCODE") -ForegroundColor Gray
    Write-Host '  [i] foxhound logs: %LOCALAPPDATA%\foxhound\logs' -ForegroundColor Gray
}

# ---------- البديل 5: darner (Old Nvidia-Victory) ----------
function Start-Darner {
    if (-not (Test-Path $darnerExe)) { Write-Host '  [X] darner.exe not found in the game folder' -ForegroundColor Red; return }
    Write-Host '  [..] Launching fallback runner: darner ...' -ForegroundColor Yellow
    Set-Location $gameDir
    & $darnerExe run "$gameExe" --execute
    Write-Host ("  [i] darner exited. code=$LASTEXITCODE") -ForegroundColor Gray
}

# ---------- البديل 6: kelvaroq (تجريبي جداً - آخر حل) ----------
# المشروع بمرحلة مبكرة: على كرت RTX 5080 يعطي ~10fps - هذا الجهاز أضعف من ذلك بكثير.
# نستخدم series-s + experimental-render (أقل ضغط ذاكرة) ونتحمل النتيجة.
function Start-Kelvaroq {
    if (-not (Test-Path $kelvaroqCli)) { Write-Host '  [X] kelvaroq-cli.exe not found' -ForegroundColor Red; return }
    Write-Host '  [..] Launching fallback runner: kelvaroq 0.2.0 (series-s + experimental-render) ...' -ForegroundColor Yellow
    Write-Host '       تحذير صريح: هذا المشروع تجريبي جداً - توقّع فريمات منخفضة (حتى ~10fps).' -ForegroundColor DarkYellow
    Set-Location $kelvaroqDir
    & $kelvaroqCli play --console series-s --experimental-render "$gameExe"
    Write-Host ("  [i] kelvaroq exited. code=$LASTEXITCODE") -ForegroundColor Gray
}

# ---------- واجهة vesper الرسومية (بروفايل 1440p-fast) ----------
function Start-Vesper {
    if (-not (Test-Path $vesperGui)) { Write-Host '  [X] VesperLauncher.exe not found' -ForegroundColor Red; return }
    Write-Host '  [..] Opening vesper launcher GUI (profile 1440p-fast is preselected) ...' -ForegroundColor Yellow
    Write-Host '       اضغط Play من نافذة vesper - البروفايل المختار جاهز من قبل.' -ForegroundColor Gray
    Start-Process -FilePath $vesperGui -WorkingDirectory $vesperDir
}

# ---------- واجهة AmericasLauncher (إدارة runners) ----------
function Start-Americas {
    if (-not (Test-Path $americasExe)) { Write-Host '  [X] AmericasLauncher.exe not found' -ForegroundColor Red; return }
    Write-Host '  [..] Opening AmericasLauncher GUI (runners manager) ...' -ForegroundColor Yellow
    Start-Process -FilePath $americasExe -WorkingDirectory (Split-Path -Parent $americasExe)
}

# ---------- فحص قدرات الكرت (Xbox2Windows) ----------
# ثلاث اختبارات D3D12 اصطناعية تتأكد أن الكرت يدعم اللي تحتاجه طبقة الترجمة
function Invoke-GpuCheck {
    if (-not (Test-Path $x2wRunner)) { Write-Host '  [X] Run-GpuCheck.ps1 not found in Xbox2Windows-main' -ForegroundColor Red; return }
    Write-Host '  [..] Xbox2Windows GPU check (اختبارات D3D12 اصطناعية، دقيقة تقريباً) ...' -ForegroundColor Yellow
    Push-Location $x2wDir
    try {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $x2wRunner
    } finally {
        Pop-Location
    }
    $rep = Join-Path $x2wDir 'gpu-report-hardware.md'
    if (Test-Path $rep) { Write-Host ("  [OK] تقرير الفحص: " + $rep) -ForegroundColor Green }
    else { Write-Host '  [!] ما انكتب ملف التقرير (شوف مخرجات الفحص فوق)' -ForegroundColor Yellow }
}

# ---------- ضبط ملف الصفحة (علاج نفاد الذاكرة الجذري) ----------
# الجهاز: 16GB رام + صفحة ~10GB = حد التزام 25.8GB < طلب اللعبة ~30GB.
# رفع الصفحة إلى 20-40GB يرفع حد الالتزام فوق ما تطلب اللعبة.
function Invoke-FixPagefile {
    Write-Host '  هذا الإجراء يضبط ملف الصفحة على القرص C: بحد 20GB أولي / 40GB أقصى.'
    Write-Host '  هيدا يرفع حد الالتزام من ~25.8GB إلى ~56GB حتى تقدر اللعبة تلتزم ~30GB.'
    Write-Host '  يحتاج صلاحيات مدير، ويأخذ مفعوله بعد إعادة تشغيل ويندوز.'
    $a = Read-Host '  تطبيق الآن؟ (y/n)'
    if ($a -ne 'y') { Write-Host '  تم الإلغاء - ما تغير شي.' -ForegroundColor Gray; return }
    try {
        $cs = Get-CimInstance Win32_ComputerSystem
        if ($cs.AutomaticManagedPagefile) {
            $cs | Set-CimInstance -Property @{ AutomaticManagedPagefile = $false } | Out-Null
            Write-Host '  [OK] أوقفنا الإدارة التلقائية لملف الصفحة' -ForegroundColor Green
        }
        $pf = Get-CimInstance Win32_PageFileSetting | Where-Object { $_.Name -like 'C:*pagefile.sys' }
        if (-not $pf) {
            New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys'; InitialSize = [uint32]20480; MaximumSize = [uint32]40960 } | Out-Null
            Write-Host '  [OK] أنشأنا ملف صفحة جديد: 20480MB / 40960MB على C:' -ForegroundColor Green
        } else {
            $pf | Set-CimInstance -Property @{ InitialSize = [uint32]20480; MaximumSize = [uint32]40960 } | Out-Null
            Write-Host '  [OK] عدّلنا ملف الصفحة: 20480MB / 40960MB على C:' -ForegroundColor Green
        }
        Write-Host '  [i] أعِد تشغيل ويندوز ليأخذ الإعداد مفعوله، بعدها شغّل check للتأكد أن حد الالتزام صار ~56GB.' -ForegroundColor Yellow
    } catch {
        Write-Host ('  [X] فشل (غالباً تحتاج تشغيل كمسؤول/مسؤول UAC): ' + $_.Exception.Message) -ForegroundColor Red
    }
}

# ---------- عرض المشغلات المدموجة ----------
function Invoke-Runners {
    Write-Host '  المشغلات المدموجة في loack v3:' -ForegroundColor Cyan
    $items = @(
        @{ N = 'sixmoon 1.1.7';  E = $sixmoonExe;          D = 'النواة الأساسية - قفل 30Hz + FSR3 FG + DLSS (مجرّب ومثبت)' },
        @{ N = 'jaxe';           E = $jaxeExe;             D = 'إيقاع فريمات مقفول 30 + FSR 3 PC' },
        @{ N = 'victory (CGBJ)'; E = $victoryExe;          D = 'بروفايل NVIDIA كامل (نسخة مجلد اللعبة)' },
        @{ N = 'revictory 0.2.0';E = $revictoryExe;        D = 'بنية NVIDIA من ReVIctory-main (بدون RT)' },
        @{ N = 'foxhound 0.8.2'; E = $foxhoundVictoryExe;  D = 'pareto-residency + Agility لويندوز 10' },
        @{ N = 'darner';         E = $darnerExe;           D = 'Old Nvidia-Victory' },
        @{ N = 'kelvaroq 0.2.0'; E = $kelvaroqCli;         D = 'تجريبي جداً - آخر حل فقط' },
        @{ N = 'vesper GUI';     E = $vesperGui;           D = 'واجهة رسومية ببروفايل 1440p-fast' },
        @{ N = 'americas GUI';   E = $americasExe;         D = 'مدير runners (الأمريكا لانشر)' },
        @{ N = 'Xbox2Windows';   E = $x2wRunner;           D = 'فحص قدرات D3D12 (gpucheck)' }
    )
    foreach ($it in $items) {
        $ok = Test-Path $it.E
        $mark = if ($ok) { '[OK]  ' } else { '[X]   ' }
        $color = if ($ok) { 'Green' } else { 'Red' }
        Write-Host ("  " + $mark + ("{0,-18}" -f $it.N) + " " + $it.D) -ForegroundColor $color
    }
    Write-Host ("  [i] مستوى طوابير النصوص: " + (Get-MemTier) + " (ينزل تلقائياً عند نفاد الذاكرة)") -ForegroundColor DarkGray
}

# ---------- فحص سريع بدون تشغيل اللعبة ----------
function Invoke-Check {
    Write-Host '  [i] شرح الأوامر:' -ForegroundColor Gray
    Write-Host '      play        التشغيل العادي (الافتراضي) - sixmoon مع كل إعدادات loack v3'
    Write-Host '      preload     تجهيز/تحديث الشيدرات مسبقاً'
    Write-Host '      report      تقرير آخر جلسة (قفل 30؟ FG؟ نفاد ذاكرة؟)'
    Write-Host '      runners     حالة كل المشغلات المدموجة'
    Write-Host '      gpucheck    فحص قدرات D3D12 للكرت (Xbox2Windows)'
    Write-Host '      fixpagefile ضبط ملف الصفحة لعلاج نفاد الذاكرة (يحتاج مدير + إعادة تشغيل)'
    Write-Host '      check       هذا الفحص'
    Write-Host '      jaxe / victory / revictory / foxhound / darner / kelvaroq  تشغيل البدائل مباشرة'
    Write-Host '      vesper / americas                                       الواجهات الرسومية'
    Write-Host ''
    Invoke-Runners
    Set-LoackProfile -Tier (Get-MemTier)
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
    'play'       { Start-Sixmoon }
    'preload'    { Set-Location $sixmoonDir; & $sixmoonExe preload; Write-Host '  [OK] preload action finished' -ForegroundColor Green }
    'report'     { Show-Report }
    'runners'    { Invoke-Runners }
    'gpucheck'   { Invoke-GpuCheck }
    'fixpagefile'{ Invoke-FixPagefile }
    'check'      { Invoke-Check }
    'victory'    { Start-Victory }
    'revictory'  { Start-Revictory }
    'foxhound'   { Start-Foxhound }
    'darner'     { Start-Darner }
    'kelvaroq'   { Start-Kelvaroq }
    'jaxe'       { Start-Jaxe }
    'vesper'     { Start-Vesper }
    'americas'   { Start-Americas }
    default      { Write-Host "  Unknown action: '$Action'" -ForegroundColor Red; Write-Host '  use: play | preload | report | runners | gpucheck | fixpagefile | check | jaxe | victory | revictory | foxhound | darner | kelvaroq | vesper | americas' -ForegroundColor Gray }
}
Write-Host ''
Write-Host '  loack gta6 by dab3 v3 - done.' -ForegroundColor Cyan
