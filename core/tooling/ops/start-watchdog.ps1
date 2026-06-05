# =============================================================================
#  PaverOS Watchdog - Wrapper PowerShell para Task Scheduler
#  2026-06-01 v2
#
#  Ejecuta watchdog.py con el Python del venv. Si el venv no existe, usa
#  el Python global. Escribe log de arranque propio.
#
#  USO desde Task Scheduler:
#    Programa : powershell.exe
#    Argumentos: -ExecutionPolicy Bypass -NonInteractive
#                -File "F:\PaverOS\GrupoPaver\core\tooling\ops\start-watchdog.ps1"
#    Trigger  : Al iniciar Windows (delay 45s para esperar SQL Server)
#    Usuario  : NT AUTHORITY\SYSTEM  o cuenta de servicio
#    Reinicio : Si falla, reiniciar cada 1 min, hasta 99 veces
#
#  NUNCA correr junto a watchdog.bat (reemplaza al anterior).
# =============================================================================

$ErrorActionPreference = "Continue"

$root        = "F:\PaverOS"
$venvPython  = "$root\backend\.venv\Scripts\python.exe"
$globalPy    = "python"
$watchdogPy  = "$root\backend\scripts\maintenance\watchdog.py"
$logDir      = "$root\logs"
$wrapperLog  = "$logDir\watchdog-wrapper.log"

function Write-WLog {
    param([string]$msg)
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') [WRAPPER] $msg"
    Write-Host $line
    Add-Content -Path $wrapperLog -Value $line -ErrorAction SilentlyContinue
}

# Crear logs dir
if (-not (Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}

Write-WLog "=== start-watchdog.ps1 arrancado ==="

# Verificar que watchdog.py existe
if (-not (Test-Path $watchdogPy)) {
    Write-WLog "ERROR: $watchdogPy no encontrado."
    exit 1
}

# Elegir interprete Python
$python = $null
if (Test-Path $venvPython) {
    $python = $venvPython
    Write-WLog "Python venv: $python"
} else {
    try {
        $pyPath = (Get-Command $globalPy -ErrorAction Stop).Source
        $python = $pyPath
        Write-WLog "WARN: venv no encontrado en $venvPython. Usando Python global: $python"
    } catch {
        Write-WLog "ERROR: Python no encontrado ni en venv ni en PATH."
        exit 1
    }
}

Write-WLog "Lanzando watchdog.py..."
Write-WLog "CMD: $python $watchdogPy"

# Rotar wrapper log si supera 5 MB
try {
    $sz = (Get-Item $wrapperLog -ErrorAction SilentlyContinue).Length
    if ($sz -gt 5MB) {
        Move-Item $wrapperLog "$wrapperLog.bak" -Force -ErrorAction SilentlyContinue
    }
} catch {}

# Ejecutar watchdog.py - bloqueante (Task Scheduler reiniciara si termina)
try {
    & $python $watchdogPy
    Write-WLog "watchdog.py termino con exit code $LASTEXITCODE"
} catch {
    Write-WLog "Excepcion al ejecutar watchdog.py: $($_.Exception.Message)"
    exit 1
}
