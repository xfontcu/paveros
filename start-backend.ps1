# start-backend.ps1 - Arranca backend FastAPI PaverOS
# Ejecutar desde PowerShell interactivo (necesario para token Windows + Trusted_Connection SQL Server)
#
# Uso:   .\start-backend.ps1
# Stop:  Ctrl+C en esta terminal
#
# Big Bang ADR-002 (2026-05-18): solo sesion interactiva del Director puede arrancar backend
# que conecte a SQL Server via Trusted_Connection.

$ErrorActionPreference = "Stop"
$BackendDir = "F:\PaverOS\backend"
$Port = 8012

Write-Host "================================" -ForegroundColor Cyan
Write-Host "  PaverOS Backend launcher" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Directorio: $BackendDir"
Write-Host "Puerto:     $Port"
Write-Host ""

# Matar procesos previos en el puerto
$existing = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -eq $Port }
if ($existing) {
    Write-Host "Puerto $Port en uso por PID $($existing.OwningProcess). Matando..." -ForegroundColor Yellow
    Stop-Process -Id $existing.OwningProcess -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
}

Set-Location $BackendDir
Write-Host "Arrancando uvicorn..." -ForegroundColor Green
Write-Host "Para parar: Ctrl+C" -ForegroundColor Gray
Write-Host ""

python -m uvicorn app.main:app --host 127.0.0.1 --port $Port
