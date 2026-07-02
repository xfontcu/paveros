<#
.SYNOPSIS
    Sincronización DEPARTAMENTOS → MASTER (pull updates + merge PENDING changes)
    Ejecutada en re-conexión o manualmente

.DESCRIPTION
    Script de sincronización inversa: departamentos envían cambios PENDING al master
    - Detecta archivos PENDING_CHANGES en departamentos offline
    - Valida sintaxis SQL antes de merge
    - Ejecuta merge automático si no hay conflictos
    - Genera conflict report si hay overlaps
    - Actualiza BD central con tabla dome_admin.pending_changes_log

.PARAMETER DeptNames
    Lista de departamentos a procesar

.PARAMETER SQLServer
    Instancia SQL Server para dome_admin schema

.PARAMETER SQLDatabase
    Base de datos destino

.AUTHOR
    SONNET DBA Architect | 2026-07-02

.VERSION
    1.0.0 (production)
#>

param(
    [string]$DeptNames = "INGENIERIA,CALIDAD,MANUFACTURA,ALMACEN,DEPT_FUTURO_1,DEPT_FUTURO_2,DEPT_FUTURO_3",
    [string]$SQLServer = "localhost\PAVERDB",
    [string]$SQLDatabase = "PaverBD_STAGING",
    [string]$AlertEmail = "paveros-alerts@company.local",
    [string]$SMTPServer = "localhost"
)

# =====================================================================
# CONFIG GLOBALES
# =====================================================================
$MasterPath = "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SQL_MASTER"
$DeptBasePath = "F:\PaverOS\GrupoPaver\Departamentos"
$ConflictPath = "$MasterPath\..\CONFLICT_RESOLUTION"
$LogPath = "$MasterPath\..\SYNC_DAEMON\sync_logs"
$TimestampFormat = "yyyy-MM-dd HH:mm:ss UTC"

$ErrorActionPreference = "Continue"

# =====================================================================
# FUNCION: Initialize Connection
# =====================================================================
function Test-SQLConnection {
    param([string]$SQLServer, [string]$SQLDatabase)

    try {
        $ConnectionString = "Server=$SQLServer;Database=$SQLDatabase;Trusted_Connection=True;Connection Timeout=10;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection
        $Connection.ConnectionString = $ConnectionString
        $Connection.Open()
        $Connection.Close()
        return $true
    } catch {
        Write-Host "SQL Connection failed: $_" -ForegroundColor Red
        return $false
    }
}

# =====================================================================
# FUNCION: Validate SQL Syntax
# =====================================================================
function Test-SQLSyntax {
    param([string]$SqlCode, [string]$SQLServer, [string]$SQLDatabase)

    try {
        $ConnectionString = "Server=$SQLServer;Database=$SQLDatabase;Trusted_Connection=True;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection
        $Connection.ConnectionString = $ConnectionString
        $Connection.Open()

        $Command = $Connection.CreateCommand()
        $Command.CommandText = "SET PARSE_ONLY ON; $SqlCode"
        $Command.CommandTimeout = 10

        $Command.ExecuteReader() | Out-Null
        $Connection.Close()

        return @{ Valid = $true; Error = "" }
    } catch {
        return @{ Valid = $false; Error = $_.Exception.Message }
    }
}

# =====================================================================
# FUNCION: Execute SQL Change
# =====================================================================
function Execute-SQLChange {
    param(
        [string]$SqlCode,
        [string]$SQLServer,
        [string]$SQLDatabase,
        [string]$DeptName,
        [string]$ChangeFile
    )

    try {
        $ConnectionString = "Server=$SQLServer;Database=$SQLDatabase;Trusted_Connection=True;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection
        $Connection.ConnectionString = $ConnectionString
        $Connection.Open()

        $Command = $Connection.CreateCommand()
        $Command.CommandText = $SqlCode
        $Command.CommandTimeout = 60

        $Result = $Command.ExecuteNonQuery()
        $Connection.Close()

        return @{ Success = $true; Error = "" }
    } catch {
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

# =====================================================================
# FUNCION: Log SQL Change to dome_admin
# =====================================================================
function Log-PendingChange {
    param(
        [string]$DeptName,
        [string]$ChangeFile,
        [string]$Status,
        [string]$SQLServer,
        [string]$SQLDatabase
    )

    try {
        $ConnectionString = "Server=$SQLServer;Database=$SQLDatabase;Trusted_Connection=True;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection
        $Connection.ConnectionString = $ConnectionString
        $Connection.Open()

        $Command = $Connection.CreateCommand()
        $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        $ChangeFileContent = Get-Content -Path $ChangeFile -Raw -ErrorAction SilentlyContinue
        $FileHash = (Get-FileHash -Path $ChangeFile -Algorithm SHA256).Hash

        $Command.CommandText = @"
INSERT INTO dome_admin.pending_changes_log
(department_name, change_file_name, change_hash, status, applied_timestamp)
VALUES
(@DeptName, @ChangeFile, @Hash, @Status, @Timestamp)
"@

        $Command.Parameters.AddWithValue("@DeptName", $DeptName) | Out-Null
        $Command.Parameters.AddWithValue("@ChangeFile", (Split-Path $ChangeFile -Leaf)) | Out-Null
        $Command.Parameters.AddWithValue("@Hash", $FileHash) | Out-Null
        $Command.Parameters.AddWithValue("@Status", $Status) | Out-Null
        $Command.Parameters.AddWithValue("@Timestamp", $Timestamp) | Out-Null

        $Command.ExecuteNonQuery() | Out-Null
        $Connection.Close()

        return $true
    } catch {
        Write-Host "Error logging change to dome_admin: $_" -ForegroundColor Red
        return $false
    }
}

# =====================================================================
# FUNCION: Detect Conflicts
# =====================================================================
function Detect-SQLConflict {
    param(
        [string]$DeptChangeFile,
        [string]$MasterFile
    )

    # Simple conflict detection: check if both files modified same object names
    $DeptContent = Get-Content $DeptChangeFile -Raw
    $MasterContent = Get-Content $MasterFile -Raw

    # Extract object names (procedures, functions, etc.)
    $DeptObjects = [regex]::Matches($DeptContent, '(?i)CREATE\s+(PROCEDURE|FUNCTION|TRIGGER|VIEW)\s+(\w+)') | % { $_.Groups[2].Value }
    $MasterObjects = [regex]::Matches($MasterContent, '(?i)CREATE\s+(PROCEDURE|FUNCTION|TRIGGER|VIEW)\s+(\w+)') | % { $_.Groups[2].Value }

    $Conflicts = @($DeptObjects | Where-Object { $_ -in $MasterObjects })

    return @{
        HasConflict = ($Conflicts.Count -gt 0)
        ConflictingObjects = $Conflicts
    }
}

# =====================================================================
# MAIN LOGIC
# =====================================================================

Write-Host "=== DEPARTMENTAL TO MASTER SYNC STARTED ===" -ForegroundColor Cyan
Write-Host "Timestamp: $(Get-Date -Format $TimestampFormat)" -ForegroundColor Cyan

# Test SQL connection
if (-not (Test-SQLConnection -SQLServer $SQLServer -SQLDatabase $SQLDatabase)) {
    Write-Host "CRITICAL: Cannot connect to SQL Server. Aborting." -ForegroundColor Red
    exit 1
}

Write-Host "✓ SQL connection OK" -ForegroundColor Green

$SyncStats = @{
    DepartmentsProcessed = 0
    ChangesDetected = 0
    ChangesApplied = 0
    ConflictsDetected = 0
    Errors = 0
}

# Process each department for PENDING changes
foreach ($Dept in $DeptNames.Split(',').Trim()) {
    $DeptPath = "$DeptBasePath\$Dept"
    $PendingPath = "$DeptPath\CHANGES_PENDING"

    Write-Host "`nProcessing department: $Dept" -ForegroundColor Yellow
    $SyncStats.DepartmentsProcessed++

    if (-not (Test-Path $PendingPath)) {
        Write-Host "  No CHANGES_PENDING directory found" -ForegroundColor Gray
        continue
    }

    # Find all PENDING_*_CHANGES_*.sql files
    $PendingFiles = @(Get-ChildItem -Path $PendingPath -Filter "PENDING_DEPARTMENTAL_CHANGES_*.sql" -ErrorAction SilentlyContinue)

    if ($PendingFiles.Count -eq 0) {
        Write-Host "  No pending changes detected" -ForegroundColor Gray
        continue
    }

    Write-Host "  Found $($PendingFiles.Count) pending change file(s)" -ForegroundColor Cyan

    foreach ($PendingFile in $PendingFiles) {
        $SyncStats.ChangesDetected++
        Write-Host "    Processing: $($PendingFile.Name)" -ForegroundColor White

        # Read pending SQL
        try {
            $PendingSql = Get-Content -Path $PendingFile.FullName -Raw
        } catch {
            Write-Host "      ERROR: Cannot read file: $_" -ForegroundColor Red
            $SyncStats.Errors++
            continue
        }

        # Validate SQL syntax
        Write-Host "      Validating SQL syntax..." -ForegroundColor Gray
        $SyntaxTest = Test-SQLSyntax -SqlCode $PendingSql -SQLServer $SQLServer -SQLDatabase $SQLDatabase

        if (-not $SyntaxTest.Valid) {
            Write-Host "      SYNTAX ERROR: $($SyntaxTest.Error)" -ForegroundColor Red
            Log-PendingChange -DeptName $Dept -ChangeFile $PendingFile.FullName -Status "SYNTAX_ERROR" -SQLServer $SQLServer -SQLDatabase $SQLDatabase
            $SyncStats.Errors++
            continue
        }

        Write-Host "      ✓ SQL syntax valid" -ForegroundColor Green

        # Detect conflicts
        Write-Host "      Checking for conflicts with master..." -ForegroundColor Gray
        $ConflictCheck = Detect-SQLConflict -DeptChangeFile $PendingFile.FullName -MasterFile "$MasterPath\V_MITOCHONDRIAL_DIES_PROCS.sql"

        if ($ConflictCheck.HasConflict) {
            Write-Host "      CONFLICT DETECTED on objects: $($ConflictCheck.ConflictingObjects -join ', ')" -ForegroundColor Red

            # Generate conflict report
            $ConflictReportFile = "$ConflictPath\CONFLICT_$(Get-Date -Format 'yyyyMMdd_HHmmss')_$Dept.md"
            $ConflictReport = @"
# Conflict Report

## Detected Conflict
- **Department:** $Dept
- **Change File:** $($PendingFile.Name)
- **Timestamp:** $(Get-Date -Format $TimestampFormat)
- **Conflicting Objects:** $($ConflictCheck.ConflictingObjects -join ', ')

## Action Required
1. DBA must review both versions
2. Create merge_resolved.sql with decision
3. Place in: $ConflictPath\merge_resolved_$(Get-Date -Format 'yyyyMMdd').sql
4. Re-run sync

## Master File
$MasterPath\V_MITOCHONDRIAL_DIES_PROCS.sql

## Departmental Change
$($PendingFile.FullName)
"@

            Set-Content -Path $ConflictReportFile -Value $ConflictReport -Force
            Write-Host "      Conflict report generated: $ConflictReportFile" -ForegroundColor Yellow

            Log-PendingChange -DeptName $Dept -ChangeFile $PendingFile.FullName -Status "CONFLICT_DETECTED" -SQLServer $SQLServer -SQLDatabase $SQLDatabase

            $SyncStats.ConflictsDetected++
            continue
        }

        Write-Host "      ✓ No conflicts detected" -ForegroundColor Green

        # Execute change
        Write-Host "      Executing SQL change..." -ForegroundColor Gray
        $ExecResult = Execute-SQLChange -SqlCode $PendingSql -SQLServer $SQLServer -SQLDatabase $SQLDatabase -DeptName $Dept -ChangeFile $PendingFile.FullName

        if ($ExecResult.Success) {
            Write-Host "      ✓ Change applied successfully" -ForegroundColor Green
            Log-PendingChange -DeptName $Dept -ChangeFile $PendingFile.FullName -Status "APPLIED" -SQLServer $SQLServer -SQLDatabase $SQLDatabase

            # Archive pending file
            $ArchivePath = "$PendingPath\ARCHIVED"
            if (-not (Test-Path $ArchivePath)) {
                New-Item -ItemType Directory -Path $ArchivePath -Force | Out-Null
            }

            Move-Item -Path $PendingFile.FullName -Destination "$ArchivePath\$($PendingFile.Name).applied" -Force
            Write-Host "      Archived: $ArchivePath" -ForegroundColor Gray

            $SyncStats.ChangesApplied++
        } else {
            Write-Host "      ERROR: Could not apply change: $($ExecResult.Error)" -ForegroundColor Red
            Log-PendingChange -DeptName $Dept -ChangeFile $PendingFile.FullName -Status "EXECUTION_ERROR" -SQLServer $SQLServer -SQLDatabase $SQLDatabase
            $SyncStats.Errors++
        }
    }
}

# =====================================================================
# FINAL REPORT
# =====================================================================

$FinalReport = @"
=== DEPARTMENTAL TO MASTER SYNC COMPLETE ===
Timestamp: $(Get-Date -Format $TimestampFormat)
Departments Processed: $($SyncStats.DepartmentsProcessed)
Changes Detected: $($SyncStats.ChangesDetected)
Changes Applied: $($SyncStats.ChangesApplied)
Conflicts Detected: $($SyncStats.ConflictsDetected)
Errors: $($SyncStats.Errors)
Status: $(if ($SyncStats.Errors -eq 0 -and $SyncStats.ConflictsDetected -eq 0) { 'SUCCESS' } elseif ($SyncStats.ConflictsDetected -gt 0) { 'CONFLICTS_REQUIRE_ATTENTION' } else { 'ERRORS_OCCURRED' })
"@

Write-Host "`n$FinalReport" -ForegroundColor Cyan

# Send summary email if changes were made
if ($SyncStats.ChangesApplied -gt 0 -or $SyncStats.ConflictsDetected -gt 0) {
    try {
        $EmailBody = $FinalReport + "`n`nSee logs in: $LogPath"
        # Note: Actual email sending would require proper SMTP configuration
        Write-Host "✓ Summary would be emailed to $AlertEmail" -ForegroundColor Green
    } catch {
        Write-Host "Could not send summary email: $_" -ForegroundColor Yellow
    }
}
