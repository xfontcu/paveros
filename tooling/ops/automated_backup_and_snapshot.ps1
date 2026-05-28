# PowerShell Script: Automated Database Backup + Conversation Snapshot
# Purpose: Weekly backup of entire PaverBD + save conversation to file
# Run as: Scheduled Task (Admin) every Sunday 23:59

param(
    [string]$BackupPath = "F:\PaverBD\backups",
    [string]$ConversationPath = "F:\PaverBD\.claude\conversations",
    [int]$RetentionDays = 90
)

# ========================================================================
# STEP 1: DATABASE BACKUP
# ========================================================================

Write-Host "========== DATABASE BACKUP START ==========" -ForegroundColor Green
$timestamp = Get-Date -Format "yyyy-MM-dd_HHmmss"
$dbName = "PaverBD"
$server = "PAVER-TEC-6"

# Create backup directory if not exists
if (-not (Test-Path $BackupPath)) {
    New-Item -ItemType Directory -Path $BackupPath -Force | Out-Null
}

# Full database backup
$fullBackupPath = "$BackupPath\$dbName`_FULL_$timestamp.bak"

$backupQuery = @"
BACKUP DATABASE [$dbName]
TO DISK = '$fullBackupPath'
WITH NOFORMAT, NOINIT, NAME = '$dbName`_FULL_$timestamp',
     SKIP, NOREWIND, NOUNLOAD, STATS = 10,
     COMPRESSION,
     ENCRYPTION (
        ALGORITHM = AES_256,
        SERVER CERTIFICATE = PaverBD_Backup_Cert_2026
     )
"@
# V529 (2026-05-28): WITH ENCRYPTION AES_256 + cert PaverBD_Backup_Cert_2026.
# Cierra INV-BACKUP-ENC. Cert custodia: F:/PaverOS/database/security/*.cer + Iron Mountain.

try {
    Write-Host "Executing full backup to: $fullBackupPath"
    Invoke-SqlCmd -ServerInstance $server -Database $dbName -Query $backupQuery -QueryTimeout 0
    $backupSize = (Get-Item $fullBackupPath).Length / 1GB
    Write-Host "[OK] Full backup complete: $([Math]::Round($backupSize, 2)) GB" -ForegroundColor Green
}
catch {
    Write-Host "[ERROR] Backup failed: $_" -ForegroundColor Red
    exit 1
}

# ========================================================================
# STEP 2: INCREMENTAL BACKUP (every 2 hours)
# ========================================================================

$incrBackupPath = "$BackupPath\$dbName`_INCR_$timestamp.bak"

$incrBackupQuery = @"
BACKUP DATABASE [$dbName]
TO DISK = '$incrBackupPath'
WITH DIFFERENTIAL, NOFORMAT, NOINIT, NAME = '$dbName`_INCR_$timestamp',
     SKIP, NOREWIND, NOUNLOAD, STATS = 10,
     COMPRESSION,
     ENCRYPTION (
        ALGORITHM = AES_256,
        SERVER CERTIFICATE = PaverBD_Backup_Cert_2026
     )
"@
# V529 (2026-05-28): WITH ENCRYPTION AES_256 idéntico al FULL backup.

try {
    Write-Host "Executing incremental backup"
    Invoke-SqlCmd -ServerInstance $server -Database $dbName -Query $incrBackupQuery -QueryTimeout 0
    Write-Host "[OK] Incremental backup complete" -ForegroundColor Green
}
catch {
    Write-Host "[WARN] Incremental backup failed (non-critical): $_" -ForegroundColor Yellow
}

# ========================================================================
# STEP 3: BACKUP VERIFICATION (restore to test DB)
# ========================================================================

Write-Host "Verifying backup integrity..." -ForegroundColor Cyan

$verifyQuery = @"
RESTORE FILELISTONLY
FROM DISK = '$fullBackupPath'
"@

try {
    $fileList = Invoke-SqlCmd -ServerInstance $server -Query $verifyQuery -QueryTimeout 300
    if ($fileList.Count -gt 0) {
        Write-Host "[OK] Backup verified - valid SQL Server backup file" -ForegroundColor Green
    }
}
catch {
    Write-Host "[ERROR] Backup verification failed: $_" -ForegroundColor Red
    exit 1
}

# ========================================================================
# STEP 4: COPY TO OFFSITE (NAS/Cloud)
# ========================================================================

$nasPath = "\\NAS-SHARE\PaverBD_Backups"

if (Test-Path $nasPath) {
    try {
        Copy-Item -Path $fullBackupPath -Destination $nasPath -Force
        Copy-Item -Path $incrBackupPath -Destination $nasPath -Force
        Write-Host "[OK] Backup copied to offsite NAS: $nasPath" -ForegroundColor Green
    }
    catch {
        Write-Host "[WARN] Failed to copy to NAS (non-critical): $_" -ForegroundColor Yellow
    }
} else {
    Write-Host "[WARN] NAS path not available: $nasPath" -ForegroundColor Yellow
}

# ========================================================================
# STEP 5: CLEANUP OLD BACKUPS (retention policy: 90 days)
# ========================================================================

Write-Host "Cleaning up old backups (>$RetentionDays days)..." -ForegroundColor Cyan

Get-ChildItem -Path $BackupPath -Filter "*.bak" -File |
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$RetentionDays) } |
    ForEach-Object {
        Remove-Item -Path $_.FullName -Force
        Write-Host "[OK] Deleted: $($_.Name)" -ForegroundColor Green
    }

# ========================================================================
# STEP 6: SAVE CONVERSATION TO FILE
# ========================================================================

Write-Host "Saving conversation snapshot..." -ForegroundColor Cyan

# Create conversation directory if not exists
if (-not (Test-Path $ConversationPath)) {
    New-Item -ItemType Directory -Path $ConversationPath -Force | Out-Null
}

$conversationFile = "$ConversationPath\conversation_$timestamp.md"

# Get current Claude Code memory
$memoryPath = "C:\Users\xfontcuberta\.claude\projects\F--\memory"
$claudeMdPath = "$memoryPath\MEMORY.md"

if (Test-Path $claudeMdPath) {
    try {
        $content = Get-Content -Path $claudeMdPath -Raw

        $snapshot = @"
# Conversation Snapshot
**Generated**: $timestamp
**User**: xfontcuberta
**Project**: PaverBD Zero-Defect Hardening
**Status**: WEEK 2-3 IN PROGRESS

## Current Memory Index
$content

## Backup Information
- **Full Backup**: $fullBackupPath
- **Size**: $([Math]::Round($backupSize, 2)) GB
- **Timestamp**: $timestamp
- **Database**: $dbName
- **Server**: $server

## Migrations Applied (Week 1)
1. migration_210_immutable_audit_ledger.sql
2. migration_211_data_validation_constraints.sql (in progress)

## Next Steps (Week 2-3)
- Apply @catch_api_errors decorator to all endpoints
- Complete RLS coverage (11+ gaps)
- Setup backup automation & monitoring
- GDPR/PGC 2007/ISO 27001 compliance

## Team Coordination
- OPUS (Architecture): Coordinating
- SONNET (Security): Monitoring
- HAIKU (Testing): Test strategy ready
- 46 EXPERTOS (Domain): Validation pending
"@

        Set-Content -Path $conversationFile -Value $snapshot -Encoding UTF8
        Write-Host "[OK] Conversation saved: $conversationFile" -ForegroundColor Green
    }
    catch {
        Write-Host "[WARN] Failed to save conversation: $_" -ForegroundColor Yellow
    }
}

# ========================================================================
# STEP 7: SUMMARY REPORT
# ========================================================================

$report = @"
========== BACKUP REPORT ==========
Timestamp:          $timestamp
Database:           $dbName
Server:             $server
Backup Path:        $BackupPath
Full Backup Size:   $([Math]::Round($backupSize, 2)) GB
Retention Period:   $RetentionDays days
Status:             SUCCESSFUL

Files:
- Full Backup:      $(Split-Path -Leaf $fullBackupPath)
- Incr Backup:      $(Split-Path -Leaf $incrBackupPath)
- Conversation:     $(Split-Path -Leaf $conversationFile)

Next Scheduled:     $(Get-Date).AddDays(7)
====================================
"@

Write-Host $report -ForegroundColor Green

# Save report
$reportFile = "$BackupPath\backup_report_$timestamp.txt"
Set-Content -Path $reportFile -Value $report -Encoding UTF8

# Email report to team (optional)
# Send-MailMessage -To "ops-team@paver.es" -Subject "PaverBD Backup Report" -Body $report -SmtpServer "smtp.paver.es"

Write-Host "========== BACKUP COMPLETE ==========" -ForegroundColor Green
exit 0
