# =============================================================================
# GAP 7: Log Rotation & Disk Retention — PaverOS
# Equivalent to: /etc/logrotate.d/paver-backend
# Schedule: Daily at 02:00 via Windows Task Scheduler
# Policy:  daily | gzip | size trigger 500 MB | keep 30 days
# Author:  GAP-7 implementation 2026-06-30
# =============================================================================
#Requires -Version 5.1

[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$LogDir       = "F:\PaverOS\GrupoPaver\logs",
    [string]$ArchiveDir   = "F:\PaverOS\GrupoPaver\logs\archive",
    [int]$RetentionDays   = 30,
    [int]$SizeTriggerMB   = 500,
    [string]$ReportLog    = "F:\PaverOS\GrupoPaver\logs\gap7-logrotate-report.log",
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ---- helpers ----------------------------------------------------------------
function Write-Report {
    param([string]$Msg, [string]$Level = "INFO")
    $ts  = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $line = "[$ts][$Level] $Msg"
    Write-Host $line
    Add-Content -Path $ReportLog -Value $line -Encoding UTF8
}

function Get-GzipPath { param([string]$src) return "$src.gz" }

function Compress-FileToGzip {
    param([string]$SourcePath, [string]$DestPath)
    $srcStream  = [System.IO.File]::OpenRead($SourcePath)
    $dstStream  = [System.IO.File]::Create($DestPath)
    $gzipStream = New-Object System.IO.Compression.GzipStream($dstStream, [System.IO.Compression.CompressionMode]::Compress)
    try   { $srcStream.CopyTo($gzipStream) }
    finally {
        $gzipStream.Dispose()
        $dstStream.Dispose()
        $srcStream.Dispose()
    }
}

# ---- bootstrap --------------------------------------------------------------
Write-Report "=== GAP-7 LogRotate START ==="
Write-Report "LogDir=$LogDir | Archive=$ArchiveDir | RetentionDays=$RetentionDays | SizeTriggerMB=$SizeTriggerMB | DryRun=$DryRun"

if (-not (Test-Path $ArchiveDir)) {
    if (-not $DryRun) { New-Item -ItemType Directory -Path $ArchiveDir -Force | Out-Null }
    Write-Report "Created archive directory: $ArchiveDir"
}

$stats = @{ Rotated = 0; Compressed = 0; Deleted = 0; BytesSaved = 0 }
$now   = Get-Date

# ---- PHASE 1: Rotate active logs that exceed size threshold ----------------
Write-Report "--- Phase 1: Size-triggered rotation (threshold: ${SizeTriggerMB} MB) ---"

$activePatterns = @("backend-service.out.log", "backend-service.err.log",
                    "nginx-service.out.log",    "nginx-service.err.log",
                    "watchdog*.log")

foreach ($pattern in $activePatterns) {
    Get-ChildItem -Path $LogDir -Filter $pattern -File -ErrorAction SilentlyContinue | ForEach-Object {
        $fileMB = [math]::Round($_.Length / 1MB, 2)
        if ($fileMB -ge $SizeTriggerMB) {
            $stamp      = $now.ToString("yyyyMMddTHHmmss")
            $rotated    = Join-Path $ArchiveDir ("{0}-{1}.log" -f $_.BaseName, $stamp)
            $compressed = "$rotated.gz"

            Write-Report "Rotating $($_.Name) ($fileMB MB) -> $([System.IO.Path]::GetFileName($compressed))"

            if (-not $DryRun) {
                # Move (rename) the log; service keeps writing to same path (NSSM reopens)
                Move-Item -Path $_.FullName -Destination $rotated -Force

                # Compress rotated file
                Compress-FileToGzip -SourcePath $rotated -DestPath $compressed
                Remove-Item -Path $rotated -Force

                $stats.Rotated++
                $stats.Compressed++
                $stats.BytesSaved += $_.Length
            }
        }
    }
}

# ---- PHASE 2: Compress already-rotated .log files not yet gzipped ----------
Write-Report "--- Phase 2: Compress uncompressed rotated logs ---"

# Rotated logs in main logs dir (NSSM pattern: name-TIMESTAMP.log)
$rotatedInMain = Get-ChildItem -Path $LogDir -Filter "*-2026*.log" -File -ErrorAction SilentlyContinue
$rotatedInMain += Get-ChildItem -Path $LogDir -Filter "*-2025*.log" -File -ErrorAction SilentlyContinue

foreach ($f in $rotatedInMain) {
    $destGz = Join-Path $ArchiveDir ("$($f.BaseName).gz")
    if (-not (Test-Path $destGz)) {
        $fileMB = [math]::Round($f.Length / 1MB, 2)
        Write-Report "Compressing rotated log: $($f.Name) ($fileMB MB)"
        if (-not $DryRun) {
            Compress-FileToGzip -SourcePath $f.FullName -DestPath $destGz
            Remove-Item -Path $f.FullName -Force
            $stats.Compressed++
            $stats.BytesSaved += $f.Length
        }
    }
}

# ---- PHASE 3: Delete archives older than RetentionDays ---------------------
Write-Report "--- Phase 3: Purge archives older than $RetentionDays days ---"

$cutoff = $now.AddDays(-$RetentionDays)

Get-ChildItem -Path $ArchiveDir -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
    $_.LastWriteTime -lt $cutoff
} | ForEach-Object {
    $ageDays = [math]::Round(($now - $_.LastWriteTime).TotalDays, 1)
    Write-Report "Deleting expired archive: $($_.Name) (age: $ageDays days)" "WARN"
    if (-not $DryRun) {
        $stats.BytesSaved += $_.Length
        Remove-Item -Path $_.FullName -Force
        $stats.Deleted++
    }
}

# ---- PHASE 4: Disk usage report --------------------------------------------
Write-Report "--- Phase 4: Disk usage monitoring ---"

$drive     = Get-PSDrive F -ErrorAction SilentlyContinue
$usedGB    = [math]::Round($drive.Used  / 1GB, 2)
$freeGB    = [math]::Round($drive.Free  / 1GB, 2)
$totalGB   = [math]::Round(($drive.Used + $drive.Free) / 1GB, 2)
$usedPct   = [math]::Round($drive.Used / ($drive.Used + $drive.Free) * 100, 1)

$logsizeMB  = [math]::Round((Get-ChildItem $LogDir -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1MB, 1)
$backupGB   = [math]::Round((Get-ChildItem "F:\Backups\" -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1GB, 2)

Write-Report "Disk F: used=$usedGB GB free=$freeGB GB total=$totalGB GB pct=$usedPct%"
Write-Report "Logs size: $logsizeMB MB | Backups: $backupGB GB"

# Alert thresholds (mirrors alert_thresholds table, disk_usage_percent=85)
if ($usedPct -ge 95) {
    Write-Report "CRITICAL: Disk usage $usedPct% >= 95% — IMMEDIATE ACTION REQUIRED" "CRITICAL"
} elseif ($usedPct -ge 85) {
    Write-Report "WARNING: Disk usage $usedPct% >= 85% — alertas-paveros@paver.es" "WARN"
}

# ---- Summary ----------------------------------------------------------------
$savedMB = [math]::Round($stats.BytesSaved / 1MB, 1)
Write-Report "=== GAP-7 LogRotate COMPLETE: rotated=$($stats.Rotated) compressed=$($stats.Compressed) deleted=$($stats.Deleted) saved=${savedMB}MB disk=${usedPct}% ==="

# Return structured result for caller
@{
    status        = if ($usedPct -ge 95) { "CRITICAL" } elseif ($usedPct -ge 85) { "WARNING" } else { "OK" }
    disk_used_pct = $usedPct
    disk_free_gb  = $freeGB
    logs_size_mb  = $logsizeMB
    backups_gb    = $backupGB
    rotated       = $stats.Rotated
    compressed    = $stats.Compressed
    deleted       = $stats.Deleted
    saved_mb      = $savedMB
    timestamp     = $now.ToString("yyyy-MM-ddTHH:mm:ssZ")
}
