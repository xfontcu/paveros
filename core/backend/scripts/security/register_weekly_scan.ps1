#!/usr/bin/env pwsh
# ============================================================
# GAP 9 — Register weekly CVE scan as Windows Scheduled Task
# Run ONCE as admin: .\scripts\security\register_weekly_scan.ps1
# Task: PaverOS-CVE-Scan, every Monday 03:00
# ============================================================

$TaskName   = "PaverOS-CVE-Scan"
$ScriptPath = "F:\PaverOS\GrupoPaver\core\backend\scripts\security\cve_scan.ps1"
$LogPath    = "F:\PaverOS\GrupoPaver\security\sca-reports\task-scheduler.log"

# Remove existing task if any
if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
    Write-Host "Removed existing task: $TaskName"
}

# Action: run PowerShell with the scan script
$Action = New-ScheduledTaskAction `
    -Execute "pwsh.exe" `
    -Argument "-NonInteractive -ExecutionPolicy Bypass -File `"$ScriptPath`" >> `"$LogPath`" 2>&1"

# Trigger: weekly on Monday at 03:00
$Trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At "03:00"

# Principal: run as SYSTEM, regardless of user logon
$Principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest

# Settings
$Settings = New-ScheduledTaskSettingsSet `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 30) `
    -RestartCount 1 `
    -RestartInterval (New-TimeSpan -Minutes 5) `
    -StartWhenAvailable `
    -WakeToRun:$false

# Register
Register-ScheduledTask `
    -TaskName  $TaskName `
    -Action    $Action `
    -Trigger   $Trigger `
    -Principal $Principal `
    -Settings  $Settings `
    -Description "GAP 9 PaverOS: weekly pip-audit + bandit CVE/SCA scan. Output -> F:\PaverOS\GrupoPaver\security\sca-reports\" `
    -Force | Out-Null

Write-Host "Registered scheduled task: $TaskName"
Write-Host "  Schedule: Every Monday at 03:00"
Write-Host "  Script:   $ScriptPath"
Write-Host "  Log:      $LogPath"

# Verify
$Task = Get-ScheduledTask -TaskName $TaskName
Write-Host "  State:    $($Task.State)"
Write-Host ""
Write-Host "To run manually: Start-ScheduledTask -TaskName '$TaskName'"
