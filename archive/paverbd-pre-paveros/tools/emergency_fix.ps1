# EMERGENCY FIX: Limpiar certificado SSL y arrancar SQL Server
$regPath = "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL16.MSSQLSERVER\MSSQLServer\SuperSocketNetLib"
Write-Host "Limpiando certificado del registro..."
Set-ItemProperty -Path $regPath -Name "Certificate" -Value ""
$val = (Get-ItemProperty -Path $regPath -Name "Certificate").Certificate
Write-Host "Certificate value ahora: '$val'"

Write-Host "Arrancando SQL Server..."
Start-Service MSSQLSERVER
Start-Sleep -Seconds 10
$svc = Get-Service MSSQLSERVER
Write-Host "Status: $($svc.Status)"

if ($svc.Status -eq "Running") {
    $test = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT 'OK' AS status" -t 10 2>&1
    Write-Host "Test: $test"
}

Write-Host ""
Write-Host "Lanzando SSMS..."
Start-Process "C:\Program Files\Microsoft SQL Server Management Studio 22\Release\Common7\IDE\SSMS.exe" -ArgumentList "-S", "PAVER-TEC-6", "-d", "PaverBD"
Write-Host "RECUERDA: En SSMS -> Options >> Connection Properties -> Encryption = Optional"
Read-Host "Pulsa Enter"
