# Replay secuencial de V277 -> V309 EXCLUYENDO V308 y V310
# Ejecutar TRAS restore desde backup 06:19.
#
# Cada migration se aplica con sqlcmd -b (exit on error). Si una falla,
# el script para y reporta cual.

$ErrorActionPreference = 'Stop'
$migrationsDir = 'F:\PaverBD\production\database\migrations\regenerated_v227_v233'
$server = 'PAVER-TEC-6'
$database = 'PaverBD'
$logFile = "F:\PaverBD\production\database\maintenance\replay_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

# Orden exacto de replay (excluye V308, V310, V303 deprecado mio, V290_ROLLBACK)
$replayOrder = @(
    'V277_fix_payment_entries_fk_target.sql',
    'V278_install_documentation_gate.sql',
    'V279_create_missing_fks.sql',
    'V279_apply_missing_foreign_keys.sql',
    'V280_apply_remaining_foreign_keys_corrected_targets.sql',
    'V281_repair_orphan_user_to_staff_then_fk.sql',
    'V282_fix_55_broken_audit_triggers.sql',
    'V283_add_record_id_to_audit_ledger.sql',
    'V284_fix_cast_system_user_triggers.sql',
    'V285_more_fks_and_missing_pks.sql',
    'V286_final_fks_massive_mapping.sql',
    'V287_consolidate_fks_polymorphic_checks_cleanup.sql',
    'V288_register_fk_exclusions_and_type_debt.sql',
    'V289_pii_encryption_infrastructure.sql',
    'V290_pci_dss_remove_cvv_and_encrypt_card_data.sql',
    'V291_pci_dss_drop_cvv_encrypted_backfill_last4.sql',
    'V292_rls_coverage_catalog_and_critical_tables.sql',
    'V293_rls_high_priority_and_type_debt_uuid.sql',
    'V294_rls_medium_low_and_proper_int_to_uuid.sql',
    'V295_complete_rls_coverage_handle_indexed_view.sql',
    'V296_type_debt_int_to_uuid_with_data.sql',
    'V297_auto_discover_check_constraints.sql',
    'V298_dynamic_data_masking_pii_coverage.sql',
    'V299_residual_type_debt_plan.sql',
    'V300_drop_uniques_alter_types_recreate.sql',
    'V301_recreate_uniques_with_proper_columns.sql',
    'V302_db_health_dashboard_view.sql',
    'V303_reenable_critical_triggers_and_set_nocount.sql',
    'V304_rls_function_bypass_db_owner_and_null.sql',
    'V305_purge_pci_backup_business_invariants.sql',
    'V306_duplicate_tables_audit_security_summary.sql',
    'V307_index_maintenance_stats_health.sql',
    'V309_full_stats_refresh_and_sp_recompile.sql'
)

# Migrations EXCLUIDAS y razon:
# - V308_drop_empty_legacy_tables_consolidate.sql  -> dropea 12 tablas oficiales (root cause)
# - V310_audit_ledger_hash_chain_tamper_evident.sql -> backfill paralizado, controvertible
# - V303_rls_predicate_admin_bypass.sql             -> mio, deprecado en favor de V304 del sub-agente
# - V290_ROLLBACK_unauthorized_RLS.sql              -> mio, deprecado tras confirmacion RLS seguras

"=== REPLAY START: $(Get-Date -Format 's') ===" | Tee-Object -FilePath $logFile

$applied = 0
$failed = $null

foreach ($file in $replayOrder) {
    $fullPath = Join-Path $migrationsDir $file
    if (-not (Test-Path $fullPath)) {
        "  SKIP (file missing): $file" | Tee-Object -FilePath $logFile -Append
        continue
    }
    "  [$($applied+1)/$($replayOrder.Count)] Applying: $file" | Tee-Object -FilePath $logFile -Append

    & sqlcmd -S $server -d $database -E -b -i $fullPath 2>&1 | Tee-Object -FilePath $logFile -Append

    if ($LASTEXITCODE -ne 0) {
        $failed = $file
        "  !!! FAILED at: $file (exit=$LASTEXITCODE)" | Tee-Object -FilePath $logFile -Append
        break
    }
    $applied++
}

if ($failed) {
    "=== REPLAY FAILED at $failed. Applied: $applied / $($replayOrder.Count) ===" | Tee-Object -FilePath $logFile -Append
    exit 1
}

"=== REPLAY OK: $applied migrations applied. Log: $logFile ===" | Tee-Object -FilePath $logFile -Append

# Smoke test post-replay
"=== Smoke test final ===" | Tee-Object -FilePath $logFile -Append
& sqlcmd -S $server -d $database -E -h -1 -W -s "|" -Q @"
SET NOCOUNT ON;
SELECT 'doc_cols'  AS metric, CAST(100.0 * SUM(CASE WHEN EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=c.object_id AND ep.minor_id=c.column_id AND ep.name='MS_Description') THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS value
FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id WHERE t.is_ms_shipped=0
UNION ALL SELECT 'fks_total', COUNT(*) FROM sys.foreign_keys
UNION ALL SELECT 'fks_not_trusted', COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=1
UNION ALL SELECT 'rls_enabled', COUNT(*) FROM sys.security_policies WHERE is_enabled=1
UNION ALL SELECT 'machines_visible', COUNT(*) FROM master.machines
UNION ALL SELECT 'gap13_tables', (SELECT COUNT(*) FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE s.name='gap13')
UNION ALL SELECT 'gap14_tables', (SELECT COUNT(*) FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE s.name='gap14')
UNION ALL SELECT 'knowledge_mgmt_tables', (SELECT COUNT(*) FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE s.name='knowledge_mgmt');
"@ 2>&1 | Tee-Object -FilePath $logFile -Append
