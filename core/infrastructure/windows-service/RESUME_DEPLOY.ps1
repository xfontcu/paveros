# =============================================================================
# PaverOS - Reanudar deploy desde PASO 3 (backend ya instalado, cv2 ya en venv)
# 2026-06-01 - Tras instalar opencv-python-headless en venv
#
# Ejecuta:
#   3b) Restart PaverOS-Backend (recoger cv2 instalado)
#   4)  Instalar servicio PaverOS-Nginx
#   5)  Registrar Task Scheduler PaverOS-Watchdog
#   6)  Smoke local + LAN
#
# Uso (como Admin):
#   Set-ExecutionPolicy -Scope Process Bypass -Force
#   & "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\RESUME_DEPLOY.ps1"
# =============================================================================

#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"

function Step($n, $msg) {
    Write-Host ""
    Write-Host "================================================================" -ForegroundColor Cyan
    Write-Host (" PASO {0} - {1}" -f $n, $msg) -ForegroundColor Cyan
    Write-Host "================================================================" -ForegroundColor Cyan
}

# ---- PASO 3b. RESTART BACKEND (cv2 recien instalado) -----------------------
Step "3b" "Reiniciar PaverOS-Backend (recoger cv2 instalado en venv)"
$svc = Get-Service PaverOS-Backend -ErrorAction SilentlyContinue
if (-not $svc) {
    Write-Host "[ERROR] PaverOS-Backend no esta instalado. Ejecuta DEPLOY_ALL_ADMIN.ps1 primero." -ForegroundColor Red
    exit 1
}
Write-Host ("[INFO] Estado actual: " + $svc.Status) -ForegroundColor Gray
Restart-Service PaverOS-Backend -Force
Write-Host "[OK] Restart enviado." -ForegroundColor Green

# Polling hasta 90s
$start = Get-Date
$backendOk = $false
do {
    Start-Sleep -Seconds 3
    try {
        $r = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
        if ($r.StatusCode -eq 200) { $backendOk = $true; break }
    } catch {}
} until (((Get-Date) - $start).TotalSeconds -gt 90)

if ($backendOk) {
    Write-Host ("[OK] Backend HTTP 200 tras " + [int]((Get-Date)-$start).TotalSeconds + "s") -ForegroundColor Green
    Write-Host ("     " + $r.Content) -ForegroundColor Gray
} else {
    Write-Host "[ERROR] Backend no responde tras 90s. Logs:" -ForegroundColor Red
    Get-Content 'F:\PaverOS\GrupoPaver\logs\backend-service.err.log' -Tail 20
    exit 1
}

# ---- PASO 4. INSTALAR SERVICIO NGINX --------------------------------------
Step 4 "Instalar servicio Windows PaverOS-Nginx"

# 4a) Liberar puerto 80: parar IIS y limpiar reservas HTTP.sys si bloquean
$w3svc = Get-Service W3SVC -ErrorAction SilentlyContinue
if ($w3svc -and $w3svc.Status -eq 'Running') {
    Write-Host "[INFO] IIS (W3SVC + WAS) bloquea puerto 80 - deteniendolos y deshabilitando..." -ForegroundColor Gray
    Stop-Service W3SVC, WAS -Force -ErrorAction SilentlyContinue
    Set-Service W3SVC -StartupType Disabled -ErrorAction SilentlyContinue
    Set-Service WAS -StartupType Disabled -ErrorAction SilentlyContinue
    # Limpiar urlacl que IIS deja colgadas
    netsh http delete urlacl url=http://*:80/ 2>&1 | Out-Null
    netsh http delete urlacl url=http://+:8082/ 2>&1 | Out-Null
    Start-Sleep -Seconds 3
    Write-Host "[OK] IIS detenido y deshabilitado." -ForegroundColor Green
}

# 4b) Verificar que puerto 80 libre
$port80 = Get-NetTCPConnection -State Listen -LocalPort 80 -ErrorAction SilentlyContinue
if ($port80) {
    Write-Host "[WARN] Puerto 80 sigue ocupado por PID $($port80.OwningProcess). Intentando detener HTTP.sys driver..." -ForegroundColor Yellow
    Stop-Service http -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

# 4c) Si dev Vite corre todavia, parar (puerto 3001)
$listenPid = (Get-NetTCPConnection -State Listen -LocalPort 3001 -ErrorAction SilentlyContinue).OwningProcess
if ($listenPid) {
    Write-Host ("[INFO] Vite dev en PID " + $listenPid + " - parandolo.") -ForegroundColor Gray
    Stop-Process -Id $listenPid -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

# 4d) Pre-validar nginx config para evitar el pause del .bat
# nginx escribe TODO a stderr (incluso "syntax is ok"). Hay que aislar de
# $ErrorActionPreference = Stop para no abortar en stderr legitimo.
Write-Host "[INFO] Pre-validando nginx.conf..." -ForegroundColor Gray
$prevEAP = $ErrorActionPreference
$ErrorActionPreference = "Continue"
$nginxTest = & 'F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe' -t -c 'F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf' -p 'F:\PaverOS\GrupoPaver\core\infrastructure\nginx\' 2>&1
$nginxTestExit = $LASTEXITCODE
$ErrorActionPreference = $prevEAP
if ($nginxTestExit -ne 0) {
    Write-Host "[ERROR] nginx -t fallo (exit $nginxTestExit). Output:" -ForegroundColor Red
    $nginxTest | ForEach-Object { Write-Host "  $_" -ForegroundColor Yellow }
    Write-Host "Probable causa: puerto 80/443 ocupado o config invalida. Aborto." -ForegroundColor Red
    exit 1
}
Write-Host "[OK] nginx.conf valida." -ForegroundColor Green

# 4e) Matar cualquier cmd.exe colgado de intentos previos (pause buffereado)
$staleCmd = Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'service_install_nginx' }
foreach ($c in $staleCmd) {
    Write-Host ("[INFO] Matando cmd.exe colgado PID " + $c.ProcessId) -ForegroundColor Gray
    Stop-Process -Id $c.ProcessId -Force -ErrorAction SilentlyContinue
}

# 4f) Instalar servicio NSSM directamente desde PS1 (sin .bat con pauses)
$nssm = 'F:\PaverOS\GrupoPaver\core\tooling\nssm.exe'
$svc  = 'PaverOS-Nginx'
$nxExe  = 'F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe'
$nxConf = 'F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf'
$nxPrefix = 'F:\PaverOS\GrupoPaver\core\infrastructure\nginx\'
$nxWorkdir = 'F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin'
$logDir = 'F:\PaverOS\logs'
$logOut = "$logDir\nginx-service.out.log"
$logErr = "$logDir\nginx-service.err.log"

if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
if (-not (Test-Path "$logDir\nginx")) { New-Item -ItemType Directory -Path "$logDir\nginx" -Force | Out-Null }

# Si existe servicio, quitarlo primero
if (Get-Service $svc -ErrorAction SilentlyContinue) {
    Write-Host "[INFO] Servicio PaverOS-Nginx existente - removiendo." -ForegroundColor Gray
    & $nssm stop $svc 2>&1 | Out-Null
    Start-Sleep -Seconds 2
    & $nssm remove $svc confirm 2>&1 | Out-Null
    Start-Sleep -Seconds 1
}

Write-Host "[INFO] Instalando PaverOS-Nginx via NSSM..." -ForegroundColor Gray
$nginxArgs = "-c `"$nxConf`" -p `"$nxPrefix`""
& $nssm install $svc $nxExe $nginxArgs 2>&1 | Out-Host
& $nssm set $svc AppDirectory $nxWorkdir 2>&1 | Out-Null
& $nssm set $svc DisplayName "PaverOS Production Nginx" 2>&1 | Out-Null
& $nssm set $svc Description "PaverOS Nginx reverse proxy HTTPS/TLS :443 to backend :8012 + frontend estatico" 2>&1 | Out-Null
& $nssm set $svc AppStdout $logOut 2>&1 | Out-Null
& $nssm set $svc AppStderr $logErr 2>&1 | Out-Null
& $nssm set $svc AppRotateFiles 1 2>&1 | Out-Null
& $nssm set $svc AppRotateOnline 1 2>&1 | Out-Null
& $nssm set $svc AppRotateBytes 5242880 2>&1 | Out-Null
& $nssm set $svc AppStdoutCreationDisposition 4 2>&1 | Out-Null
& $nssm set $svc AppStderrCreationDisposition 4 2>&1 | Out-Null
& $nssm set $svc Start SERVICE_AUTO_START 2>&1 | Out-Null
& $nssm set $svc AppExit Default Restart 2>&1 | Out-Null
& $nssm set $svc AppRestartDelay 5000 2>&1 | Out-Null
& $nssm set $svc AppThrottle 10000 2>&1 | Out-Null
Write-Host "[OK] PaverOS-Nginx configurado en NSSM." -ForegroundColor Green

# Arrancar (aislar de $ErrorActionPreference = Stop)
Write-Host "[INFO] Arrancando PaverOS-Nginx..." -ForegroundColor Gray
$prevEAP2 = $ErrorActionPreference
$ErrorActionPreference = "Continue"
& $nssm start $svc 2>&1 | Out-Host
$ErrorActionPreference = $prevEAP2
# nssm start devuelve PENDING como stderr cuando el servicio aun arranca - no es error.
Start-Sleep -Seconds 3

# Polling 30s hasta Running
$start = Get-Date
do {
    Start-Sleep -Seconds 2
    $svc = Get-Service PaverOS-Nginx -ErrorAction SilentlyContinue
} until ($svc -and $svc.Status -eq "Running" -or ((Get-Date) - $start).TotalSeconds -gt 30)

if ($svc.Status -ne "Running") {
    Write-Host "[ERROR] PaverOS-Nginx no llego a Running tras 30s. Logs:" -ForegroundColor Red
    if (Test-Path 'F:\PaverOS\GrupoPaver\logs\nginx-service.log') { Get-Content 'F:\PaverOS\GrupoPaver\logs\nginx-service.log' -Tail 10 }
    if (Test-Path 'F:\PaverOS\GrupoPaver\logs\nginx\error.log') { Write-Host '--- nginx error.log ---'; Get-Content 'F:\PaverOS\GrupoPaver\logs\nginx\error.log' -Tail 10 }
    exit 1
}
Write-Host "[OK] PaverOS-Nginx = Running." -ForegroundColor Green

# ---- PASO 5. TASK SCHEDULER WATCHDOG --------------------------------------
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
schtasks /Run /TN "PaverOS-Watchdog" | Out-Null
Write-Host "[OK] PaverOS-Watchdog registrado y arrancado." -ForegroundColor Green

# ---- PASO 6. SMOKE FINAL --------------------------------------------------
Step 6 "Smoke checks finales"

# Bypass TLS validation (cert autofirmado)
try {
    Add-Type @"
using System.Net;
using System.Security.Cryptography.X509Certificates;
public class TrustAllCerts2 : ICertificatePolicy {
    public bool CheckValidationResult(ServicePoint sp, X509Certificate cert, WebRequest req, int problem) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllCerts2
} catch { }

try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -UseBasicParsing -TimeoutSec 5
    Write-Host ("[OK]  Backend  http://127.0.0.1:8012/health = " + $r.StatusCode) -ForegroundColor Green
} catch {
    Write-Host "[FAIL] Backend /health no responde." -ForegroundColor Red
}

try {
    $r = Invoke-WebRequest -Uri "https://localhost/" -UseBasicParsing -TimeoutSec 5
    Write-Host ("[OK]  Nginx    https://localhost/ = " + $r.StatusCode + " (len=" + $r.RawContentLength + ")") -ForegroundColor Green
} catch {
    Write-Host ("[FAIL] Nginx HTTPS: " + $_.Exception.Message.Split([Environment]::NewLine)[0]) -ForegroundColor Red
}

$lan = (Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Dhcp -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
if ($lan) {
    try {
        $r = Invoke-WebRequest -Uri ("https://" + $lan + "/") -UseBasicParsing -TimeoutSec 5
        Write-Host ("[OK]  Nginx LAN  https://" + $lan + "/ = " + $r.StatusCode) -ForegroundColor Green
    } catch {
        Write-Host ("[FAIL] Nginx LAN https://" + $lan + ": " + $_.Exception.Message.Split([Environment]::NewLine)[0]) -ForegroundColor Red
    }
}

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
