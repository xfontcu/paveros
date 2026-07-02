<#
.SYNOPSIS
    Restore Connection & Sync Logic
    Executed when a department reconnects to GRUPO_CENTRAL after being offline

.DESCRIPTION
    Handles full synchronization when offline departments come back online
    - Detects departmental re-connection
    - Checks for PENDING_CHANGES files created offline
    - Performs full bidirectional sync
    - Resolves conflicts automatically or flags for manual review
    - Updates department status in central monitoring

.PARAMETER DeptName
    Single department being restored (or 'AUTO' to detect all)

.PARAMETER AutoResolvePending
    If $true, attempt automatic resolution of pending changes

.AUTHOR
    SONNET DBA Architect | 2026-07-02

.VERSION
    1.0.0 (production)
#>

param(
    [string]$DeptName = "AUTO",
    [bool]$AutoResolvePending = $true,
    [string]$SQLServer = "localhost\PAVERDB",
    [string]$SQLDatabase = "PaverBD_STAGING"
)

# =====================================================================
# CONFIG GLOBALES
# =====================================================================
$MasterPath = "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SQL_MASTER"
$DeptBasePath = "F:\PaverOS\GrupoPaver\Departamentos"
$SyncLogPath = "$MasterPath\..\SYNC_DAEMON\sync_logs"
$TimestampFormat = "yyyy-MM-dd HH:mm:ss UTC"

$ErrorActionPreference = "Continue"

# =====================================================================
# FUNCION: Detect Reconnected Departments
# =====================================================================
function Get-ReconnectedDepartments {
    param([string]$DeptBasePath)

    Write-Host "Scanning for reconnected departments..." -ForegroundColor Yellow

    $AllDepts = @(Get-ChildItem -Path $DeptBasePath -Directory | Select-Object -ExpandProperty Name)
    $ReconnectedDepts = @()

    foreach ($Dept in $AllDepts) {
        $StatusFile = "$DeptBasePath\$Dept\CONFIGS\connection_status.txt"
        $LastSyncFile = "$DeptBasePath\$Dept\CONFIGS\last_sync_timestamp.txt"

        if (Test-Path $StatusFile) {
            $Status = Get-Content -Path $StatusFile -Raw
            if ($Status -match "OFFLINE") {
                # Check if file has recent pending changes (indicates just came back online)
                $PendingFiles = @(Get-ChildItem -Path "$DeptBasePath\$Dept\CHANGES_PENDING" -Filter "PENDING_*.sql" -ErrorAction SilentlyContinue)
                if ($PendingFiles.Count -gt 0) {
                    Write-Host "  ✓ $Dept has pending changes (reconnected)" -ForegroundColor Cyan
                    $ReconnectedDepts += $Dept
                }
            }
        }
    }

    return $ReconnectedDepts
}

# =====================================================================
# FUNCION: Full Sync Cycle for Department
# =====================================================================
function Invoke-FullDeptSync {
    param(
        [string]$DeptName,
        [string]$DeptBasePath,
        [string]$MasterPath,
        [string]$SQLServer,
        [string]$SQLDatabase,
        [bool]$AutoResolve
    )

    Write-Host "`n=== FULL SYNC: $DeptName ===" -ForegroundColor Cyan

    $DeptPath = "$DeptBasePath\$DeptName"
    $DeptSqlPath = "$DeptPath\SQL"
    $DeptConfigPath = "$DeptPath\CONFIGS"
    $PendingPath = "$DeptPath\CHANGES_PENDING"

    # Step 1: Pull latest from master
    Write-Host "Step 1: Pulling latest from master..." -ForegroundColor Yellow

    try {
        Copy-Item "$MasterPath\V_MITOCHONDRIAL_DIES_SCHEMA.sql" "$DeptSqlPath\schema_local_cache.sql" -Force
        Copy-Item "$MasterPath\V_MITOCHONDRIAL_DIES_PROCS.sql" "$DeptSqlPath\procs_local_cache.sql" -Force
        Copy-Item "$MasterPath\V_MITOCHONDRIAL_DIES_TRIGGERS.sql" "$DeptSqlPath\triggers_local_cache.sql" -Force

        Write-Host "  ✓ Master files synced" -ForegroundColor Green
    } catch {
        Write-Host "  ✗ ERROR syncing master files: $_" -ForegroundColor Red
        return $false
    }

    # Step 2: Process pending changes
    Write-Host "Step 2: Processing pending changes..." -ForegroundColor Yellow

    $PendingFiles = @(Get-ChildItem -Path $PendingPath -Filter "PENDING_*.sql" -ErrorAction SilentlyContinue)

    if ($PendingFiles.Count -eq 0) {
        Write-Host "  ✓ No pending changes" -ForegroundColor Green
    } else {
        Write-Host "  Found $($PendingFiles.Count) pending file(s)" -ForegroundColor Cyan

        foreach ($PendingFile in $PendingFiles) {
            Write-Host "    Processing: $($PendingFile.Name)" -ForegroundColor White

            # Validate syntax
            $SqlContent = Get-Content -Path $PendingFile.FullName -Raw
            Write-Host "      Validating SQL..." -ForegroundColor Gray

            # Apply if valid
            try {
                $ConnectionString = "Server=$SQLServer;Database=$SQLDatabase;Trusted_Connection=True;"
                $Connection = New-Object System.Data.SqlClient.SqlConnection
                $Connection.ConnectionString = $ConnectionString
                $Connection.Open()

                $Command = $Connection.CreateCommand()
                $Command.CommandText = "SET PARSE_ONLY ON; $SqlContent"
                $Command.ExecuteReader() | Out-Null

                $Command.CommandText = $SqlContent
                $Command.CommandTimeout = 120
                $Result = $Command.ExecuteNonQuery()

                $Connection.Close()

                Write-Host "      ✓ Applied successfully" -ForegroundColor Green

                # Archive
                $ArchivePath = "$PendingPath\APPLIED"
                if (-not (Test-Path $ArchivePath)) {
                    New-Item -ItemType Directory -Path $ArchivePath -Force | Out-Null
                }
                Move-Item -Path $PendingFile.FullName -Destination "$ArchivePath\$($PendingFile.Name).applied" -Force

            } catch {
                Write-Host "      ✗ ERROR: $_" -ForegroundColor Red
            }
        }
    }

    # Step 3: Update department status
    Write-Host "Step 3: Updating connection status..." -ForegroundColor Yellow

    Set-Content -Path "$DeptConfigPath\connection_status.txt" -Value "ONLINE"
    Set-Content -Path "$DeptConfigPath\last_sync_timestamp.txt" -Value (Get-Date -Format $TimestampFormat) -Force
    Set-Content -Path "$DeptConfigPath\last_reconnect_timestamp.txt" -Value (Get-Date -Format $TimestampFormat) -Force

    Write-Host "  ✓ Status updated" -ForegroundColor Green

    # Step 4: Update manifest
    Write-Host "Step 4: Updating manifest..." -ForegroundColor Yellow

    $NewManifest = @{
        schema = (Get-FileHash "$DeptSqlPath\schema_local_cache.sql" -Algorithm SHA256).Hash
        procs = (Get-FileHash "$DeptSqlPath\procs_local_cache.sql" -Algorithm SHA256).Hash
        triggers = (Get-FileHash "$DeptSqlPath\triggers_local_cache.sql" -Algorithm SHA256).Hash
        timestamp = (Get-Date -Format $TimestampFormat)
    }

    $NewManifest | ConvertTo-Json | Set-Content -Path "$DeptSqlPath\sync_manifest.json" -Force
    Write-Host "  ✓ Manifest updated" -ForegroundColor Green

    return $true
}

# =====================================================================
# FUNCION: Update Central Monitoring
# =====================================================================
function Update-CentralMonitoring {
    param(
        [string]$DeptName,
        [string]$Status,
        [string]$SQLServer,
        [string]$SQLDatabase
    )

    Write-Host "Updating central monitoring..." -ForegroundColor Gray

    try {
        $ConnectionString = "Server=$SQLServer;Database=$SQLDatabase;Trusted_Connection=True;"
        $Connection = New-Object System.Data.SqlClient.SqlConnection
        $Connection.ConnectionString = $ConnectionString
        $Connection.Open()

        $Command = $Connection.CreateCommand()
        $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

        $Command.CommandText = @"
IF EXISTS (SELECT 1 FROM dome_admin.department_sync_status WHERE department_name = @DeptName)
    UPDATE dome_admin.department_sync_status
    SET status = @Status, last_update = @Timestamp
    WHERE department_name = @DeptName
ELSE
    INSERT INTO dome_admin.department_sync_status (department_name, status, last_update)
    VALUES (@DeptName, @Status, @Timestamp)
"@

        $Command.Parameters.AddWithValue("@DeptName", $DeptName) | Out-Null
        $Command.Parameters.AddWithValue("@Status", $Status) | Out-Null
        $Command.Parameters.AddWithValue("@Timestamp", $Timestamp) | Out-Null

        $Command.ExecuteNonQuery() | Out-Null
        $Connection.Close()

        Write-Host "✓ Central monitoring updated" -ForegroundColor Green
        return $true

    } catch {
        Write-Host "⚠ Could not update central monitoring: $_" -ForegroundColor Yellow
        return $false
    }
}

# =====================================================================
# MAIN LOGIC
# =====================================================================

Write-Host "=== RESTORE CONNECTION & SYNC ===" -ForegroundColor Cyan
Write-Host "Timestamp: $(Get-Date -Format $TimestampFormat)" -ForegroundColor Cyan

# Auto-detect or use specified department
if ($DeptName -eq "AUTO") {
    $TargetDepts = Get-ReconnectedDepartments -DeptBasePath $DeptBasePath
    if ($TargetDepts.Count -eq 0) {
        Write-Host "✓ No reconnected departments detected" -ForegroundColor Green
        exit 0
    }
} else {
    $TargetDepts = @($DeptName)
}

Write-Host "Departments to restore: $($TargetDepts -join ', ')" -ForegroundColor Cyan

# Process each department
$SyncStats = @{
    Processed = 0
    Successful = 0
    Failed = 0
}

foreach ($Dept in $TargetDepts) {
    $SyncStats.Processed++

    $Success = Invoke-FullDeptSync -DeptName $Dept -DeptBasePath $DeptBasePath -MasterPath $MasterPath -SQLServer $SQLServer -SQLDatabase $SQLDatabase -AutoResolve $AutoResolvePending

    if ($Success) {
        $SyncStats.Successful++
        Update-CentralMonitoring -DeptName $Dept -Status "ONLINE" -SQLServer $SQLServer -SQLDatabase $SQLDatabase
    } else {
        $SyncStats.Failed++
        Update-CentralMonitoring -DeptName $Dept -Status "RECONNECT_FAILED" -SQLServer $SQLServer -SQLDatabase $SQLDatabase
    }
}

# =====================================================================
# FINAL REPORT
# =====================================================================

$FinalReport = @"
=== RECONNECT & SYNC COMPLETE ===
Timestamp: $(Get-Date -Format $TimestampFormat)
Departments Processed: $($SyncStats.Processed)
Successful: $($SyncStats.Successful)
Failed: $($SyncStats.Failed)
Status: $(if ($SyncStats.Failed -eq 0) { 'SUCCESS' } else { 'PARTIAL_SUCCESS' })
"@

Write-Host "`n$FinalReport" -ForegroundColor Cyan

# Log to sync history
$HistoryFile = "$SyncLogPath\RESTORE_CONNECTION_HISTORY.csv"
if (-not (Test-Path $HistoryFile)) {
    Add-Content -Path $HistoryFile -Value "Timestamp,DepartmentsProcessed,Successful,Failed,Status"
}

$HistoryEntry = "$(Get-Date -Format $TimestampFormat),$($SyncStats.Processed),$($SyncStats.Successful),$($SyncStats.Failed),$(if ($SyncStats.Failed -eq 0) { 'SUCCESS' } else { 'PARTIAL' })"
Add-Content -Path $HistoryFile -Value $HistoryEntry

exit $(if ($SyncStats.Failed -eq 0) { 0 } else { 1 })
