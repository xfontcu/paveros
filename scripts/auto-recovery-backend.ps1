# ============================================================================
# PaverOS Backend Auto-Recovery Script
# ============================================================================
# Problema: Backend startup se cuelga regularmente aunque reporta "Uvicorn running"
# Los procesos Python existen pero no escuchan en puerto 8012
#
# Solución: Script de recovery automática ejecutado cada 5 minutos
# - Verifica si puerto 8012 responde
# - Si no responde después de 10 segundos, mata procesos y reinicia
# - Registra CADA intento en log
# - NO espera indefinidamente
# ============================================================================

param(
    [int]$HealthCheckTimeout = 10,      # segundos antes de timeout
    [int]$MaxFailures = 3               # intentos de restart antes de alertar
)

$logFile = "F:\PaverOS\GrupoPaver\logs\backend-auto-recovery.log"

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMsg = "[$timestamp] [$Level] $Message"
    $logMsg | Add-Content -Path $logFile -Encoding UTF8 -Force
    Write-Host $logMsg -ForegroundColor $(
        if ($Level -eq "ERROR") { "Red" }
        elseif ($Level -eq "WARN") { "Yellow" }
        else { "Green" }
    )
}

function Test-BackendPort {
    # FIX 2026-07-04 (reorg v2.1, Prereq 6 — causa raíz): el backend sirve HTTP PLANO en 8012
    # (TLS lo termina nginx en 443). La versión anterior sondeaba https://...:8012 con
    # -SkipCertificateCheck (parámetro INEXISTENTE en Windows PowerShell 5.1, el host real de la
    # tarea): el check fallaba SIEMPRE y cada ejecución habría matado python y reiniciado un
    # backend SANO cada 5 minutos. Verificado 2026-07-04: http://127.0.0.1:8012/health => 200 db:true.
    try {
        $response = Invoke-WebRequest 'http://127.0.0.1:8012/health' `
            -UseBasicParsing -TimeoutSec $HealthCheckTimeout -ErrorAction Stop
        return $response.StatusCode -eq 200
    } catch {
        return $false
    }
}

# =============================================================================
# Main logic
# =============================================================================

Write-Log "Starting health check..." "INFO"

if (Test-BackendPort) {
    Write-Log "✅ Backend responding on 8012" "INFO"
    exit 0
}

Write-Log "❌ Backend NOT responding. Attempting recovery..." "WARN"

# Kill all Python processes (aggressive recovery)
Write-Log "Killing all Python processes..." "WARN"
Stop-Process -Name python -Force -ErrorAction SilentlyContinue

Start-Sleep -Seconds 3

# Restart service
Write-Log "Restarting PaverOS-Backend service..." "WARN"
Stop-Service PaverOS-Backend -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
Start-Service PaverOS-Backend -ErrorAction SilentlyContinue

# Wait for service to come up
Write-Log "Waiting for Backend startup (90 seconds)..." "INFO"
for ($i = 0; $i -lt 18; $i++) {
    Start-Sleep -Seconds 5
    if (Test-BackendPort) {
        Write-Log "✅ Backend recovered and responding" "INFO"
        exit 0
    }
    Write-Log "  ⏳ Still waiting... ($([int]($i+1)*5) sec elapsed)" "INFO"
}

# If we get here, recovery failed
Write-Log "❌ CRITICAL: Backend recovery failed after 30 seconds" "ERROR"
Write-Log "Action required: Manual intervention needed. Check service status and logs." "ERROR"

# Send alert (if SMTP configured)
$smtpConfigured = Test-Path "F:\PaverOS\GrupoPaver\core\backend\.env" -PathType Leaf
if ($smtpConfigured) {
    Write-Log "Attempting to send alert email..." "WARN"
    # TODO: Implement email alert via SMTP from .env
}

exit 1
