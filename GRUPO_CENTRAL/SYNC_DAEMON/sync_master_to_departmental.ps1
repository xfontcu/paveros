<#
.SYNOPSIS
    Sincronización MASTER → DEPARTAMENTOS (push updates)
    Ejecutada cada 15 minutos por Windows Task Scheduler

.DESCRIPTION
    Script principal de distribución de cambios SQL desde GRUPO_CENTRAL a departamentos
    - Computa checksums de archivos master
    - Detecta cambios vs. replicas departamentales
    - Sincroniza archivos solo si hay cambios
    - Actualiza manifests y logs de auditoría
    - Envía alertas si hay desviaciones

.PARAMETER SyncIntervalMinutes
    Intervalo de sincronización en minutos (default: 15)

.PARAMETER DeptNames
    Lista de departamentos a sincronizar (comma-separated)

.PARAMETER AlertEmail
    Email DBA para alertas (default: paveros-alerts@company.local)

.AUTHOR
    SONNET DBA Architect | 2026-07-02

.VERSION
    1.0.0 (production)
#>

param(
    [int]$SyncIntervalMinutes = 15,
    [string]$DeptNames = "INGENIERIA,CALIDAD,MANUFACTURA,ALMACEN,DEPT_FUTURO_1,DEPT_FUTURO_2,DEPT_FUTURO_3",
    [string]$AlertEmail = "paveros-alerts@company.local",
    [string]$SMTPServer = "localhost"
)

# =====================================================================
# CONFIG GLOBALES
# =====================================================================
$MasterPath = "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SQL_MASTER"
$DeptBasePath = "F:\PaverOS\GrupoPaver\Departamentos"
$LogPath = "$MasterPath\..\SYNC_DAEMON\sync_logs"
$TimestampFormat = "yyyy-MM-dd HH:mm:ss UTC"

$ErrorActionPreference = "Continue"
$DebugPreference = "SilentlyContinue"

# =====================================================================
# FUNCION: Initialize Log
# =====================================================================
function Initialize-SyncLog {
    param([string]$LogDir)

    if (-not (Test-Path $LogDir)) {
        New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
    }

    $LogFile = "$LogDir\SYNC_MASTER_$(Get-Date -Format 'yyyy_MM_dd').log"
    return $LogFile
}

# =====================================================================
# FUNCION: Log Entry
# =====================================================================
function Write-SyncLog {
    param(
        [string]$Message,
        [string]$Level = "INFO",
        [string]$LogFile
    )

    $Timestamp = Get-Date -Format $TimestampFormat
    $LogEntry = "[$Timestamp] [$Level] $Message"

    Add-Content -Path $LogFile -Value $LogEntry
    Write-Host $LogEntry -ForegroundColor $(
        if ($Level -eq "ERROR") { "Red" }
        elseif ($Level -eq "WARNING") { "Yellow" }
        elseif ($Level -eq "SUCCESS") { "Green" }
        else { "White" }
    )
}

# =====================================================================
# FUNCION: Compute File Hashes
# =====================================================================
function Get-FileHashManifest {
    param([string]$MasterPath)

    $Manifest = @{
        schema = ""
        procs = ""
        triggers = ""
        timestamp = (Get-Date -Format $TimestampFormat)
    }

    $SchemaFile = "$MasterPath\V_MITOCHONDRIAL_DIES_SCHEMA.sql"
    $ProcsFile = "$MasterPath\V_MITOCHONDRIAL_DIES_PROCS.sql"
    $TriggersFile = "$MasterPath\V_MITOCHONDRIAL_DIES_TRIGGERS.sql"

    if (Test-Path $SchemaFile) {
        $Manifest.schema = (Get-FileHash $SchemaFile -Algorithm SHA256).Hash
    } else {
        $Manifest.schema = "FILE_NOT_FOUND"
    }

    if (Test-Path $ProcsFile) {
        $Manifest.procs = (Get-FileHash $ProcsFile -Algorithm SHA256).Hash
    } else {
        $Manifest.procs = "FILE_NOT_FOUND"
    }

    if (Test-Path $TriggersFile) {
        $Manifest.triggers = (Get-FileHash $TriggersFile -Algorithm SHA256).Hash
    } else {
        $Manifest.triggers = "FILE_NOT_FOUND"
    }

    return $Manifest
}

# =====================================================================
# FUNCION: Update Department Manifest
# =====================================================================
function Update-DepartmentManifest {
    param(
        [string]$DeptPath,
        [hashtable]$NewManifest,
        [string]$LogFile
    )

    $ManifestFile = "$DeptPath\SQL\sync_manifest.json"
    $ManifestJson = $NewManifest | ConvertTo-Json

    try {
        Set-Content -Path $ManifestFile -Value $ManifestJson -Force
        Write-SyncLog "Updated manifest: $ManifestFile" "SUCCESS" $LogFile
        return $true
    } catch {
        Write-SyncLog "ERROR updating manifest: $_" "ERROR" $LogFile
        return $false
    }
}

# =====================================================================
# FUNCION: Sync Single File
# =====================================================================
function Sync-SingleFile {
    param(
        [string]$SourceFile,
        [string]$DestFile,
        [string]$FileName,
        [string]$LogFile
    )

    try {
        Copy-Item $SourceFile $DestFile -Force
        Write-SyncLog "Synced $FileName to departmental cache" "SUCCESS" $LogFile
        return $true
    } catch {
        Write-SyncLog "ERROR syncing $FileName: $_" "ERROR" $LogFile
        return $false
    }
}

# =====================================================================
# FUNCION: Record Sync Event
# =====================================================================
function Record-SyncEvent {
    param(
        [string]$DeptName,
        [string]$Status,
        [string]$Details,
        [string]$DeptPath,
        [string]$LogFile
    )

    $SyncLogFile = "$DeptPath\SQL\sync_log.csv"
    $Timestamp = Get-Date -Format $TimestampFormat
    $CsvEntry = "$Timestamp,$DeptName,$Status,$Details"

    if (-not (Test-Path $SyncLogFile)) {
        Add-Content -Path $SyncLogFile -Value "Timestamp,Department,Status,Details"
    }

    Add-Content -Path $SyncLogFile -Value $CsvEntry
    Write-SyncLog "Recorded sync event: $DeptName - $Status" "INFO" $LogFile
}

# =====================================================================
# MAIN SYNC LOGIC
# =====================================================================

$SyncLog = Initialize-SyncLog -LogDir $LogPath
Write-SyncLog "=== SYNC CYCLE STARTED ===" "INFO" $SyncLog
Write-SyncLog "Sync Interval: $SyncIntervalMinutes minutes" "INFO" $SyncLog

# Compute master checksums
$MasterManifest = Get-FileHashManifest -MasterPath $MasterPath
Write-SyncLog "Master manifest computed: schema=$($MasterManifest.schema.Substring(0,16))..." "INFO" $SyncLog

# Track statistics
$SyncStats = @{
    DepartmentsProcessed = 0
    SyncsPerformed = 0
    ErrorsEncountered = 0
    DepartmentsOffline = 0
}

# Process each department
foreach ($Dept in $DeptNames.Split(',').Trim()) {
    $DeptPath = "$DeptBasePath\$Dept"
    $DeptSqlPath = "$DeptPath\SQL"
    $DeptConfigPath = "$DeptPath\CONFIGS"

    Write-SyncLog "Processing department: $Dept" "INFO" $SyncLog
    $SyncStats.DepartmentsProcessed++

    # Check if department path exists
    if (-not (Test-Path $DeptPath)) {
        Write-SyncLog "Department path not found: $DeptPath" "WARNING" $SyncLog
        continue
    }

    # Check if department is online (look for connection indicator)
    $LastSyncFile = "$DeptConfigPath\last_sync_timestamp.txt"
    $IsOnline = $true

    if (Test-Path $LastSyncFile) {
        $LastSync = Get-Content $LastSyncFile -Raw
        $LastSyncTime = [datetime]::ParseExact($LastSync.Trim(), $TimestampFormat, $null)
        $MinutesSinceSync = [math]::Round((New-TimeSpan -Start $LastSyncTime -End (Get-Date)).TotalMinutes)

        # If last sync > 2x SyncInterval, mark as offline
        if ($MinutesSinceSync -gt ($SyncIntervalMinutes * 2)) {
            $IsOnline = $false
            $SyncStats.DepartmentsOffline++
            Write-SyncLog "$Dept appears OFFLINE (last sync $MinutesSinceSync min ago)" "WARNING" $SyncLog
        }
    }

    # Check critical: max 2 departments offline simultaneously
    if ($SyncStats.DepartmentsOffline -gt 2) {
        Write-SyncLog "CRITICAL: More than 2 departments offline!" "ERROR" $SyncLog
        # Send alert email
        try {
            $AlertBody = @"
CRITICAL ALERT: Multiple Departments Offline

Departments Offline: $($SyncStats.DepartmentsOffline)
Sync Cycle: $(Get-Date -Format $TimestampFormat)

Action Required: Verify network connectivity and department status.
"@
            Send-EmailAlert -To $AlertEmail -Subject "CRITICAL: Multiple Departments Offline" -Body $AlertBody -SMTPServer $SMTPServer
        } catch {
            Write-SyncLog "Could not send alert email: $_" "ERROR" $SyncLog
        }
    }

    # Read departmental manifest (if exists)
    $DeptManifestFile = "$DeptSqlPath\sync_manifest.json"
    $DeptManifest = @{ schema = ""; procs = ""; triggers = ""; timestamp = "" }

    if (Test-Path $DeptManifestFile) {
        try {
            $DeptManifest = ConvertFrom-Json (Get-Content $DeptManifestFile -Raw)
        } catch {
            Write-SyncLog "Could not parse departmental manifest: $_" "WARNING" $SyncLog
        }
    }

    # Detect changes and sync
    $FilesToSync = @()
    $NeedsSync = $false

    if ($MasterManifest.schema -ne $DeptManifest.schema) {
        Write-SyncLog "  → Schema NEEDS SYNC (hash mismatch)" "INFO" $SyncLog
        $FilesToSync += @{ Source = "$MasterPath\V_MITOCHONDRIAL_DIES_SCHEMA.sql"; Dest = "$DeptSqlPath\schema_local_cache.sql"; Name = "schema" }
        $NeedsSync = $true
    }

    if ($MasterManifest.procs -ne $DeptManifest.procs) {
        Write-SyncLog "  → Procs NEEDS SYNC (hash mismatch)" "INFO" $SyncLog
        $FilesToSync += @{ Source = "$MasterPath\V_MITOCHONDRIAL_DIES_PROCS.sql"; Dest = "$DeptSqlPath\procs_local_cache.sql"; Name = "procs" }
        $NeedsSync = $true
    }

    if ($MasterManifest.triggers -ne $DeptManifest.triggers) {
        Write-SyncLog "  → Triggers NEEDS SYNC (hash mismatch)" "INFO" $SyncLog
        $FilesToSync += @{ Source = "$MasterPath\V_MITOCHONDRIAL_DIES_TRIGGERS.sql"; Dest = "$DeptSqlPath\triggers_local_cache.sql"; Name = "triggers" }
        $NeedsSync = $true
    }

    # Perform syncs
    if ($NeedsSync) {
        foreach ($File in $FilesToSync) {
            $Success = Sync-SingleFile -SourceFile $File.Source -DestFile $File.Dest -FileName $File.Name -LogFile $SyncLog
            if ($Success) {
                $SyncStats.SyncsPerformed++
                Record-SyncEvent -DeptName $Dept -Status "SYNCED" -Details $File.Name -DeptPath $DeptPath -LogFile $SyncLog
            } else {
                $SyncStats.ErrorsEncountered++
            }
        }

        # Update manifest
        Update-DepartmentManifest -DeptPath $DeptPath -NewManifest $MasterManifest -LogFile $SyncLog

        # Update last sync timestamp
        Set-Content -Path "$DeptConfigPath\last_sync_timestamp.txt" -Value (Get-Date -Format $TimestampFormat) -Force

    } else {
        Write-SyncLog "  $Dept already in sync" "SUCCESS" $SyncLog
        Record-SyncEvent -DeptName $Dept -Status "ALREADY_SYNCED" -Details "All files identical" -DeptPath $DeptPath -LogFile $SyncLog
    }
}

# =====================================================================
# FINAL REPORT
# =====================================================================

$FinalReport = @"
=== SYNC CYCLE COMPLETE ===
Timestamp: $(Get-Date -Format $TimestampFormat)
Departments Processed: $($SyncStats.DepartmentsProcessed)
Syncs Performed: $($SyncStats.SyncsPerformed)
Errors: $($SyncStats.ErrorsEncountered)
Departments Offline: $($SyncStats.DepartmentsOffline)
Status: $(if ($SyncStats.ErrorsEncountered -eq 0) { "SUCCESS" } else { "COMPLETED_WITH_ERRORS" })
"@

Write-SyncLog $FinalReport "SUCCESS" $SyncLog

# Record central sync history
$MasterSyncHistory = "$MasterPath\..\SYNC_DAEMON\sync_logs\MASTER_SYNC_HISTORY.csv"
if (-not (Test-Path $MasterSyncHistory)) {
    Add-Content -Path $MasterSyncHistory -Value "Timestamp,DepartmentsProcessed,SyncsPerformed,Errors,OfflineDepts,Status"
}

$HistoryEntry = "$(Get-Date -Format $TimestampFormat),$($SyncStats.DepartmentsProcessed),$($SyncStats.SyncsPerformed),$($SyncStats.ErrorsEncountered),$($SyncStats.DepartmentsOffline),$(if ($SyncStats.ErrorsEncountered -eq 0) { 'SUCCESS' } else { 'ERRORS' })"
Add-Content -Path $MasterSyncHistory -Value $HistoryEntry

Write-Host "`n$FinalReport"
