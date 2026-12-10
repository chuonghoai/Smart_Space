# ==============================================================================
# SMART SPACE - TU DONG BUILD APK RELEASE CHO CAC APP FLUTTER
# (Ho tro build ca 3 app, nhieu app hoac tung app don le; tu dong retry toi da 1 lan)
# ==============================================================================

param(
    [Parameter(Position = 0)]
    [string]$TargetApp = "all",

    [Parameter(Position = 1)]
    [string]$ExtraArgs = "",

    [ValidateSet("", "local", "aws", "ec2", "prod")]
    [string]$BackendTarget = "",

    [switch]$DryRun
)

# Thiet lap UTF-8 cho console output
chcp 65001 > $null
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
$OutputEncoding           = [System.Text.Encoding]::UTF8

$rootPath = $PSScriptRoot
$envProdPath = Join-Path $rootPath ".env.prod"
$apkReleaseDir = Join-Path $rootPath "apk_release"

# 1. Dinh nghia danh sach 3 ung dung
$allApps = @(
    @{
        Key           = "client"
        Name          = "Client"
        Folder        = "smartspace_client"
        OutputApkName = "SmartSpace.apk"
        ApkPaths      = @(
            "$rootPath\smartspace_client\build\app\outputs\flutter-apk\app-release.apk",
            "$rootPath\smartspace_client\build\app\outputs\apk\release\app-release.apk"
        )
    },
    @{
        Key           = "admin"
        Name          = "Admin"
        Folder        = "smartspace_admin"
        OutputApkName = "SmartSpace Admin.apk"
        ApkPaths      = @(
            "$rootPath\smartspace_admin\build\app\outputs\flutter-apk\app-release.apk",
            "$rootPath\smartspace_admin\build\app\outputs\apk\release\app-release.apk"
        )
    },
    @{
        Key           = "staff"
        Name          = "Staff"
        Folder        = "smartspace_staff"
        OutputApkName = "SmartSpace Staff.apk"
        ApkPaths      = @(
            "$rootPath\smartspace_staff\build\app\outputs\flutter-apk\app-release.apk",
            "$rootPath\smartspace_staff\build\app\outputs\apk\release\app-release.apk"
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
function Try-GetLocalLanIp([string]$rootDir) {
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
            # Xu ly kiem tra IP neu nguoi dung chon che do Local
        }
    }

    if ([string]::IsNullOrWhiteSpace($lanIp) -or $lanIp -notmatch '^\d{1,3}(\.\d{1,3}){3}$') {
        return $null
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

# Ham doc API_URL AWS EC2 tu file .env.prod o root du an (mac dinh https://smartspace-project.duckdns.org)
function Get-AwsApiUrl([string]$envFilePath) {
    $defaultAwsUrl = "https://smartspace-project.duckdns.org"
    if (-not (Test-Path $envFilePath)) {
        return @{
            Url    = $defaultAwsUrl
            Source = "mac dinh (khong tim thay .env.prod)"
        }
    }

    $rawApiUrl = $null
    $lines = Get-Content -Path $envFilePath -Encoding UTF8
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith("#")) {
            continue
        }
        if ($trimmed -match '^\s*API_URL\s*=\s*(.*)$') {
            $val = $matches[1].Trim()
            if (($val.StartsWith('"') -and $val.EndsWith('"') -and $val.Length -ge 2) -or
                ($val.StartsWith("'") -and $val.EndsWith("'") -and $val.Length -ge 2)) {
                $val = $val.Substring(1, $val.Length - 2).Trim()
            }
            $rawApiUrl = $val
            break
        }
    }

    if ([string]::IsNullOrWhiteSpace($rawApiUrl) -or $rawApiUrl -eq "..." -or $rawApiUrl -notmatch '^https?://') {
        return @{
            Url    = $defaultAwsUrl
            Source = "mac dinh (API_URL trong .env.prod chua hop le)"
        }
    }

    return @{
        Url    = $rawApiUrl.TrimEnd('/')
        Source = "doc tu .env.prod"
    }
}

# Ham hoi developer chon backend (Local hoac AWS EC2)
function Select-BackendTarget(
    [string]$extraArgsValue,
    [string]$backendTargetParam,
    [string]$selectedNamesText,
    [string]$localPreviewText,
    [string]$awsUrlValue
) {
    if ($extraArgsValue -match '--dart-define(?:=|\s+)API_URL=') {
        return "custom"
    }

    if (-not [string]::IsNullOrWhiteSpace($backendTargetParam)) {
        switch ($backendTargetParam.Trim().ToLower()) {
            "local" { return "local" }
            { $_ -in @("aws", "ec2", "prod") } { return "aws" }
        }
    }

    Write-Host ""
    Write-Host "================================================================================" -ForegroundColor Cyan
    Write-Host "  CHON BACKEND CHO BAN BUILD APK RELEASE ($selectedNamesText)" -ForegroundColor Yellow -BackgroundColor Black
    Write-Host "================================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Backend Local   : $localPreviewText" -ForegroundColor Green
    Write-Host "  [2] Backend AWS EC2 : $awsUrlValue/" -ForegroundColor Cyan
    Write-Host "================================================================================" -ForegroundColor Cyan

    while ($true) {
        $rawChoice = Read-Host "Ban muon su dung backend nao? Nhap 1 (Local) hoac 2 (AWS EC2) [q de huy]"
        if ($null -eq $rawChoice) {
            Write-Host "[LOI] Khong nhan duoc du lieu nhap tu terminal (stdin da dong)." -ForegroundColor Red
            exit 1
        }

        $choice = $rawChoice.Trim().ToLower()
        switch ($choice) {
            { $_ -in @("1", "local") } { return "local" }
            { $_ -in @("2", "aws", "ec2", "prod") } { return "aws" }
            { $_ -in @("q", "quit", "exit") } {
                Write-Host "[HUY] Da huy tien trinh build APK Release theo yeu cau." -ForegroundColor Yellow
                exit 1
            }
            default {
                Write-Host "[CANH BAO] Lua chon '$rawChoice' khong hop le. Vui long nhap 1 hoac 2 (hoac q de huy)." -ForegroundColor Yellow
            }
        }
    }
}

$selectedApps = @(Resolve-SelectedApps $allApps $TargetApp)
$selectedNamesText = ($selectedApps | ForEach-Object { $_.Name }) -join ", "

$lanIp = Try-GetLocalLanIp $rootPath
$localAppUrls = @{}
$uniquePorts = @()
foreach ($app in $selectedApps) {
    $appPath = Join-Path $rootPath $app.Folder
    $port = Get-AppPort $appPath
    if ($null -ne $lanIp) {
        $localAppUrls[$app.Key] = "http://${lanIp}:${port}"
    }
    if ($uniquePorts -notcontains $port) {
        $uniquePorts += $port
    }
}

$localPreviewText = if ($null -eq $lanIp) {
    $portText = if ($uniquePorts.Count -eq 1) { $uniquePorts[0] } else { ($uniquePorts -join "/") }
    "http://<IP_LAN>:$portText (chua xac dinh duoc IP LAN)"
} elseif ($uniquePorts.Count -eq 1) {
    "http://${lanIp}:$($uniquePorts[0])"
} else {
    ($selectedApps | ForEach-Object { "$($_.Key)=$($localAppUrls[$_.Key])" }) -join ", "
}

$awsConfig = Get-AwsApiUrl $envProdPath
$awsApiUrl = $awsConfig.Url
$awsSource = $awsConfig.Source

$backendMode = Select-BackendTarget $ExtraArgs $BackendTarget $selectedNamesText $localPreviewText $awsApiUrl

$appApiUrls = @{}
$backendLabel = ""
$apiUrlDisplay = ""

if ($backendMode -eq "local") {
    if ($null -eq $lanIp) {
        Write-Host "[LOI NGHIEM TRONG] Khong xac dinh duoc dia chi IP LAN hop le cua may tinh." -ForegroundColor Red
        Write-Host "Vui long kiem tra ket noi mang va chay thu: powershell -ExecutionPolicy Bypass -File update_ip.ps1" -ForegroundColor Yellow
        exit 1
    }
    foreach ($app in $selectedApps) {
        $appApiUrls[$app.Key] = $localAppUrls[$app.Key]
    }
    $backendLabel = "Backend Local ([IP_LAN]:[PORT])"
    $apiUrlDisplay = "$localPreviewText (IP may tinh tu local.json / .env)"
} elseif ($backendMode -eq "aws") {
    foreach ($app in $selectedApps) {
        $appApiUrls[$app.Key] = $awsApiUrl
    }
    $backendLabel = "Backend AWS EC2"
    $apiUrlDisplay = "$awsApiUrl ($awsSource)"
} else {
    $backendLabel = "Custom (truyen qua ExtraArgs)"
    $apiUrlDisplay = "Su dung co --dart-define=API_URL tu tham so ExtraArgs"
}

Write-Host ""
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "              SMART SPACE - QUY TRINH BUILD APK RELEASE                         " -ForegroundColor Yellow -BackgroundColor Black
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "  * Ung dung : $selectedNamesText ($($selectedApps.Count)/$($allApps.Count) app)" -ForegroundColor Gray
Write-Host "  * Che do   : Chay tuan tu tung ung dung nham tiet kiem RAM" -ForegroundColor Gray
Write-Host "  * Co che   : Tu dong giam sat tien trinh va Retry toi da 1 lan neu build loi" -ForegroundColor Gray
Write-Host "  * Backend  : $backendLabel" -ForegroundColor Gray
Write-Host "  * API_URL  : $apiUrlDisplay" -ForegroundColor Gray
Write-Host "  * Xuat APK : $apkReleaseDir" -ForegroundColor Gray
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

# Chuan bi danh sach tham so chung cho flutter build apk
$extraTokens = @()
if (-not [string]::IsNullOrWhiteSpace($ExtraArgs)) {
    $extraTokens = @($ExtraArgs -split '\s+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

if ($DryRun) {
    Write-Host "[DRY-RUN] Kiem tra cau hinh build APK Release (khong thuc thi flutter build):" -ForegroundColor Yellow
    foreach ($app in $selectedApps) {
        $dryArgs = if ($backendMode -eq "custom") {
            @("build", "apk") + $extraTokens
        } else {
            @("build", "apk", "--dart-define=API_URL=$($appApiUrls[$app.Key])") + $extraTokens
        }
        Write-Host "  - $($app.Name) ($($app.Folder)): flutter $($dryArgs -join ' ')" -ForegroundColor Gray
    }
    Write-Host ""
    exit 0
}

# 3. Tien hanh build tuan tu tung ung dung duoc chon
$totalWatch = [System.Diagnostics.Stopwatch]::StartNew()
$results = @()
$totalCount = $selectedApps.Count
$currentIndex = 0

foreach ($app in $selectedApps) {
    $currentIndex++
    $appPath = Join-Path $rootPath $app.Folder
    $flutterArgs = if ($backendMode -eq "custom") {
        @("build", "apk") + $extraTokens
    } else {
        @("build", "apk", "--dart-define=API_URL=$($appApiUrls[$app.Key])") + $extraTokens
    }
    
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "[$currentIndex/$totalCount] BAT DAU TIEN TRINH BUILD: $($app.Name) ($($app.Folder))" -ForegroundColor Cyan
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
            ReleasePath   = "-"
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
            Write-Host "[RETRY 1/1] DANG THU LAI TIEN TRINH BUILD CHO $($app.Name)..." -ForegroundColor Yellow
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
            Write-Host "[THANH CONG] Build $($app.Name) hoan tat o lan thu thu $attempts!" -ForegroundColor Green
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
        ReleasePath   = "-"
        FileSize      = if ($isSuccess -and $null -ne $finalApk) { Format-FileSize $finalApk } else { "-" }
        Note          = if ($isSuccess) { if ($attempts -eq 1) { "Thanh cong lan 1" } else { "Thanh cong sau Retry" } } else { "That bai sau 2 lan" }
    }

    Write-Host ""
}

# 4. Doi ten va copy cac file APK build thanh cong sang thu muc apk_release o root du an
#    (Ap dung giong nhau cho ca build tat ca va build don le)
$builtResults = @($results | Where-Object { $_.Success -and $_.ApkPath -ne "-" -and (Test-Path $_.ApkPath) })
if ($builtResults.Count -gt 0) {
    if (-not (Test-Path $apkReleaseDir)) {
        New-Item -ItemType Directory -Force -Path $apkReleaseDir | Out-Null
    }

    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "[EXPORT] Dang doi ten va copy $($builtResults.Count) file APK vao '$apkReleaseDir'..." -ForegroundColor Cyan
    foreach ($res in $builtResults) {
        $destPath = Join-Path $apkReleaseDir $res.OutputApkName
        Copy-Item -Path $res.ApkPath -Destination $destPath -Force
        $res.ReleasePath = $destPath
        Write-Host "  -> $($res.OutputApkName) ($($res.FileSize))" -ForegroundColor Green
    }
    Write-Host ""
}

$totalWatch.Stop()

# 5. Hien thi bang tong ket chi tiet
Write-Host ""
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "                    TONG KET TIEN TRINH BUILD APK RELEASE                       " -ForegroundColor Yellow -BackgroundColor Black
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
Write-Host "Backend da chon: $backendLabel | API_URL: $apiUrlDisplay" -ForegroundColor Cyan
Write-Host "Tong thoi gian toan bo tien trinh: $(Format-Duration $totalWatch.Elapsed)" -ForegroundColor Cyan

if ($builtResults.Count -gt 0) {
    Write-Host "Thu muc APK da xuat: $apkReleaseDir" -ForegroundColor Cyan
    foreach ($res in $builtResults) {
        Write-Host "  - $($res.ReleasePath)" -ForegroundColor Gray
    }
}

if ($failCount -eq 0) {
    Write-Host "[OK] TAT CA $successCount/$totalCount UNG DUNG DA DUOC BUILD THANH CONG!" -ForegroundColor Green
    if ($selectedApps.Count -eq 1) {
        Write-Host "Ban co the tien hanh cai dat APK bang lenh: npm run $($selectedApps[0].Key):install" -ForegroundColor Yellow
    } else {
        Write-Host "Ban co the tien hanh cai dat APK bang lenh: npm run install:release" -ForegroundColor Yellow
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
