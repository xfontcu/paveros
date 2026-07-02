# PaverOS Watchdog - Monitorea y reinicia servicios automáticamente
# Script: F:\PaverOS\GrupoPaver\scripts\watchdog-services.ps1
# Ejecutado cada 5 minutos por Task Scheduler
# Log: F:\PaverOS\GrupoPaver\logs\watchdog.log

param(
    [string]$LogPath = "F:\PaverOS\GrupoPaver\logs\watchdog.log"
)

# ─────────────────────────────────────────────────────────────────────
# LOGGING FUNCTION
# ─────────────────────────────────────────────────────────────────────

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] [$Level] $Message"

    # Write to console
    $color = @{ "INFO" = "Green"; "WARN" = "Yellow"; "ERROR" = "Red"; "RESTART" = "Cyan" }
    Write-Host $logMessage -ForegroundColor $color[$Level]

    # Write to log file
    Add-Content -Path $LogPath -Value $logMessage -ErrorAction SilentlyContinue
}

# ─────────────────────────────────────────────────────────────────────
# MONITORING FUNCTIONS
# ─────────────────────────────────────────────────────────────────────

function Test-ServiceHealth {
    param([string]$ServiceName, [int]$Port)

    # Check if service is running
    $service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if (-not $service -or $service.Status -ne "Running") {
        return @{ Status = "DOWN"; Reason = "Service not running" }
    }

    # Check if port is listening
    $portTest = Test-NetConnection -ComputerName 127.0.0.1 -Port $Port -WarningAction SilentlyContinue
    if (-not $portTest.TcpTestSucceeded) {
        return @{ Status = "DOWN"; Reason = "Port $Port not responding" }
    }

    return @{ Status = "UP"; Reason = "OK" }
}

function Restart-ServiceSafe {
    param([string]$ServiceName)

    try {
        Write-Log "🔄 Restarting $ServiceName..." "RESTART"
        Stop-Service -Name $ServiceName -Force -ErrorAction Stop
        Start-Sleep -Seconds 3
        Start-Service -Name $ServiceName -ErrorAction Stop
        Start-Sleep -Seconds 2

        $newStatus = (Get-Service -Name $ServiceName).Status
        if ($newStatus -eq "Running") {
            Write-Log "✅ $ServiceName restarted successfully" "RESTART"
            return $true
        } else {
            Write-Log "❌ $ServiceName restart failed (status: $newStatus)" "ERROR"
            return $false
        }
    } catch {
        Write-Log "❌ Failed to restart $ServiceName : $_" "ERROR"
        return $false
    }
}

# ─────────────────────────────────────────────────────────────────────
# MAIN MONITORING LOOP
# ─────────────────────────────────────────────────────────────────────

Write-Log "═══════════════════════════════════════════" "INFO"
Write-Log "🐕 PaverOS Watchdog Check" "INFO"
Write-Log "═══════════════════════════════════════════" "INFO"

$restartCount = 0

# 1. Check NGINX (port 443)
Write-Log "Checking Nginx (port 443)..." "INFO"
$nginxHealth = Test-ServiceHealth "PaverOS-Nginx" 443
if ($nginxHealth.Status -eq "DOWN") {
    Write-Log "⚠️ Nginx is DOWN: $($nginxHealth.Reason)" "WARN"
    if (Restart-ServiceSafe "PaverOS-Nginx") {
        $restartCount++
    }
} else {
    Write-Log "✅ Nginx is UP" "INFO"
}

Start-Sleep -Seconds 1

# 2. Check BACKEND (port 8012)
Write-Log "Checking Backend (port 8012)..." "INFO"
$backendHealth = Test-ServiceHealth "PaverOS-Backend" 8012
if ($backendHealth.Status -eq "DOWN") {
    Write-Log "⚠️ Backend is DOWN: $($backendHealth.Reason)" "WARN"
    if (Restart-ServiceSafe "PaverOS-Backend") {
        $restartCount++
    }
} else {
    Write-Log "✅ Backend is UP" "INFO"
}

# 3. Summary
Write-Log "═══════════════════════════════════════════" "INFO"
if ($restartCount -gt 0) {
    Write-Log "🔧 Restarted $restartCount service(s)" "WARN"
} else {
    Write-Log "✅ All services healthy - No restarts needed" "INFO"
}
Write-Log "═══════════════════════════════════════════" "INFO"
Write-Log "" "INFO"
