# =============================================================================
# PaverOS - Apply BD migrations Concilio 2026-06-01 (V657 + V658 + V659)
#
# Este script complementa DEPLOY_ALL_ADMIN.ps1 aplicando las migraciones SQL
# que cierran los bloques 1 (ADR-040 BD lock) y bloque 3 (modal Zero-Typing).
#
# Aplicar ANTES de instalar el servicio backend (porque service_install.bat
# arranca uvicorn --workers 4 que necesita dome_core.sp_TryAcquireWorkerLock
# de V657 para no duplicar los 27 workers asyncio entre procesos).
#
# Ejecutar como Admin no es estrictamente necesario, pero recomendado para
# alinear con el resto del deploy.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\DEPLOY_BD_MIGRATIONS.ps1
#
# Encoding: ASCII puro (PowerShell 5.1 sin BOM corrompe non-ASCII).
# =============================================================================

$ErrorActionPreference = "Stop"
$sql = "PAVER-TEC-6"
$db  = "PaverBD"
$migrationsDir = "F:\PaverOS\GrupoPaver\core\database\migrations"

function Apply-Migration($version, $name) {
    $file = Join-Path $migrationsDir $name
    if (-not (Test-Path $file)) {
        Write-Host ("[SKIP] " + $name + " no existe - saltando.") -ForegroundColor Yellow
        return
    }
    # Comprobar si ya esta aplicada
    $check = sqlcmd -S $sql -d $db -E -Q ("SELECT COUNT(*) FROM dbo.migration_history WHERE version='" + $version + "'") -h-1 -W
    if ($check -match "^1") {
        Write-Host ("[OK] V" + $version + " ya aplicada, saltando.") -ForegroundColor Green
        return
    }
    Write-Host ("[APPLY] " + $name) -ForegroundColor Cyan
    sqlcmd -S $sql -d $db -E -i $file -b
    if ($LASTEXITCODE -ne 0) {
        Write-Host ("[ERROR] " + $name + " fallo (exit " + $LASTEXITCODE + ").") -ForegroundColor Red
        exit 1
    }
    Write-Host ("[OK] V" + $version + " aplicada.") -ForegroundColor Green
}

Write-Host ""
Write-Host "================================================================" -ForegroundColor Cyan
Write-Host " PaverOS - BD migrations Concilio 2026-06-01" -ForegroundColor Cyan
Write-Host "================================================================" -ForegroundColor Cyan
Write-Host ""

# V657 - Worker leadership lock (ADR-040)
Apply-Migration "657" "V657_worker_leadership_lock.sql"

# V658 - Milestone delay reasons (Zero-Typing)
Apply-Migration "658" "V658_milestone_delay_reasons.sql"

# V659 - Production readiness action approvals (IATF 8.5.1 / 8.5.6)
Apply-Migration "659" "V659_production_readiness_action_approvals.sql"

# Verificacion post-apply
Write-Host ""
Write-Host "=== Verificacion migraciones ===" -ForegroundColor Cyan
sqlcmd -S $sql -d $db -E -Q "SELECT TOP 5 version, script_name, applied_at, success FROM dbo.migration_history WHERE TRY_CAST(version AS INT) IS NOT NULL ORDER BY TRY_CAST(version AS INT) DESC" -W -s "|"

Write-Host ""
Write-Host "=== verify_all_invariants ===" -ForegroundColor Cyan
Push-Location "F:\PaverOS\backend"
python scripts/invariants/verify_all_invariants.py 2>&1 | Select-Object -Last 12
Pop-Location

Write-Host ""
Write-Host "Migraciones BD aplicadas. Siguiente paso: DEPLOY_ALL_ADMIN.ps1" -ForegroundColor Green
