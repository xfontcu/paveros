# Script: Restart PaverOS Backend Service
# Purpose: Ensure backend is always running; used by Windows Task Scheduler
# Requires: Run as Administrator

param(
    [int]$MaxRetries = 3,
    [int]$RetryDelaySeconds = 5,
    [int]$HealthCheckTimeoutSeconds = 10
)

$serviceName = "PaverOS-Backend"
$servicePort = 8012
$healthCheckUrl = "http://127.0.0.1:$servicePort/docs"
$logFile = "F:\PaverOS\GrupoPaver\logs\backend_restart.log"

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] $Message"
    Write-Host $logMessage
    Add-Content -Path $logFile -Value $logMessage -ErrorAction SilentlyContinue
}

Write-Log "=== Backend Service Health Check Started ==="

# Check if service exists
try {
    $service = Get-Service -Name $serviceName -ErrorAction Stop
    Write-Log "Service found: $serviceName (Current state: $($service.Status))"
} catch {
    Write-Log "ERROR: Service '$serviceName' not found!"
    exit 1
}

# Check if service is running
if ($service.Status -eq "Running") {
    Write-Log "Service is RUNNING. Checking HTTP health..."

    # Verify HTTP endpoint responds
    $isHealthy = $false
    try {
        $response = Invoke-WebRequest -Uri $healthCheckUrl -TimeoutSec $HealthCheckTimeoutSeconds -ErrorAction Stop
        if ($response.StatusCode -eq 200) {
            Write-Log "✅ HTTP health check PASSED (Status: 200)"
            $isHealthy = $true
        }
    } catch {
        Write-Log "⚠️ HTTP health check FAILED: $($_.Exception.Message)"
    }

    if ($isHealthy) {
        Write-Log "Backend is healthy. No restart needed."
        exit 0
    } else {
        Write-Log "Service running but not responding to HTTP. Attempting restart..."
    }
} else {
    Write-Log "Service is NOT RUNNING (State: $($service.Status)). Attempting restart..."
}

# Restart service with retries
$restartSuccess = $false
for ($i = 1; $i -le $MaxRetries; $i++) {
    Write-Log "Restart attempt $i/$MaxRetries..."

    try {
        Stop-Service -Name $serviceName -Force -ErrorAction Stop
        Write-Log "Service stopped."
        Start-Sleep -Seconds 2

        Start-Service -Name $serviceName -ErrorAction Stop
        Write-Log "Service started."
        Start-Sleep -Seconds $RetryDelaySeconds

        # Verify it's running
        $service = Get-Service -Name $serviceName -ErrorAction Stop
        if ($service.Status -eq "Running") {
            Write-Log "✅ Service is now RUNNING"
            $restartSuccess = $true
            break
        }
    } catch {
        Write-Log "Error during restart: $($_.Exception.Message)"
        if ($i -lt $MaxRetries) {
            Write-Log "Waiting before retry..."
            Start-Sleep -Seconds $RetryDelaySeconds
        }
    }
}

if (-not $restartSuccess) {
    Write-Log "❌ FAILED to restart service after $MaxRetries attempts"
    exit 1
}

# Final HTTP health check
Write-Log "Performing final HTTP health check..."
$finalHealthy = $false
for ($i = 1; $i -le 5; $i++) {
    try {
        $response = Invoke-WebRequest -Uri $healthCheckUrl -TimeoutSec $HealthCheckTimeoutSeconds -ErrorAction Stop
        if ($response.StatusCode -eq 200) {
            Write-Log "✅ FINAL CHECK PASSED - Backend fully operational"
            $finalHealthy = $true
            break
        }
    } catch {
        Write-Log "Health check attempt $i/5 failed, retrying..."
        Start-Sleep -Seconds 2
    }
}

if ($finalHealthy) {
    Write-Log "=== SUCCESS: Backend service restarted and healthy ==="
    exit 0
} else {
    Write-Log "=== WARNING: Service restarted but HTTP not responding yet (may need more time) ==="
    exit 0  # Don't fail - service is running, just not responding yet
}
