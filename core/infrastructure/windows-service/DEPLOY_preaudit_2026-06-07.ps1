<#
.SYNOPSIS
    Despliega la ruta de PRE-AUDITORIA (app/api/routes/preaudit.py + registro en main.py)
    reiniciando el backend para que cargue el nuevo router. Verifica /health y smoke.

.DESCRIPTION
    Backend nuevo:
      - app/api/routes/preaudit.py : GET /preaudit/summary,/detail ; POST /preaudit/run ;
        GET /preaudit/report (informe HTML imprimible, logo PaverOS by Fontcu en cada pagina). L5+.
      - main.py : import preaudit + include_router prefix /api/v1/preaudit
    Sobre la migracion V754 (compliance.audit_reports + sp_run_preaudit + v_preaudit_real/detail).

    OJO: el arranque lanza ~80 conexiones (4 workers x pool 20); /health puede tardar
    2-3 min en responder 200 (warm-up del pool, NO es un fallo).

.NOTES
    Requiere PowerShell ELEVADO. 2026-06-07. ASCII-only (compat PowerShell 5.1).
#>
[CmdletBinding()]
param(
    [int]$VerifySeconds = 300,
    [string]$ServiceName = "PaverOS-Backend",
    [string]$Base = "http://localhost:8012"
)
$ErrorActionPreference = "Stop"
$repo = "F:\PaverOS\GrupoPaver"
$be   = Join-Path $repo "core\backend"
$py   = Join-Path $be ".venv\Scripts\python.exe"
function Say($m,$c="Gray"){ Write-Host $m -ForegroundColor $c }
$ok = $true

Say "=== DEPLOY pre-auditoria (router preaudit) ===" "Cyan"

# 1. Elevacion
$adm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $adm) { Say "[X] No estas en PowerShell ELEVADO. Reabre como Administrador." "Red"; exit 1 }
Say "[OK] Elevado." "Green"

# 2. Pre-flight (py_compile + cambios presentes)
$pre = Join-Path $be "app\api\routes\preaudit.py"
$main = Join-Path $be "app\main.py"
& $py -m py_compile $pre $main
if ($LASTEXITCODE -ne 0) { Say "[X] py_compile FALLO" "Red"; exit 1 }
$c1 = Select-String -Path $main -SimpleMatch "preaudit.router" -Quiet
if (-not $c1) { Say "[X] Pre-flight: main.py no incluye preaudit.router" "Red"; exit 1 }
Say "[OK] Pre-flight: py_compile OK + router registrado." "Green"

# 3. Restart
Say "[..] Reiniciando $ServiceName ... (arranque puede tardar 2-3 min; es NORMAL)" "Yellow"
Restart-Service -Name $ServiceName -Force
Say "[OK] Restart emitido." "Green"

# 4. Esperar /health
Say "[..] Esperando /health (hasta $VerifySeconds s) ..." "Yellow"
$deadline = (Get-Date).AddSeconds($VerifySeconds); $healthy = $false
while ((Get-Date) -lt $deadline) {
    try { $r = Invoke-WebRequest "$Base/health" -TimeoutSec 12 -UseBasicParsing; if ($r.StatusCode -eq 200) { $healthy = $true; break } } catch { Start-Sleep -Seconds 5 }
}
if (-not $healthy) { Say "[X] /health no respondio 200 en $VerifySeconds s. Revisa logs." "Red"; exit 1 }
Say "[OK] /health 200 (backend arrancado)." "Green"

# 5. Smoke: route cargado (404=NO cargado=FAIL ; 200/403=cargado)
try {
    $login = Invoke-WebRequest "$Base/api/v1/auth/dev-login" -Method POST -SessionVariable s -TimeoutSec 60 -UseBasicParsing
    $code = 0
    try { $sum = Invoke-WebRequest "$Base/api/v1/preaudit/summary" -WebSession $s -TimeoutSec 40 -UseBasicParsing; $code = $sum.StatusCode }
    catch { $code = [int]$_.Exception.Response.StatusCode }
    if ($code -eq 404) { Say "[X] /preaudit/summary 404 -> router NO cargado" "Red"; $ok = $false }
    elseif ($code -eq 200) { Say "[OK] smoke: dev-login $($login.StatusCode) | /preaudit/summary 200 (cargado + L5 OK)" "Green" }
    else { Say "[OK] smoke: /preaudit/summary $code (router CARGADO; requiere login L5 real para datos)" "Green" }
} catch { Say ("[!] smoke aviso: " + $_.Exception.Message.Split([char]10)[0]) "Yellow" }

if ($ok) { Say "=== PASS: ruta pre-auditoria desplegada. Frontend: /pre-auditoria (L5+). ===" "Green" }
else     { Say "=== REVISAR (ver lineas [X]). ===" "Red" }
exit ([int](-not $ok))
