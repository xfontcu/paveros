# Fix SSMS SSL Certificate Issue for PaverBD
# Creates a self-signed certificate with CN=PAVER-TEC-6 and assigns it to SQL Server

$ErrorActionPreference = "Stop"

Write-Host "=== Creando certificado TLS para SQL Server ===" -ForegroundColor Cyan

# Create self-signed cert
$cert = New-SelfSignedCertificate -DnsName "PAVER-TEC-6" -CertStoreLocation "Cert:\LocalMachine\My" -KeyAlgorithm RSA -KeyLength 2048 -NotAfter (Get-Date).AddYears(5) -FriendlyName "PaverBD SQL Server TLS"

Write-Host "Certificado creado: $($cert.Thumbprint)" -ForegroundColor Green
Write-Host "Subject: $($cert.Subject)"

# Assign cert to SQL Server
$regPath = "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL16.MSSQLSERVER\MSSQLServer\SuperSocketNetLib"
Set-ItemProperty -Path $regPath -Name "Certificate" -Value $cert.Thumbprint.ToLower()
Write-Host "Certificado asignado a SQL Server" -ForegroundColor Green

# Grant read permissions to MSSQLSERVER service
$rsaPrivateKey = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($cert)
$uniqueName = $rsaPrivateKey.Key.UniqueName
$keyPath = Join-Path ([Environment]::GetFolderPath("CommonApplicationData")) "Microsoft\Crypto\RSA\MachineKeys" $uniqueName

if (Test-Path $keyPath) {
    $acl = Get-Acl $keyPath
    $rule = New-Object System.Security.AccessControl.FileSystemAccessRule("NT SERVICE\MSSQLSERVER", "Read", "Allow")
    $acl.AddAccessRule($rule)
    Set-Acl -Path $keyPath -AclObject $acl
    Write-Host "Permisos de clave privada otorgados" -ForegroundColor Green
}

# Restart SQL Server
Write-Host "Reiniciando SQL Server..." -ForegroundColor Yellow
Restart-Service MSSQLSERVER -Force
Start-Sleep -Seconds 10

$svc = Get-Service MSSQLSERVER
Write-Host "SQL Server status: $($svc.Status)" -ForegroundColor $(if($svc.Status -eq "Running"){"Green"}else{"Red"})

# Launch SSMS
$ssmsPath = "C:\Program Files\Microsoft SQL Server Management Studio 22\Release\Common7\IDE\SSMS.exe"
if (Test-Path $ssmsPath) {
    Start-Process $ssmsPath -ArgumentList "-S", "PAVER-TEC-6", "-d", "PaverBD"
    Write-Host "SSMS lanzado" -ForegroundColor Green
}

Write-Host "`n=== Completado ===" -ForegroundColor Cyan
