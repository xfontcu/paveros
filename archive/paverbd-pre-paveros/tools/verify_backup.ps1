# ╔══════════════════════════════════════════════════════════════════╗
# ║  PaverBD Backup Verification                                    ║
# ║  Verifies the latest backup integrity using RESTORE VERIFYONLY  ║
# ║  No data is restored — only structure validation                ║
# ╚══════════════════════════════════════════════════════════════════╝

param(
    [string]$BackupDir = "F:\PaverBD\backups\full",
    [string]$Server = "PAVER-TEC-6"
)

Write-Host "`n=== PaverBD Backup Verification ===" -ForegroundColor Cyan
Write-Host "Server: $Server" -ForegroundColor Gray
Write-Host "Backup dir: $BackupDir" -ForegroundColor Gray
Write-Host ""

# ── 1. Find latest backup ────────────────────────────────────────
if (-not (Test-Path $BackupDir)) {
    Write-Host "ERROR: Backup directory not found: $BackupDir" -ForegroundColor Red
    exit 1
}

$latestBackup = Get-ChildItem "$BackupDir\*.bak" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $latestBackup) {
    Write-Host "ERROR: No .bak files found in $BackupDir" -ForegroundColor Red
    exit 1
}

$sizeMB = [math]::Round($latestBackup.Length / 1MB, 1)
$age = [math]::Round(((Get-Date) - $latestBackup.LastWriteTime).TotalHours, 1)

Write-Host "Latest backup: $($latestBackup.Name)" -ForegroundColor White
Write-Host "  Size:    $sizeMB MB" -ForegroundColor Gray
Write-Host "  Date:    $($latestBackup.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))" -ForegroundColor Gray
Write-Host "  Age:     $age hours ago" -ForegroundColor Gray
Write-Host ""

# ── 2. Warn if backup is old ─────────────────────────────────────
if ($age -gt 48) {
    Write-Host "WARNING: Backup is older than 48 hours ($age h)" -ForegroundColor Yellow
}

# ── 3. RESTORE VERIFYONLY (non-destructive) ──────────────────────
Write-Host "Verifying backup integrity..." -ForegroundColor Cyan

$sql = "RESTORE VERIFYONLY FROM DISK = N'$($latestBackup.FullName)' WITH CHECKSUM;"

try {
    $result = sqlcmd -S $Server -E -Q $sql -b 2>&1
    $resultText = $result -join "`n"

    if ($resultText -match "successfully processed" -or $resultText -match "is valid" -or $resultText -match "lido") {
        Write-Host ""
        Write-Host "BACKUP VERIFIED OK" -ForegroundColor Green
        Write-Host "  The backup file is structurally valid and can be restored." -ForegroundColor Gray
        $exitCode = 0
    } else {
        Write-Host ""
        Write-Host "BACKUP VERIFICATION FAILED" -ForegroundColor Red
        Write-Host $resultText -ForegroundColor Yellow
        $exitCode = 2
    }
} catch {
    Write-Host ""
    Write-Host "ERROR executing RESTORE VERIFYONLY:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Yellow
    $exitCode = 3
}

# ── 4. Quick DBCC check on live database ─────────────────────────
Write-Host ""
Write-Host "Running DBCC CHECKDB (PHYSICAL_ONLY) on live database..." -ForegroundColor Cyan

try {
    $dbccResult = sqlcmd -S $Server -E -Q "DBCC CHECKDB ('PaverBD') WITH PHYSICAL_ONLY, NO_INFOMSGS;" -b 2>&1
    $dbccText = $dbccResult -join "`n"

    if ($dbccText -match "found 0 errors" -or $dbccText.Trim() -eq "" -or $dbccText -match "CHECKDB found 0 allocation") {
        Write-Host "DBCC CHECKDB: 0 errors" -ForegroundColor Green
    } else {
        Write-Host "DBCC CHECKDB result:" -ForegroundColor Yellow
        Write-Host $dbccText
    }
} catch {
    Write-Host "Could not run DBCC CHECKDB: $($_.Exception.Message)" -ForegroundColor Yellow
}

# ── 5. Summary ───────────────────────────────────────────────────
Write-Host ""
Write-Host "=== Verification Complete ===" -ForegroundColor Cyan
Write-Host "  Backup file:  $($latestBackup.Name) ($sizeMB MB)" -ForegroundColor Gray
Write-Host "  Backup age:   $age hours" -ForegroundColor Gray
Write-Host "  Result:       $(if ($exitCode -eq 0) { 'PASSED' } else { 'FAILED' })" -ForegroundColor $(if ($exitCode -eq 0) { 'Green' } else { 'Red' })

exit $exitCode
