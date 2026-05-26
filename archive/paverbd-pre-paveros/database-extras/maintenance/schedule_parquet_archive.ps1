# schedule_parquet_archive.ps1 — Programa el export Parquet anual en Task Scheduler
# Cierra obsesiones experto #12 Longevidad HW + #23 Arqueología (2075 readable)
# Requiere ejecución como Administrador.

$action = New-ScheduledTaskAction `
    -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -File `"F:\PaverBD\production\database\maintenance\export_parquet_archive.ps1`""

$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 4am

$principal = New-ScheduledTaskPrincipal `
    -UserId 'SYSTEM' `
    -LogonType ServiceAccount `
    -RunLevel Highest

$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -RestartInterval (New-TimeSpan -Minutes 30) `
    -RestartCount 3 `
    -ExecutionTimeLimit (New-TimeSpan -Hours 2)

Register-ScheduledTask `
    -TaskName 'PaverBD_Parquet_Archive_Weekly' `
    -Action $action `
    -Trigger $trigger `
    -Principal $principal `
    -Settings $settings `
    -Description 'Export semanal de tablas críticas a Parquet para longevidad 50+ años (experts #12 + #23)' `
    -Force

Write-Host "OK: PaverBD_Parquet_Archive_Weekly programado (Domingo 04:00)"
Write-Host "Verificar: Get-ScheduledTask -TaskName 'PaverBD_Parquet_Archive_Weekly'"
