# ==============================================================================
# 2026-06-05_oleada2_iatf_high_apply.ps1
# Oleada 2 IATF HIGH - Aplicar migraciones V740-V744 y verificar resultados.
# Autor: Sonnet-B (Oleada 2, 2026-06-05)
# Ejecutar como: Director xfontcuberta (Windows Auth, no Admin requerido para sqlcmd)
#
# Pasos:
#   1. Baseline sp_check_all_invariants (guardar estado pre)
#   2. Aplicar V740-V744 con TRY/CATCH individual
#   3. Re-ejecutar sp_check_all_invariants
#   4. Delta PASS/FAIL y verificar las 7 INV antes con violations=-1
#   5. Test jobs AI: sp_start_job + verificar sysjobhistory
#
# ENCODING: ASCII puro (sin tildes ni caracteres especiales en codigo)
# Norma: Claude prepara, Director ejecuta. NO tocar produccion sin revision.
# ==============================================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# --- CONFIGURACION ---
$SqlInstance  = "localhost"
$Database     = "PaverBD"
$MigPath      = "F:\PaverOS\GrupoPaver\core\database\migrations"
$LogFile      = "F:\PaverOS\GrupoPaver\Manteniment\2026-06-05_oleada2_apply.log"

$Migrations = @(
    "V740_fix_7_invariants_sql_roto.sql",
    "V741_fix_sp_check_all_invariants_violations_neg.sql",
    "V742_fix_ai_stuck_reset_jobs_set_options.sql",
    "V743_inv_doc_100_action_plan.sql",
    "V744_reactivate_dome_sec_ddl_audit.sql"
)

$InvFix7 = @(
    "INV-INTERCHANGE-GROUP-MIN-2-MEMBERS",
    "INV-CSR-MANDATORY-COMPLIANCE",
    "INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT",
    "INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT",
    "INV-ENG-OEM-ACCESS-LOG-PRESENT",
    "INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT",
    "INV-COMP-SHARED-OK"
)

$JobsAi = @(
    "PaverBD_AI_Embedding_Stuck_Reset",
    "PaverBD_AI_Predictions_Stuck_Reset"
)

# --- FUNCIONES ---
function Write-Log {
    param([string]$Msg, [string]$Level = "INFO")
    $ts  = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $line = "[$ts] [$Level] $Msg"
    Write-Host $line
    Add-Content -Path $LogFile -Value $line -Encoding ASCII
}

function Invoke-Sqlcmd2 {
    param([string]$Query, [string]$Db = $Database)
    $result = sqlcmd -S $SqlInstance -E -d $Db -Q $Query -h -1 -W 2>&1
    return $result
}

function Invoke-SqlFile {
    param([string]$FilePath)
    $result = sqlcmd -S $SqlInstance -E -d $Database -i $FilePath 2>&1
    return $result
}

# --- INICIO ---
Write-Log "=== OLEADA 2 IATF HIGH: inicio ==="
Write-Log "Instancia: $SqlInstance | BD: $Database"

# Verificar version maxima antes de aplicar
$maxVer = Invoke-Sqlcmd2 "SELECT MAX(TRY_CAST(REPLACE(version,'V','') AS INT)) FROM dbo.migration_history;"
Write-Log "Version MAX actual en migration_history: $($maxVer -join '')"
if ($maxVer -notmatch "724") {
    Write-Log "ADVERTENCIA: Se esperaba MAX=724. Revisar antes de continuar." "WARN"
}

# ==============================================================================
# PASO 1: Baseline invariantes
# ==============================================================================
Write-Log "--- PASO 1: Baseline sp_check_all_invariants ---"

Invoke-Sqlcmd2 "EXEC dbo.sp_check_all_invariants @verbose=0, @persist=1;" | Out-Null

$baselineQ = @"
SELECT TOP 7 invariant_code, passed, violations_count, sample_violation
FROM dbo.invariant_check_results
WHERE invariant_code IN (
    'INV-INTERCHANGE-GROUP-MIN-2-MEMBERS',
    'INV-CSR-MANDATORY-COMPLIANCE',
    'INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT',
    'INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT',
    'INV-ENG-OEM-ACCESS-LOG-PRESENT',
    'INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT',
    'INV-COMP-SHARED-OK'
)
AND check_at = (SELECT MAX(check_at) FROM dbo.invariant_check_results)
ORDER BY invariant_code;
"@

$baselineRaw = Invoke-Sqlcmd2 $baselineQ
Write-Log "Baseline 7 INV objetivo:"
$baselineRaw | ForEach-Object { Write-Log "  $_" }

$totalBaseQ = "SELECT SUM(CAST(passed AS INT)) AS n_pass, COUNT(*) AS n_total FROM dbo.invariant_check_results WHERE check_at=(SELECT MAX(check_at) FROM dbo.invariant_check_results);"
$totalBase = Invoke-Sqlcmd2 $totalBaseQ
Write-Log "Baseline total: $($totalBase -join ' ')"

# ==============================================================================
# PASO 2: Aplicar migraciones V740-V744
# ==============================================================================
Write-Log "--- PASO 2: Aplicar migraciones ---"

$AppliedOk  = @()
$AppliedErr = @()

foreach ($mig in $Migrations) {
    $fp = Join-Path $MigPath $mig
    if (-not (Test-Path $fp)) {
        Write-Log "FALTA fichero: $fp" "ERROR"
        $AppliedErr += $mig
        continue
    }

    Write-Log "Aplicando $mig ..."
    try {
        $out = Invoke-SqlFile $fp
        $hasError = $out | Where-Object { $_ -match "FAIL|Error|Msg \d+|Level \d+" }
        if ($hasError) {
            Write-Log "  RESULTADO: posible error en $mig" "WARN"
            $out | ForEach-Object { Write-Log "  > $_" "WARN" }
            $AppliedErr += $mig
        } else {
            Write-Log "  RESULTADO: $mig OK"
            $out | ForEach-Object { if ($_ -match "OK|aplicada|creada|actualizado") { Write-Log "  > $_" } }
            $AppliedOk += $mig
        }
    } catch {
        Write-Log "  EXCEPCION aplicando $mig : $_" "ERROR"
        $AppliedErr += $mig
    }
}

Write-Log "Migraciones OK:  $($AppliedOk.Count)/$($Migrations.Count)"
Write-Log "Migraciones ERR: $($AppliedErr.Count)/$($Migrations.Count)"
if ($AppliedErr.Count -gt 0) {
    Write-Log "Migraciones con error: $($AppliedErr -join ', ')" "ERROR"
    Write-Log "ATENCION: revisar errores antes de continuar." "WARN"
}

# ==============================================================================
# PASO 3: Re-ejecutar sp_check_all_invariants
# ==============================================================================
Write-Log "--- PASO 3: sp_check_all_invariants post-aplicacion ---"

Invoke-Sqlcmd2 "EXEC dbo.sp_check_all_invariants @verbose=0, @persist=1;" | Out-Null

$postRaw = Invoke-Sqlcmd2 $baselineQ
Write-Log "Post 7 INV objetivo:"
$postRaw | ForEach-Object { Write-Log "  $_" }

$totalPost = Invoke-Sqlcmd2 $totalBaseQ
Write-Log "Post total: $($totalPost -join ' ')"

# ==============================================================================
# PASO 4: Delta y verificacion violations >= 0
# ==============================================================================
Write-Log "--- PASO 4: Verificar que las 7 INV tienen violations >= 0 ---"

$checkNegQ = @"
SELECT invariant_code, violations_count, sample_violation
FROM dbo.invariant_check_results
WHERE invariant_code IN (
    'INV-INTERCHANGE-GROUP-MIN-2-MEMBERS',
    'INV-CSR-MANDATORY-COMPLIANCE',
    'INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT',
    'INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT',
    'INV-ENG-OEM-ACCESS-LOG-PRESENT',
    'INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT',
    'INV-COMP-SHARED-OK'
)
AND check_at = (SELECT MAX(check_at) FROM dbo.invariant_check_results)
AND (violations_count IS NULL OR violations_count < 0)
ORDER BY invariant_code;
"@

$negRemaining = Invoke-Sqlcmd2 $checkNegQ
$negLines = $negRemaining | Where-Object { $_ -match "\S" -and $_ -notmatch "^\(" }

if ($negLines) {
    Write-Log "FAIL: todavia hay INV con violations < 0 o NULL despues de V740+V741:" "ERROR"
    $negLines | ForEach-Object { Write-Log "  $_" "ERROR" }
} else {
    Write-Log "PASS: todas las 7 INV objetivo tienen violations >= 0."
}

# Verificar sample_violation = 'EXEC ERROR' (query aun rota tras V740)
$execErrQ = @"
SELECT invariant_code, violations_count, LEFT(sample_violation,100) AS sample
FROM dbo.invariant_check_results
WHERE invariant_code IN (
    'INV-INTERCHANGE-GROUP-MIN-2-MEMBERS',
    'INV-CSR-MANDATORY-COMPLIANCE',
    'INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT',
    'INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT',
    'INV-ENG-OEM-ACCESS-LOG-PRESENT',
    'INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT',
    'INV-COMP-SHARED-OK'
)
AND check_at = (SELECT MAX(check_at) FROM dbo.invariant_check_results)
AND sample_violation LIKE 'EXEC ERROR%'
ORDER BY invariant_code;
"@

$execErrRows = Invoke-Sqlcmd2 $execErrQ
$execErrLines = $execErrRows | Where-Object { $_ -match "\S" -and $_ -notmatch "^\(" }
if ($execErrLines) {
    Write-Log "WARN: INV con EXEC ERROR en sample (query posiblemente aun rota):" "WARN"
    $execErrLines | ForEach-Object { Write-Log "  $_" "WARN" }
} else {
    Write-Log "PASS: ninguna de las 7 INV reporta EXEC ERROR - queries funcionando."
}

# ==============================================================================
# PASO 5: Test jobs AI
# ==============================================================================
Write-Log "--- PASO 5: Test jobs AI (start + verificar resultado) ---"

foreach ($jobName in $JobsAi) {
    Write-Log "Iniciando job: $jobName ..."
    try {
        Invoke-Sqlcmd2 "EXEC msdb.dbo.sp_start_job N'$jobName';" "msdb" | Out-Null
        Write-Log "  Job $jobName iniciado. Esperando 30s para resultado..."
        Start-Sleep -Seconds 30

        $histQ = @"
SELECT TOP 1 h.run_status, h.message
FROM msdb.dbo.sysjobs j
JOIN msdb.dbo.sysjobhistory h ON h.job_id = j.job_id
WHERE j.name = N'$jobName'
  AND h.step_id = 1
ORDER BY h.instance_id DESC;
"@
        $histResult = Invoke-Sqlcmd2 $histQ "msdb"
        $histLines = $histResult | Where-Object { $_ -match "\S" -and $_ -notmatch "^\(" }

        if ($histLines -match "^1 ") {
            Write-Log "  PASS: $jobName ultimo step1 = SUCCESS"
        } elseif ($histLines -match "^0 ") {
            Write-Log "  FAIL: $jobName ultimo step1 = FAILED. Detalle: $histLines" "ERROR"
        } else {
            Write-Log "  INFO: $jobName historial: $($histLines -join ' | ')"
        }
    } catch {
        Write-Log "  ERROR iniciando job $jobName : $_" "ERROR"
    }
}

# ==============================================================================
# RESUMEN FINAL
# ==============================================================================
Write-Log "=== RESUMEN FINAL OLEADA 2 ==="
Write-Log "Migraciones aplicadas OK : $($AppliedOk -join ', ')"
if ($AppliedErr.Count -gt 0) {
    Write-Log "Migraciones con ERROR   : $($AppliedErr -join ', ')" "ERROR"
}

$maxVerPost = Invoke-Sqlcmd2 "SELECT MAX(TRY_CAST(REPLACE(version,'V','') AS INT)) FROM dbo.migration_history;"
Write-Log "Version MAX post-aplicacion: $($maxVerPost -join '')"

Write-Log "Log guardado en: $LogFile"
Write-Log "=== FIN OLEADA 2 ==="
