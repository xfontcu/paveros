<#
.SYNOPSIS
    PaverBD Automated Backup Script
    C-01: Full backup daily | C-02: Transaction log backup every 15 min
    Cleanup: remove backups older than 30 days
.DESCRIPTION
    Run via Windows Task Scheduler since SQL Agent is stopped.
    Usage:
      backup_paverbd.ps1 -Type Full     (daily at 2:00 AM)
      backup_paverbd.ps1 -Type Log      (every 15 minutes)
      backup_paverbd.ps1 -Type Cleanup  (daily cleanup of old backups)
#>
param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("Full","Log","Cleanup")]
    [string]$Type
)

$ErrorActionPreference = "Stop"
$ServerName   = "PAVER-TEC-6"
$DatabaseName = "PaverBD"
$BackupRoot   = "F:\PaverBD\backups"
$FullDir      = "$BackupRoot\full"
$LogDir       = "$BackupRoot\log"
$RetentionDays = 30
$LogFile      = "$BackupRoot\backup_log.txt"
$Timestamp    = Get-Date -Format "yyyyMMdd_HHmmss"

# Ensure directories exist
foreach ($dir in @($BackupRoot, $FullDir, $LogDir)) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
}

function Write-Log {
    param([string]$Message)
    $entry = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') | $Message"
    Add-Content -Path $LogFile -Value $entry -Encoding UTF8
    Write-Host $entry
}

try {
    switch ($Type) {
        "Full" {
            $backupFile = "$FullDir\PaverBD_FULL_$Timestamp.bak"
            Write-Log "Starting FULL backup to $backupFile"
            $sql = @"
BACKUP DATABASE [$DatabaseName]
TO DISK = N'$backupFile'
WITH FORMAT, INIT, COMPRESSION,
     NAME = N'PaverBD-Full-$Timestamp',
     STATS = 10,
     CHECKSUM;
RESTORE VERIFYONLY FROM DISK = N'$backupFile' WITH CHECKSUM;
"@
            sqlcmd -S $ServerName -d master -Q $sql -b
            if ($LASTEXITCODE -ne 0) { throw "sqlcmd full backup failed with exit code $LASTEXITCODE" }
            $size = (Get-Item $backupFile).Length / 1MB
            Write-Log "FULL backup completed: $([math]::Round($size, 1)) MB"
        }
        "Log" {
            $backupFile = "$LogDir\PaverBD_LOG_$Timestamp.trn"
            Write-Log "Starting LOG backup to $backupFile"
            $sql = @"
BACKUP LOG [$DatabaseName]
TO DISK = N'$backupFile'
WITH FORMAT, INIT, COMPRESSION,
     NAME = N'PaverBD-Log-$Timestamp',
     STATS = 10;
"@
            sqlcmd -S $ServerName -d master -Q $sql -b
            if ($LASTEXITCODE -ne 0) { throw "sqlcmd log backup failed with exit code $LASTEXITCODE" }
            $size = (Get-Item $backupFile).Length / 1MB
            Write-Log "LOG backup completed: $([math]::Round($size, 2)) MB"
        }
        "Cleanup" {
            Write-Log "Starting cleanup of backups older than $RetentionDays days"
            $cutoff = (Get-Date).AddDays(-$RetentionDays)
            $removed = 0
            foreach ($dir in @($FullDir, $LogDir)) {
                Get-ChildItem -Path $dir -File | Where-Object { $_.LastWriteTime -lt $cutoff } | ForEach-Object {
                    Write-Log "Removing old backup: $($_.FullName)"
                    Remove-Item $_.FullName -Force
                    $removed++
                }
            }
            Write-Log "Cleanup completed: $removed files removed"
        }
    }
} catch {
    Write-Log "ERROR: $($_.Exception.Message)"
    exit 1
}
