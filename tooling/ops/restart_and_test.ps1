# PowerShell script to restart backend and run tests
# Usage: powershell -ExecutionPolicy Bypass -File restart_and_test.ps1

Write-Host "======================================"
Write-Host "BACKEND RESTART AND TEST SCRIPT"
Write-Host "======================================"
Write-Host ""

# Step 1: Kill existing Python process
Write-Host "[1/4] Killing existing backend process..."
$pythonProcesses = Get-Process python -ErrorAction SilentlyContinue | Where-Object {
    $_.CommandLine -like "*8012*" -or $_.CommandLine -like "*main.py*"
}

if ($pythonProcesses) {
    foreach ($process in $pythonProcesses) {
        Write-Host "Killing PID $($process.Id)..."
        Stop-Process -Id $process.Id -Force
    }
    Start-Sleep -Seconds 3
    Write-Host "OK - Process killed"
} else {
    Write-Host "No backend process found"
}

Write-Host ""

# Step 2: Start backend
Write-Host "[2/4] Starting backend..."
$backendDir = "F:\PaverBD\production\backend"
$logFile = "$backendDir\backend_restart_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

Write-Host "Working directory: $backendDir"
Write-Host "Log file: $logFile"

# Start backend in background
$logFileOut = "$backendDir\backend_restart_out_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"
$logFileErr = "$backendDir\backend_restart_err_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

$job = Start-Process -FilePath "python" `
    -ArgumentList @("-m", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8013") `
    -WorkingDirectory $backendDir `
    -RedirectStandardOutput $logFileOut `
    -RedirectStandardError $logFileErr `
    -PassThru

Write-Host "Backend started (PID: $($job.Id))"
Write-Host "Log (stdout): $logFileOut"
Write-Host "Log (stderr): $logFileErr"
Write-Host "Waiting 5 seconds for backend to initialize..."
Start-Sleep -Seconds 5

Write-Host ""

# Step 3: Verify connectivity
Write-Host "[3/4] Verifying connectivity..."
$retries = 5
$connected = $false

for ($i = 1; $i -le $retries; $i++) {
    try {
        $response = Invoke-WebRequest -Uri "http://127.0.0.1:8013/api/v1/health/live" `
            -TimeoutSec 5 `
            -ErrorAction SilentlyContinue

        if ($response.StatusCode -eq 200) {
            Write-Host "OK - Backend responding (HTTP 200)"
            $connected = $true
            break
        }
    } catch {
        Write-Host "Attempt $i/$retries - No response (waiting 2 seconds...)"
        Start-Sleep -Seconds 2
    }
}

if (-not $connected) {
    Write-Host "ERROR - Backend not responding after $retries attempts"
    Write-Host "Stdout log contents:"
    if (Test-Path $logFileOut) {
        Get-Content $logFileOut -Tail 20
    } else {
        Write-Host "(file not found)"
    }
    Write-Host "Stderr log contents:"
    if (Test-Path $logFileErr) {
        Get-Content $logFileErr -Tail 20
    } else {
        Write-Host "(file not found)"
    }
    exit 1
}

Write-Host ""

# Step 4: Run tests
Write-Host "[4/4] Running test suite..."
Write-Host ""

# Get JWT token
$authUrl = "http://127.0.0.1:8013/api/v1/auth/dev-login"
$authPayload = @{email = "xfontcuberta@paver.es"} | ConvertTo-Json

$authResponse = Invoke-RestMethod -Uri $authUrl `
    -Method POST `
    -ContentType "application/json" `
    -Body $authPayload `
    -TimeoutSec 10

$jwt = $authResponse.access_token

if (-not $jwt) {
    Write-Host "ERROR - Could not obtain JWT token"
    exit 1
}

Write-Host "JWT Token obtained"
Write-Host ""

# Run individual tests
$testsPassed = 0
$testsFailed = 0

# TEST 2.1: /health without auth
Write-Host -NoNewline "TEST 2.1 (/health no auth): "
try {
    $response = Invoke-WebRequest -Uri "http://127.0.0.1:8013/api/v1/health" `
        -TimeoutSec 5 `
        -ErrorAction SilentlyContinue
    Write-Host "FAIL (Expected 403, got $($response.StatusCode))"
    $testsFailed++
} catch {
    if ($_.Exception.Response.StatusCode -eq 403) {
        Write-Host "PASS (403)"
        $testsPassed++
    } else {
        Write-Host "FAIL (Status: $($_.Exception.Response.StatusCode))"
        $testsFailed++
    }
}

# TEST 2.2: /health with auth
Write-Host -NoNewline "TEST 2.2 (/health with auth): "
try {
    $response = Invoke-WebRequest -Uri "http://127.0.0.1:8013/api/v1/health" `
        -Headers @{"Authorization" = "Bearer $jwt"} `
        -TimeoutSec 5
    if ($response.StatusCode -eq 200) {
        Write-Host "PASS (200)"
        $testsPassed++
    } else {
        Write-Host "FAIL (Expected 200, got $($response.StatusCode))"
        $testsFailed++
    }
} catch {
    Write-Host "FAIL (Exception: $($_.Exception.Message))"
    $testsFailed++
}

# TEST 2.3: /health/live
Write-Host -NoNewline "TEST 2.3 (/health/live): "
try {
    $start = [DateTime]::UtcNow
    $response = Invoke-WebRequest -Uri "http://127.0.0.1:8013/api/v1/health/live" `
        -TimeoutSec 5
    $duration = ([DateTime]::UtcNow - $start).TotalMilliseconds

    if ($response.StatusCode -eq 200 -and $duration -lt 100) {
        Write-Host "PASS (200, ${duration}ms)"
        $testsPassed++
    } else {
        Write-Host "FAIL (Status: $($response.StatusCode), Duration: ${duration}ms)"
        $testsFailed++
    }
} catch {
    Write-Host "FAIL (Exception: $($_.Exception.Message))"
    $testsFailed++
}

# TEST 2.4: /health/ready
Write-Host -NoNewline "TEST 2.4 (/health/ready): "
try {
    $response = Invoke-WebRequest -Uri "http://127.0.0.1:8013/api/v1/health/ready" `
        -TimeoutSec 5
    if ($response.StatusCode -eq 200) {
        Write-Host "PASS (200)"
        $testsPassed++
    } else {
        Write-Host "FAIL (Expected 200, got $($response.StatusCode))"
        $testsFailed++
    }
} catch {
    Write-Host "FAIL (Exception: $($_.Exception.Message))"
    $testsFailed++
}

# TEST 2.5: /metrics without API key
Write-Host -NoNewline "TEST 2.5 (/metrics no key): "
try {
    $response = Invoke-WebRequest -Uri "http://127.0.0.1:8013/api/v1/health/metrics" `
        -TimeoutSec 5 `
        -ErrorAction SilentlyContinue
    Write-Host "FAIL (Expected 403, got $($response.StatusCode))"
    $testsFailed++
} catch {
    if ($_.Exception.Response.StatusCode -eq 403) {
        Write-Host "PASS (403)"
        $testsPassed++
    } else {
        Write-Host "FAIL (Status: $($_.Exception.Response.StatusCode))"
        $testsFailed++
    }
}

Write-Host ""
Write-Host "======================================"
Write-Host "RESULTS"
Write-Host "======================================"
Write-Host "Tests Passed: $testsPassed / 5"
Write-Host "Tests Failed: $testsFailed / 5"
Write-Host ""

if ($testsFailed -eq 0) {
    Write-Host "SUCCESS - All tests passed!"
    exit 0
} else {
    Write-Host "FAILURE - Some tests failed"
    exit 1
}
