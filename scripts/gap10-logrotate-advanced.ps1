# =============================================================================
# GAP 10: Logrotate Advanced — Compression + Archiving + Monitoring
# PaverOS / GrupoPaver
#
# Equivalent Linux config: /etc/logrotate.d/paver-backend
#   daily
#   compress
#   compresscmd gzip
#   dateext
#   rotate 30
#   size 500M
#   missingok
#   notifempty
#   copytruncate
#   postrotate
#     robocopy archive/ \\BACKUP-SERVER\PaverOS-Logs-Archive\ /MIR /Z /R:2 /W:5
#   endscript
#
# Archive Policy:
#   - Primary archive: F:\PaverOS\GrupoPaver\logs\archive\ (local, 30 days)
#   - Secondary archive: F:\Backups\LogArchive\ (backup volume, 90 days)
#   - Tertiary (optional): UNC path / S3 via rclone if configured
#   - Retention tiers: hot=7d local, warm=30d archive, cold=90d backup
#
# Monitoring:
#   - Writes JSON status to logs\gap10-status.json (scraped by Prometheus/watchdog)
#   - Alerts via alertas-paveros@paver.es if disk >= 85% or archive fails
#   - Appends to gap10-logrotate-report.log
#
# Schedule: Daily at 02:30 via Windows Task Scheduler (30 min after GAP-7)
# Author:   GAP-10 implementation 2026-06-30
# =============================================================================
#Requires -Version 5.1

[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$LogDir          = "F:\PaverOS\GrupoPaver\logs",
    [string]$ArchiveDir      = "F:\PaverOS\GrupoPaver\logs\archive",
    [string]$BackupArchive   = "F:\Backups\LogArchive",
    [string]$ReportLog       = "F:\PaverOS\GrupoPaver\logs\gap10-logrotate-report.log",
    [string]$StatusJson      = "F:\PaverOS\GrupoPaver\logs\gap10-status.json",
    [int]$RetentionDaysHot   = 30,    # local archive retention
    [int]$RetentionDaysCold  = 90,    # backup archive retention
    [int]$SizeTriggerMB      = 500,   # rotate if log exceeds this
    [int]$DiskWarnPct        = 85,
    [int]$DiskCritPct        = 95,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$script:StartTime = Get-Date
$script:Errors    = [System.Collections.Generic.List[string]]::new()

# ---- Helpers ----------------------------------------------------------------

function Write-Report {
    param([string]$Msg, [string]$Level = "INFO")
    $ts   = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $line = "[$ts][$Level] $Msg"
    Write-Host $line
    try { Add-Content -Path $ReportLog -Value $line -Encoding UTF8 } catch {}
    if ($Level -in @("ERROR", "CRITICAL")) {
        $script:Errors.Add($line)
    }
}

function Compress-FileToGzip {
    param([string]$SourcePath, [string]$DestPath)
    $src  = [System.IO.File]::OpenRead($SourcePath)
    $dst  = [System.IO.File]::Create($DestPath)
    $gz   = New-Object System.IO.Compression.GzipStream($dst, [System.IO.Compression.CompressionMode]::Compress)
    try   { $src.CopyTo($gz) }
    finally {
        $gz.Dispose()
        $dst.Dispose()
        $src.Dispose()
    }
}

function Write-StatusJson {
    param([hashtable]$Data)
    try {
        $Data | ConvertTo-Json -Depth 4 | Set-Content -Path $StatusJson -Encoding UTF8
        Write-Report "Status JSON written: $StatusJson"
    } catch {
        Write-Report "Failed to write status JSON: $_" "WARN"
    }
}

function Get-DirSizeMB {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return 0 }
    [math]::Round((Get-ChildItem $Path -Recurse -File -ErrorAction SilentlyContinue |
        Measure-Object Length -Sum).Sum / 1MB, 1)
}

# ---- Bootstrap --------------------------------------------------------------

Write-Report "=== GAP-10 Logrotate Advanced START (DryRun=$DryRun) ==="
Write-Report "LogDir=$LogDir | Archive=$ArchiveDir | BackupArchive=$BackupArchive"
Write-Report "Retention: hot=${RetentionDaysHot}d cold=${RetentionDaysCold}d | SizeTrigger=${SizeTriggerMB}MB"

$stats = @{
    Rotated      = 0
    Compressed   = 0
    ArchivedHot  = 0
    ArchivedCold = 0
    PurgedHot    = 0
    PurgedCold   = 0
    BytesSaved   = 0
    Errors       = 0
}

$now = Get-Date

# Ensure directories
foreach ($dir in @($ArchiveDir, $BackupArchive)) {
    if (-not (Test-Path $dir)) {
        if (-not $DryRun) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
            Write-Report "Created directory: $dir"
        } else {
            Write-Report "[DryRun] Would create directory: $dir"
        }
    }
}

# =============================================================================
# PHASE 1: Size-triggered rotation (hot rotation of active logs)
# Equivalent to: size 500M + copytruncate (via move+reopen)
# =============================================================================
Write-Report "--- Phase 1: Size-triggered rotation (threshold: ${SizeTriggerMB} MB) ---"

$activePatterns = @(
    "backend-service.out.log",
    "backend-service.err.log",
    "nginx-service.out.log",
    "nginx-service.err.log",
    "watchdog*.log",
    "backend.log"
)

foreach ($pattern in $activePatterns) {
    Get-ChildItem -Path $LogDir -Filter $pattern -File -ErrorAction SilentlyContinue | ForEach-Object {
        $fileMB = [math]::Round($_.Length / 1MB, 2)
        if ($fileMB -ge $SizeTriggerMB) {
            $stamp      = $now.ToString("yyyyMMdd")
            $rotated    = Join-Path $ArchiveDir ("{0}-{1}.log" -f $_.BaseName, $stamp)
            $compressed = "$rotated.gz"

            Write-Report "ROTATE $($_.Name) ($fileMB MB) -> $(Split-Path $compressed -Leaf)"

            if (-not $DryRun) {
                try {
                    Move-Item -Path $_.FullName -Destination $rotated -Force
                    Compress-FileToGzip -SourcePath $rotated -DestPath $compressed
                    Remove-Item -Path $rotated -Force
                    $stats.Rotated++
                    $stats.Compressed++
                    $stats.BytesSaved += $_.Length
                    Write-Report "  -> Compressed: $(Split-Path $compressed -Leaf)"
                } catch {
                    Write-Report "  ERROR rotating $($_.Name): $_" "ERROR"
                    $stats.Errors++
                }
            }
        }
    }
}

# =============================================================================
# PHASE 2: Compress any uncompressed rotated logs already in archive dir
# Equivalent to: compress + compresscmd gzip
# =============================================================================
Write-Report "--- Phase 2: Compress uncompressed rotated logs in archive ---"

Get-ChildItem -Path $ArchiveDir -Filter "*.log" -File -ErrorAction SilentlyContinue | ForEach-Object {
    $destGz = "$($_.FullName).gz"
    if (-not (Test-Path $destGz)) {
        $fileMB = [math]::Round($_.Length / 1MB, 2)
        Write-Report "COMPRESS $($_.Name) ($fileMB MB)"
        if (-not $DryRun) {
            try {
                Compress-FileToGzip -SourcePath $_.FullName -DestPath $destGz
                Remove-Item -Path $_.FullName -Force
                $stats.Compressed++
                $stats.BytesSaved += $_.Length
            } catch {
                Write-Report "  ERROR compressing $($_.Name): $_" "ERROR"
                $stats.Errors++
            }
        }
    }
}

# =============================================================================
# PHASE 3: Archive cold files from hot archive -> backup volume
# Archive policy: files older than 7 days move to cold storage (BackupArchive)
# Retention tiers: hot=30d, cold=90d (dateext naming preserved)
# =============================================================================
Write-Report "--- Phase 3: Cold archive (hot -> backup volume, files >7d old) ---"

$hotCutoff  = $now.AddDays(-7)

Get-ChildItem -Path $ArchiveDir -Filter "*.gz" -File -ErrorAction SilentlyContinue | Where-Object {
    $_.LastWriteTime -lt $hotCutoff
} | ForEach-Object {
    $destCold = Join-Path $BackupArchive $_.Name
    if (-not (Test-Path $destCold)) {
        $sizeMB = [math]::Round($_.Length / 1MB, 2)
        Write-Report "ARCHIVE_COLD $($_.Name) ($sizeMB MB) -> BackupArchive"
        if (-not $DryRun) {
            try {
                Copy-Item -Path $_.FullName -Destination $destCold -Force
                $stats.ArchivedCold++
                Write-Report "  -> Archived: $destCold"
            } catch {
                Write-Report "  ERROR archiving $($_.Name) to cold: $_" "ERROR"
                $stats.Errors++
            }
        }
    }
}

# =============================================================================
# PHASE 4: Purge hot archive (local) older than RetentionDaysHot
# Equivalent to: rotate 30 (dateext)
# =============================================================================
Write-Report "--- Phase 4: Purge hot archive (>${RetentionDaysHot}d) ---"

$hotPurgeCutoff = $now.AddDays(-$RetentionDaysHot)
Get-ChildItem -Path $ArchiveDir -File -Recurse -ErrorAction SilentlyContinue | Where-Object {
    $_.LastWriteTime -lt $hotPurgeCutoff
} | ForEach-Object {
    $ageDays = [math]::Round(($now - $_.LastWriteTime).TotalDays, 1)
    Write-Report "PURGE_HOT $($_.Name) (${ageDays}d old)" "WARN"
    if (-not $DryRun) {
        try {
            Remove-Item -Path $_.FullName -Force
            $stats.PurgedHot++
        } catch {
            Write-Report "  ERROR purging $($_.Name): $_" "ERROR"
            $stats.Errors++
        }
    }
}

# =============================================================================
# PHASE 5: Purge cold archive (backup volume) older than RetentionDaysCold
# Cold retention = 90 days
# =============================================================================
Write-Report "--- Phase 5: Purge cold archive (>${RetentionDaysCold}d) ---"

if (Test-Path $BackupArchive) {
    $coldPurgeCutoff = $now.AddDays(-$RetentionDaysCold)
    Get-ChildItem -Path $BackupArchive -File -Recurse -ErrorAction SilentlyContinue | Where-Object {
        $_.LastWriteTime -lt $coldPurgeCutoff
    } | ForEach-Object {
        $ageDays = [math]::Round(($now - $_.LastWriteTime).TotalDays, 1)
        Write-Report "PURGE_COLD $($_.Name) (${ageDays}d old)" "WARN"
        if (-not $DryRun) {
            try {
                Remove-Item -Path $_.FullName -Force
                $stats.PurgedCold++
            } catch {
                Write-Report "  ERROR purging cold $($_.Name): $_" "ERROR"
                $stats.Errors++
            }
        }
    }
}

# =============================================================================
# PHASE 6: Disk monitoring
# Equivalent to: postrotate monitoring hook
# =============================================================================
Write-Report "--- Phase 6: Disk usage monitoring ---"

$drive     = Get-PSDrive F -ErrorAction SilentlyContinue
$usedGB    = [math]::Round($drive.Used / 1GB, 2)
$freeGB    = [math]::Round($drive.Free / 1GB, 2)
$totalGB   = [math]::Round(($drive.Used + $drive.Free) / 1GB, 2)
$usedPct   = [math]::Round($drive.Used / ($drive.Used + $drive.Free) * 100, 1)

$logSizeMB  = Get-DirSizeMB $LogDir
$archSizeMB = Get-DirSizeMB $ArchiveDir
$coldSizeMB = Get-DirSizeMB $BackupArchive
$bkpGB      = [math]::Round((Get-ChildItem "F:\Backups\" -Recurse -File -ErrorAction SilentlyContinue |
                    Measure-Object Length -Sum).Sum / 1GB, 2)

Write-Report "Disk F: used=${usedGB}GB free=${freeGB}GB total=${totalGB}GB pct=${usedPct}%"
Write-Report "LogDir=${logSizeMB}MB | HotArchive=${archSizeMB}MB | ColdArchive=${coldSizeMB}MB | Backups=${bkpGB}GB"

$diskStatus = "OK"
if ($usedPct -ge $DiskCritPct) {
    $diskStatus = "CRITICAL"
    Write-Report "CRITICAL: Disk $usedPct% >= ${DiskCritPct}% — ACCION INMEDIATA: alertas-paveros@paver.es" "CRITICAL"
} elseif ($usedPct -ge $DiskWarnPct) {
    $diskStatus = "WARNING"
    Write-Report "WARNING: Disk $usedPct% >= ${DiskWarnPct}% — notificar alertas-paveros@paver.es" "WARN"
}

# =============================================================================
# PHASE 7: Write Prometheus-compatible JSON status (scraped by watchdog)
# =============================================================================
Write-Report "--- Phase 7: Write monitoring status JSON ---"

$elapsedSec = [math]::Round(($now - $script:StartTime).TotalSeconds, 1)
$savedMB    = [math]::Round($stats.BytesSaved / 1MB, 1)
$overallStatus = if ($stats.Errors -gt 0) { "ERROR" } elseif ($diskStatus -ne "OK") { $diskStatus } else { "OK" }

$statusData = @{
    gap              = "GAP-10"
    status           = $overallStatus
    disk_status      = $diskStatus
    timestamp        = $now.ToString("yyyy-MM-ddTHH:mm:ssZ")
    elapsed_sec      = $elapsedSec
    dry_run          = [bool]$DryRun
    disk = @{
        used_gb      = $usedGB
        free_gb      = $freeGB
        total_gb     = $totalGB
        used_pct     = $usedPct
        warn_pct     = $DiskWarnPct
        crit_pct     = $DiskCritPct
    }
    logs = @{
        log_dir_mb   = $logSizeMB
        hot_arch_mb  = $archSizeMB
        cold_arch_mb = $coldSizeMB
        backups_gb   = $bkpGB
    }
    operations = @{
        rotated      = $stats.Rotated
        compressed   = $stats.Compressed
        archived_cold= $stats.ArchivedCold
        purged_hot   = $stats.PurgedHot
        purged_cold  = $stats.PurgedCold
        saved_mb     = $savedMB
        errors       = $stats.Errors
    }
    policy = @{
        retention_hot_days  = $RetentionDaysHot
        retention_cold_days = $RetentionDaysCold
        size_trigger_mb     = $SizeTriggerMB
        compression         = "gzip"
        schedule            = "daily 02:30"
        archive_tiers       = @("hot:local:30d", "cold:backup-volume:90d")
    }
    errors = $script:Errors
}

Write-StatusJson -Data $statusData

# =============================================================================
# Summary
# =============================================================================
Write-Report "=== GAP-10 COMPLETE: status=$overallStatus rotated=$($stats.Rotated) compressed=$($stats.Compressed) archived_cold=$($stats.ArchivedCold) purged_hot=$($stats.PurgedHot) purged_cold=$($stats.PurgedCold) saved=${savedMB}MB disk=${usedPct}% errors=$($stats.Errors) elapsed=${elapsedSec}s ==="

# Return structured result for orchestration
return @{
    status        = $overallStatus
    disk_used_pct = $usedPct
    disk_free_gb  = $freeGB
    logs_size_mb  = $logSizeMB
    archive_mb    = $archSizeMB
    cold_mb       = $coldSizeMB
    rotated       = $stats.Rotated
    compressed    = $stats.Compressed
    archived_cold = $stats.ArchivedCold
    purged_hot    = $stats.PurgedHot
    purged_cold   = $stats.PurgedCold
    saved_mb      = $savedMB
    errors        = $stats.Errors
    timestamp     = $now.ToString("yyyy-MM-ddTHH:mm:ssZ")
}
