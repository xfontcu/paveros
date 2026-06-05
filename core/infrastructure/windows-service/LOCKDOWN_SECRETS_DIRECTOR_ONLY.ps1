# =============================================================================
# PaverOS - Lockdown .secrets/ Director-only ACL
# 2026-06-01 - Sprint 5S Concilio ADR-041 BLOQUE A.2
#
# DIRECTIVA Director 2026-06-01: "Solo tiene que haber un unico usuario, que soy yo".
# Aplica a F:\PaverOS\.secrets\.
#
# Antes:  SYSTEM + Administradores + DOMINIO\xfontcuberta (3 identidades).
# Despues: SOLO DOMINIO\xfontcuberta (1 identidad).
#
# RIESGO DOCUMENTADO:
# - Si el Director se incapacita, recovery requiere Take Ownership por
#   un Administrador local con privilegio SeTakeOwnership o SeRestore.
# - SQL Server runtime NO accede a estos archivos (los .cer + .pvk son DR backups).
# - SYSTEM jobs no acceden (no hay tareas que lean .secrets/).
#
# Requiere Admin (icacls cambia ACL).
# =============================================================================

#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"

$target = 'F:\PaverOS\.secrets'
$me = "$env:USERDOMAIN\$env:USERNAME"

if (-not (Test-Path $target)) {
    Write-Host "[ERROR] $target no existe." -ForegroundColor Red
    exit 1
}

Write-Host "[INFO] Aplicando ACL Director-only a $target ..."
Write-Host "       Solo $me tendra acceso (FullControl, OI+CI)."
Write-Host ""

# /inheritance:r       elimina herencia del padre
# /grant:r ...:(OI)(CI)F  concede FullControl recursivo a un solo principal
# El /grant:r sobrescribe ACL existentes; combinado con /inheritance:r deja SOLO esa entrada.
icacls $target /inheritance:r /grant:r "${me}:(OI)(CI)F"

if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] icacls fallo (exit $LASTEXITCODE)." -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "=== ACL final $target ===" -ForegroundColor Cyan
(Get-Acl $target).Access | Select-Object IdentityReference, FileSystemRights, AccessControlType | Format-Table -AutoSize

Write-Host ""
Write-Host "=== Verificacion archivos cert ===" -ForegroundColor Cyan
Get-ChildItem "$target\tde" -ErrorAction SilentlyContinue | Format-Table Name, Length -AutoSize

Write-Host ""
Write-Host "[OK] .secrets/ lockdown completado. Director es unico usuario con acceso." -ForegroundColor Green
Write-Host ""
Write-Host "NOTA RECOVERY: si pierdes acceso, un admin local puede recuperar via:" -ForegroundColor Yellow
Write-Host "  takeown /F F:\PaverOS\.secrets /R /D Y" -ForegroundColor Yellow
Write-Host "  icacls F:\PaverOS\.secrets /grant Administradores:F /T" -ForegroundColor Yellow
