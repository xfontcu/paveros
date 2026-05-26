#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Genera certificado TLS auto-firmado para PaverBD (uso interno LAN).

.DESCRIPTION
    Crea un certificado con SAN para localhost, PAVER-TEC-6, 192.168.0.42, 127.0.0.1.
    Exporta como .pfx (backend Python/uvicorn) y .pem/.key (nginx reverse proxy).
    Validez: 5 anos.

.NOTES
    Ejecutar como Administrador en PAVER-TEC-6.
    Los archivos se guardan en F:\PaverBD\production\certs\
#>

param(
    [string]$CertDir = "F:\PaverBD\production\certs",
    [string]$PfxPassword = "PaverBD-TLS-2026",
    [int]$ValidYears = 5
)

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host "   PaverBD - TLS Certificate Generator" -ForegroundColor Cyan
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host ""

# --- 1. Crear directorio de certificados ---
if (-not (Test-Path $CertDir)) {
    New-Item -ItemType Directory -Path $CertDir -Force | Out-Null
    Write-Host "[1/5] Directorio creado: $CertDir" -ForegroundColor Green
} else {
    Write-Host "[1/5] Directorio existente: $CertDir" -ForegroundColor Yellow
}

# --- 2. Generar certificado auto-firmado con SAN ---
Write-Host "[2/5] Generando certificado auto-firmado..." -ForegroundColor White

$dnsNames = @("localhost", "PAVER-TEC-6", "paver-tec-6")
$ipAddresses = @("192.168.0.42", "127.0.0.1")

# Construir TextExtension para SAN (Subject Alternative Names)
# OID 2.5.29.17 = Subject Alternative Name
$sanEntries = @()
foreach ($dns in $dnsNames) {
    $sanEntries += "dns=$dns"
}
foreach ($ip in $ipAddresses) {
    $sanEntries += "ipaddress=$ip"
}
$sanString = $sanEntries -join "&"

$notAfter = (Get-Date).AddYears($ValidYears)

$cert = New-SelfSignedCertificate `
    -Subject "CN=PaverBD, O=Grupo Paver, L=Barcelona, C=ES" `
    -DnsName $dnsNames `
    -TextExtension @("2.5.29.17={text}$sanString") `
    -CertStoreLocation "Cert:\LocalMachine\My" `
    -KeyAlgorithm RSA `
    -KeyLength 2048 `
    -HashAlgorithm SHA256 `
    -NotAfter $notAfter `
    -KeyUsage DigitalSignature, KeyEncipherment `
    -KeyExportPolicy Exportable `
    -FriendlyName "PaverBD TLS ($((Get-Date).ToString('yyyy')))"

Write-Host "       Thumbprint: $($cert.Thumbprint)" -ForegroundColor Gray
Write-Host "       Valido hasta: $($notAfter.ToString('yyyy-MM-dd'))" -ForegroundColor Gray
Write-Host "       SAN: $($dnsNames -join ', '), $($ipAddresses -join ', ')" -ForegroundColor Gray

# --- 3. Exportar como .pfx (para Python/uvicorn) ---
Write-Host "[3/5] Exportando .pfx..." -ForegroundColor White

$pfxPath = Join-Path $CertDir "paverbd.pfx"
$securePassword = ConvertTo-SecureString -String $PfxPassword -Force -AsPlainText

Export-PfxCertificate `
    -Cert "Cert:\LocalMachine\My\$($cert.Thumbprint)" `
    -FilePath $pfxPath `
    -Password $securePassword | Out-Null

Write-Host "       $pfxPath" -ForegroundColor Green

# --- 4. Exportar como .pem y .key (para nginx) ---
Write-Host "[4/5] Exportando .pem y .key..." -ForegroundColor White

$pemPath = Join-Path $CertDir "paverbd.pem"
$keyPath = Join-Path $CertDir "paverbd.key"

# Exportar certificado publico (.pem) - Base64 encoded
$certBytes = $cert.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Cert)
$certBase64 = [System.Convert]::ToBase64String($certBytes, [System.Base64FormattingOptions]::InsertLineBreaks)
$pemContent = "-----BEGIN CERTIFICATE-----`r`n$certBase64`r`n-----END CERTIFICATE-----"
[System.IO.File]::WriteAllText($pemPath, $pemContent)

Write-Host "       $pemPath" -ForegroundColor Green

# Exportar clave privada (.key) - RSA private key en PEM
$rsaPrivateKey = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($cert)
$keyBytes = $rsaPrivateKey.ExportRSAPrivateKey()
$keyBase64 = [System.Convert]::ToBase64String($keyBytes, [System.Base64FormattingOptions]::InsertLineBreaks)
$keyContent = "-----BEGIN RSA PRIVATE KEY-----`r`n$keyBase64`r`n-----END RSA PRIVATE KEY-----"
[System.IO.File]::WriteAllText($keyPath, $keyContent)

Write-Host "       $keyPath" -ForegroundColor Green

# --- 5. Instalar en Trusted Root (para que el navegador local confie) ---
Write-Host "[5/5] Instalando en Trusted Root Certification Authorities..." -ForegroundColor White

$store = New-Object System.Security.Cryptography.X509Certificates.X509Store("Root", "LocalMachine")
$store.Open("ReadWrite")
$store.Add($cert)
$store.Close()

Write-Host "       Certificado instalado como raiz de confianza" -ForegroundColor Green

# --- Resumen ---
Write-Host ""
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host "   CERTIFICADO TLS GENERADO CON EXITO" -ForegroundColor Green
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Archivos generados:" -ForegroundColor White
Write-Host "    PFX (backend):  $pfxPath" -ForegroundColor Gray
Write-Host "    PEM (cert):     $pemPath" -ForegroundColor Gray
Write-Host "    KEY (privada):  $keyPath" -ForegroundColor Gray
Write-Host ""
Write-Host "  Thumbprint: $($cert.Thumbprint)" -ForegroundColor Gray
Write-Host "  PFX Password: $PfxPassword" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Para usar en .env:" -ForegroundColor White
Write-Host "    HTTPS_ENABLED=true" -ForegroundColor Gray
Write-Host "    CERT_FILE=F:\PaverBD\production\certs\paverbd.pem" -ForegroundColor Gray
Write-Host "    KEY_FILE=F:\PaverBD\production\certs\paverbd.key" -ForegroundColor Gray
Write-Host ""
Write-Host "  NOTA: En otros PCs de la LAN, importar paverbd.pem" -ForegroundColor Yellow
Write-Host "  como 'Entidad de certificacion raiz de confianza'" -ForegroundColor Yellow
Write-Host "  para evitar advertencias del navegador." -ForegroundColor Yellow
Write-Host ""
