#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Descarga e instala Nginx para Windows en F:\PaverBD\production\nginx\

.DESCRIPTION
    - Descarga nginx estable para Windows desde nginx.org
    - Extrae en F:\PaverBD\production\nginx\
    - Copia la configuracion personalizada (nginx.conf)
    - Opcionalmente registra como servicio Windows via nssm

.NOTES
    Ejecutar como Administrador.
    Requiere conexion a internet para la descarga.
#>

param(
    [string]$NginxVersion = "1.26.3",
    [string]$InstallDir = "F:\PaverBD\production\nginx",
    [switch]$RegisterService
)

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host "   PaverBD - Nginx Installer for Windows" -ForegroundColor Cyan
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host ""

$zipName = "nginx-$NginxVersion.zip"
$downloadUrl = "https://nginx.org/download/$zipName"
$tempDir = Join-Path $env:TEMP "paverbd-nginx-install"
$zipPath = Join-Path $tempDir $zipName

# --- 1. Descargar nginx ---
Write-Host "[1/5] Descargando Nginx $NginxVersion..." -ForegroundColor White

if (-not (Test-Path $tempDir)) {
    New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
}

if (-not (Test-Path $zipPath)) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $downloadUrl -OutFile $zipPath -UseBasicParsing
        Write-Host "       Descargado: $zipPath" -ForegroundColor Green
    } catch {
        Write-Host "       [ERROR] No se pudo descargar desde $downloadUrl" -ForegroundColor Red
        Write-Host "       Descarga manual: $downloadUrl" -ForegroundColor Yellow
        Write-Host "       Extrae el contenido en $InstallDir" -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "       Ya descargado (cache): $zipPath" -ForegroundColor Yellow
}

# --- 2. Extraer ---
Write-Host "[2/5] Extrayendo en $InstallDir..." -ForegroundColor White

$extractTemp = Join-Path $tempDir "extracted"
if (Test-Path $extractTemp) {
    Remove-Item -Recurse -Force $extractTemp
}

Expand-Archive -Path $zipPath -DestinationPath $extractTemp -Force

# Nginx extrae en una subcarpeta nginx-X.Y.Z, mover contenido al destino
$extractedFolder = Get-ChildItem -Path $extractTemp -Directory | Select-Object -First 1

if (-not (Test-Path $InstallDir)) {
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
}

# Copiar archivos de nginx (no sobreescribir nginx.conf personalizado)
$filesToCopy = Get-ChildItem -Path $extractedFolder.FullName -Recurse
foreach ($file in $filesToCopy) {
    $relativePath = $file.FullName.Substring($extractedFolder.FullName.Length)
    $destPath = Join-Path $InstallDir $relativePath

    if ($file.PSIsContainer) {
        if (-not (Test-Path $destPath)) {
            New-Item -ItemType Directory -Path $destPath -Force | Out-Null
        }
    } else {
        # No sobreescribir nginx.conf personalizado
        if ($file.Name -eq "nginx.conf" -and (Test-Path $destPath)) {
            # Guardar como nginx.conf.default
            $defaultPath = Join-Path (Split-Path $destPath) "nginx.conf.default"
            Copy-Item -Path $file.FullName -Destination $defaultPath -Force
        } else {
            $destDir = Split-Path $destPath -Parent
            if (-not (Test-Path $destDir)) {
                New-Item -ItemType Directory -Path $destDir -Force | Out-Null
            }
            Copy-Item -Path $file.FullName -Destination $destPath -Force
        }
    }
}

Write-Host "       Extraido en $InstallDir" -ForegroundColor Green

# Crear directorio de logs si no existe
$logsDir = Join-Path $InstallDir "logs"
if (-not (Test-Path $logsDir)) {
    New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
}

# --- 3. Verificar nginx.exe ---
Write-Host "[3/5] Verificando instalacion..." -ForegroundColor White

$nginxExe = Join-Path $InstallDir "nginx.exe"
if (Test-Path $nginxExe) {
    $version = & $nginxExe -v 2>&1
    Write-Host "       $version" -ForegroundColor Green
} else {
    Write-Host "       [ERROR] nginx.exe no encontrado en $InstallDir" -ForegroundColor Red
    exit 1
}

# --- 4. Verificar configuracion ---
Write-Host "[4/5] Verificando configuracion nginx.conf..." -ForegroundColor White

$confPath = Join-Path $InstallDir "conf\nginx.conf"
$customConf = Join-Path $InstallDir "nginx.conf"

# Si existe nginx.conf en la raiz del directorio (nuestro custom), copiarlo a conf/
if ((Test-Path $customConf) -and ($customConf -ne $confPath)) {
    # Backup de la config original
    if (Test-Path $confPath) {
        $backupPath = Join-Path $InstallDir "conf\nginx.conf.original"
        if (-not (Test-Path $backupPath)) {
            Copy-Item -Path $confPath -Destination $backupPath -Force
        }
    }
    Copy-Item -Path $customConf -Destination $confPath -Force
    Write-Host "       Configuracion PaverBD copiada a conf/nginx.conf" -ForegroundColor Green
}

# Test de configuracion
Push-Location $InstallDir
$testResult = & $nginxExe -t 2>&1
Pop-Location

if ($LASTEXITCODE -eq 0) {
    Write-Host "       Configuracion valida" -ForegroundColor Green
} else {
    Write-Host "       [WARN] Configuracion con errores:" -ForegroundColor Yellow
    Write-Host "       $testResult" -ForegroundColor Yellow
    Write-Host "       (Normal si los certificados TLS aun no se han generado)" -ForegroundColor Yellow
    Write-Host "       Ejecuta generate_tls_cert.ps1 primero." -ForegroundColor Yellow
}

# --- 5. Registrar como servicio (opcional) ---
if ($RegisterService) {
    Write-Host "[5/5] Registrando como servicio Windows..." -ForegroundColor White

    # Intentar con nssm si esta disponible
    $nssm = Get-Command nssm -ErrorAction SilentlyContinue
    if ($nssm) {
        & nssm install PaverBD-Nginx $nginxExe
        & nssm set PaverBD-Nginx AppDirectory $InstallDir
        & nssm set PaverBD-Nginx Description "PaverBD Nginx Reverse Proxy (HTTPS)"
        & nssm set PaverBD-Nginx Start SERVICE_AUTO_START
        Write-Host "       Servicio PaverBD-Nginx registrado" -ForegroundColor Green
        Write-Host "       Iniciar: net start PaverBD-Nginx" -ForegroundColor Gray
    } else {
        Write-Host "       [INFO] nssm no encontrado. Para registrar como servicio:" -ForegroundColor Yellow
        Write-Host "         1. Descargar nssm: https://nssm.cc/download" -ForegroundColor Yellow
        Write-Host "         2. nssm install PaverBD-Nginx $nginxExe" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "       Alternativa sin servicio: start.bat arranca nginx automaticamente" -ForegroundColor Yellow
    }
} else {
    Write-Host "[5/5] Registro como servicio omitido (usar -RegisterService para activar)" -ForegroundColor Gray
}

# --- Limpieza ---
Remove-Item -Recurse -Force $tempDir -ErrorAction SilentlyContinue

# --- Resumen ---
Write-Host ""
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host "   NGINX INSTALADO CORRECTAMENTE" -ForegroundColor Green
Write-Host "  ============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Directorio: $InstallDir" -ForegroundColor Gray
Write-Host "  Ejecutable: $nginxExe" -ForegroundColor Gray
Write-Host "  Config:     $confPath" -ForegroundColor Gray
Write-Host ""
Write-Host "  Pasos siguientes:" -ForegroundColor White
Write-Host "    1. Ejecutar generate_tls_cert.ps1 (si no lo has hecho)" -ForegroundColor Gray
Write-Host "    2. Configurar HTTPS_ENABLED=true en .env" -ForegroundColor Gray
Write-Host "    3. Ejecutar start.bat (nginx arranca automaticamente)" -ForegroundColor Gray
Write-Host ""
Write-Host "  Comandos manuales:" -ForegroundColor White
Write-Host "    Arrancar: cd $InstallDir && nginx.exe" -ForegroundColor Gray
Write-Host "    Parar:    cd $InstallDir && nginx.exe -s stop" -ForegroundColor Gray
Write-Host "    Reload:   cd $InstallDir && nginx.exe -s reload" -ForegroundColor Gray
Write-Host "    Test:     cd $InstallDir && nginx.exe -t" -ForegroundColor Gray
Write-Host ""

# Abrir regla de firewall para 443 si no existe
$rule = Get-NetFirewallRule -DisplayName "PaverBD HTTPS (443)" -ErrorAction SilentlyContinue
if (-not $rule) {
    Write-Host "  Creando regla de firewall para puerto 443..." -ForegroundColor White
    New-NetFirewallRule -DisplayName "PaverBD HTTPS (443)" `
        -Direction Inbound -Protocol TCP -LocalPort 443 `
        -Action Allow -Profile Domain,Private `
        -Description "PaverBD - Nginx HTTPS reverse proxy" | Out-Null
    Write-Host "  Regla de firewall creada" -ForegroundColor Green
} else {
    Write-Host "  Regla de firewall ya existe" -ForegroundColor Yellow
}
Write-Host ""
