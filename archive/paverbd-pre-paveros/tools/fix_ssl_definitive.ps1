# ================================================================
# FIX DEFINITIVO — Error SSL SSMS 22 + SQL Server PAVER-TEC-6
# ================================================================
# Error: "El nombre de entidad de seguridad de destino es incorrecto"
# Causa: SSMS 22 usa Encrypt=Mandatory por defecto y el cert no coincide
# ================================================================

$ErrorActionPreference = "Continue"

Write-Host "`n=== FIX SSL DEFINITIVO ===" -ForegroundColor Cyan

# --- PASO 1: Limpiar certificado erroneo del registro ---
$regPath = "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL16.MSSQLSERVER\MSSQLServer\SuperSocketNetLib"
$currentCert = (Get-ItemProperty -Path $regPath -Name "Certificate" -ErrorAction SilentlyContinue).Certificate
Write-Host "Certificado actual en registro: '$currentCert'"

# Limpiar el cert del registro (SQL Server usara su cert auto-generado)
Set-ItemProperty -Path $regPath -Name "Certificate" -Value ""
Write-Host "Registro limpiado (Certificate = vacio)" -ForegroundColor Green

# --- PASO 2: Crear certificado nuevo correctamente ---
Write-Host "`nCreando certificado auto-firmado CN=PAVER-TEC-6..."
$params = @{
    DnsName           = "PAVER-TEC-6", "paver-tec-6", "localhost", "127.0.0.1"
    CertStoreLocation = "Cert:\LocalMachine\My"
    KeyAlgorithm      = "RSA"
    KeyLength         = 2048
    NotAfter          = (Get-Date).AddYears(5)
    FriendlyName      = "PaverBD SQL Server TLS"
    KeySpec           = "KeyExchange"
}
$newCert = New-SelfSignedCertificate @params
Write-Host "Certificado creado: $($newCert.Thumbprint)" -ForegroundColor Green
Write-Host "  Subject: $($newCert.Subject)"
Write-Host "  DNS: $($newCert.DnsNameList -join ', ')"
Write-Host "  Expira: $($newCert.NotAfter)"

# --- PASO 3: Asignar al SQL Server ---
Set-ItemProperty -Path $regPath -Name "Certificate" -Value $newCert.Thumbprint.ToLower()
Write-Host "Asignado a SQL Server via registro" -ForegroundColor Green

# --- PASO 4: Permisos de clave privada para NT SERVICE\MSSQLSERVER ---
try {
    $privateKey = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($newCert)
    $keyName = $privateKey.Key.UniqueName
    $keyDir = Join-Path ([Environment]::GetFolderPath("CommonApplicationData")) "Microsoft\Crypto\RSA\MachineKeys"
    $keyFile = Join-Path $keyDir $keyName

    if (Test-Path $keyFile) {
        $acl = Get-Acl $keyFile
        $rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
            "NT SERVICE\MSSQLSERVER", "Read", "Allow"
        )
        $acl.AddAccessRule($rule)
        Set-Acl -Path $keyFile -AclObject $acl
        Write-Host "Permisos de clave privada OK" -ForegroundColor Green
    } else {
        # Intentar ruta alternativa de CNG keys
        $keyDir2 = Join-Path ([Environment]::GetFolderPath("CommonApplicationData")) "Microsoft\Crypto\Keys"
        $keyFile2 = Join-Path $keyDir2 $keyName
        if (Test-Path $keyFile2) {
            $acl = Get-Acl $keyFile2
            $rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
                "NT SERVICE\MSSQLSERVER", "Read", "Allow"
            )
            $acl.AddAccessRule($rule)
            Set-Acl -Path $keyFile2 -AclObject $acl
            Write-Host "Permisos de clave CNG OK" -ForegroundColor Green
        } else {
            Write-Host "WARN: No se encontro fichero de clave privada" -ForegroundColor Yellow
        }
    }
} catch {
    Write-Host "WARN permisos: $_" -ForegroundColor Yellow
}

# --- PASO 5: Reiniciar SQL Server ---
Write-Host "`nReiniciando SQL Server..." -ForegroundColor Yellow
Restart-Service MSSQLSERVER -Force
Start-Sleep -Seconds 12

$svc = Get-Service MSSQLSERVER
Write-Host "SQL Server: $($svc.Status)" -ForegroundColor $(if($svc.Status -eq "Running"){"Green"}else{"Red"})

# --- PASO 6: Test rapido ---
$test = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT 'SQL_OK' AS status" -t 10 2>&1
if ($test -match "SQL_OK") {
    Write-Host "Conectividad SQL: OK" -ForegroundColor Green
} else {
    Write-Host "Conectividad SQL: FALLO" -ForegroundColor Red
    Write-Host $test
}

# --- PASO 7: Lanzar SSMS ---
$ssmsPath = "C:\Program Files\Microsoft SQL Server Management Studio 22\Release\Common7\IDE\SSMS.exe"
if (Test-Path $ssmsPath) {
    Stop-Process -Name ssms -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    Start-Process $ssmsPath -ArgumentList "-S", "PAVER-TEC-6", "-d", "PaverBD"
    Write-Host "`nSSMS lanzado. En la ventana de conexion:" -ForegroundColor Cyan
    Write-Host "  - Si el cert funciona: conectara directamente" -ForegroundColor White
    Write-Host "  - Si da error SSL: click Options >> Connection Properties" -ForegroundColor White
    Write-Host "    y marca 'Trust server certificate'" -ForegroundColor White
}

Write-Host "`n=== FIX COMPLETADO ===" -ForegroundColor Cyan
Read-Host "Pulsa Enter para cerrar"
