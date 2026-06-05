# install-backend-task.ps1 — Registra tarea programada Windows para PaverOS Backend
# Ejecutar como ADMINISTRADOR.
#
# Crea tarea PaverOS-Backend que:
#  - Arranca automáticamente al boot del PC (delay 30s para esperar SQL Server)
#  - Corre bajo NT AUTHORITY\SYSTEM (puede conectar a SQL Server Trusted_Connection)
#  - Reinicia automáticamente si crashea (99 reintentos, cada 60s)
#  - Logs combinados (stdout+stderr) a F:\PaverOS\GrupoPaver\logs\backend_task.log
#  - Sin límite de tiempo de ejecución
#  - Visible y gestionable en taskschd.msc
#
# Big Bang ADR-002 Fase 2 (2026-05-18).

$ErrorActionPreference = "Stop"

# --- Verificar admin ---
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "[ERROR] Este script requiere ADMINISTRADOR." -ForegroundColor Red
    Write-Host "Click derecho sobre PowerShell -> Ejecutar como administrador" -ForegroundColor Yellow
    exit 1
}

# --- Variables ---
$TaskName  = "PaverOS-Backend"
$VenvPython = "F:\PaverOS\GrupoPaver\core\backend\.venv\Scripts\python.exe"
$WorkDir   = "F:\PaverOS\backend"
$LogDir    = "F:\PaverOS\logs"
$LogFile   = "$LogDir\backend_task.log"

# --- Verificar python del venv ---
if (-not (Test-Path $VenvPython)) {
    Write-Host "[ERROR] No se encuentra $VenvPython" -ForegroundColor Red
    Write-Host "Cree el venv primero con: python -m venv F:\PaverOS\GrupoPaver\core\backend\.venv" -ForegroundColor Yellow
    exit 1
}

# --- Crear logs dir ---
if (-not (Test-Path $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
    Write-Host "[OK] Creado $LogDir"
}

# --- Parar backend manual si ocupa puerto 8012 ---
$portInUse = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -eq 8012 }
if ($portInUse) {
    Write-Host "[INFO] Puerto 8012 ocupado por PID $($portInUse.OwningProcess). Matando..." -ForegroundColor Yellow
    Stop-Process -Id $portInUse.OwningProcess -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
}

# --- Eliminar tarea anterior si existe ---
$existing = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host "[INFO] Tarea $TaskName ya existe. Eliminando..." -ForegroundColor Yellow
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
}

# --- Crear acción ---
# Wrapper cmd.exe para redirigir stdout+stderr al log con append
$argList = "/c cd /d `"$WorkDir`" && `"$VenvPython`" -m uvicorn app.main:app --host 127.0.0.1 --port 8012 >> `"$LogFile`" 2>&1"
$action = New-ScheduledTaskAction -Execute "cmd.exe" -Argument $argList

# --- Trigger: arrancar al boot del PC con delay 30s (esperar SQL Server) ---
$trigger = New-ScheduledTaskTrigger -AtStartup
$trigger.Delay = "PT30S"

# --- Correr como SYSTEM con máximos privilegios ---
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest

# --- Configuración: sin límite tiempo + reinicio automático ---
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -RestartCount 99 `
    -RestartInterval (New-TimeSpan -Minutes 1) `
    -ExecutionTimeLimit (New-TimeSpan -Seconds 0) `
    -MultipleInstances IgnoreNew

# --- Registrar ---
Write-Host "`n[INFO] Registrando tarea $TaskName..." -ForegroundColor Cyan
Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Principal $principal `
    -Settings $settings `
    -Description "PaverOS Backend FastAPI - autostart at boot, restart on failure (Big Bang ADR-002 Fase 2)" | Out-Null

Write-Host "[OK] Tarea registrada." -ForegroundColor Green

# --- Iniciar ya ---
Write-Host "[INFO] Iniciando tarea ahora..." -ForegroundColor Cyan
Start-ScheduledTask -TaskName $TaskName
Start-Sleep -Seconds 20

# --- Verificar ---
$task = Get-ScheduledTask -TaskName $TaskName
$info = Get-ScheduledTaskInfo -TaskName $TaskName
Write-Host "`n=== ESTADO TAREA ===" -ForegroundColor Cyan
Write-Host "  State:        $($task.State)"
Write-Host "  Last run:     $($info.LastRunTime)"
Write-Host "  Last result:  0x$('{0:X8}' -f $info.LastTaskResult)"

$port = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -eq 8012 }
if ($port) {
    Write-Host "  Puerto 8012:  ESCUCHANDO (PID $($port.OwningProcess))" -ForegroundColor Green
    Write-Host "`n✅ Backend autoarrancado y respondiendo en :8012" -ForegroundColor Green
    Write-Host "Logs: $LogFile" -ForegroundColor Gray
} else {
    Write-Host "  Puerto 8012:  NO ESCUCHANDO" -ForegroundColor Red
    Write-Host "`n⚠️ El backend no escucha aún. Revise el log:" -ForegroundColor Yellow
    Write-Host "  Get-Content $LogFile -Tail 30" -ForegroundColor Gray
}

Write-Host "`n=== COMANDOS UTILES ===" -ForegroundColor Cyan
Write-Host "  Estado:    Get-ScheduledTask -TaskName $TaskName"
Write-Host "  Parar:     Stop-ScheduledTask -TaskName $TaskName"
Write-Host "  Arrancar:  Start-ScheduledTask -TaskName $TaskName"
Write-Host "  Eliminar:  Unregister-ScheduledTask -TaskName $TaskName -Confirm:`$false"
Write-Host "  GUI:       taskschd.msc"
Write-Host "  Logs:      Get-Content $LogFile -Tail 30"
