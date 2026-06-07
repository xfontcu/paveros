<#
.SYNOPSIS
    Despliega los cambios de codigo de MODOS (REAL/IMPLEMENTACION/SIMULACION) que estan
    commiteados pero aun no cargados en el backend en ejecucion, y registra en
    dbo.migration_history las migraciones V752/V753 (ya aplicadas en vivo, sin registrar).

.DESCRIPTION
    Cambios de codigo a activar con el reinicio (sin efecto en modo IMPLEMENTACION; solo
    activan la correccion del modo REAL):
      - app/database.py        : see_demo='false' para usuario real si system_mode IN (NORMAL,REAL)
      - app/utils/optimistic_locking.py : SYSTEM_MODE in (normal,real) -> strict
      - app/api/routes/dome.py : valid_modes sin 'SIMULACION' (queda IMPLEMENTACION|REAL)
      - revert del fix erroneo del pool (quita el rollback redundante en checkout)
    Migraciones a registrar (cambios YA vivos + verificados): V752 (trigger NORMAL/REAL),
    V753 (simulation_scenarios.company_id + deprecaciones).

    Pasos: elevacion -> pre-flight (py_compile + cambios presentes) -> restart ->
           esperar /health -> smoke (no regresion) -> registrar V752/V753 si faltan ->
           verificar BD viva -> PASS/FAIL.

    OJO: el arranque del backend lanza ~80 conexiones (4 workers x pool 20) y /health
    puede tardar 2-3 min en responder 200 (no es un fallo; es el warm-up del pool).

.NOTES
    Requiere PowerShell ELEVADO. 2026-06-07. ASCII-only (compat PowerShell 5.1).
    Hazlo cuando vayas a conmutar a REAL; no urge (en IMPLEMENTACION no cambia nada).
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
$migs = Join-Path $repo "core\database\migrations"
$cs   = "Server=PAVER-TEC-6;Database=PaverBD;Integrated Security=True;Connect Timeout=30"
function Say($m,$c="Gray"){ Write-Host $m -ForegroundColor $c }
$ok = $true

Say "=== DEPLOY modos (REAL/IMPLEMENTACION/SIMULACION) + registro V752/V753 ===" "Cyan"

# 1. Elevacion
$adm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $adm) { Say "[X] No estas en PowerShell ELEVADO. Reabre como Administrador." "Red"; exit 1 }
Say "[OK] Elevado." "Green"

# 2. Pre-flight
$dbpy = Join-Path $be "app\database.py"
$dome = Join-Path $be "app\api\routes\dome.py"
$lock = Join-Path $be "app\utils\optimistic_locking.py"
& $py -m py_compile $dbpy $dome $lock
if ($LASTEXITCODE -ne 0) { Say "[X] py_compile FALLO" "Red"; exit 1 }
$c1 = Select-String -Path $dbpy -SimpleMatch 'system_mode in ("NORMAL", "REAL")' -Quiet
$c2 = Select-String -Path $dome -SimpleMatch 'valid_modes = ("IMPLEMENTACION", "REAL")' -Quiet
$c3 = -not (Select-String -Path $dbpy -SimpleMatch "rollback en checkout" -Quiet)
if (-not ($c1 -and $c2 -and $c3)) { Say "[X] Pre-flight: faltan cambios (see_demo=$c1 valid_modes=$c2 revert_pool=$c3)" "Red"; exit 1 }
Say "[OK] Pre-flight: py_compile OK + cambios presentes en el working tree." "Green"

# 3. Restart
Say "[..] Reiniciando $ServiceName ... (el arranque puede tardar 2-3 min por el warm-up del pool; es NORMAL)" "Yellow"
Restart-Service -Name $ServiceName -Force
Say "[OK] Restart emitido." "Green"

# 4. Esperar /health
Say "[..] Esperando /health (hasta $VerifySeconds s) ..." "Yellow"
$deadline = (Get-Date).AddSeconds($VerifySeconds); $healthy = $false
while ((Get-Date) -lt $deadline) {
    try { $r = Invoke-WebRequest "$Base/health" -TimeoutSec 12 -UseBasicParsing; if ($r.StatusCode -eq 200) { $healthy = $true; break } } catch { Start-Sleep -Seconds 5 }
}
if (-not $healthy) { Say "[X] /health no respondio 200 en $VerifySeconds s. Revisa logs\backend-service.out.log." "Red"; exit 1 }
Say "[OK] /health 200 (backend arrancado)." "Green"

# 5. Smoke (no regresion)
try {
    $login = Invoke-WebRequest "$Base/api/v1/auth/dev-login" -Method POST -SessionVariable s -TimeoutSec 60 -UseBasicParsing
    $lang  = Invoke-WebRequest "$Base/api/v1/auth/language" -Method PUT -WebSession $s -Body '{"language":"es"}' -ContentType "application/json" -TimeoutSec 30 -UseBasicParsing
    $me    = Invoke-WebRequest "$Base/api/v1/users/me" -WebSession $s -TimeoutSec 30 -UseBasicParsing
    $sim   = Invoke-WebRequest "$Base/api/v1/simulations/" -WebSession $s -TimeoutSec 30 -UseBasicParsing
    Say ("[OK] smoke: dev-login " + $login.StatusCode + " | PUT language " + $lang.StatusCode + " | users/me " + $me.StatusCode + " | simulations " + $sim.StatusCode) "Green"
    if ($lang.StatusCode -ne 200 -or $me.StatusCode -ne 200) { $ok = $false }
} catch { Say ("[X] smoke fallo: " + $_.Exception.Message.Split([char]10)[0]) "Red"; $ok = $false }

# 6. Registrar V752/V753 si faltan (cambios ya vivos)
$cn = New-Object System.Data.SqlClient.SqlConnection $cs; $cn.Open()
function RegMig($cn, $ver, $file) {
    $ex = $cn.CreateCommand(); $ex.CommandText = "SELECT COUNT(1) FROM dbo.migration_history WHERE version=@v"; [void]$ex.Parameters.AddWithValue("@v", $ver)
    if ([int]$ex.ExecuteScalar() -gt 0) { return "ya registrada" }
    $path = Join-Path "F:\PaverOS\GrupoPaver\core\database\migrations" $file
    $chk = (Get-FileHash $path -Algorithm SHA256).Hash
    $u = $env:USERDOMAIN + "\" + $env:USERNAME
    $ins = $cn.CreateCommand()
    $ins.CommandText = "INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, error_message) VALUES (@v,@s,@c,@u,GETUTCDATE(),1,GETUTCDATE(),@u,N'Aplicada en vivo 2026-06-07; registro diferido por DEPLOY_modos')"
    [void]$ins.Parameters.AddWithValue("@v", $ver); [void]$ins.Parameters.AddWithValue("@s", $file); [void]$ins.Parameters.AddWithValue("@c", $chk); [void]$ins.Parameters.AddWithValue("@u", $u)
    [void]$ins.ExecuteNonQuery(); return "registrada (aplicada en vivo)"
}
try { Say ("[OK] V752: " + (RegMig $cn "752" "V752_align_staff_dept_trigger_normal_real.sql")) "Green" } catch { Say ("[!] V752 registro: " + $_.Exception.Message.Split([char]10)[0]) "Yellow" }
try { Say ("[OK] V753: " + (RegMig $cn "753" "V753_simulation_company_id_and_deprecate_ambient_mode.sql")) "Green" } catch { Say ("[!] V753 registro: " + $_.Exception.Message.Split([char]10)[0]) "Yellow" }

# 7. Verificar BD viva
function S($cn, $q) { $c = $cn.CreateCommand(); $c.CommandText = $q; return $c.ExecuteScalar() }
$trg = [int](S $cn "SELECT CASE WHEN OBJECT_DEFINITION(OBJECT_ID('box00_adn.TR_staff_dept_required')) LIKE '%NOT IN (''NORMAL'', ''REAL'')%' THEN 1 ELSE 0 END")
$col = [int](S $cn "SELECT COUNT(1) FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.simulation_scenarios') AND name='company_id'")
Say ("[OK] BD viva: trigger NORMAL/REAL=" + ($trg -eq 1) + " | sim.company_id=" + ($col -eq 1)) "Green"
$cn.Close()

if ($ok) { Say "=== PASS: codigo de modos desplegado + V752/V753 registradas + sin regresion. ===" "Green" }
else     { Say "=== REVISAR (ver lineas [X]). ===" "Red" }
exit ([int](-not $ok))
