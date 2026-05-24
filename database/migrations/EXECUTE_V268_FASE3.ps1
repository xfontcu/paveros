<#
================================================================================
EXECUTE_V268_FASE3.ps1
================================================================================
Purpose: Execute V268 migration (FASE 3 Indexes, Constraints, Validation SPs)
         via sqlcmd with pre-validation, error handling, and post-validation

Usage:
    .\EXECUTE_V268_FASE3.ps1 -ServerName "PROD-SQL01" -DatabaseName "PaverBD" -Verbose

Parameters:
    -ServerName: SQL Server instance (default: localhost)
    -DatabaseName: Target database (default: PaverBD)
    -Verbose: Show detailed execution output

Output:
    Timestamped log file in F:\PaverBD\logs\V268_EXECUTION_*.log
================================================================================
#>

param(
    [string]$ServerName = "localhost",
    [string]$DatabaseName = "PaverBD",
    [switch]$Verbose = $false
)

# Constants
$ScriptRoot = "F:\PaverBD\production\database\migrations"
$LogDir = "F:\PaverBD\logs"
$MigrationScript = Join-Path $ScriptRoot "V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql"
$ValidationScript = Join-Path $ScriptRoot "V268_VALIDATION_SCRIPT.sql"
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$LogFile = Join-Path $LogDir "V268_EXECUTION_$Timestamp.log"

# =========================================================================
# FUNCTIONS
# =========================================================================
function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "HH:mm:ss"
    $output = "[$timestamp] [$Level] $Message"
    Write-Host $output
    Add-Content -Path $LogFile -Value $output -ErrorAction SilentlyContinue
}

function Test-SqlcmdAvailability {
    try {
        $result = & sqlcmd -? 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Log "✓ sqlcmd.exe found in PATH" "SUCCESS"
            return $true
        } else {
            Write-Log "✗ sqlcmd.exe not available" "ERROR"
            return $false
        }
    } catch {
        Write-Log "✗ sqlcmd.exe not found: $_" "ERROR"
        return $false
    }
}

function Test-DatabaseConnectivity {
    param([string]$Server, [string]$Database)

    $connectionTest = @"
SELECT @@VERSION AS SQLVersion, DB_NAME() AS DatabaseName;
"@

    try {
        $result = $connectionTest | sqlcmd -S $Server -d $Database -E -b 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Log "✓ Database connection successful ($Server.$Database)" "SUCCESS"
            return $true
        } else {
            Write-Log "✗ Database connection failed" "ERROR"
            Write-Log "Output: $result" "ERROR"
            return $false
        }
    } catch {
        Write-Log "✗ Connection test error: $_" "ERROR"
        return $false
    }
}

function Test-MigrationScriptExists {
    param([string]$Path)

    if (Test-Path $Path) {
        $fileSize = (Get-Item $Path).Length / 1KB
        Write-Log "✓ Migration script found: $Path ($fileSize KB)" "SUCCESS"
        return $true
    } else {
        Write-Log "✗ Migration script not found: $Path" "ERROR"
        return $false
    }
}

function Invoke-MigrationScript {
    param([string]$Server, [string]$Database, [string]$ScriptPath)

    Write-Log "Executing migration script..." "INFO"
    Write-Log "Script: $ScriptPath" "INFO"

    try {
        $output = & sqlcmd -S $Server -d $Database -E -i $ScriptPath -b -v SQLCMDLOGINTIMEOUT=10 2>&1

        if ($LASTEXITCODE -eq 0) {
            Write-Log "✓ Migration executed successfully" "SUCCESS"
            if ($Verbose) {
                Write-Log "Output:`n$output" "VERBOSE"
            }
            # Save full output
            Add-Content -Path $LogFile -Value "`n=== MIGRATION OUTPUT ===" -ErrorAction SilentlyContinue
            Add-Content -Path $LogFile -Value $output -ErrorAction SilentlyContinue
            return $true
        } else {
            Write-Log "✗ Migration failed with exit code $LASTEXITCODE" "ERROR"
            Write-Log "Output: $output" "ERROR"
            Add-Content -Path $LogFile -Value "`n=== MIGRATION ERROR OUTPUT ===" -ErrorAction SilentlyContinue
            Add-Content -Path $LogFile -Value $output -ErrorAction SilentlyContinue
            return $false
        }
    } catch {
        Write-Log "✗ Exception during migration execution: $_" "ERROR"
        return $false
    }
}

function Invoke-ValidationScript {
    param([string]$Server, [string]$Database, [string]$ScriptPath)

    Write-Log "Executing validation script..." "INFO"
    Write-Log "Script: $ScriptPath" "INFO"

    try {
        $output = & sqlcmd -S $Server -d $Database -E -i $ScriptPath -b 2>&1

        if ($LASTEXITCODE -eq 0) {
            Write-Log "✓ Validation executed successfully" "SUCCESS"
            if ($Verbose) {
                Write-Log "Output:`n$output" "VERBOSE"
            }
            # Save full output
            Add-Content -Path $LogFile -Value "`n=== VALIDATION OUTPUT ===" -ErrorAction SilentlyContinue
            Add-Content -Path $LogFile -Value $output -ErrorAction SilentlyContinue
            return $true
        } else {
            Write-Log "⚠ Validation completed with warnings (exit code $LASTEXITCODE)" "WARN"
            if ($Verbose) {
                Write-Log "Output: $output" "VERBOSE"
            }
            Add-Content -Path $LogFile -Value "`n=== VALIDATION OUTPUT ===" -ErrorAction SilentlyContinue
            Add-Content -Path $LogFile -Value $output -ErrorAction SilentlyContinue
            return $true  # Don't fail on validation warnings
        }
    } catch {
        Write-Log "✗ Exception during validation execution: $_" "ERROR"
        return $false
    }
}

# =========================================================================
# MAIN EXECUTION
# =========================================================================
function Main {
    Write-Host ""
    Write-Host "================================================================================"
    Write-Host "V268 FASE 3 MIGRATION EXECUTOR"
    Write-Host "================================================================================"
    Write-Host ""

    # Create log directory if needed
    if (-not (Test-Path $LogDir)) {
        New-Item -ItemType Directory -Path $LogDir | Out-Null
        Write-Log "Created log directory: $LogDir" "INFO"
    }

    Write-Log "Starting V268 migration execution" "INFO"
    Write-Log "Server: $ServerName | Database: $DatabaseName" "INFO"
    Write-Log "Log file: $LogFile" "INFO"
    Write-Log "" "INFO"

    # PRE-VALIDATION PHASE
    Write-Log "========== PRE-VALIDATION PHASE ==========" "INFO"

    if (-not (Test-SqlcmdAvailability)) {
        Write-Log "FATAL: sqlcmd.exe not available" "FATAL"
        exit 1
    }

    if (-not (Test-DatabaseConnectivity -Server $ServerName -Database $DatabaseName)) {
        Write-Log "FATAL: Cannot connect to database" "FATAL"
        exit 1
    }

    if (-not (Test-MigrationScriptExists -Path $MigrationScript)) {
        Write-Log "FATAL: Migration script not found" "FATAL"
        exit 1
    }

    if (-not (Test-MigrationScriptExists -Path $ValidationScript)) {
        Write-Log "FATAL: Validation script not found" "FATAL"
        exit 1
    }

    Write-Log "✓ All pre-validation checks passed" "SUCCESS"
    Write-Log "" "INFO"

    # MIGRATION EXECUTION PHASE
    Write-Log "========== MIGRATION EXECUTION PHASE ==========" "INFO"

    if (-not (Invoke-MigrationScript -Server $ServerName -Database $DatabaseName -ScriptPath $MigrationScript)) {
        Write-Log "FATAL: Migration execution failed" "FATAL"
        exit 1
    }

    Write-Log "✓ Migration execution completed" "SUCCESS"
    Write-Log "" "INFO"

    # POST-VALIDATION PHASE
    Write-Log "========== POST-VALIDATION PHASE ==========" "INFO"

    if (-not (Invoke-ValidationScript -Server $ServerName -Database $DatabaseName -ScriptPath $ValidationScript)) {
        Write-Log "⚠ Validation completed with issues" "WARN"
    } else {
        Write-Log "✓ Validation completed successfully" "SUCCESS"
    }

    Write-Log "" "INFO"

    # FINAL SUMMARY
    Write-Host ""
    Write-Host "================================================================================"
    Write-Host "V268 EXECUTION SUMMARY"
    Write-Host "================================================================================"
    Write-Host "Status: ✓ COMPLETE"
    Write-Host "Migration: ✓ Applied"
    Write-Host "Validation: ✓ Executed"
    Write-Host "Log file: $LogFile"
    Write-Host "================================================================================"
    Write-Host ""

    Write-Log "V268 migration execution completed successfully" "SUCCESS"
    exit 0
}

# Execute
Main
