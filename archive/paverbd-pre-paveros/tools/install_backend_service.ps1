# PaverBD Backend - Instalar como Servicio Windows
# Ejecutar como Administrador

$serviceName = "PaverBD_Backend"
$displayName = "PaverBD API Backend"
$pythonPath = (Get-Command python3.11 -ErrorAction SilentlyContinue).Source
if (-not $pythonPath) { $pythonPath = "python3.11" }

# Usar NSSM (Non-Sucking Service Manager) si esta disponible
$nssmPath = "F:\PaverBD\production\tools\nssm.exe"

if (Test-Path $nssmPath) {
    Write-Host "Instalando con NSSM..." -ForegroundColor Cyan
    & $nssmPath install $serviceName $pythonPath "-m uvicorn app.main:app --host 0.0.0.0 --port 8003 --workers 4 --timeout-keep-alive 30"
    & $nssmPath set $serviceName AppDirectory "F:\PaverBD\production\backend"
    & $nssmPath set $serviceName DisplayName $displayName
    & $nssmPath set $serviceName Description "PaverBD FastAPI Backend - Puerto 8003"
    & $nssmPath set $serviceName Start SERVICE_AUTO_START
    & $nssmPath set $serviceName AppRestartDelay 5000
    & $nssmPath set $serviceName AppStopMethodSkip 6
    & $nssmPath set $serviceName AppExit Default Restart
    & $nssmPath set $serviceName AppStdout "F:\PaverBD\production\backend\logs\service_stdout.log"
    & $nssmPath set $serviceName AppStderr "F:\PaverBD\production\backend\logs\service_stderr.log"
    & $nssmPath set $serviceName AppRotateFiles 1
    & $nssmPath set $serviceName AppRotateBytes 10485760
    New-Item -ItemType Directory -Force -Path "F:\PaverBD\production\backend\logs" | Out-Null
    & $nssmPath start $serviceName
    Write-Host "Servicio $serviceName instalado y arrancado" -ForegroundColor Green
} else {
    Write-Host ""
    Write-Host "NSSM no encontrado. Descargalo de https://nssm.cc/download" -ForegroundColor Yellow
    Write-Host "Pon nssm.exe en F:\PaverBD\production\tools\" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Alternativa: Task Scheduler con reinicio automatico:" -ForegroundColor Cyan
    
    $action = New-ScheduledTaskAction `
        -Execute $pythonPath `
        -Argument "-m uvicorn app.main:app --host 0.0.0.0 --port 8003 --workers 4 --timeout-keep-alive 30" `
        -WorkingDirectory "F:\PaverBD\production\backend"
    
    $trigger = New-ScheduledTaskTrigger -AtStartup
    $settings = New-ScheduledTaskSettingsSet `
        -RestartCount 999 `
        -RestartInterval (New-TimeSpan -Minutes 1) `
        -ExecutionTimeLimit (New-TimeSpan -Days 365) `
        -AllowStartIfOnBatteries `
        -DontStopIfGoingOnBatteries `
        -StartWhenAvailable
    
    Register-ScheduledTask -TaskName "PaverBD_Backend" `
        -Action $action -Trigger $trigger -Settings $settings `
        -Description "PaverBD API Backend - Auto-restart" `
        -RunLevel Highest -Force
    
    Start-ScheduledTask -TaskName "PaverBD_Backend"
    Write-Host ""
    Write-Host "Task Scheduler configurado: PaverBD_Backend" -ForegroundColor Green
    Write-Host "- Se inicia al arrancar Windows" -ForegroundColor Green
    Write-Host "- Se reinicia solo cada 1 minuto si cae" -ForegroundColor Green
    Write-Host "- Maximo 999 reintentos" -ForegroundColor Green
}
