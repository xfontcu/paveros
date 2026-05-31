# apply_bd_perfecta.ps1 — Helper Director apply V598-V609 secuencial
#
# Director 2026-05-31 directiva BD perfecta.
# Reduce runbook 90min a 1 comando.
#
# Uso:
#   pwsh -File backend/scripts/maintenance/apply_bd_perfecta.ps1 -ConfirmApply
#   (sin -ConfirmApply hace dry-run sin tocar BD)
#
# Pre-requisitos:
#   - Director presente físicamente (única autoridad apply BD)
#   - sqlcmd instalado (ODBC Driver 17+)
#   - Python 3.11 con pyodbc + pyyaml
#
# Output:
#   audits/<date>-apply-bd-perfecta-log.txt
#   audits/<date>-verify-all-invariants.json + sha256
#   audits/<date>-bd-performance-audit.json + sha256

[CmdletBinding()]
param(
    [switch]$ConfirmApply,
    [string]$Server = "localhost",
    [string]$Database = "PaverBD"
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = "F:\PaverOS"
$Date = Get-Date -Format "yyyy-MM-dd"
$LogPath = "$ProjectRoot\audits\$Date-apply-bd-perfecta-log.txt"

function Log {
    param([string]$msg)
    $line = "$(Get-Date -Format 'HH:mm:ss')  $msg"
    Write-Host $line
    Add-Content -Path $LogPath -Value $line
}

# Header
"" | Out-File $LogPath -Force
Log "===================================================="
Log "apply_bd_perfecta.ps1 — Director Xavier Fontcuberta"
Log "Mode: $(if ($ConfirmApply) { 'APPLY' } else { 'DRY-RUN' })"
Log "Server: $Server / Database: $Database"
Log "===================================================="

# Migraciones en orden estricto V598-V609
$Migrations = @(
    "V598_analytics_views_invariants.sql",
    "V599_dies_stamping_material_fk.sql",
    "V600_material_coating_compatibility_matrix.sql",
    "V601_federated_iocs_schema_stub.sql",
    "V602_cosign_drills_schema.sql",
    "V603_mesh_topology_telemetry_schema.sql",
    "V604_indexes_optimization.sql",
    "V605_sidebar_items_enjambre_metrics.sql",
    # 2026-05-31 sesión cierre — Manual MDCT v6.4 + attachments + suppliers + ref Páver
    "V606_master_mdct_component_types.sql",         # tabla maestra tipos MDCT v6.4
    "V607_die_component_attachments.sql",           # plano + VISI + STEP por componente
    "V608_seed_visi_normalized_suppliers.sql",      # 33 proveedores VISI + Fibro
    "V609_paver_internal_code_normalized.sql"       # ref interna Páver PAV-N-NNNNNN
)

# === Pre-flight ===
Log ""
Log "--- PRE-FLIGHT ---"

# Verificar archivos existen
foreach ($mig in $Migrations) {
    $path = Join-Path "$ProjectRoot\database\migrations" $mig
    if (-not (Test-Path $path)) {
        Log "[FAIL] Migration file missing: $path"
        exit 1
    }
    Log "[OK] $mig"
}

# === Verify pre-apply (sintaxis SQL sin tocar BD) ===
Log ""
Log "--- VERIFY PRE-APPLY (sintaxis SQL) ---"
Push-Location "$ProjectRoot\backend"
try {
    $preApplyExit = 1
    & python scripts\maintenance\verify_pre_apply_migrations.py 2>&1 | ForEach-Object {
        Log $_
    }
    $preApplyExit = $LASTEXITCODE
} finally {
    Pop-Location
}

if ($preApplyExit -ne 0) {
    Log "[FAIL] Pre-apply verification falló (issues detectados). ABORT."
    exit 1
}
Log "[OK] Pre-apply verification: READY_TO_APPLY"

if (-not $ConfirmApply) {
    Log ""
    Log "DRY-RUN: archivos validados + pre-apply OK."
    Log "Usar -ConfirmApply para ejecutar apply real."
    Log "Estimación apply: ~30 min."
    exit 0
}

# === Backup ===
Log ""
Log "--- BACKUP PRE-CAMBIO ---"
$BackupFile = "$ProjectRoot\database\backups\pre_V598_V609_$Date.bak"
$BackupQuery = @"
BACKUP DATABASE [$Database] TO DISK = '$BackupFile'
WITH FORMAT, INIT, COMPRESSION, STATS = 10
"@
try {
    sqlcmd -S $Server -d master -E -Q $BackupQuery -b 2>&1 | ForEach-Object { Log $_ }
    Log "[OK] Backup: $BackupFile"
} catch {
    Log "[FAIL] Backup falló: $_"
    exit 1
}

# === SHRINKFILE log (recupera ~19 GB) ===
Log ""
Log "--- SHRINKFILE log 20 GB → 1 GB ---"
try {
    sqlcmd -S $Server -d $Database -E -Q "DBCC SHRINKFILE (PaverBD_v27_log, 1024);" -b 2>&1 | ForEach-Object { Log $_ }
    Log "[OK] SHRINKFILE completado"
} catch {
    Log "[WARN] SHRINKFILE falló (no fatal): $_"
}

# === Apply secuencial V598-V609 ===
Log ""
Log "--- APPLY SECUENCIAL V598-V609 ---"
$ApplyFailed = $false
foreach ($mig in $Migrations) {
    $path = Join-Path "$ProjectRoot\database\migrations" $mig
    Log ""
    Log "[Applying] $mig"
    try {
        sqlcmd -S $Server -d $Database -E -i $path -b 2>&1 | ForEach-Object { Log $_ }
        Log "[OK] $mig applied"
    } catch {
        Log "[FAIL] ${mig}: $_"
        $ApplyFailed = $true
        break
    }
}

if ($ApplyFailed) {
    Log ""
    Log "*** APPLY ABORTED. Restore backup si necesario: $BackupFile"
    exit 1
}

# === Verify ===
Log ""
Log "--- VERIFY COMPREHENSIVE ---"

Push-Location "$ProjectRoot\backend"
try {
    Log "[Run] verify_all_invariants.py"
    & python scripts\invariants\verify_all_invariants.py 2>&1 | ForEach-Object { Log $_ }

    Log "[Run] audit_query_performance.py"
    & python scripts\invariants\audit_query_performance.py 2>&1 | ForEach-Object { Log $_ }

    Log "[Run] tests sesión subset"
    & python -m pytest tests\test_e2e_smoke_composite.py tests\test_analytics_workers.py tests\test_audit_scripts_db.py -q --tb=no 2>&1 | ForEach-Object { Log $_ }
} finally {
    Pop-Location
}

# === Summary ===
Log ""
Log "===================================================="
Log "APPLY BD PERFECTA COMPLETE"
Log "Files applied: $($Migrations.Count) migrations"
Log "Backup: $BackupFile"
Log "Verify reports: audits/$Date-verify-all-invariants.json + $Date-bd-performance-audit.json"
Log "Log: $LogPath"
Log "===================================================="
Log ""
Log "Director siguiente paso:"
Log "  1. Revisar verify_all_invariants verdict (esperado: healthy)"
Log "  2. Revisar audit_query_performance verdict"
Log "  3. Si todo OK → firmar BD PERFECTA + evidence pack"
Log "  4. Si degraded → investigar sección que falla + decisión continuar/rollback"

exit 0
