# ============================================================================
#  PaverOS Boot On Demand v1 (2026-06-15)
#  Espera a que alguien se conecte al frontend, LUEGO ejecuta boot.ps1
#
#  Uso:
#    - Se ejecuta AUTOMÁTICAMENTE en el startup del sistema
#    - Entra en loop esperando conexión HTTP al frontend (:3001 o :443)
#    - Cuando detecta conexión, ejecuta boot.ps1
#    - Evita ejecutar boot si nadie está usando el sistema
# ============================================================================

$ErrorActionPreference = "Continue"
$bootScript = "F:\PaverOS\GrupoPaver\boot.ps1"
$logFile = "F:\PaverOS\GrupoPaver\logs\boot_on_demand.log"

# Asegurar que exista el directorio de logs
$logDir = Split-Path $logFile
if (-not (Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}

function Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMsg = "[$timestamp] $Message"
    Write-Host $logMsg
    Add-Content -Path $logFile -Value $logMsg
}

Log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Log "PaverOS Boot on Demand iniciado"
Log "Esperando conexión al frontend antes de ejecutar boot.ps1..."
Log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Log ""

$maxWaitSeconds = 600  # 10 minutos máximo de espera
$checkIntervalSeconds = 5
$secondsElapsed = 0
$frontendDetected = $false

# ────────────────────────────────────────────────────────────
# Loop: Esperar conexión al frontend
# ────────────────────────────────────────────────────────────

while ($secondsElapsed -lt $maxWaitSeconds) {

    # Verificar conexión al frontend (múltiples intentos)
    $frontendReachable = $false

    # Intentar 1: Frontend via Nginx HTTPS (:443)
    try {
        # Bypass certificado autofirmado
        $null = [System.Net.ServicePointManager]::ServerCertificateValidationCallback
        $handler = [System.Net.Http.HttpClientHandler]::new()
        $handler.ServerCertificateCustomValidationCallback = { $true }

        $client = [System.Net.Http.HttpClient]::new($handler)
        $client.Timeout = [System.TimeSpan]::FromSeconds(2)

        $response = $client.GetAsync("https://127.0.0.1/health").Result
        if ($response.StatusCode -in @([System.Net.HttpStatusCode]::OK,
                                       [System.Net.HttpStatusCode]::BadRequest,
                                       [System.Net.HttpStatusCode]::NotFound)) {
            $frontendReachable = $true
        }
    } catch {
        # Silencioso
    }

    # Intentar 2: Backend HTTP (:8012/health)
    if (-not $frontendReachable) {
        try {
            $response = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" `
                -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
            if ($response.StatusCode -eq 200) {
                $frontendReachable = $true
            }
        } catch {
            # Silencioso
        }
    }

    # Intentar 3: Verificar si hay conexiones TCP activas a los puertos
    if (-not $frontendReachable) {
        try {
            $connections = Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue |
                Where-Object { $_.LocalPort -in @(443, 3001, 8012, 80) -and
                              $_.RemoteAddress -ne "127.0.0.1" }
            if ($connections) {
                $frontendReachable = $true
            }
        } catch {
            # Silencioso
        }
    }

    if ($frontendReachable) {
        Log "✅ Conexión detectada al frontend"
        $frontendDetected = $true
        break
    }

    # Mostrar estado de espera (cada 30 segundos)
    if ($secondsElapsed % 30 -eq 0 -and $secondsElapsed -gt 0) {
        Log "⏳ Esperando conexión... ($secondsElapsed segundos)"
    }

    Start-Sleep -Seconds $checkIntervalSeconds
    $secondsElapsed += $checkIntervalSeconds
}

Log ""

# ────────────────────────────────────────────────────────────
# Ejecutar boot.ps1 si se detectó conexión
# ────────────────────────────────────────────────────────────

if ($frontendDetected) {
    Log "🚀 Ejecutando boot.ps1..."
    Log ""

    try {
        & $bootScript
        Log ""
        Log "✅ boot.ps1 completado exitosamente"
    } catch {
        Log "❌ Error ejecutando boot.ps1: $($_.Exception.Message)"
    }
} else {
    Log "⏱️ Timeout: No se detectó conexión en $maxWaitSeconds segundos"
    Log "   Sistema quedará en espera. Boot.ps1 se ejecutará cuando alguien se conecte."
    Log "   (Monitoreo continuo en background)"

    # Continuar esperando en background (máximo 30 minutos más)
    $maxTotalMinutes = 30
    $totalSecondWaitMax = $maxTotalMinutes * 60

    while ($true) {
        Start-Sleep -Seconds 30

        try {
            $handler = [System.Net.Http.HttpClientHandler]::new()
            $handler.ServerCertificateCustomValidationCallback = { $true }
            $client = [System.Net.Http.HttpClient]::new($handler)
            $client.Timeout = [System.TimeSpan]::FromSeconds(2)
            $response = $client.GetAsync("https://127.0.0.1/health").Result

            if ($response.StatusCode -in @([System.Net.HttpStatusCode]::OK)) {
                Log "✅ Conexión detectada en background - Ejecutando boot.ps1"
                & $bootScript
                Log "✅ boot.ps1 completado"
                break
            }
        } catch {
            # Continuar esperando
        }
    }
}

Log ""
Log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
Log "Boot on Demand finalizado"
Log "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
