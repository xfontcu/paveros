# =============================================================================
# Apply orchestrator V678-V692 (15 migraciones)
#
# Director ya ha autorizado expresamente este apply (2026-06-03).
# Requiere: SQL Server MSSQLSERVER ARRIBA + Director presente (auditoria).
#
# Orden dependencias:
#   1. V678 (FILTER 4-dim 6 tablas piloto)
#   2. V679 (BLOCK 4-dim x24 - requiere V678)
#   3. V680 (extension 15 tablas - requiere V679)
#   4. V681 (lot traceability IATF R3)
#   5. V682 (sign-off engineering R9)
#   6. V683 (PPAP retention 5y R13)
#   7. V684 (run-at-rate cards R14)
#   8. V685 (8D link R18 - requiere V681 para FK lot_trace_id CHECK)
#   9. V686 (DR RTO/RPO config)
#   10. V687 (DR drill scheduler)
#   11. V688 (DR Iron Mountain)
#   12. V689 (heap fix iot_filtered_events)
#   13. V690 (DENY SELECT 12 History tables)
#   14. V691 (archive roles_backup_v671)
#   15. V692 (CBAM 2026)
# =============================================================================
$ErrorActionPreference = 'Stop'
$migrations_dir = "F:\PaverOS\GrupoPaver\core\database\migrations"
$temp_dir = "$env:TEMP\paveros_apply_orchestrator"
New-Item -ItemType Directory -Force -Path $temp_dir | Out-Null

$migrations = @(
    'V678_auth_3_capas_sprint1b_pilot_rls.sql',
    'V679_auth_3_capas_sprint1c_pilot_block.sql',
    'V680_auth_3_capas_sprint2b_extension_rls.sql',
    'V681_iatf_recambios_lot_traceability.sql',
    'V682_iatf_recambios_engineering_signoff.sql',
    'V683_iatf_recambios_ppap_retention_5y.sql',
    'V684_iatf_recambios_run_at_rate_cards.sql',
    'V685_iatf_recambios_8d_spare_part_link.sql',
    'V686_dr_rto_rpo_config.sql',
    'V687_dr_drill_scheduler.sql',
    'V688_iron_mountain_offsite.sql',
    'V689_fix_heap_iot_filtered_events.sql',
    'V690_history_tables_deny_select.sql',
    'V691_archive_roles_backup_v671.sql',
    'V692_cbam_2026_declarations.sql'
)

# Pre-flight: SQL Server arriba?
Write-Host "`n=== Pre-flight ===" -ForegroundColor Cyan
$svc = Get-Service MSSQLSERVER -ErrorAction SilentlyContinue
if ($null -eq $svc -or $svc.Status -ne 'Running') {
    Write-Host "[ERROR] MSSQLSERVER NO esta Running. Aborta." -ForegroundColor Red
    exit 1
}
Write-Host "[OK] MSSQLSERVER Running"

# Backup pre-apply (FULL)
Write-Host "`n=== Backup FULL pre-apply ===" -ForegroundColor Cyan
$backup_dir = "F:\PaverOS\GrupoPaver\core\database\backups\pre_V678_V692_apply_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
New-Item -ItemType Directory -Force -Path $backup_dir | Out-Null
$backup_file = "$backup_dir\PaverBD_FULL.bak"
$backup_sql = "BACKUP DATABASE PaverBD TO DISK = '$backup_file' WITH COMPRESSION, FORMAT, INIT, STATS = 25;"
sqlcmd -S "localhost" -d PaverBD -E -Q "$backup_sql" 2>&1 | Tee-Object -FilePath "$backup_dir\backup.log"
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] Backup FAILED. Aborta apply." -ForegroundColor Red
    exit 1
}
Write-Host "[OK] Backup FULL en $backup_file"

# Apply loop
$results = @()
foreach ($mig in $migrations) {
    Write-Host "`n=== Aplicando $mig ===" -ForegroundColor Yellow

    $src = Join-Path $migrations_dir $mig
    $tmp = Join-Path $temp_dir $mig

    # Patch @apply = 0 -> @apply = 1
    $content = Get-Content $src -Raw
    $patched = $content -replace 'DECLARE @apply BIT = 0;', 'DECLARE @apply BIT = 1;'
    Set-Content -Path $tmp -Value $patched -Encoding ASCII

    # Apply
    $log_file = "$backup_dir\apply_${mig}.log"
    sqlcmd -S "localhost" -d PaverBD -E -b -i $tmp 2>&1 | Tee-Object -FilePath $log_file
    $exit = $LASTEXITCODE

    $status = if ($exit -eq 0) { 'OK' } else { 'FAIL' }
    $results += [PSCustomObject]@{ Migration = $mig; Status = $status; ExitCode = $exit }

    if ($exit -ne 0) {
        Write-Host "`n[ABORT] $mig FALLO. Migraciones restantes NO aplicadas." -ForegroundColor Red
        Write-Host "Resultado parcial:"
        $results | Format-Table -AutoSize
        Write-Host "`nRollback recomendado: RESTORE DATABASE PaverBD FROM DISK = '$backup_file' WITH REPLACE;"
        exit 1
    }
}

# Verify INV final
Write-Host "`n=== Verificando INV post-apply ===" -ForegroundColor Cyan
sqlcmd -S "localhost" -d PaverBD -E -h -1 -W -Q "SET NOCOUNT ON; SELECT 'INV total=' + CAST(COUNT(*) AS NVARCHAR) + ' active=' + CAST(SUM(CAST(is_active AS INT)) AS NVARCHAR) FROM dbo.business_invariants; SELECT 'migrations max=' + CAST(MAX(CAST(version AS INT)) AS NVARCHAR) FROM dbo.migration_history WHERE TRY_CAST(version AS INT) IS NOT NULL;"

# Cleanup
Remove-Item $temp_dir -Recurse -Force

Write-Host "`n=== Resumen final ===" -ForegroundColor Green
$results | Format-Table -AutoSize
Write-Host "`n[OK] 15/15 migraciones aplicadas con exito. Backup pre-apply en $backup_dir"
