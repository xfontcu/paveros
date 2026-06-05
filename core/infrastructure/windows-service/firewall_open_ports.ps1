#Requires -RunAsAdministrator
# =============================================================================
# PaverOS - Reglas Windows Defender Firewall para Nginx
# 2026-06-01 v1 - Experto Redes Caja-30
#
# DESCRIPCION:
#   Abre los puertos 80 (HTTP redirect) y 443 (HTTPS) en los perfiles
#   Domain y Private de Windows Defender Firewall, restringiendo el
#   programa a nginx.exe.
#
#   NO abre en perfil Public (seguridad: PaverOS es air-gapped LAN).
#
# USO:
#   Ejecutar como Administrador en PowerShell:
#     powershell -ExecutionPolicy Bypass -File firewall_open_ports.ps1
#
#   O desde cmd como Admin:
#     powershell -NoProfile -ExecutionPolicy Bypass -File "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\firewall_open_ports.ps1"
#
# REVERSIBILIDAD:
#   Remove-NetFirewallRule -DisplayName "PaverOS HTTPS LAN"
#   Remove-NetFirewallRule -DisplayName "PaverOS HTTP redirect LAN"
# =============================================================================

$nginxExe = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe"
$profiles  = @("Domain", "Private")  # NO Public (air-gapped LAN)

# Verificar que nginx.exe existe antes de registrar la regla de programa
if (-not (Test-Path $nginxExe)) {
    Write-Warning "nginx.exe no encontrado en: $nginxExe"
    Write-Warning "La regla de firewall se creara sin restriccion de programa."
    Write-Warning "Instala nginx primero (zip ya descargado en F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx-1.27.3.zip)."
    $nginxExe = $null
}

# ---- Funcion auxiliar para crear/actualizar regla -------------------------
function Set-PaverFirewallRule {
    param(
        [string] $RuleName,
        [string] $Description,
        [int]    $Port,
        [string] $Program
    )

    $existing = Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue

    $params = @{
        DisplayName  = $RuleName
        Description  = $Description
        Direction    = "Inbound"
        Protocol     = "TCP"
        LocalPort    = $Port
        Action       = "Allow"
        Profile      = $profiles
        Enabled      = "True"
    }

    if ($Program -and (Test-Path $Program)) {
        $params["Program"] = $Program
    }

    if ($existing) {
        Write-Host "[INFO] Regla ya existe: '$RuleName'. Actualizando..."
        Remove-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue
    }

    New-NetFirewallRule @params | Out-Null
    Write-Host "[OK] Regla creada: '$RuleName' (TCP:$Port, Profiles: Domain+Private)"
}

# ---- Regla 1: HTTPS :443 ---------------------------------------------------
Set-PaverFirewallRule `
    -RuleName   "PaverOS HTTPS LAN" `
    -Description "PaverOS: permite acceso HTTPS (puerto 443) desde LAN (Domain+Private). Solo nginx.exe. No Public (air-gapped)." `
    -Port        443 `
    -Program     $nginxExe

# ---- Regla 2: HTTP redirect :80 -------------------------------------------
Set-PaverFirewallRule `
    -RuleName   "PaverOS HTTP redirect LAN" `
    -Description "PaverOS: permite acceso HTTP (puerto 80) desde LAN (Domain+Private) solo para redirect 301 a HTTPS. Solo nginx.exe. No Public (air-gapped)." `
    -Port        80 `
    -Program     $nginxExe

# ---- Verificacion ----------------------------------------------------------
Write-Host ""
Write-Host "=== Verificacion reglas PaverOS ==="
Get-NetFirewallRule -DisplayName "PaverOS*" | ForEach-Object {
    $portFilter    = $_ | Get-NetFirewallPortFilter
    $programFilter = $_ | Get-NetFirewallApplicationFilter
    Write-Host (
        "  {0,-30} TCP:{1,-5} Prog:{2}" -f $_.DisplayName, $portFilter.LocalPort, $programFilter.Program
    )
}

Write-Host ""
Write-Host "Firewall configurado. Puertos 80 y 443 abiertos para LAN (Domain+Private)."
Write-Host "Para deshacer:"
Write-Host "  Remove-NetFirewallRule -DisplayName 'PaverOS HTTPS LAN'"
Write-Host "  Remove-NetFirewallRule -DisplayName 'PaverOS HTTP redirect LAN'"
