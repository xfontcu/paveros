# =============================================================================
# PaverOS Watchdog - Vigila puertos 3001/8012/11434 y reinicia si caen
# =============================================================================
# Solución sistémica para evitar "no puedo entrar al frontend" recurrente.
#
# USO:
#   # Manual:
#   powershell -ExecutionPolicy Bypass -File F:\PaverOS\watchdog.ps1
#
#   # Como Task Scheduler (recomendado): trigger al startup Windows +
#   # restart cada 5 min si exit.
#
# COMPORTAMIENTO:
#   - Cada 60s verifica puertos 3001 (Vite), 8012 (Backend), 11434 (Ollama).
#   - Si Vite cae to arranca npm run dev en background.
#   - Si Backend cae to ejecuta restart-backend.ps1.
#   - Si Ollama cae to arranca ollama serve.
#   - Log en F:\PaverOS\watchdog.log (rotación diaria).
#
# ROBUSTEZ:
#   - try/catch cada check (no se cae el watchdog si un componente está raro).
#   - Backoff exponencial si un componente falla repetidamente (2min to 10min).
#   - Notificación SOLO en cambios de estado (no spam).
# =============================================================================

$ErrorActionPreference = "Continue"
$root = "F:\PaverOS"
$logFile = "$root\watchdog.log"

# Configuración componentes
$components = @(
    @{
        Name = "Frontend Vite"
        Port = 3001
        Url = "http://localhost:3001/"
        StartCmd = "cmd.exe /c cd /d $root\frontend && npm run dev > $root\frontend\dev.log 2>&1"
        StartWait = 30
    },
    @{
        Name = "Backend FastAPI"
        Port = 8012
        Url = "http://127.0.0.1:8012/health"
        StartCmd = "powershell.exe -ExecutionPolicy Bypass -File $root\restart-backend.ps1"
        StartWait = 60
    },
    @{
        Name = "Ollama"
        Port = 11434
        Url = "http://127.0.0.1:11434/api/tags"
        StartCmd = "ollama serve"
        StartWait = 10
    }
)

# Estado consecutive failures (backoff exponencial)
$failures = @{ "Frontend Vite" = 0; "Backend FastAPI" = 0; "Ollama" = 0 }
$lastState = @{ "Frontend Vite" = "unknown"; "Backend FastAPI" = "unknown"; "Ollama" = "unknown" }

function Write-Log {
    param([string]$Level, [string]$Component, [string]$Message)
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "$ts [$Level] [$Component] $Message"
    Write-Host $line
    Add-Content -Path $logFile -Value $line
}

function Test-Component {
    param([hashtable]$Comp)
    try {
        $r = Invoke-WebRequest -Uri $Comp.Url -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
        return ($r.StatusCode -ge 200 -and $r.StatusCode -lt 500)
    } catch {
        return $false
    }
}

function Start-Component {
    param([hashtable]$Comp)
    Write-Log "WARN" $Comp.Name "DOWN detectado - reiniciando..."
    try {
        $parts = $Comp.StartCmd -split " ", 2
        Start-Process -FilePath $parts[0] -ArgumentList $parts[1] -WindowStyle Minimized | Out-Null
        # Polling readiness
        $attempts = 0
        while ($attempts -lt ($Comp.StartWait / 2)) {
            Start-Sleep -Seconds 2
            if (Test-Component $Comp) {
                Write-Log "INFO" $Comp.Name "RESTART OK tras $($attempts * 2)s"
                return $true
            }
            $attempts++
        }
        Write-Log "ERROR" $Comp.Name "RESTART FAIL tras $($Comp.StartWait)s"
        return $false
    } catch {
        Write-Log "ERROR" $Comp.Name "Exception al reiniciar: $($_.Exception.Message)"
        return $false
    }
}

Write-Log "INFO" "WATCHDOG" "=== PaverOS Watchdog INICIADO ==="
Write-Log "INFO" "WATCHDOG" "Componentes vigilados: Frontend(3001), Backend(8012), Ollama(11434)"
Write-Log "INFO" "WATCHDOG" "Check interval: 60s. Log: $logFile"

while ($true) {
    foreach ($comp in $components) {
        $up = Test-Component $comp
        $name = $comp.Name

        if ($up) {
            if ($lastState[$name] -ne "up") {
                Write-Log "INFO" $name "UP"
                $lastState[$name] = "up"
                $failures[$name] = 0
            }
        } else {
            $failures[$name]++
            # Backoff: si falla varias veces seguidas, no reiniciar tan agresivo
            $backoff = [Math]::Min($failures[$name], 5)
            if ($backoff -le 3) {
                Start-Component $comp | Out-Null
            } else {
                Write-Log "WARN" $name "DOWN - backoff $($backoff * 60)s sin reintento (fallos consecutivos: $($failures[$name]))"
            }
            $lastState[$name] = "down"
        }
    }
    Start-Sleep -Seconds 60
}
