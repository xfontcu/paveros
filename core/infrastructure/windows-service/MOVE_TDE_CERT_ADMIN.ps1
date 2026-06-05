# =============================================================================
# PaverOS - Mover cert TDE backup desde database/security/ a .secrets/tde/
# 2026-06-01 - Sprint 5S Concilio ADR-041 BLOQUE A
#
# CONTEXTO:
# - database/security/ tiene ACL restrictiva que requiere Admin para tocar.
# - PaverBD esta TDE ENCRYPTED por cert PaverBD_TDE_Cert (en master BD).
# - Los .cer + .pvk en disco son backups exportados para disaster recovery.
# - NO se usan runtime - solo para CREATE CERTIFICATE en server nuevo o restore.
# - Moverlos a .secrets/tde/ con ACL Director Only mejora seguridad sin romper nada.
#
# Requiere Admin.
# =============================================================================

#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"

$srcDir = 'F:\PaverOS\GrupoPaver\core\database\security'
$dstDir = 'F:\PaverOS\.secrets\tde'

# 1) Crear .secrets/tde/ si no existe
if (-not (Test-Path $dstDir)) {
    New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
    Write-Host "[OK] Creado $dstDir" -ForegroundColor Green
}

# 2) Restringir ACL de .secrets/ a Director + SYSTEM only (SOC2 CC6.1)
$me = "$env:USERDOMAIN\$env:USERNAME"
Write-Host "[INFO] Aplicando ACL restrictiva a F:\PaverOS\.secrets\ (solo $me + SYSTEM)..."
icacls 'F:\PaverOS\.secrets' /inheritance:r /grant:r "${me}:(OI)(CI)F" "NT AUTHORITY\SYSTEM:(OI)(CI)F" "BUILTIN\Administradores:(OI)(CI)F"
Write-Host "[OK] ACL aplicada." -ForegroundColor Green

# 3) Mover los 2 archivos cert
$certs = Get-ChildItem $srcDir -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'PaverBD.*\.(cer|pvk)$' }
$moved = 0
foreach ($f in $certs) {
    Move-Item $f.FullName "$dstDir\$($f.Name)" -Force
    if (-not (Test-Path $f.FullName)) { $moved++; Write-Host "[OK] Movido: $($f.Name)" -ForegroundColor Green }
}

# 4) Verificacion final
Write-Host ""
Write-Host "=== Estado final ===" -ForegroundColor Cyan
Write-Host "database/security/:"
Get-ChildItem $srcDir | Format-Table Name, Length -AutoSize
Write-Host ".secrets/tde/:"
Get-ChildItem $dstDir | Format-Table Name, Length -AutoSize
Write-Host ""
Write-Host "ACL .secrets/:" -ForegroundColor Cyan
(Get-Acl 'F:\PaverOS\.secrets').Access | Format-Table IdentityReference, FileSystemRights -AutoSize
Write-Host ""
Write-Host "[OK] Sprint 5S BLOQUE A completado. $moved cert(s) protegidos." -ForegroundColor Green
