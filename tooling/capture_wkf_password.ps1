# PaverBD - Capturador de contrasena WKF VISI 2025.x
# Ejecutar ANTES de abrir el WKF en VISI
# La contrasena aparecera automaticamente cuando VISI procese el archivo

Write-Host ""
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  PaverBD - Capturador contrasena WKF VISI 2025.x" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "PASOS:" -ForegroundColor Yellow
Write-Host "  1. Deja esta ventana abierta"
Write-Host "  2. Abre el archivo WKF en VISI (cualquiera)"
Write-Host "  3. La contrasena aparecera aqui automaticamente"
Write-Host "  4. Ctrl+C para detener"
Write-Host ""
Write-Host "Esperando proceso 7za.exe..." -ForegroundColor Green
Write-Host ""

$outputFile = "$env:TEMP\wkf_password.txt"
$found = $false

$query = "SELECT * FROM __InstanceCreationEvent WITHIN 0.5 WHERE TargetInstance ISA 'Win32_Process' AND TargetInstance.Name='7za.exe'"

try {
    $watcher = New-Object System.Management.ManagementEventWatcher
    $watcher.Query = New-Object System.Management.WqlEventQuery $query
    $watcher.Options.Timeout = [System.TimeSpan]::FromMinutes(10)

    while (-not $found) {
        try {
            $event = $watcher.WaitForNextEvent()
            $proc = $event.SourceEventArgs.NewEvent.TargetInstance
            $cmdline = $proc.CommandLine

            if (-not $cmdline) {
                Write-Host "[INFO] 7za.exe detectado pero sin CommandLine visible" -ForegroundColor DarkYellow
                continue
            }

            Write-Host ""
            Write-Host "==================================================" -ForegroundColor Green
            Write-Host "  7za.exe DETECTADO" -ForegroundColor Green
            Write-Host "==================================================" -ForegroundColor Green
            Write-Host "  CMD: $cmdline" -ForegroundColor White
            Write-Host ""

            $pwdMatch = [regex]::Match($cmdline, '-p([^ ]+)')
            if ($pwdMatch.Success) {
                $password = $pwdMatch.Groups[1].Value
                Write-Host "  CONTRASENA ENCONTRADA: $password" -ForegroundColor Cyan
                Write-Host ""
                "PASSWORD=$password" | Out-File -FilePath $outputFile -Encoding UTF8
                "CMDLINE=$cmdline" | Out-File -FilePath $outputFile -Encoding UTF8 -Append
                Write-Host "  Guardado en: $outputFile" -ForegroundColor Green
                Write-Host ""
                Write-Host "  Ahora dile a Claude la contrasena para anadirla al backend." -ForegroundColor Yellow
                $found = $true
            } else {
                Write-Host "  [INFO] 7za.exe sin argumento -p (sin contrasena o diferente)" -ForegroundColor DarkYellow
                Write-Host "  CMD completo: $cmdline" -ForegroundColor DarkGray
            }

        } catch {
            if ($_.Exception.Message -like "*Timeout*") {
                Write-Host "[$(Get-Date -Format HH:mm:ss)] Esperando..." -ForegroundColor DarkGray
            } else {
                throw
            }
        }
    }

    $watcher.Dispose()

} catch {
    Write-Host ""
    Write-Host "Error WMI: $_" -ForegroundColor Red
    Write-Host ""
    Write-Host "Alternativa: usar Process Monitor de Sysinternals" -ForegroundColor Yellow
    Write-Host "  https://learn.microsoft.com/sysinternals/downloads/procmon"
    Write-Host "  Filtro: Process Name = 7za.exe"
    Write-Host "  Abre WKF en VISI y mira la columna Command Line"
}

Write-Host ""
if (Test-Path $outputFile) {
    Write-Host "Resultado en: $outputFile" -ForegroundColor Green
}
Write-Host "Script finalizado." -ForegroundColor Cyan
