# ==============================================================================
# SMARTSPACE - CHAY TOAN BO TEST PLAYWRIGHT VA NATIVE + IN BAO CAO TERMINAL
# ==============================================================================

param(
    [switch]$SkipPlaywright,
    [switch]$SkipNative,
    [switch]$RebuildBackend,
    [switch]$RebuildWeb,
    [switch]$ReportOnly
)

chcp 65001 > $null
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
$OutputEncoding           = [System.Text.Encoding]::UTF8

$rootPath         = $PSScriptRoot
$backendDir       = Join-Path $rootPath "SmartSpace_Backend"
$surefireDir      = Join-Path $backendDir "target\surefire-reports"
$nativeResultsDir = Join-Path $rootPath "native-results"
$pwReportDir      = Join-Path $rootPath "playwright-report"
$testResultsDir   = Join-Path $rootPath "test-results"

function Format-Duration([TimeSpan]$span) {
    if ($span.TotalMinutes -ge 1) {
        return "$([math]::Floor($span.TotalMinutes))m $($span.Seconds)s"
    }
    return "$($span.Seconds)s"
}

function Strip-Ansi([string]$text) {
    if ([string]::IsNullOrEmpty($text)) { return "" }
    return ([regex]::Replace($text, "\x1B\[[0-9;]*[A-Za-z]", "")).Trim()
}

function Get-FirstLine([string]$text, [int]$maxLen = 160) {
    $clean = Strip-Ansi $text
    if ([string]::IsNullOrEmpty($clean)) { return "" }
    $first = ($clean -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -First 1)
    if (-not $first) { return "" }
    $first = $first.Trim()
    if ($first.Length -gt $maxLen) {
        return $first.Substring(0, $maxLen - 3) + "..."
    }
    return $first
}

function To-RepoRelativePath([string]$rawPath) {
    if ([string]::IsNullOrWhiteSpace($rawPath)) { return "-" }
    $normalized = $rawPath -replace '\\', '/'
    $rootNorm = ($rootPath -replace '\\', '/').TrimEnd('/') + '/'
    if ($normalized.StartsWith($rootNorm, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $normalized.Substring($rootNorm.Length)
    }
    return $normalized
}

function Clear-SurefireXmls {
    if (Test-Path $surefireDir) {
        Get-ChildItem -Path $surefireDir -Filter "TEST-*.xml" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    }
}

function Copy-SurefireXmls([string]$destDir) {
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    if (Test-Path $surefireDir) {
        Get-ChildItem -Path $surefireDir -Filter "TEST-*.xml" -ErrorAction SilentlyContinue | Copy-Item -Destination $destDir -Force
    }
}

function Test-BackendReady([string]$url = "http://localhost:8989/v3/api-docs") {
    try {
        $resp = Invoke-WebRequest -Uri $url -Method Get -TimeoutSec 2 -UseBasicParsing -ErrorAction Stop
        return ($resp.StatusCode -eq 200)
    } catch {
        return $false
    }
}

function Stop-ProcessTreeById([int]$pidToStop) {
    if ($pidToStop -le 0) { return }
    try {
        & taskkill /PID $pidToStop /T /F 2>&1 | Out-Null
    } catch {
        # Bo qua neu tien trinh da thoat
    }
}

function Ensure-BackendForTests {
    if (Test-BackendReady) {
        Write-Host "[BACKEND] Backend da san sang tai http://localhost:8989 (tai su dung)." -ForegroundColor Green
        return $null
    }

    $jarPath = Join-Path $backendDir "target\SmartSpace-0.0.1-SNAPSHOT.jar"
    if ($RebuildBackend -or -not (Test-Path $jarPath)) {
        Write-Host "[BACKEND] Dang dong goi JAR Backend (mvn package -DskipTests)..." -ForegroundColor Cyan
        Push-Location $backendDir
        try {
            & cmd /c "mvn package -DskipTests -Dfile.encoding=UTF-8" | Out-Host
            if ($LASTEXITCODE -ne 0) {
                throw "Dong goi JAR Backend that bai (Exit Code: $LASTEXITCODE)."
            }
        } finally {
            Pop-Location
        }
    }

    if (-not (Test-Path $jarPath)) {
        throw "Khong tim thay file JAR Backend tai $jarPath."
    }

    $beOutDir = Join-Path $nativeResultsDir "backend"
    New-Item -ItemType Directory -Force -Path $beOutDir | Out-Null
    $beLogOut = Join-Path $beOutDir "backend-runner.out.log"
    $beLogErr = Join-Path $beOutDir "backend-runner.err.log"

    $jarRelPath = "target\SmartSpace-0.0.1-SNAPSHOT.jar"
    Write-Host "[BACKEND] Dang khoi chay Spring Boot Backend tam thoi tren cong 8989..." -ForegroundColor Cyan
    $proc = Start-Process -FilePath "java" `
        -ArgumentList @("-Xmx512m", "-Dfile.encoding=UTF-8", "-jar", $jarRelPath, "--server.port=8989") `
        -WorkingDirectory $backendDir `
        -RedirectStandardOutput $beLogOut `
        -RedirectStandardError $beLogErr `
        -PassThru `
        -NoNewWindow

    $deadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $deadline) {
        if ($proc.HasExited) {
            throw "Backend thoat som voi ma $($proc.ExitCode). Xem log tai $beLogOut / $beLogErr"
        }
        if (Test-BackendReady) {
            Write-Host "[BACKEND] Backend tam thoi da san sang (http://localhost:8989 -> 200 OK)." -ForegroundColor Green
            return $proc
        }
        Start-Sleep -Seconds 1
    }

    Stop-ProcessTreeById $proc.Id
    throw "Qua thoi gian cho Backend khoi dong 90s. Xem log tai $beLogOut / $beLogErr"
}

function Seed-ControllerRedisSessions([string]$baseUrl = "http://localhost:8989") {
    Write-Host "[REDIS SEED] Dang khoi tao Redis session cho Controller Integration Tests..." -ForegroundColor Cyan
    $defaultPw = "Ad123456!"
    $adminPw  = if ($env:PW_ADMIN_PASSWORD)  { $env:PW_ADMIN_PASSWORD }  else { $defaultPw }
    $staffPw  = if ($env:PW_STAFF_PASSWORD)  { $env:PW_STAFF_PASSWORD }  else { $defaultPw }
    $clientPw = if ($env:PW_CLIENT_PASSWORD) { $env:PW_CLIENT_PASSWORD } else { $defaultPw }

    $logins = @(
        @{ email = "admin@gmail.com";  password = $adminPw;  role = "admin";  deviceId = "test-device-uuid" },
        @{ email = "admin@gmail.com";  password = $adminPw;  role = "admin";  deviceId = "test-admin-device" },
        @{ email = "user@gmail.com";   password = $clientPw; role = "client"; deviceId = "test-device-uuid" },
        @{ email = "user@gmail.com";   password = $clientPw; role = "client"; deviceId = "test-device-client-1" },
        @{ email = "cudan@gmail.com";  password = $clientPw; role = "client"; deviceId = "test-device-uuid" },
        @{ email = "staff1@gmail.com"; password = $staffPw;  role = "staff";  deviceId = "test-device-uuid" },
        @{ email = "staff2@gmail.com"; password = $staffPw;  role = "staff";  deviceId = "test-device-uuid" }
    )

    $seeded = 0
    foreach ($item in $logins) {
        $payload = @{
            email      = $item.email
            password   = $item.password
            deviceId   = $item.deviceId
            deviceName = "Local Test Runner Seed"
            platform   = "android"
            role       = $item.role
            rememberMe = $true
        } | ConvertTo-Json -Compress

        try {
            $resp = Invoke-WebRequest -Uri "$baseUrl/auth/login" -Method Post -ContentType "application/json" -Body $payload -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
            if ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 300) {
                $seeded++
            }
        } catch {
            Write-Host "[CANH BAO] Seed session that bai cho $($item.email) ($($item.role)/$($item.deviceId)): $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
    Write-Host "[REDIS SEED] Da seed thanh cong $seeded/$($logins.Count) Redis sessions." -ForegroundColor Gray
}

function Invoke-StageCommand([string]$label, [string]$cmdLine, [string]$workDir = $rootPath) {
    Write-Host ""
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host ">> $label" -ForegroundColor Cyan
    Write-Host "   Lenh: $cmdLine" -ForegroundColor DarkGray
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor DarkGray

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $exitCode = 1
    Push-Location $workDir
    try {
        & cmd /c $cmdLine | Out-Host
        $exitCode = $LASTEXITCODE
    } catch {
        Write-Host "[LOI] Ngoai le khi chay '$label': $($_.Exception.Message)" -ForegroundColor Red
        $exitCode = 1
    } finally {
        Pop-Location
    }
    $sw.Stop()

    if ($exitCode -eq 0) {
        Write-Host "[PASS STAGE] $label ($(Format-Duration $sw.Elapsed))" -ForegroundColor Green
    } else {
        Write-Host "[FAIL STAGE] $label (Exit Code: $exitCode | $(Format-Duration $sw.Elapsed))" -ForegroundColor Red
    }

    return [PSCustomObject]@{
        Label    = $label
        ExitCode = $exitCode
        Duration = Format-Duration $sw.Elapsed
    }
}

# ==============================================================================
# CAC HAM DOC KET QUA TEST (PLAYWRIGHT JSON, FLUTTER JSON, SUREFIRE XML)
# ==============================================================================

function Collect-PlaywrightSuiteFailures($suiteNode, [string]$region, [System.Collections.ArrayList]$failuresOut) {
    if ($null -eq $suiteNode) { return }

    if ($suiteNode.specs) {
        foreach ($spec in $suiteNode.specs) {
            $isFailed = ($spec.ok -eq $false)
            $errMsg = ""
            if ($spec.tests) {
                foreach ($t in $spec.tests) {
                    if ($t.status -eq "unexpected") {
                        $isFailed = $true
                    }
                    if ($t.results) {
                        foreach ($r in $t.results) {
                            if ($r.errors -and $r.errors.Count -gt 0 -and [string]::IsNullOrEmpty($errMsg)) {
                                $errMsg = Get-FirstLine $r.errors[0].message
                            } elseif ($r.error -and $r.error.message -and [string]::IsNullOrEmpty($errMsg)) {
                                $errMsg = Get-FirstLine $r.error.message
                            }
                        }
                    }
                }
            }
            if ($isFailed) {
                $relFile = if ($spec.file) {
                    $f = ($spec.file -replace '\\', '/')
                    if (-not $f.StartsWith("playwright/")) { $f = "playwright/$f" }
                    if ($spec.line) { "${f}:$($spec.line)" } else { $f }
                } else {
                    "playwright/$region"
                }
                [void]$failuresOut.Add([PSCustomObject]@{
                    Suite    = "Playwright / $region"
                    File     = $relFile
                    TestCase = $spec.title
                    Reason   = if ($errMsg) { $errMsg } else { "Playwright test failed" }
                })
            }
        }
    }

    if ($suiteNode.suites) {
        foreach ($child in $suiteNode.suites) {
            Collect-PlaywrightSuiteFailures $child $region $failuresOut
        }
    }
}

function Parse-PlaywrightRegionReport([string]$region) {
    $jsonFile = Join-Path $pwReportDir "$region\results.json"
    $failures = New-Object System.Collections.ArrayList

    if (-not (Test-Path $jsonFile)) {
        return [PSCustomObject]@{
            Label    = "Playwright / $region"
            Found    = $false
            Total    = 0
            Pass     = 0
            Fail     = 0
            Skip     = 0
            Failures = $failures
        }
    }

    $raw = [System.IO.File]::ReadAllText($jsonFile, [System.Text.Encoding]::UTF8)
    $data = $raw | ConvertFrom-Json
    $stats = $data.stats
    $pass = [int]($stats.expected) + [int]($stats.flaky)
    $fail = [int]($stats.unexpected)
    $skip = [int]($stats.skipped)

    if ($data.suites) {
        foreach ($s in $data.suites) {
            Collect-PlaywrightSuiteFailures $s $region $failures
        }
    }

    if ($data.errors -and $data.errors.Count -gt 0) {
        foreach ($gErr in $data.errors) {
            $errFile = if ($gErr.location -and $gErr.location.file) { To-RepoRelativePath $gErr.location.file } else { "playwright/$region" }
            $errLine = if ($gErr.location -and $gErr.location.line) { ":$($gErr.location.line)" } else { "" }
            [void]$failures.Add([PSCustomObject]@{
                Suite    = "Playwright / $region"
                File     = "${errFile}${errLine}"
                TestCase = "(Loi khoi tao/nap file test)"
                Reason   = Get-FirstLine $gErr.message
            })
        }
        if ($fail -lt $data.errors.Count) {
            $fail += $data.errors.Count
        }
    }

    $total = $pass + $fail + $skip
    return [PSCustomObject]@{
        Label    = "Playwright / $region"
        Found    = $true
        Total    = $total
        Pass     = $pass
        Fail     = $fail
        Skip     = $skip
        Failures = $failures
    }
}

function Parse-FlutterNativeReport([string]$label, [string]$jsonFile) {
    $failures = New-Object System.Collections.ArrayList
    if (-not (Test-Path $jsonFile)) {
        return [PSCustomObject]@{
            Label    = $label
            Found    = $false
            Total    = 0
            Pass     = 0
            Fail     = 0
            Skip     = 0
            Failures = $failures
        }
    }

    $suites = @{}
    $tests  = @{}
    $errors = @{}
    $pass   = 0
    $fail   = 0
    $skip   = 0

    $lines = [System.IO.File]::ReadAllLines($jsonFile, [System.Text.Encoding]::UTF8)
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if (-not $trimmed.StartsWith("{")) { continue }
        try {
            $ev = $trimmed | ConvertFrom-Json
        } catch {
            continue
        }

        if ($ev.type -eq "suite" -and $null -ne $ev.suite) {
            $suites[[int]$ev.suite.id] = [string]$ev.suite.path
        } elseif ($ev.type -eq "testStart" -and $null -ne $ev.test) {
            $tests[[int]$ev.test.id] = $ev.test
        } elseif ($ev.type -eq "error" -and $null -ne $ev.testID) {
            $tid = [int]$ev.testID
            if (-not $errors.ContainsKey($tid)) {
                $errors[$tid] = Get-FirstLine ([string]$ev.error)
            }
        } elseif ($ev.type -eq "testDone" -and $null -ne $ev.testID) {
            $tid = [int]$ev.testID
            $tInfo = $tests[$tid]
            $tName = if ($tInfo) { [string]$tInfo.name } else { "Test #$tid" }
            $isSynthetic = $tName.StartsWith("loading ") -or $tName -eq "(setUpAll)" -or $tName -eq "(tearDownAll)" -or $tName.StartsWith("(setUpAll)") -or $tName.StartsWith("(tearDownAll)")

            if ($isSynthetic) {
                if ($ev.result -ne "success" -and -not $ev.skipped) {
                    $fail++
                    $sPath = if ($tInfo -and $suites.ContainsKey([int]$tInfo.suiteID)) { To-RepoRelativePath $suites[[int]$tInfo.suiteID] } else { "-" }
                    [void]$failures.Add([PSCustomObject]@{
                        Suite    = $label
                        File     = $sPath
                        TestCase = $tName
                        Reason   = if ($errors.ContainsKey($tid)) { $errors[$tid] } else { "Setup/Load test file failed" }
                    })
                }
                continue
            }

            if ($ev.hidden) { continue }

            if ($ev.skipped) {
                $skip++
            } elseif ($ev.result -eq "success") {
                $pass++
            } else {
                $fail++
                $sPath = if ($tInfo -and $suites.ContainsKey([int]$tInfo.suiteID)) { To-RepoRelativePath $suites[[int]$tInfo.suiteID] } else { "-" }
                if ($tInfo -and $tInfo.line) { $sPath = "${sPath}:$($tInfo.line)" }
                [void]$failures.Add([PSCustomObject]@{
                    Suite    = $label
                    File     = $sPath
                    TestCase = $tName
                    Reason   = if ($errors.ContainsKey($tid)) { $errors[$tid] } else { "Assertion/Runtime error" }
                })
            }
        }
    }

    return [PSCustomObject]@{
        Label    = $label
        Found    = $true
        Total    = ($pass + $fail + $skip)
        Pass     = $pass
        Fail     = $fail
        Skip     = $skip
        Failures = $failures
    }
}

function Resolve-JavaTestSourcePath([string]$classname) {
    if ([string]::IsNullOrWhiteSpace($classname)) { return "SmartSpace_Backend/src/test/java" }
    $outer = ($classname -split '\$')[0]
    $rel = "SmartSpace_Backend/src/test/java/" + ($outer -replace '\.', '/') + ".java"
    return $rel
}

function Parse-SurefireReport([string]$label, [string]$dirPath) {
    $failures = New-Object System.Collections.ArrayList
    if (-not (Test-Path $dirPath)) {
        return [PSCustomObject]@{
            Label    = $label
            Found    = $false
            Total    = 0
            Pass     = 0
            Fail     = 0
            Skip     = 0
            Failures = $failures
        }
    }

    $xmlFiles = @(Get-ChildItem -Path $dirPath -Filter "TEST-*.xml" -ErrorAction SilentlyContinue)
    if ($xmlFiles.Count -eq 0) {
        return [PSCustomObject]@{
            Label    = $label
            Found    = $false
            Total    = 0
            Pass     = 0
            Fail     = 0
            Skip     = 0
            Failures = $failures
        }
    }

    $pass = 0
    $fail = 0
    $skip = 0

    foreach ($xf in $xmlFiles) {
        try {
            [xml]$doc = [System.IO.File]::ReadAllText($xf.FullName, [System.Text.Encoding]::UTF8)
        } catch {
            continue
        }
        $ts = $doc.testsuite
        if ($null -eq $ts) { continue }

        $tCount = [int]$ts.tests
        $eCount = [int]$ts.errors
        $fCount = [int]$ts.failures
        $sCount = [int]$ts.skipped
        $badCount = $eCount + $fCount

        $fail += $badCount
        $skip += $sCount
        $pass += [math]::Max(0, $tCount - $badCount - $sCount)

        foreach ($tc in @($ts.testcase)) {
            if ($null -eq $tc) { continue }
            $failNode = $tc.SelectSingleNode("failure")
            $errNode  = $tc.SelectSingleNode("error")
            $badNode  = if ($null -ne $failNode) { $failNode } else { $errNode }
            if ($null -ne $badNode) {
                $msg = if ($badNode.message) { [string]$badNode.message } else { [string]$badNode.InnerText }
                $cls = if ($tc.classname) { [string]$tc.classname } else { [string]$ts.name }
                [void]$failures.Add([PSCustomObject]@{
                    Suite    = $label
                    File     = Resolve-JavaTestSourcePath $cls
                    TestCase = "$cls#$($tc.name)"
                    Reason   = Get-FirstLine $msg
                })
            }
        }
    }

    return [PSCustomObject]@{
        Label    = $label
        Found    = $true
        Total    = ($pass + $fail + $skip)
        Pass     = $pass
        Fail     = $fail
        Skip     = $skip
        Failures = $failures
    }
}

# ==============================================================================
# THUC THI CAC BO TEST
# ==============================================================================

$totalWatch = [System.Diagnostics.Stopwatch]::StartNew()
$stageResults = @()
$tempBackendProc = $null

Write-Host ""
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "         SMARTSPACE - FULL AUTOMATION TEST RUNNER (PLAYWRIGHT + NATIVE)         " -ForegroundColor Yellow -BackgroundColor Black
Write-Host "================================================================================" -ForegroundColor Cyan

if (-not $ReportOnly) {
    # Don rac ket qua cu de bao cao chi phan anh dung lan chay hien tai
    if (-not $SkipPlaywright) {
        foreach ($reg in @("backend", "admin", "staff", "client")) {
            $rp = Join-Path $pwReportDir $reg
            $tr = Join-Path $testResultsDir $reg
            if (Test-Path $rp) { Remove-Item $rp -Recurse -Force -ErrorAction SilentlyContinue }
            if (Test-Path $tr) { Remove-Item $tr -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
    if (-not $SkipNative) {
        if (Test-Path $nativeResultsDir) { Remove-Item $nativeResultsDir -Recurse -Force -ErrorAction SilentlyContinue }
        New-Item -ItemType Directory -Force -Path $nativeResultsDir | Out-Null
    }

    try {
        # --- PHAN 1: NATIVE FLUTTER TESTS ---
        if (-not $SkipNative) {
            $flutterSuites = @(
                @{ Label = "Native / Shared (mobile_shared)"; Folder = "mobile_shared";     JsonOut = Join-Path $nativeResultsDir "client\native-shared.json" },
                @{ Label = "Native / Admin (Flutter)";        Folder = "smartspace_admin";  JsonOut = Join-Path $nativeResultsDir "admin\native-admin.json" },
                @{ Label = "Native / Client (Flutter)";       Folder = "smartspace_client"; JsonOut = Join-Path $nativeResultsDir "client\native-client.json" },
                @{ Label = "Native / Staff (Flutter)";        Folder = "smartspace_staff";  JsonOut = Join-Path $nativeResultsDir "staff\native-staff.json" }
            )

            foreach ($fs in $flutterSuites) {
                $appDir = Join-Path $rootPath $fs.Folder
                # Xoa cache unit_test_assets cu de tranh loi lech phien ban shader (vd: ink_sparkle.frag) khi may co nhieu Flutter SDK
                $unitTestAssets = Join-Path $appDir "build\unit_test_assets"
                if (Test-Path $unitTestAssets) {
                    Remove-Item $unitTestAssets -Recurse -Force -ErrorAction SilentlyContinue
                }
                $jsonParent = Split-Path -Parent $fs.JsonOut
                New-Item -ItemType Directory -Force -Path $jsonParent | Out-Null
                $cmd = "flutter test --file-reporter=`"json:$($fs.JsonOut)`""
                $stageResults += Invoke-StageCommand $fs.Label $cmd $appDir
            }

            # --- PHAN 2: NATIVE BACKEND UNIT TESTS ---
            Clear-SurefireXmls
            $stageResults += Invoke-StageCommand "Native / Backend Unit" "npm run backend:test:native" $rootPath
            Copy-SurefireXmls (Join-Path $nativeResultsDir "backend\surefire-unit")
        }

        # --- PHAN 3: CHUAN BI BACKEND SONG CHO PLAYWRIGHT & CONTROLLER INTEGRATION ---
        $needLiveBackend = (-not $SkipPlaywright) -or (-not $SkipNative)
        if ($needLiveBackend) {
            try {
                $tempBackendProc = Ensure-BackendForTests
            } catch {
                Write-Host "[LOI BACKEND] $($_.Exception.Message)" -ForegroundColor Red
                $stageResults += [PSCustomObject]@{
                    Label    = "Backend Live Startup (port 8989)"
                    ExitCode = 1
                    Duration = "0s"
                }
            }
        }

        # --- PHAN 4: PLAYWRIGHT FULL TESTS (4 PROJECTS) ---
        if (-not $SkipPlaywright) {
            if ($RebuildWeb) { $env:PW_REBUILD_WEB = "true" }
            $stageResults += Invoke-StageCommand "Playwright / All (backend, admin, staff, client)" "npm run test:all" $rootPath
            if ($RebuildWeb) { Remove-Item Env:PW_REBUILD_WEB -ErrorAction SilentlyContinue }
        }

        # --- PHAN 5: NATIVE BACKEND CONTROLLER INTEGRATION TESTS ---
        if (-not $SkipNative) {
            if (Test-BackendReady) {
                Seed-ControllerRedisSessions
            } else {
                Write-Host "[CANH BAO] Backend khong phan hoi tai http://localhost:8989, bo qua buoc seed Redis session." -ForegroundColor Yellow
            }
            Clear-SurefireXmls
            $stageResults += Invoke-StageCommand "Native / Backend Controller Integration" "npm run backend:test:integration" $rootPath
            Copy-SurefireXmls (Join-Path $nativeResultsDir "backend\surefire-controller")
        }
    } finally {
        if ($null -ne $tempBackendProc) {
            Write-Host ""
            Write-Host "[BACKEND] Dang tat tien trinh Backend tam thoi (PID: $($tempBackendProc.Id))..." -ForegroundColor Gray
            Stop-ProcessTreeById $tempBackendProc.Id
            $tempBackendProc = $null
        }
    }

    # --- PHAN 6: NATIVE BACKEND APP CONTEXT TESTS ---
    if (-not $SkipNative) {
        Clear-SurefireXmls
        $stageResults += Invoke-StageCommand "Native / Backend App Context" "npm run backend:test:app" $rootPath
        Copy-SurefireXmls (Join-Path $nativeResultsDir "backend\surefire-app")
    }
}

$totalWatch.Stop()

# ==============================================================================
# TONG HOP VA IN BAO CAO RA TERMINAL (KHONG GHI FILE MD)
# ==============================================================================

$pwStats = @()
if (-not $SkipPlaywright) {
    foreach ($reg in @("backend", "admin", "staff", "client")) {
        $pwStats += Parse-PlaywrightRegionReport $reg
    }
}

$nativeStats = @()
if (-not $SkipNative) {
    $nativeStats += Parse-SurefireReport "Native / Backend Unit" (Join-Path $nativeResultsDir "backend\surefire-unit")
    $nativeStats += Parse-SurefireReport "Native / Backend Controller" (Join-Path $nativeResultsDir "backend\surefire-controller")
    $nativeStats += Parse-SurefireReport "Native / Backend App Context" (Join-Path $nativeResultsDir "backend\surefire-app")
    $nativeStats += Parse-FlutterNativeReport "Native / Shared (mobile_shared)" (Join-Path $nativeResultsDir "client\native-shared.json")
    $nativeStats += Parse-FlutterNativeReport "Native / Admin (Flutter)" (Join-Path $nativeResultsDir "admin\native-admin.json")
    $nativeStats += Parse-FlutterNativeReport "Native / Client (Flutter)" (Join-Path $nativeResultsDir "client\native-client.json")
    $nativeStats += Parse-FlutterNativeReport "Native / Staff (Flutter)" (Join-Path $nativeResultsDir "staff\native-staff.json")
}

$allStats = @($pwStats + $nativeStats)
$allFailures = New-Object System.Collections.ArrayList

foreach ($st in $allStats) {
    foreach ($f in $st.Failures) {
        [void]$allFailures.Add($f)
    }
}

# Kiem tra cac stage bi fail nhung khong sinh ra report fail (vd: build loi, backend khong len)
$failedStagesWithoutReport = @()
foreach ($sr in $stageResults) {
    if ($null -ne $sr -and ($sr.PSObject.Properties.Match('ExitCode').Count -gt 0) -and $sr.ExitCode -ne 0) {
        $hasMatchingFailure = $false
        if ($sr.Label -like "Playwright*") {
            $pwFailSum = ($pwStats | Measure-Object -Property Fail -Sum).Sum
            if ($pwFailSum -gt 0) { $hasMatchingFailure = $true }
        } else {
            $matched = $nativeStats | Where-Object { $_.Label -eq $sr.Label -or ($sr.Label -eq "Native / Backend Controller Integration" -and $_.Label -eq "Native / Backend Controller") } | Select-Object -First 1
            if ($matched -and $matched.Fail -gt 0) { $hasMatchingFailure = $true }
        }
        if (-not $hasMatchingFailure) {
            $failedStagesWithoutReport += $sr
        }
    }
}

$pwTotal = ($pwStats | Measure-Object -Property Total -Sum).Sum
$pwPass  = ($pwStats | Measure-Object -Property Pass  -Sum).Sum
$pwFail  = ($pwStats | Measure-Object -Property Fail  -Sum).Sum
$pwSkip  = ($pwStats | Measure-Object -Property Skip  -Sum).Sum

$ntTotal = ($nativeStats | Measure-Object -Property Total -Sum).Sum
$ntPass  = ($nativeStats | Measure-Object -Property Pass  -Sum).Sum
$ntFail  = ($nativeStats | Measure-Object -Property Fail  -Sum).Sum
$ntSkip  = ($nativeStats | Measure-Object -Property Skip  -Sum).Sum

$grandTotal = [int]$pwTotal + [int]$ntTotal
$grandPass  = [int]$pwPass  + [int]$ntPass
$grandFail  = [int]$pwFail  + [int]$ntFail
$grandSkip  = [int]$pwSkip  + [int]$ntSkip

Write-Host ""
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "                BAO CAO TONG HOP TEST (PLAYWRIGHT + NATIVE)                     " -ForegroundColor Yellow -BackgroundColor Black
Write-Host "================================================================================" -ForegroundColor Cyan

if ($pwStats.Count -gt 0) {
    Write-Host ""
    Write-Host "[1] PLAYWRIGHT AUTOMATION" -ForegroundColor Cyan
    Write-Host ("{0,-32} | {1,6} | {2,7} | {3,6} | {4,7} | {5}" -f "Suite", "Total", "Success", "Fail", "Skipped", "Status") -ForegroundColor White
    Write-Host ("{0,-32}-+-{1,6}-+-{2,7}-+-{3,6}-+-{4,7}-+-{5}" -f ("-" * 32), ("-" * 6), ("-" * 7), ("-" * 6), ("-" * 7), ("-" * 10)) -ForegroundColor DarkGray
    foreach ($s in $pwStats) {
        $stLabel = if (-not $s.Found) { "NO REPORT" } elseif ($s.Fail -eq 0) { "PASS" } else { "FAIL" }
        $stColor = if (-not $s.Found -or $s.Fail -gt 0) { "Red" } else { "Green" }
        Write-Host ("{0,-32} | {1,6} | {2,7} | {3,6} | {4,7} | " -f $s.Label, $s.Total, $s.Pass, $s.Fail, $s.Skip) -NoNewline
        Write-Host $stLabel -ForegroundColor $stColor
    }
    Write-Host ("{0,-32} | {1,6} | {2,7} | {3,6} | {4,7} |" -f "Tong Playwright", [int]$pwTotal, [int]$pwPass, [int]$pwFail, [int]$pwSkip) -ForegroundColor Yellow
}

if ($nativeStats.Count -gt 0) {
    Write-Host ""
    Write-Host "[2] NATIVE TEST SUITES (JUNIT + FLUTTER)" -ForegroundColor Cyan
    Write-Host ("{0,-32} | {1,6} | {2,7} | {3,6} | {4,7} | {5}" -f "Suite", "Total", "Success", "Fail", "Skipped", "Status") -ForegroundColor White
    Write-Host ("{0,-32}-+-{1,6}-+-{2,7}-+-{3,6}-+-{4,7}-+-{5}" -f ("-" * 32), ("-" * 6), ("-" * 7), ("-" * 6), ("-" * 7), ("-" * 10)) -ForegroundColor DarkGray
    foreach ($s in $nativeStats) {
        $stLabel = if (-not $s.Found) { "NO REPORT" } elseif ($s.Fail -eq 0) { "PASS" } else { "FAIL" }
        $stColor = if (-not $s.Found -or $s.Fail -gt 0) { "Red" } else { "Green" }
        Write-Host ("{0,-32} | {1,6} | {2,7} | {3,6} | {4,7} | " -f $s.Label, $s.Total, $s.Pass, $s.Fail, $s.Skip) -NoNewline
        Write-Host $stLabel -ForegroundColor $stColor
    }
    Write-Host ("{0,-32} | {1,6} | {2,7} | {3,6} | {4,7} |" -f "Tong Native", [int]$ntTotal, [int]$ntPass, [int]$ntFail, [int]$ntSkip) -ForegroundColor Yellow
}

Write-Host ""
Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "TONG KET TOAN HE THONG:" -ForegroundColor White
Write-Host "  * Tong so test cases : $grandTotal" -ForegroundColor Gray
Write-Host "  * Success (PASS)     : $grandPass" -ForegroundColor Green
Write-Host "  * Fail (FAIL)        : $grandFail" -ForegroundColor $(if ($grandFail -gt 0) { "Red" } else { "Green" })
Write-Host "  * Skipped            : $grandSkip" -ForegroundColor Yellow
Write-Host "  * Thoi gian thuc thi : $(Format-Duration $totalWatch.Elapsed)" -ForegroundColor Gray

if ($allFailures.Count -gt 0) {
    Write-Host ""
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor Red
    Write-Host "CHI TIET TEST CASE BI FAIL ($($allFailures.Count) case):" -ForegroundColor Red
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor Red
    $idx = 0
    foreach ($f in $allFailures) {
        $idx++
        Write-Host ("  [{0}] [{1}]" -f $idx, $f.Suite) -ForegroundColor Red
        Write-Host ("      File     : {0}" -f $f.File) -ForegroundColor Yellow
        Write-Host ("      TestCase : {0}" -f $f.TestCase) -ForegroundColor White
        if ($f.Reason) {
            Write-Host ("      Loi      : {0}" -f $f.Reason) -ForegroundColor Gray
        }
    }
}

if ($failedStagesWithoutReport.Count -gt 0) {
    Write-Host ""
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor Red
    Write-Host "CAC STAGE LOI KHONG CO REPORT TEST CASE ($($failedStagesWithoutReport.Count) stage):" -ForegroundColor Red
    Write-Host "--------------------------------------------------------------------------------" -ForegroundColor Red
    foreach ($fs in $failedStagesWithoutReport) {
        Write-Host "  - $($fs.Label) (Exit Code: $($fs.ExitCode))" -ForegroundColor Red
    }
}

$anyStageFailed = (@($stageResults | Where-Object { $null -ne $_ -and ($_.PSObject.Properties.Match('ExitCode').Count -gt 0) -and $_.ExitCode -ne 0 })).Count -gt 0
$overallFail = ($grandFail -gt 0) -or ($allFailures.Count -gt 0) -or ($failedStagesWithoutReport.Count -gt 0) -or $anyStageFailed

Write-Host "================================================================================" -ForegroundColor Cyan
if (-not $overallFail) {
    Write-Host "[OK] TAT CA TEST PLAYWRIGHT VA NATIVE DEU PASS ($grandPass/$grandTotal)!" -ForegroundColor Green
    Write-Host "================================================================================" -ForegroundColor Cyan
    Write-Host ""
    exit 0
} else {
    Write-Host "[FAIL] CO TEST BI THAT BAI! Kiem tra danh sach chi tiet o tren." -ForegroundColor Red
    Write-Host "================================================================================" -ForegroundColor Cyan
    Write-Host ""
    exit 1
}
