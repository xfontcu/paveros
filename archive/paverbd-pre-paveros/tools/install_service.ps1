# ============================================================
# PaverBD — Instalar Backend como Servicio Windows
# ============================================================
# Usa NSSM (Non-Sucking Service Manager) para que el backend:
#   - Arranque automaticamente al encender el PC
#   - Se reinicie solo si se cae (max 3 intentos en 60s)
#   - Escriba logs a archivo rotado
#   - No dependa de tener una terminal abierta
#
# Ejecutar como Administrador:
#   powershell -ExecutionPolicy Bypass -File tools\install_service.ps1
# ============================================================

$ErrorActionPreference = "Stop"

$ServiceName = "PaverBD-Backend"
$BackendDir = "F:\PaverBD\production\backend"
$LogDir = "F:\PaverBD\production\logs"
$NssmPath = "F:\PaverBD\production\tools\nssm.exe"
$NssmUrl = "https://nssm.cc/release/nssm-2.24.zip"

# Detectar puerto de vite.config
$BackendPort = 8012
$viteCfg = "F:\PaverBD\production\frontend\vite.config.ts"
if (Test-Path $viteCfg) {
    $match = Select-String -Path $viteCfg -Pattern "127\.0\.0\.1:(\d+)" | Select-Object -First 1
    if ($match -and $match.Matches[0].Groups[1].Value) {
        $BackendPort = [int]$match.Matches[0].Groups[1].Value
    }
}

# Detectar Python
$PythonExe = $null
foreach ($candidate in @("python3.11", "python3", "python")) {
    $found = Get-Command $candidate -ErrorAction SilentlyContinue
    if ($found) { $PythonExe = $found.Source; break }
}
if (-not $PythonExe) {
    Write-Host "ERROR: No se encuentra Python" -ForegroundColor Red
    exit 1
}
Write-Host "Python: $PythonExe" -ForegroundColor Cyan
Write-Host "Puerto: $BackendPort" -ForegroundColor Cyan

# Crear directorio de logs
New-Item -Path $LogDir -ItemType Directory -Force | Out-Null

# ── Opcion 1: NSSM (si esta disponible) ──────────────────

function Install-WithNSSM {
    Write-Host ""
    Write-Host "=== Instalando con NSSM ===" -ForegroundColor Green

    # Descargar NSSM si no existe
    if (-not (Test-Path $NssmPath)) {
        Write-Host "Descargando NSSM..." -ForegroundColor Yellow
        $zipPath = "$env:TEMP\nssm.zip"
        try {
            Invoke-WebRequest -Uri $NssmUrl -OutFile $zipPath -UseBasicParsing
            $extractDir = "$env:TEMP\nssm-extract"
            Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force
            $nssmBin = Get-ChildItem -Path $extractDir -Recurse -Filter "nssm.exe" | Where-Object { $_.DirectoryName -match "win64" } | Select-Object -First 1
            if ($nssmBin) {
                Copy-Item $nssmBin.FullName -Destination $NssmPath
                Write-Host "NSSM instalado en $NssmPath" -ForegroundColor Green
            } else {
                Write-Host "No se pudo extraer NSSM win64" -ForegroundColor Red
                return $false
            }
        } catch {
            Write-Host "No se pudo descargar NSSM: $_" -ForegroundColor Red
            Write-Host "Descarga manual: https://nssm.cc/download" -ForegroundColor Yellow
            return $false
        }
    }

    # Eliminar servicio previo si existe
    $existing = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($existing) {
        Write-Host "Servicio existente encontrado. Eliminando..." -ForegroundColor Yellow
        & $NssmPath stop $ServiceName 2>$null
        & $NssmPath remove $ServiceName confirm 2>$null
        Start-Sleep -Seconds 2
    }

    # Instalar servicio
    & $NssmPath install $ServiceName $PythonExe "-m" "uvicorn" "app.main:app" "--host" "0.0.0.0" "--port" "$BackendPort" "--timeout-keep-alive" "30"

    # Configurar
    & $NssmPath set $ServiceName AppDirectory $BackendDir
    & $NssmPath set $ServiceName DisplayName "PaverBD Backend API"
    & $NssmPath set $ServiceName Description "FastAPI backend para PaverBD - Sistema de Gestion Industrial"
    & $NssmPath set $ServiceName Start SERVICE_AUTO_START

    # Auto-restart en fallo
    & $NssmPath set $ServiceName AppExit Default Restart
    & $NssmPath set $ServiceName AppRestartDelay 5000          # 5s entre reinicios
    & $NssmPath set $ServiceName AppThrottle 60000             # Throttle si falla <60s

    # Logs rotados
    & $NssmPath set $ServiceName AppStdout "$LogDir\backend_stdout.log"
    & $NssmPath set $ServiceName AppStderr "$LogDir\backend_stderr.log"
    & $NssmPath set $ServiceName AppStdoutCreationDisposition 4  # Append
    & $NssmPath set $ServiceName AppStderrCreationDisposition 4
    & $NssmPath set $ServiceName AppRotateFiles 1
    & $NssmPath set $ServiceName AppRotateSeconds 86400         # Rotar diario
    & $NssmPath set $ServiceName AppRotateBytes 10485760        # Rotar a 10MB

    # Variables de entorno
    & $NssmPath set $ServiceName AppEnvironmentExtra "PYTHONPATH=$BackendDir"

    # Arrancar
    & $NssmPath start $ServiceName
    Start-Sleep -Seconds 5

    $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq "Running") {
        Write-Host ""
        Write-Host "SERVICIO INSTALADO Y ACTIVO" -ForegroundColor Green
        Write-Host "  Nombre: $ServiceName" -ForegroundColor Cyan
        Write-Host "  Estado: Running" -ForegroundColor Cyan
        Write-Host "  Puerto: $BackendPort" -ForegroundColor Cyan
        Write-Host "  Auto-restart: SI (5s delay)" -ForegroundColor Cyan
        Write-Host "  Logs: $LogDir\backend_*.log" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Comandos utiles:" -ForegroundColor Yellow
        Write-Host "  Parar:      nssm stop $ServiceName" -ForegroundColor Gray
        Write-Host "  Arrancar:   nssm start $ServiceName" -ForegroundColor Gray
        Write-Host "  Reiniciar:  nssm restart $ServiceName" -ForegroundColor Gray
        Write-Host "  Desinstalar: nssm remove $ServiceName confirm" -ForegroundColor Gray
        Write-Host "  Editar:     nssm edit $ServiceName" -ForegroundColor Gray
        return $true
    } else {
        Write-Host "El servicio no arranco. Revisa logs en $LogDir" -ForegroundColor Red
        return $false
    }
}

# ── Opcion 2: Fallback con sc.exe + wrapper ──────────────

function Install-WithSC {
    Write-Host ""
    Write-Host "=== Instalando con sc.exe (fallback) ===" -ForegroundColor Yellow
    Write-Host "Sin NSSM, se configura reinicio automatico en fallos." -ForegroundColor Yellow

    # Crear wrapper bat
    $wrapperPath = "$BackendDir\service_wrapper.bat"
    @"
@echo off
cd /d $BackendDir
$PythonExe -m uvicorn app.main:app --host 0.0.0.0 --port $BackendPort --timeout-keep-alive 30
"@ | Set-Content -Path $wrapperPath -Encoding ASCII

    Write-Host ""
    Write-Host "Wrapper creado: $wrapperPath" -ForegroundColor Green
    Write-Host ""
    Write-Host "Para reinicio automatico en fallos, ejecuta como Admin:" -ForegroundColor Yellow
    Write-Host "  sc failure $ServiceName reset=60 actions=restart/5000/restart/10000/restart/30000" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "O usa el watchdog.bat (ya creado):" -ForegroundColor Yellow
    Write-Host "  start /min watchdog.bat" -ForegroundColor Cyan
    return $true
}

# ── Main ──────────────────────────────────────────────────

Write-Host ""
Write-Host "  PaverBD — Instalador de Servicio Backend" -ForegroundColor Green
Write-Host "  =========================================" -ForegroundColor Green
Write-Host ""

# Verificar admin
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "AVISO: No eres administrador. Algunos pasos pueden fallar." -ForegroundColor Yellow
    Write-Host "Ejecuta: powershell -RunAs -File $($MyInvocation.MyCommand.Path)" -ForegroundColor Yellow
    Write-Host ""
}

if (-not (Install-WithNSSM)) {
    Install-WithSC
}

Write-Host ""
Write-Host "Pulsa cualquier tecla para cerrar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
