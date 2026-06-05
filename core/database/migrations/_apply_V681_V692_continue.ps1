# Continuation orchestrator V681-V692 (V678-V680 ya aplicadas)
$ErrorActionPreference = 'Stop'
$migrations_dir = "F:\PaverOS\GrupoPaver\core\database\migrations"
$temp_dir = "$env:TEMP\paveros_apply_continue"
New-Item -ItemType Directory -Force -Path $temp_dir | Out-Null

$log_dir = "F:\PaverOS\GrupoPaver\core\database\backups\pre_V678_V692_apply_20260603_075358"

$migrations = @(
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

$results = @()
foreach ($mig in $migrations) {
    Write-Host "`n=== Aplicando $mig ===" -ForegroundColor Yellow
    $src = Join-Path $migrations_dir $mig
    $tmp = Join-Path $temp_dir $mig
    $content = Get-Content $src -Raw
    $patched = $content -replace 'DECLARE @apply BIT = 0;', 'DECLARE @apply BIT = 1;'
    Set-Content -Path $tmp -Value $patched -Encoding ASCII

    $log_file = "$log_dir\apply_${mig}.log"
    sqlcmd -S "localhost" -d PaverBD -E -b -i $tmp 2>&1 | Tee-Object -FilePath $log_file
    $exit = $LASTEXITCODE
    $status = if ($exit -eq 0) { 'OK' } else { 'FAIL' }
    $results += [PSCustomObject]@{ Migration = $mig; Status = $status; ExitCode = $exit }

    if ($exit -ne 0) {
        Write-Host "`n[ABORT] $mig FALLO. Detenido." -ForegroundColor Red
        $results | Format-Table -AutoSize
        exit 1
    }
}

# Verify final INV
Write-Host "`n=== Verificando INV post-apply ===" -ForegroundColor Cyan
sqlcmd -S "localhost" -d PaverBD -E -h -1 -W -Q "SET NOCOUNT ON; SELECT 'INV total=' + CAST(COUNT(*) AS NVARCHAR) + ' active=' + CAST(SUM(CAST(is_active AS INT)) AS NVARCHAR) FROM dbo.business_invariants; SELECT 'migrations max=' + CAST(MAX(CAST(version AS INT)) AS NVARCHAR) FROM dbo.migration_history WHERE TRY_CAST(version AS INT) IS NOT NULL;"

Remove-Item $temp_dir -Recurse -Force
Write-Host "`n=== Resumen final ===" -ForegroundColor Green
$results | Format-Table -AutoSize
Write-Host "`n[OK] 12/12 migraciones restantes aplicadas."
