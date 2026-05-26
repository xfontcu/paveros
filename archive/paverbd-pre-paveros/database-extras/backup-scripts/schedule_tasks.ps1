# Programar backups automáticos en Windows Task Scheduler
# Requiere ejecución como Administrador
# Crea 4 tareas:
#   1. PaverBD_FULL_Daily      02:00 diario
#   2. PaverBD_DIFF_6h          cada 6 horas
#   3. PaverBD_LOG_15min        cada 15 minutos
#   4. PaverBD_DRILL_Weekly     domingo 03:00

$SqlInstance = 'PAVER-TEC-6'
$ScriptDir   = 'F:\PaverBD\production\database\backup'

function New-BackupTask {
    param([string]$Name, [string]$ScriptFile, [Microsoft.Management.Infrastructure.CimInstance]$Trigger)
    $action = New-ScheduledTaskAction `
        -Execute 'sqlcmd' `
        -Argument "-S $SqlInstance -E -i `"$ScriptDir\$ScriptFile`" -b"
    $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    Register-ScheduledTask -TaskName $Name -Action $action -Trigger $Trigger -Principal $principal -Force
    Write-Host "OK: $Name programada"
}

New-BackupTask 'PaverBD_FULL_Daily'  'backup_full.sql' (New-ScheduledTaskTrigger -Daily -At 2am)
New-BackupTask 'PaverBD_DIFF_6h'     'backup_diff.sql' (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Hours 6))
New-BackupTask 'PaverBD_LOG_15min'   'backup_log.sql'  (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 15))
New-BackupTask 'PaverBD_DRILL_Weekly' 'restore_drill.sql' (New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 3am)

Write-Host ""
Write-Host "Verificacion: Get-ScheduledTask -TaskName 'PaverBD_*'"
