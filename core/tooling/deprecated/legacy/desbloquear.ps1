#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Desbloquea production/ para sesión de desarrollo con Claude Code.
    Ejecutar al INICIO de cada sesión de trabajo.
.USAGE
    PowerShell Admin > .\desbloquear.ps1
#>

$target = "F:\PaverBD\production"
$marker = "F:\PaverBD\.dev_unlocked"

Write-Host "`n=== PaverBD: MODO DESARROLLO ===" -ForegroundColor Yellow
Write-Host "Desbloqueando $target ...`n" -ForegroundColor Cyan

# 1. Tomar posesion recursiva (necesario para archivos con DACL vacio)
Write-Host "[1/3] Tomando posesion..." -ForegroundColor Gray
takeown /F $target /R /A /D S 2>&1 | Select-Object -Last 1

# 2. Resetear herencia + dar acceso total
Write-Host "[2/3] Aplicando permisos..." -ForegroundColor Gray
icacls $target /reset /T /C /Q 2>&1 | Select-Object -Last 1
icacls $target /grant "Todos:(OI)(CI)F" /T /C /Q 2>&1 | Select-Object -Last 1

# 3. Crear marker
Set-Content -Path $marker -Value (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
Write-Host "[3/3] Marker creado`n" -ForegroundColor Gray

Write-Host "DESBLOQUEADO. Claude Code puede leer/escribir production/" -ForegroundColor Green
Write-Host "Cuando acabes, ejecuta: .\bloquear.ps1`n" -ForegroundColor Yellow
