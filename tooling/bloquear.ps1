#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Bloquea production/ al terminar la sesión de desarrollo con Claude Code.
    Ejecutar al FINAL de cada sesión de trabajo.
.USAGE
    PowerShell Admin > .\bloquear.ps1
#>

$target = "F:\PaverBD\production"
$marker = "F:\PaverBD\.dev_unlocked"

Write-Host "`n=== PaverBD: MODO PRODUCCION ===" -ForegroundColor Red
Write-Host "Bloqueando $target ...`n" -ForegroundColor Cyan

# 1. Quitar herencia y permisos amplios
Write-Host "[1/3] Eliminando permisos amplios..." -ForegroundColor Gray
icacls $target /inheritance:r /T /C /Q 2>&1 | Select-Object -Last 1

# 2. Solo Administrators y SYSTEM tienen acceso
Write-Host "[2/3] Aplicando permisos restrictivos..." -ForegroundColor Gray
icacls $target /grant "Administrators:(OI)(CI)F" /T /C /Q 2>&1 | Select-Object -Last 1
icacls $target /grant "SYSTEM:(OI)(CI)F" /T /C /Q 2>&1 | Select-Object -Last 1
# Usuario interactivo solo lectura (para SSMS, navegacion manual)
icacls $target /grant "$env:USERNAME:(OI)(CI)RX" /T /C /Q 2>&1 | Select-Object -Last 1

# 3. Eliminar marker
if (Test-Path $marker) {
    Remove-Item $marker -Force
    Write-Host "[3/3] Marker eliminado`n" -ForegroundColor Gray
} else {
    Write-Host "[3/3] No habia marker activo`n" -ForegroundColor Gray
}

Write-Host "BLOQUEADO. production/ protegido contra escritura accidental." -ForegroundColor Green
Write-Host "Para volver a desarrollar: .\desbloquear.ps1`n" -ForegroundColor Yellow
