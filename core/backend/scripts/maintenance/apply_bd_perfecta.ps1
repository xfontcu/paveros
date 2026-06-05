# apply_bd_perfecta.ps1 — Helper Director apply V598-V654 secuencial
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

# Migraciones en orden estricto V598-V654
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
    "V609_paver_internal_code_normalized.sql",      # ref interna Páver PAV-N-NNNNNN

    # 2026-05-31 fixes post-apply
    "V610_fix_v606_v608_v609_post_apply.sql",       # category=calidad invariantes
    "V611_fix_seed_v606_v608.sql",                  # 20 tipos MDCT seed
    "V612_seed_suppliers_visi_final.sql",           # 33 suppliers VISI + Fibro (corrected)

    # 2026-05-31 Sprint Concilio TOP 10 — H1A quick wins (V613-V616)
    "V613_kpc_ctq_tolerances.sql",                  # IATF §8.3.3.3 KPC/CTQ
    "V614_safe_launch_status.sql",                  # IATF §8.3.4.4 safe launch gate
    "V615_supplier_lead_time_real.sql",             # Hadley-Whitin LT real
    "V616_dfmea_pfmea_action_priority.sql",         # AIAG-VDA PFMEA 2019

    # Sprint Concilio H1B — estructurales (V617-V621)
    "V617_kraljic_dual_sourcing.sql",               # Kraljic 1983 strategy
    "V618_failure_modes_iso14224.sql",              # ISO 14224 taxonomía
    "V619_intervention_type_lifecycle.sql",         # IATF §8.5.1 MP/MC ratio
    "V620_mtbf_mttr_oee_contribution.sql",          # MTBF/MTTR/OEE individual
    "V621_quality_component_measurements.sql",      # ISO 17025 §6.4 k=2

    # Sprint Concilio H2 Legal — REACH+3TG+CBAM (V622-V625)
    "V622_reach_svhc_declaration.sql",              # EC 1907/2006 Art.33 (45d)
    "V623_conflict_minerals_3tg.sql",               # EU 2017/821 Sn/Ta/W/Au
    "V624_cbam_carbon_border.sql",                  # EU 2023/956 vigor 2026
    "V625_country_origin_cn_code.sql",              # CN code + país origen

    # Sprint Concilio H2 IoT+PCF (V626-V630)
    "V626_iot_sensor_profiles.sql",                 # schema iot.* + 10 perfiles
    "V627_component_sensor_assignments_health.sql", # health_score per instancia
    "V628_iot_telemetry_ai_features.sql",           # telemetry_raw + ai.features
    "V629_pcf_cradle_to_gate.sql",                  # ISO 14067 PCF cradle-to-gate
    "V630_material_pcf_epd_library.sql",            # PCF defaults + EPD library

    # 2026-05-31 fix post-apply V615/V619 tablas base + V631
    "V631_create_missing_tables_for_v615_v619.sql", # component_supplier_alternatives + component_lifecycle_log

    # Sprint Concilio H3 — audit-ready 100% (V632-V637)
    "V632_ppap_die_component_link.sql",             # PPAP component-level
    "V633_control_plan_die_component_link.sql",     # control_plan_characteristic FK
    "V634_change_orders_dfmea_pfmea_bases.sql",     # ECR/ECN + dfmea/pfmea base
    "V635_msa_die_component_link.sql",              # MSA gauge R&R link
    "V636_interchangeability_groups.sql",           # Grupos N:N
    "V637_csr_customer_requirements.sql",           # CSR (VW/BMW/Stellantis/Ford/Toyota)
    "V638_fix_inv_v632_v633.sql",                   # Fix INV drift V632+V633

    # Sprint Cierre 100% HEALTHY (V639-V654)
    "V639_fix_safelaunch_inv_legacy_exempt.sql",    # legacy exempt safelaunch
    "V640_fix_is_demo_default_and_csr_rls.sql",     # is_demo + CSR RLS
    "V641_rls_block_predicate_audit_tables.sql",    # 7 BLOCK predicates
    "V643_fix_inv_query_drift.sql",                 # 3 INV drift (col/table real)
    "V644_fix_more_inv_drift.sql",                  # 26 INV drift (queries NULL)
    "V645_migration_history_fix.sql",               # history rows faltantes
    "V646_msdescription_inv_doc_100.sql",           # 37 MS_Description
    "V647_inv_audit_hash_chain_legacy_exempt.sql",  # 14 hashes legacy SOC2
    "V648_alter_company_id_not_null_4_tables.sql",  # ALTER NOT NULL 3 tablas
    "V649_fix_csr_requirements_alter_combined.sql", # CSR NOT NULL + FILTER+BLOCK
    "V650_close_all_inv_violations_100_percent.sql",# 7 INV legacy exempt
    "V651_final_100pct_close_2_inv.sql",            # 2 INV últimas
    "V652_fix_inv_datetime_format.sql",             # CONVERT datetime ISO
    "V653_inv_adr005_final_criterion.sql",          # ADR-005 refined
    "V654_add_is_demo_data_to_25_tables.sql"        # 25 tablas is_demo_data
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
$BackupFile = "$ProjectRoot\database\backups\pre_V598_V654_$Date.bak"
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

# === Apply secuencial V598-V654 ===
Log ""
Log "--- APPLY SECUENCIAL V598-V654 ---"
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
