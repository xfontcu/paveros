# Direct PowerShell script to create scheduled tasks
# Run this with: powershell -ExecutionPolicy Bypass -File create_tasks_direct.ps1

$scriptPath = "F:\PaverBD\production\scripts\restart_backend_service.ps1"

if (-not (Test-Path $scriptPath)) {
    Write-Error "Script not found: $scriptPath"
    exit 1
}

Write-Host "Creating Windows Task Scheduler tasks..."
Write-Host ""

# Create task action
$taskAction = New-ScheduledTaskAction -Execute "powershell.exe" `
    -Argument "-ExecutionPolicy Bypass -File `"$scriptPath`""

$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -RunLevel Highest

# Task 1: At Startup
Write-Host "[1/2] Creating Backend-Startup task..."
try {
    $triggerStartup = New-ScheduledTaskTrigger -AtStartup
    Register-ScheduledTask -TaskName "PaverBD\Backend-Startup" `
        -Action $taskAction `
        -Trigger $triggerStartup `
        -Principal $principal `
        -Force -ErrorAction Stop | Out-Null
    Write-Host "✅ Backend-Startup task created"
} catch {
    Write-Host "❌ Error creating Backend-Startup: $_"
}

# Task 2: Every 30 minutes
Write-Host "[2/2] Creating Backend-HealthCheck task (every 30 min)..."
try {
    $triggerRepeat = New-ScheduledTaskTrigger `
        -Once -At (Get-Date).AddSeconds(60) `
        -RepetitionInterval (New-TimeSpan -Minutes 30) `
        -RepetitionDuration (New-TimeSpan -Days 999)

    Register-ScheduledTask -TaskName "PaverBD\Backend-HealthCheck" `
        -Action $taskAction `
        -Trigger $triggerRepeat `
        -Principal $principal `
        -Force -ErrorAction Stop | Out-Null
    Write-Host "✅ Backend-HealthCheck task created"
} catch {
    Write-Host "❌ Error creating Backend-HealthCheck: $_"
}

Write-Host ""
Write-Host "Verifying tasks..."
Get-ScheduledTask -TaskPath "\PaverBD\*" -ErrorAction SilentlyContinue | `
    Where-Object {$_.TaskName -match "Backend"} | `
    Select-Object -Property TaskName, State | `
    Format-Table

Write-Host ""
Write-Host "✅ Task Scheduler setup complete!"
Write-Host ""
Write-Host "Tasks will:"
Write-Host "  1. Run automatically at Windows startup"
Write-Host "  2. Health-check every 30 minutes"
Write-Host "  3. Auto-restart backend if it goes down"
Write-Host ""
Write-Host "Log file: F:\PaverBD\production\logs\backend_restart.log"
