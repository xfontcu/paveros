<#
.SYNOPSIS
    Register Windows Task Scheduler tasks for PaverBD automated backups.
    Run this script once as Administrator.
#>
$ErrorActionPreference = "Stop"
$ScriptPath = "F:\PaverBD\production\tools\backup_paverbd.ps1"
$TaskFolder  = "\PaverBD\"

# Ensure task folder exists
try { $null = Get-ScheduledTask -TaskPath $TaskFolder -ErrorAction SilentlyContinue } catch {}

# 1. Full Backup - Daily at 2:00 AM
$action  = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptPath`" -Type Full"
$trigger = New-ScheduledTaskTrigger -Daily -At "02:00"
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -DontStopOnIdleEnd -AllowStartIfOnBatteries
Register-ScheduledTask -TaskName "PaverBD Full Backup" -TaskPath $TaskFolder `
    -Action $action -Trigger $trigger -Settings $settings `
    -Description "PaverBD daily full database backup at 2:00 AM" `
    -RunLevel Highest -Force
Write-Host "Registered: PaverBD Full Backup (daily 2:00 AM)"

# 2. Log Backup - Every 15 minutes
$action  = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptPath`" -Type Log"
$trigger = New-ScheduledTaskTrigger -Once -At "00:00" -RepetitionInterval (New-TimeSpan -Minutes 15) -RepetitionDuration (New-TimeSpan -Days 9999)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -DontStopOnIdleEnd -AllowStartIfOnBatteries
Register-ScheduledTask -TaskName "PaverBD Log Backup" -TaskPath $TaskFolder `
    -Action $action -Trigger $trigger -Settings $settings `
    -Description "PaverBD transaction log backup every 15 minutes" `
    -RunLevel Highest -Force
Write-Host "Registered: PaverBD Log Backup (every 15 min)"

# 3. Cleanup - Daily at 3:00 AM
$action  = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptPath`" -Type Cleanup"
$trigger = New-ScheduledTaskTrigger -Daily -At "03:00"
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -DontStopOnIdleEnd -AllowStartIfOnBatteries
Register-ScheduledTask -TaskName "PaverBD Backup Cleanup" -TaskPath $TaskFolder `
    -Action $action -Trigger $trigger -Settings $settings `
    -Description "Remove PaverBD backups older than 30 days" `
    -RunLevel Highest -Force
Write-Host "Registered: PaverBD Backup Cleanup (daily 3:00 AM)"

Write-Host "`nAll 3 tasks registered successfully. Run 'taskschd.msc' to verify."
