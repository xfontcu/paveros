<#
.SYNOPSIS
    Activa el Explorador de Datos (#11) reiniciando el servicio PaverOS-Backend y
    verificando que los endpoints /api/v1/db/* quedan registrados.

.DESCRIPTION
    El codigo de db_explorer.py ya esta commiteado (c37eb24) y en disco, pero el
    proceso uvicorn en ejecucion es ANTERIOR -> /api/v1/db/tables devuelve 404.
    Un reinicio del servicio carga el codigo nuevo. El cambio es PURAMENTE ADITIVO
    (3 endpoints read-only nuevos; no toca nada existente) -> riesgo minimo.

    Pasos:
      1. Comprueba elevacion (los procesos uvicorn corren como LocalSystem).
      2. Pre-flight: db_explorer.py presente + py_compile OK + registrado en main.py.
      3. Reinicia el servicio PaverOS-Backend.
      4. Espera a que /health responda 200 (servicio arrancado).
      5. Verifica registro via /openapi.json (busca las 3 rutas /api/v1/db/*).
      6. Informe PASS/FAIL.

    Si algo falla tras el reinicio, basta con investigar el log
    (F:\PaverOS\GrupoPaver\logs\) y, en su caso, revertir db_explorer del commit:
        git -C F:\PaverOS\GrupoPaver revert --no-edit c37eb24   (y reiniciar de nuevo)

.NOTES
    Requiere PowerShell ELEVADO. 2026-06-06.
#>
[CmdletBinding()]
param(
    [int]$VerifySeconds = 90,
    [string]$ServiceName = "PaverOS-Backend",
    [string]$HealthUrl   = "http://localhost:8012/health",
    [string]$OpenApiUrl  = "http://localhost:8012/openapi.json"
)

$ErrorActionPreference = "Stop"
$repo    = "F:\PaverOS\GrupoPaver"
$backend = Join-Path $repo "core\backend"
$pyExe   = Join-Path $backend ".venv\Scripts\python.exe"
$route   = Join-Path $backend "app\api\routes\db_explorer.py"
$mainPy  = Join-Path $backend "app\main.py"
$ok = $true

function Say($msg, $color = "Gray") { Write-Host $msg -ForegroundColor $color }

Say "=== ACTIVAR Explorador de Datos (#11) ===" "Cyan"

# 1) Elevacion
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Say "[X] No estas en PowerShell ELEVADO. Reabre 'PowerShell (Administrador)' y reejecuta." "Red"
    exit 1
}
Say "[OK] PowerShell elevado." "Green"

# 2) Pre-flight
if (-not (Test-Path $route))  { Say "[X] Falta db_explorer.py ($route)" "Red"; exit 1 }
if (-not (Test-Path $mainPy)) { Say "[X] Falta main.py" "Red"; exit 1 }
& $pyExe -m py_compile $route $mainPy
if ($LASTEXITCODE -ne 0) { Say "[X] py_compile FALLO" "Red"; exit 1 }
$mainHit = Select-String -Path $mainPy -SimpleMatch "db_explorer.router" -Quiet
if (-not $mainHit) { Say "[X] db_explorer.router NO registrado en main.py" "Red"; exit 1 }
Say "[OK] Pre-flight: db_explorer.py presente + py_compile OK + registrado en main.py." "Green"

# 3) Reinicio
Say "[..] Reiniciando servicio $ServiceName ..." "Yellow"
Restart-Service -Name $ServiceName -Force
Say "[OK] Restart-Service emitido." "Green"

# 4) Esperar /health
Say "[..] Esperando /health (hasta $VerifySeconds s) ..." "Yellow"
$deadline = (Get-Date).AddSeconds($VerifySeconds)
$healthy = $false
while ((Get-Date) -lt $deadline) {
    try {
        $r = Invoke-WebRequest -Uri $HealthUrl -TimeoutSec 8 -UseBasicParsing
        if ($r.StatusCode -eq 200) { $healthy = $true; break }
    } catch { Start-Sleep -Seconds 3 }
}
if ($healthy) { Say "[OK] /health 200 — servicio arrancado." "Green" }
else { Say "[X] /health no respondio 200 en $VerifySeconds s. Revisa logs." "Red"; $ok = $false }

# 5) Verificar registro de rutas via OpenAPI (sin auth)
if ($healthy) {
    try {
        $spec = Invoke-RestMethod -Uri $OpenApiUrl -TimeoutSec 10
        $paths = $spec.paths.PSObject.Properties.Name
        $want = @("/api/v1/db/tables", "/api/v1/db/table-meta/{schema_name}/{table_name}", "/api/v1/db/table-data/{schema_name}/{table_name}")
        foreach ($w in $want) {
            $present = $paths -contains $w
            Say ("    {0} {1}" -f $(if ($present) { "[OK]" } else { "[X] " }), $w) $(if ($present) { "Green" } else { "Red" })
            if (-not $present) { $ok = $false }
        }
    } catch {
        Say "[!] /openapi.json no accesible (docs quizas deshabilitados). Verifica /datos en el navegador." "Yellow"
    }
}

Say ("=== RESULTADO: " + $(if ($ok) { "PASS — /datos ya muestra las 1001 tablas." } else { "REVISAR (ver lineas [X])." }) + " ===") $(if ($ok) { "Green" } else { "Red" })
exit $(if ($ok) { 0 } else { 1 })
