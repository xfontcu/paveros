# PowerShell Script: Deploy Migrations 210-213 to PaverBD Production Database
# Purpose: Apply critical hardening migrations in sequence with verification
# Date: 2026-04-18

param(
    [string]$Server = "PAVER-TEC-6",
    [string]$Database = "PaverBD",
    [string]$MigrationsPath = "F:\PaverBD\production\database\migrations"
)

Write-Host "========== MIGRATION DEPLOYMENT START ==========" -ForegroundColor Green
$timestamp = Get-Date -Format "yyyy-MM-dd HHmmss"
$deploymentLog = "F:\PaverBD\production\logs\migration_deployment_$timestamp.log"

# Create logs directory if needed
if (-not (Test-Path "F:\PaverBD\production\logs")) {
    New-Item -ItemType Directory -Path "F:\PaverBD\production\logs" -Force | Out-Null
}

$migrations = @(
    @{ Number = 210; Name = "migration_210_immutable_audit_ledger.sql"; Description = "Immutable audit ledger (write-once)" },
    @{ Number = 211; Name = "migration_211_data_validation_constraints.sql"; Description = "Data validation constraints (negative values, date ranges, enums)" },
    @{ Number = 212; Name = "migration_212_state_machine_enforcement.sql"; Description = "State machine enforcement (valid transitions only)" },
    @{ Number = 213; Name = "migration_213_gdpr_controls.sql"; Description = "GDPR controls (consent tracking, right-to-erasure)" }
)

function Deploy-Migration {
    param(
        [int]$MigrationNumber,
        [string]$FileName,
        [string]$Description
    )

    Write-Host "`n[Migration $MigrationNumber] $Description" -ForegroundColor Cyan
    $filePath = Join-Path $MigrationsPath $FileName

    if (-not (Test-Path $filePath)) {
        Write-Host "  [ERROR] File not found: $filePath" -ForegroundColor Red
        return $false
    }

    try {
        Write-Host "  Reading: $FileName"
        $sqlContent = Get-Content -Path $filePath -Raw

        Write-Host "  Executing migration..."
        $result = Invoke-SqlCmd -ServerInstance $Server -Database $Database -Query $sqlContent -QueryTimeout 300

        Write-Host "  [OK] Migration $MigrationNumber completed successfully" -ForegroundColor Green
        Add-Content -Path $deploymentLog -Value "[$timestamp] Migration $MigrationNumber: SUCCESS`n$Description"
        return $true
    }
    catch {
        Write-Host "  [ERROR] Migration $MigrationNumber failed: $_" -ForegroundColor Red
        Add-Content -Path $deploymentLog -Value "[$timestamp] Migration $MigrationNumber: FAILED`nError: $_"
        return $false
    }
}

# Deploy all migrations in sequence
$successCount = 0
$failedMigrations = @()

foreach ($migration in $migrations) {
    $success = Deploy-Migration -MigrationNumber $migration.Number -FileName $migration.Name -Description $migration.Description
    if ($success) {
        $successCount++
    } else {
        $failedMigrations += $migration.Number
    }
}

# Summary
Write-Host "`n========== DEPLOYMENT SUMMARY ==========" -ForegroundColor Green
Write-Host "Total migrations processed: $($migrations.Count)"
Write-Host "Successful: $successCount" -ForegroundColor Green
Write-Host "Failed: $($migrations.Count - $successCount)" -ForegroundColor Red

if ($failedMigrations.Count -gt 0) {
    Write-Host "Failed migrations: $($failedMigrations -join ', ')" -ForegroundColor Red
}

Write-Host "Deployment log: $deploymentLog"
Write-Host "========== DEPLOYMENT COMPLETE ==========" -ForegroundColor Green

exit 0
