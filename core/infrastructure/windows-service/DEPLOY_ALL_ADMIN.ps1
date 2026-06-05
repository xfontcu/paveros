# =============================================================================
# PaverOS - Deploy produccion completo (ADR-039)
# 2026-06-01 - Concilio reunido (Experto Redes + Experto Programacion)
#
# REQUIERE EJECUTAR COMO ADMINISTRADOR.
#
# Ejecuta en orden, parando en el primer error:
#   1) Limpia regla firewall obsoleta "PaverOS API Dev" (8000 Any)
#   2) Abre firewall 80 + 443 LAN (Domain+Private), restringido a nginx.exe
#   3) Instala servicio Windows PaverOS-Backend (NSSM, uvicorn + limits)
#   4) Instala servicio Windows PaverOS-Nginx (NSSM, HTTP/2 + TLS)
#   5) Registra Task Scheduler PaverOS-Watchdog (SYSTEM, every minute)
#   6) Smoke check HTTPS local + LAN
#
# Uso:
#   1. Click derecho sobre PowerShell -> "Ejecutar como administrador"
#   2. Set-ExecutionPolicy -Scope Process Bypass -Force
#   3. & "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\DEPLOY_ALL_ADMIN.ps1"
#
# Nota encoding: este script es ASCII puro a proposito. PowerShell 5.1 sin BOM
# UTF-8 corrompe caracteres no-ASCII (em-dash, tildes, etc.) y rompe el parser.
# =============================================================================

#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"

function Step($n, $msg) {
    Write-Host ""
    Write-Host "================================================================" -ForegroundColor Cyan
    Write-Host (" PASO {0} - {1}" -f $n, $msg) -ForegroundColor Cyan
    Write-Host "================================================================" -ForegroundColor Cyan
}

# ---- VALIDACIONES PREVIAS --------------------------------------------------
Step 0 "Validaciones previas"

$NginxExe = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe"
$NginxConf = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf"
$Cert = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.crt"
$Key = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.key"
$Nssm = "F:\PaverOS\GrupoPaver\core\tooling\nssm.exe"
$DistIndex = "F:\PaverOS\GrupoPaver\core\frontend\dist\index.html"

$missing = @()
foreach ($p in @($NginxExe, $NginxConf, $Cert, $Key, $Nssm, $DistIndex)) {
    if (-not (Test-Path $p)) { $missing += $p }
}
if ($missing.Count -gt 0) {
    Write-Host "[ERROR] Faltan artefactos:" -ForegroundColor Red
    $missing | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
Write-Host "[OK] Todos los artefactos requeridos presentes." -ForegroundColor Green

# SHA-256 esperado del nginx.exe extraido (calculado en sesion Concilio 2026-06-01)
$ExpectedNginxSha = "01E86507AE98974A89BFC357BC96E5F4E0645C9A992B680FAA9771AEB5A72D5A"
$ActualNginxSha = (Get-FileHash $NginxExe -Algorithm SHA256).Hash
if ($ActualNginxSha -ne $ExpectedNginxSha) {
    Write-Host "[ERROR] SHA-256 nginx.exe no coincide." -ForegroundColor Red
    Write-Host ("  Esperado: " + $ExpectedNginxSha) -ForegroundColor Red
    Write-Host ("  Actual:   " + $ActualNginxSha) -ForegroundColor Red
    exit 1
}
Write-Host "[OK] SHA-256 nginx.exe verificado." -ForegroundColor Green

# ---- 0b. APLICAR MIGRACIONES BD (V657 + V658 + V659) -----------------------
Step "0b" "Aplicar migraciones BD pendientes (V657 worker_leadership_lock + V658 + V659)"
& "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\DEPLOY_BD_MIGRATIONS.ps1"
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] DEPLOY_BD_MIGRATIONS.ps1 fallo - abortando deploy." -ForegroundColor Red
    exit 1
}
Write-Host "[OK] Migraciones BD aplicadas." -ForegroundColor Green

# ---- 1. ELIMINAR REGLA FIREWALL OBSOLETA -----------------------------------
Step 1 "Eliminar regla firewall obsoleta 'PaverOS API Dev' (TCP 8000 Any)"
$obsolete = Get-NetFirewallRule -DisplayName "PaverOS API Dev" -ErrorAction SilentlyContinue
if ($obsolete) {
    Remove-NetFirewallRule -DisplayName "PaverOS API Dev"
    Write-Host "[OK] Regla obsoleta eliminada." -ForegroundColor Green
} else {
    Write-Host "[INFO] Regla obsoleta ya no existe - saltando." -ForegroundColor Gray
}

# ---- 2. ABRIR FIREWALL LAN (443 + 80) --------------------------------------
Step 2 "Reglas firewall nuevas (443 + 80, Domain+Private, solo nginx.exe)"
& "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\firewall_open_ports.ps1"
if ($LASTEXITCODE -ne 0) {
    Write-Host ("[ERROR] firewall_open_ports.ps1 fallo (exit " + $LASTEXITCODE + ").") -ForegroundColor Red
    exit 1
}
Write-Host "[OK] Firewall configurado." -ForegroundColor Green

# ---- 3. INSTALAR SERVICIO BACKEND ------------------------------------------
Step 3 "Instalar servicio Windows PaverOS-Backend"

# Si dev backend esta corriendo, lo paramos primero para no chocar al iniciar el servicio
$pidBackend = (Get-NetTCPConnection -State Listen -LocalPort 8012 -ErrorAction SilentlyContinue).OwningProcess
if ($pidBackend) {
    Write-Host ("[INFO] Backend dev corriendo en PID " + $pidBackend + " - parandolo.") -ForegroundColor Gray
    Stop-Process -Id $pidBackend -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
}

cmd.exe /c "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install.bat" | Out-Host
if ($LASTEXITCODE -ne 0) {
    Write-Host ("[ERROR] service_install.bat fallo (exit " + $LASTEXITCODE + ").") -ForegroundColor Red
    exit 1
}

# Esperar arranque servicio (max 30s)
$start = Get-Date
do {
    Start-Sleep -Seconds 2
    $svc = Get-Service PaverOS-Backend -ErrorAction SilentlyContinue
} until ($svc -and $svc.Status -eq "Running" -or ((Get-Date) - $start).TotalSeconds -gt 30)

if ($svc.Status -ne "Running") {
    Write-Host "[ERROR] PaverOS-Backend no llego a Running tras 30s." -ForegroundColor Red
    Write-Host "Logs: F:\PaverOS\GrupoPaver\logs\backend-service.err.log" -ForegroundColor Yellow
    exit 1
}
Write-Host "[OK] PaverOS-Backend = Running." -ForegroundColor Green

# Smoke backend
try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -UseBasicParsing -TimeoutSec 5
    Write-Host ("[OK] Backend /health = " + $r.StatusCode + " " + $r.Content) -ForegroundColor Green
} catch {
    Write-Host "[WARN] Backend instalado pero /health no responde aun. Logs: F:\PaverOS\GrupoPaver\logs\backend-service.err.log" -ForegroundColor Yellow
}

# ---- 4. INSTALAR SERVICIO NGINX --------------------------------------------
Step 4 "Instalar servicio Windows PaverOS-Nginx"

# Si dev frontend (Vite) corre, paramos para liberar terminal
$pidFrontend = (Get-NetTCPConnection -State Listen -LocalPort 3001 -ErrorAction SilentlyContinue).OwningProcess
if ($pidFrontend) {
    Write-Host ("[INFO] Frontend dev (Vite) corriendo en PID " + $pidFrontend + " - parandolo.") -ForegroundColor Gray
    Stop-Process -Id $pidFrontend -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

cmd.exe /c "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install_nginx.bat" | Out-Host
if ($LASTEXITCODE -ne 0) {
    Write-Host ("[ERROR] service_install_nginx.bat fallo (exit " + $LASTEXITCODE + ").") -ForegroundColor Red
    exit 1
}

# Esperar arranque servicio (max 30s)
$start = Get-Date
do {
    Start-Sleep -Seconds 2
    $svc = Get-Service PaverOS-Nginx -ErrorAction SilentlyContinue
} until ($svc -and $svc.Status -eq "Running" -or ((Get-Date) - $start).TotalSeconds -gt 30)

if ($svc.Status -ne "Running") {
    Write-Host "[ERROR] PaverOS-Nginx no llego a Running tras 30s." -ForegroundColor Red
    Write-Host "Logs: F:\PaverOS\GrupoPaver\logs\nginx-service.log y F:\PaverOS\GrupoPaver\logs\nginx\error.log" -ForegroundColor Yellow
    exit 1
}
Write-Host "[OK] PaverOS-Nginx = Running." -ForegroundColor Green

# ---- 5. REGISTRAR TASK SCHEDULER WATCHDOG ----------------------------------
Step 5 "Registrar Task Scheduler PaverOS-Watchdog"
$existing = schtasks /Query /TN "PaverOS-Watchdog" 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Host "[INFO] PaverOS-Watchdog ya existe - recreando." -ForegroundColor Gray
    schtasks /Delete /TN "PaverOS-Watchdog" /F | Out-Null
}
schtasks /Create /TN "PaverOS-Watchdog" /SC ONSTART /DELAY 0000:45 `
    /TR "powershell.exe -ExecutionPolicy Bypass -NonInteractive -File F:\PaverOS\GrupoPaver\core\tooling\ops\start-watchdog.ps1" `
    /RU SYSTEM /RL HIGHEST /F /RI 1 /DU 9999:59 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host ("[ERROR] schtasks /Create fallo (exit " + $LASTEXITCODE + ").") -ForegroundColor Red
    exit 1
}
# Arrancarlo ya, sin esperar al proximo reboot
schtasks /Run /TN "PaverOS-Watchdog" | Out-Null
Write-Host "[OK] PaverOS-Watchdog registrado y arrancado." -ForegroundColor Green

# ---- 6. SMOKE TEST FINAL ---------------------------------------------------
Step 6 "Smoke checks finales"

# 6.a Backend interno
try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -UseBasicParsing -TimeoutSec 5
    Write-Host ("[OK]  Backend  http://127.0.0.1:8012/health = " + $r.StatusCode) -ForegroundColor Green
} catch {
    Write-Host "[FAIL] Backend /health no responde." -ForegroundColor Red
}

# 6.b Nginx HTTPS local (PowerShell 5.1 no acepta -SkipCertificateCheck; bypass nativo)
try {
    Add-Type @"
using System.Net;
using System.Security.Cryptography.X509Certificates;
public class TrustAll : ICertificatePolicy {
    public bool CheckValidationResult(ServicePoint sp, X509Certificate cert, WebRequest req, int problem) { return true; }
}
"@
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAll
} catch { }
try {
    $r = Invoke-WebRequest -Uri "https://localhost/" -UseBasicParsing -TimeoutSec 5
    Write-Host ("[OK]  Nginx    https://localhost/ = " + $r.StatusCode + " (len=" + $r.RawContentLength + ")") -ForegroundColor Green
} catch {
    Write-Host ("[FAIL] Nginx HTTPS: " + $_.Exception.Message.Split([Environment]::NewLine)[0]) -ForegroundColor Red
}

# 6.c Nginx HTTPS LAN
$lan = (Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Dhcp -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
if ($lan) {
    try {
        $r = Invoke-WebRequest -Uri ("https://" + $lan + "/") -UseBasicParsing -TimeoutSec 5
        Write-Host ("[OK]  Nginx LAN  https://" + $lan + "/ = " + $r.StatusCode) -ForegroundColor Green
    } catch {
        Write-Host ("[FAIL] Nginx LAN https://" + $lan + ": " + $_.Exception.Message.Split([Environment]::NewLine)[0]) -ForegroundColor Red
    }
}

# 6.d Servicios resumen
Write-Host ""
Write-Host "=== Resumen servicios ===" -ForegroundColor Cyan
Get-Service PaverOS-Backend, PaverOS-Nginx -ErrorAction SilentlyContinue | Format-Table Name, Status

Write-Host ""
Write-Host "================================================================" -ForegroundColor Green
Write-Host " DEPLOY COMPLETADO" -ForegroundColor Green
Write-Host "================================================================" -ForegroundColor Green
Write-Host ""
Write-Host " Acceso interno:  https://localhost/" -ForegroundColor White
if ($lan) { Write-Host (" Acceso LAN:      https://" + $lan + "/") -ForegroundColor White }
Write-Host " Acceso hostname: https://PAVER-TEC-6/" -ForegroundColor White
Write-Host ""
Write-Host " Para confiar el certificado en otros terminales:" -ForegroundColor Yellow
Write-Host "   ver F:\PaverOS\GrupoPaver\docs\runbooks\nginx-prod-deploy.md seccion 'Push cert raiz'" -ForegroundColor Yellow
Write-Host ""
