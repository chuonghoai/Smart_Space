# ==============================================================================
# SMART SPACE - TU DONG BUILD APK DEBUG CHO CAC APP FLUTTER
# (Ho tro build ca 3 app, nhieu app hoac tung app don le; tu dong retry toi da 1 lan)
# ==============================================================================

param(
    [Parameter(Position = 0)]
    [string]$TargetApp = "all",

    [Parameter(Position = 1)]
    [string]$ExtraArgs = ""
)

# Thiet lap UTF-8 cho console output
chcp 65001 > $null
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
$OutputEncoding           = [System.Text.Encoding]::UTF8

$rootPath = $PSScriptRoot
$apkDebugDir = Join-Path $rootPath "apk_debug"

# 1. Dinh nghia danh sach 3 ung dung
$allApps = @(
    @{
        Key           = "client"
        Name          = "Client"
        Folder        = "smartspace_client"
        OutputApkName = "SmartSpace Debug.apk"
        ApkPaths      = @(
            "$rootPath\smartspace_client\build\app\outputs\flutter-apk\app-debug.apk",
            "$rootPath\smartspace_client\build\app\outputs\apk\debug\app-debug.apk"
        )
    },
    @{
        Key           = "admin"
        Name          = "Admin"
        Folder        = "smartspace_admin"
        OutputApkName = "SmartSpace Admin Debug.apk"
        ApkPaths      = @(
            "$rootPath\smartspace_admin\build\app\outputs\flutter-apk\app-debug.apk",
            "$rootPath\smartspace_admin\build\app\outputs\apk\debug\app-debug.apk"
        )
    },
    @{
        Key           = "staff"
        Name          = "Staff"
        Folder        = "smartspace_staff"
        OutputApkName = "SmartSpace Staff Debug.apk"
        ApkPaths      = @(
            "$rootPath\smartspace_staff\build\app\outputs\flutter-apk\app-debug.apk",
            "$rootPath\smartspace_staff\build\app\outputs\apk\debug\app-debug.apk"
        )
    }
)

# Ham chon danh sach ung dung can build (ho tro: all/rong, 1 app, hoac nhieu app cach nhau bang dau phay)
function Resolve-SelectedApps([array]$apps, [string]$target) {
    if ([string]::IsNullOrWhiteSpace($target) -or $target.Trim().ToLower() -eq "all") {
        return @($apps)
    }

    $tokens = @($target -split ',' | ForEach-Object { $_.Trim().ToLower() } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($tokens.Count -eq 0 -or $tokens -contains "all") {
        return @($apps)
    }

    $selected = @()
    $seenKeys = @{}
    foreach ($token in $tokens) {
        $matched = $apps | Where-Object {
            $_.Key -eq $token -or $_.Name.ToLower() -eq $token -or $_.Folder.ToLower() -eq $token
        } | Select-Object -First 1

        if ($null -eq $matched) {
            Write-Host "[LOI] Khong tim thay ung dung '$token'. Cac gia tri hop le: client, admin, staff, all (hoac vi du: admin,staff)." -ForegroundColor Red
            exit 1
        }
        if (-not $seenKeys.ContainsKey($matched.Key)) {
            $seenKeys[$matched.Key] = $true
            $selected += $matched
        }
    }

    return @($selected)
}

# Ham doc IP LAN tu mobile_shared\assets\local.json (tu dong chay update_ip.ps1 neu thieu)
function Get-LocalLanIp([string]$rootDir) {
    $localJsonPath = Join-Path $rootDir "mobile_shared\assets\local.json"
    $updateIpScript = Join-Path $rootDir "update_ip.ps1"

    function Read-LanIpFromFile([string]$path) {
        if (-not (Test-Path $path)) { return $null }
        try {
            $json = Get-Content -Path $path -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($null -ne $json -and -not [string]::IsNullOrWhiteSpace($json.lanIp)) {
                return $json.lanIp.Trim()
            }
        } catch {
            return $null
        }
        return $null
    }

    $lanIp = Read-LanIpFromFile $localJsonPath
    if ([string]::IsNullOrWhiteSpace($lanIp) -and (Test-Path $updateIpScript)) {
        Write-Host "[INFO] Chua co IP trong '$localJsonPath', dang chay update_ip.ps1..." -ForegroundColor Yellow
        try {
            & $updateIpScript
            if ($LASTEXITCODE -eq 0) {
                $lanIp = Read-LanIpFromFile $localJsonPath
            }
        } catch {
            # Xu ly bao loi o ben duoi
        }
    }

    if ([string]::IsNullOrWhiteSpace($lanIp) -or $lanIp -notmatch '^\d{1,3}(\.\d{1,3}){3}$') {
        Write-Host "[LOI NGHIEM TRONG] Khong xac dinh duoc dia chi IP LAN hop le cua may tinh." -ForegroundColor Red
        Write-Host "Vui long kiem tra ket noi mang va chay thu: powershell -ExecutionPolicy Bypass -File update_ip.ps1" -ForegroundColor Yellow
        exit 1
    }

    return $lanIp
}

# Ham doc PORT tu file .env cua tung app (mac dinh 8989 neu khong co)
function Get-AppPort([string]$appPath) {
    $envPath = Join-Path $appPath ".env"
    if (Test-Path $envPath) {
        $lines = Get-Content -Path $envPath -Encoding UTF8
        foreach ($line in $lines) {
            $trimmed = $line.Trim()
            if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith("#")) {
                continue
            }
            if ($trimmed -match '^\s*PORT\s*=\s*(.*)$') {
                $val = $matches[1].Trim()
                if (($val.StartsWith('"') -and $val.EndsWith('"') -and $val.Length -ge 2) -or
                    ($val.StartsWith("'") -and $val.EndsWith("'") -and $val.Length -ge 2)) {
                    $val = $val.Substring(1, $val.Length - 2).Trim()
                }
                if ($val -match '^\d+$') {
                    return $val
                }
            }
        }
    }
    return "8989"
}

$selectedApps = @(Resolve-SelectedApps $allApps $TargetApp)
$lanIp = Get-LocalLanIp $rootPath

$appApiUrls = @{}
$uniquePorts = @()
foreach ($app in $selectedApps) {
    $appPath = Join-Path $rootPath $app.Folder
    $port = Get-AppPort $appPath
    $appApiUrls[$app.Key] = "http://${lanIp}:${port}"
    if ($uniquePorts -notcontains $port) {
        $uniquePorts += $port
    }
}

$apiUrlDisplay = if ($uniquePorts.Count -eq 1) {
    "http://${lanIp}:$($uniquePorts[0]) (IP may tinh tu local.json / .env)"
} else {
    $pairs = $selectedApps | ForEach-Object { "$($_.Key)=$($appApiUrls[$_.Key])" }
    "$($pairs -join ', ') (IP may tinh tu local.json / .env)"
}

$selectedNamesText = ($selectedApps | ForEach-Object { $_.Name }) -join ", "

Write-Host ""
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "               SMART SPACE - QUY TRINH BUILD APK DEBUG                          " -ForegroundColor Yellow -BackgroundColor Black
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "  * Ung dung : $selectedNamesText ($($selectedApps.Count)/$($allApps.Count) app)" -ForegroundColor Gray
Write-Host "  * Che do   : Chay tuan tu tung ung dung nham tiet kiem RAM" -ForegroundColor Gray
Write-Host "  * Co che   : Tu dong giam sat tien trinh va Retry toi da 1 lan neu build loi" -ForegroundColor Gray
Write-Host "  * API_URL  : $apiUrlDisplay" -ForegroundColor Gray
Write-Host "  * Xuat APK : $apkDebugDir" -ForegroundColor Gray
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host ""

# 2. Kiem tra Flutter SDK
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "[LOI NGHIEM TRONG] Khong tim thay lenh 'flutter' trong bien moi truong PATH!" -ForegroundColor Red
    Write-Host "Vui long cai dat Flutter SDK hoac cau hinh bien moi truong truoc khi chay." -ForegroundColor Yellow
    exit 1
}

# Ham tro giup tim file APK da build
function Get-BuiltApkPath([string[]]$paths) {
    foreach ($p in $paths) {
        if (Test-Path $p) {
            return $p
        }
    }
    return $null
}

# Ham chuyen doi thoi gian sang dang doc duoc
function Format-Duration([TimeSpan]$span) {
    if ($span.TotalMinutes -ge 1) {
        return "$([math]::Floor($span.TotalMinutes))m $($span.Seconds)s"
    } else {
        return "$($span.Seconds)s"
    }
}

# Ham lay dung luong file
function Format-FileSize([string]$filePath) {
    if (-not (Test-Path $filePath)) { return "" }
    $bytes = (Get-Item $filePath).Length
    $mb = [math]::Round($bytes / 1MB, 2)
    return "$mb MB"
}

$extraTokens = @()
if (-not [string]::IsNullOrWhiteSpace($ExtraArgs)) {
    $extraTokens = @($ExtraArgs -split '\s+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

# 3. Tien hanh build tuan tu tung ung dung duoc chon
$totalWatch = [System.Diagnostics.Stopwatch]::StartNew()
$results = @()
$totalCount = $selectedApps.Count
$currentIndex = 0

foreach ($app in $selectedApps) {
    $currentIndex++
    $appPath = Join-Path $rootPath $app.Folder
    $appApiUrl = $appApiUrls[$app.Key]
    $flutterArgs = @("build", "apk", "--debug", "--dart-define=API_URL=$appApiUrl") + $extraTokens

    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "[$currentIndex/$totalCount] BAT DAU TIEN TRINH BUILD DEBUG: $($app.Name) ($($app.Folder))" -ForegroundColor Cyan
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor DarkGray

    if (-not (Test-Path $appPath)) {
        Write-Host "[LOI] Khong tim thay thu muc '$($app.Folder)' tai $appPath" -ForegroundColor Red
        $results += [PSCustomObject]@{
            Key           = $app.Key
            Name          = $app.Name
            Folder        = $app.Folder
            OutputApkName = $app.OutputApkName
            Success       = $false
            Attempts      = 0
            Duration      = "0s"
            ApkPath       = "-"
            DebugPath     = "-"
            FileSize      = "-"
            Note          = "Thu muc khong ton tai"
        }
        continue
    }

    # Xoa file APK cu neu co de tranh nhan nham file cu
    foreach ($p in $app.ApkPaths) {
        if (Test-Path $p) {
            Remove-Item $p -Force -ErrorAction SilentlyContinue
        }
    }

    $appWatch = [System.Diagnostics.Stopwatch]::StartNew()
    $attempts = 0
    $isSuccess = $false
    $maxAttempts = 2 # 1 lan dau + toi da 1 lan retry

    while ($attempts -lt $maxAttempts -and -not $isSuccess) {
        $attempts++

        if ($attempts -gt 1) {
            Write-Host ""
            Write-Host "[RETRY 1/1] DANG THU LAI TIEN TRINH BUILD DEBUG CHO $($app.Name)..." -ForegroundColor Yellow
            Write-Host "[INFO] Dang don dep bo nho Gradle daemon truoc khi thu lai..." -ForegroundColor Gray

            $gradlew = Join-Path $appPath "android\gradlew.bat"
            if (Test-Path $gradlew) {
                try {
                    Push-Location (Join-Path $appPath "android")
                    & .\gradlew.bat --stop 2>&1 | Out-Null
                    Pop-Location
                } catch {
                    # Bo qua neu co loi
                }
            }
            Start-Sleep -Seconds 3
        } else {
            Write-Host "[RUN] Thuc thi lenh: flutter $($flutterArgs -join ' ')" -ForegroundColor Gray
        }

        # Doi thu muc lam viec sang app can build
        Push-Location $appPath

        # Dong bo dependencies truoc khi build de tranh cache cu bi thieu package
        Write-Host "[PRE-BUILD] Dang dong bo dependencies (flutter pub get)..." -ForegroundColor Gray
        & flutter pub get

        try {
            & flutter @flutterArgs
            $buildExitCode = $LASTEXITCODE
        } catch {
            Write-Host "[LOI NGOAI LE] $($_.Exception.Message)" -ForegroundColor Red
            $buildExitCode = 1
        } finally {
            Pop-Location
        }

        # Kiem tra su ton tai cua file APK sau khi build
        $apkFile = Get-BuiltApkPath $app.ApkPaths

        if ($buildExitCode -eq 0 -and $null -ne $apkFile) {
            $isSuccess = $true
            Write-Host ""
            Write-Host "[THANH CONG] Build Debug $($app.Name) hoan tat o lan thu thu $attempts!" -ForegroundColor Green
            Write-Host "             Duong dan file: $apkFile" -ForegroundColor Gray
            Write-Host "             Dung luong: $(Format-FileSize $apkFile)" -ForegroundColor Gray
        } else {
            Write-Host ""
            Write-Host "[THAT BAI] Lan build thu $attempts cua $($app.Name) khong thanh cong (Exit Code: $buildExitCode)!" -ForegroundColor Red
        }
    }

    $appWatch.Stop()

    $finalApk = Get-BuiltApkPath $app.ApkPaths
    $results += [PSCustomObject]@{
        Key           = $app.Key
        Name          = $app.Name
        Folder        = $app.Folder
        OutputApkName = $app.OutputApkName
        Success       = $isSuccess
        Attempts      = $attempts
        Duration      = Format-Duration $appWatch.Elapsed
        ApkPath       = if ($isSuccess -and $null -ne $finalApk) { $finalApk } else { "-" }
        DebugPath     = "-"
        FileSize      = if ($isSuccess -and $null -ne $finalApk) { Format-FileSize $finalApk } else { "-" }
        Note          = if ($isSuccess) { if ($attempts -eq 1) { "Thanh cong lan 1" } else { "Thanh cong sau Retry" } } else { "That bai sau 2 lan" }
    }

    Write-Host ""
}

# 4. Doi ten va copy cac file APK build thanh cong sang thu muc apk_debug o root du an
#    (Ap dung giong nhau cho ca build tat ca va build don le)
$builtResults = @($results | Where-Object { $_.Success -and $_.ApkPath -ne "-" -and (Test-Path $_.ApkPath) })
if ($builtResults.Count -gt 0) {
    if (-not (Test-Path $apkDebugDir)) {
        New-Item -ItemType Directory -Force -Path $apkDebugDir | Out-Null
    }

    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "[EXPORT] Dang doi ten va copy $($builtResults.Count) file APK vao '$apkDebugDir'..." -ForegroundColor Cyan
    foreach ($res in $builtResults) {
        $destPath = Join-Path $apkDebugDir $res.OutputApkName
        Copy-Item -Path $res.ApkPath -Destination $destPath -Force
        $res.DebugPath = $destPath
        Write-Host "  -> $($res.OutputApkName) ($($res.FileSize))" -ForegroundColor Green
    }
    Write-Host ""
}

$totalWatch.Stop()

# 5. Hien thi bang tong ket chi tiet
Write-Host ""
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "                     TONG KET TIEN TRINH BUILD APK DEBUG                        " -ForegroundColor Yellow -BackgroundColor Black
Write-Host "================================================================================" -ForegroundColor Cyan
$header = "{0,-12} | {1,-14} | {2,-10} | {3,-10} | {4,-10} | {5}" -f "Ung dung", "Trang thai", "Lan thu", "Thoi gian", "Dung luong", "Ghi chu"
Write-Host $header -ForegroundColor White
$divider = "{0,-12}-|-{1,-14}-|-{2,-10}-|-{3,-10}-|-{4,-10}-|-{5}" -f ("-" * 12), ("-" * 14), ("-" * 10), ("-" * 10), ("-" * 10), ("-" * 20)
Write-Host $divider -ForegroundColor DarkGray

$successCount = 0
$failCount = 0

foreach ($res in $results) {
    $statusText = if ($res.Success) { "THANH CONG" } else { "THAT BAI" }
    $statusColor = if ($res.Success) { "Green" } else { "Red" }

    if ($res.Success) {
        $successCount++
    } else {
        $failCount++
    }

    Write-Host ("{0,-12} | " -f $res.Name) -NoNewline
    Write-Host ("{0,-14}" -f $statusText) -ForegroundColor $statusColor -NoNewline
    Write-Host (" | {0,-10} | {1,-10} | {2,-10} | {3}" -f "$($res.Attempts) lan", $res.Duration, $res.FileSize, $res.Note)
}

Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "Tong thoi gian toan bo tien trinh: $(Format-Duration $totalWatch.Elapsed)" -ForegroundColor Cyan

if ($builtResults.Count -gt 0) {
    Write-Host "Thu muc APK da xuat: $apkDebugDir" -ForegroundColor Cyan
    foreach ($res in $builtResults) {
        Write-Host "  - $($res.DebugPath)" -ForegroundColor Gray
    }
}

if ($failCount -eq 0) {
    Write-Host "[OK] TAT CA $successCount/$totalCount UNG DUNG DA DUOC BUILD DEBUG THANH CONG!" -ForegroundColor Green
    if ($selectedApps.Count -eq 1) {
        Write-Host "Ban co the tien hanh cai dat APK bang lenh: npm run $($selectedApps[0].Key):install:debug" -ForegroundColor Yellow
    } else {
        Write-Host "Ban co the tien hanh cai dat APK bang lenh: npm run install:debug" -ForegroundColor Yellow
    }
    Write-Host "================================================================================" -ForegroundColor Cyan
    Write-Host ""
    exit 0
} else {
    Write-Host "[!] CANH BAO: Co $failCount/$totalCount ung dung build THAT BAI!" -ForegroundColor Red
    Write-Host "Vui long kiem tra lai log chi tiet o tren de xu ly loi." -ForegroundColor Yellow
    Write-Host "================================================================================" -ForegroundColor Cyan
    Write-Host ""
    exit 1
}
