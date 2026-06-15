#!/usr/bin/env pwsh
<#
.SYNOPSIS
  Configura HashiCorp Vault en Docker para desarrollo local

.DESCRIPTION
  Automatiza:
  1. Crear container Vault DEV
  2. Inicializar secretos (JWT, API keys)
  3. Generar archivo .env.vault para backend
  4. Validar conectividad

.USAGE
  .\setup-vault-dev.ps1
  .\setup-vault-dev.ps1 -VaultToken "s.xxxxxxxxxxxxxxxx"
  .\setup-vault-dev.ps1 -Cleanup  # Detiene Vault anterior

.NOTES
  Requiere: Docker Desktop instalado
  Porta: 8200 (Vault HTTP)
  Token por defecto (DEV): dev-token
#>

param(
  [string]$VaultToken = "dev-token",
  [string]$VaultAddr = "http://localhost:8200",
  [switch]$Cleanup,
  [string]$OutputFile = ".env.vault"
)

$ErrorActionPreference = "Stop"

Write-Host "🔐 SETUP VAULT DEV — PAVERBD" -ForegroundColor Blue
Write-Host "═" * 60 -ForegroundColor Blue

# ─────────────────────────────────────────────────────────────────────
# 0. VERIFICAR DOCKER
# ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "Verificando Docker..." -ForegroundColor Cyan

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  Write-Host "❌ Docker no instalado. Instalar Docker Desktop desde https://docker.com" -ForegroundColor Red
  exit 1
}

Write-Host "✅ Docker encontrado" -ForegroundColor Green

# ─────────────────────────────────────────────────────────────────────
# 1. CLEANUP SI EXISTE VAULT ANTERIOR
# ─────────────────────────────────────────────────────────────────────

if ($Cleanup) {
  Write-Host ""
  Write-Host "🧹 Removiendo Vault anterior..." -ForegroundColor Yellow
  docker stop paverbd-vault 2>$null
  docker rm paverbd-vault 2>$null
  Write-Host "✅ Vault anterior removido" -ForegroundColor Green
}

# ─────────────────────────────────────────────────────────────────────
# 2. INICIAR VAULT EN DOCKER
# ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "Iniciando Vault en Docker..." -ForegroundColor Cyan

try {
  docker run -d `
    --name paverbd-vault `
    -p 8200:8200 `
    -e "VAULT_DEV_ROOT_TOKEN_ID=$VaultToken" `
    -e "VAULT_DEV_LISTEN_ADDRESS=0.0.0.0:8200" `
    vault:latest | Out-Null

  Write-Host "✅ Vault iniciado" -ForegroundColor Green
} catch {
  Write-Host "❌ Error iniciando Vault: $_" -ForegroundColor Red
  exit 1
}

# Esperar a que Vault esté listo
Write-Host "Esperando que Vault inicie..." -ForegroundColor Cyan
Start-Sleep -Seconds 2

for ($i = 0; $i -lt 10; $i++) {
  try {
    $response = curl -s "$VaultAddr/v1/sys/health" -ErrorAction SilentlyContinue
    if ($response) {
      Write-Host "✅ Vault está listo" -ForegroundColor Green
      break
    }
  } catch {}
  if ($i -eq 9) {
    Write-Host "❌ Timeout esperando Vault" -ForegroundColor Red
    exit 1
  }
  Start-Sleep -Seconds 1
}

# ─────────────────────────────────────────────────────────────────────
# 3. GENERAR SECRETOS
# ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "Generando secretos..." -ForegroundColor Cyan

# JWT_SECRET (96 caracteres)
$jwtSecret = python.exe -c "import secrets; print(secrets.token_urlsafe(96))" 2>$null
if (-not $jwtSecret) {
  Write-Host "⚠️  Python no disponible, usando valor test" -ForegroundColor Yellow
  $jwtSecret = "dev-jwt-secret-$(New-Guid -AsString).substr(0,96)"
}

# API Keys
$visiKey = "dev-visi-key-$(New-Guid -AsString)".Substring(0, 32)
$prometheusKey = "dev-prometheus-key-$(New-Guid -AsString)".Substring(0, 32)
$iotKey = "dev-iot-key-$(New-Guid -AsString)".Substring(0, 32)

Write-Host "  - JWT_SECRET: $($jwtSecret.Substring(0, 20))..." -ForegroundColor DarkGray
Write-Host "  - VISI_BRIDGE_API_KEY: $($visiKey)" -ForegroundColor DarkGray
Write-Host "  - PROMETHEUS_API_KEY: $($prometheusKey)" -ForegroundColor DarkGray
Write-Host "  - IOT_API_KEY: $($iotKey)" -ForegroundColor DarkGray

# ─────────────────────────────────────────────────────────────────────
# 4. CARGAR SECRETOS EN VAULT
# ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "Cargando secretos en Vault..." -ForegroundColor Cyan

# Preparar payload JSON
$secretsPayload = @{
  data = @{
    jwt_secret = $jwtSecret
    visi_bridge_api_key = $visiKey
    prometheus_api_key = $prometheusKey
    iot_api_key = $iotKey
  }
} | ConvertTo-Json

try {
  $response = Invoke-WebRequest `
    -Uri "$VaultAddr/v1/secret/data/paverbd/dev" `
    -Method POST `
    -Headers @{ "X-Vault-Token" = $VaultToken } `
    -ContentType "application/json" `
    -Body $secretsPayload `
    -ErrorAction Stop

  Write-Host "✅ Secretos cargados en Vault" -ForegroundColor Green
} catch {
  Write-Host "❌ Error cargando secretos: $_" -ForegroundColor Red
  exit 1
}

# ─────────────────────────────────────────────────────────────────────
# 5. CREAR .env.vault PARA BACKEND
# ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "Generando $OutputFile..." -ForegroundColor Cyan

$envVault = @"
# Vault Integration — Desarrollo Local
# Generado por: setup-vault-dev.ps1 @ $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')

ENVIRONMENT=development
DEBUG=true
LOG_LEVEL=DEBUG

# Vault
VAULT_ENABLED=true
VAULT_ADDR=$VaultAddr
VAULT_TOKEN=$VaultToken
VAULT_NAMESPACE=paverbd
VAULT_SECRET_PATH=secret/paverbd/dev

# Database (Windows Auth local)
DB_SERVER=PAVER-TEC-6
DB_NAME=PaverBD_STAGING
DB_USER=
DB_PASSWORD=

# Los siguientes se cargan de Vault automáticamente:
# JWT_SECRET
# VISI_BRIDGE_API_KEY
# PROMETHEUS_API_KEY
# IOT_API_KEY

# Features
VISI_ENABLED=false
MQTT_DISABLED=true
HTTPS_ENABLED=false

# Directorio de storage (relativo a repo)
STORAGE_ROOT=./storage
"@

$envVault | Out-File -FilePath $OutputFile -Encoding UTF8

Write-Host "✅ $OutputFile creado" -ForegroundColor Green
Write-Host "   Ubicación: $(Resolve-Path $OutputFile)" -ForegroundColor DarkGray

# ─────────────────────────────────────────────────────────────────────
# 6. CREAR SCRIPT DE VALIDACIÓN
# ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "Creando script de validación..." -ForegroundColor Cyan

$validationScript = @"
# test-vault-connection.ps1
`$VaultAddr = "http://localhost:8200"
`$VaultToken = "dev-token"

Write-Host "🔐 Testeando conexión Vault..." -ForegroundColor Cyan

try {
  `$response = Invoke-WebRequest `
    -Uri "`$VaultAddr/v1/secret/data/paverbd/dev" `
    -Method GET `
    -Headers @{ "X-Vault-Token" = `$VaultToken } `
    -ErrorAction Stop

  `$secrets = `$response.Content | ConvertFrom-Json
  Write-Host "✅ Conexión Vault OK" -ForegroundColor Green
  Write-Host ""
  Write-Host "Secretos disponibles:" -ForegroundColor Cyan
  `$secrets.data.data.PSObject.Properties | ForEach-Object {
    Write-Host "  - `$(`$_.Name): [REDACTED]" -ForegroundColor DarkGray
  }
} catch {
  Write-Host "❌ Error: `$_" -ForegroundColor Red
  exit 1
}
"@

$validationScript | Out-File -FilePath "test-vault-connection.ps1" -Encoding UTF8
Write-Host "✅ test-vault-connection.ps1 creado" -ForegroundColor Green

# ─────────────────────────────────────────────────────────────────────
# 7. INSTRUCCIONES FINALES
# ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "═" * 60 -ForegroundColor Blue
Write-Host "✅ SETUP COMPLETADO" -ForegroundColor Green
Write-Host "═" * 60 -ForegroundColor Blue

Write-Host ""
Write-Host "📋 PRÓXIMOS PASOS:" -ForegroundColor Yellow

Write-Host ""
Write-Host "1️⃣  Validar conexión Vault:" -ForegroundColor Cyan
Write-Host "   .\test-vault-connection.ps1" -ForegroundColor DarkGray

Write-Host ""
Write-Host "2️⃣  Copiar .env a backend:" -ForegroundColor Cyan
Write-Host "   cp .env.vault core\backend\.env" -ForegroundColor DarkGray

Write-Host ""
Write-Host "3️⃣  Instalar cliente Vault Python:" -ForegroundColor Cyan
Write-Host "   cd core\backend" -ForegroundColor DarkGray
Write-Host "   pip install hvac" -ForegroundColor DarkGray

Write-Host ""
Write-Host "4️⃣  Arrancar backend:" -ForegroundColor Cyan
Write-Host "   python -m uvicorn app.main:app --reload" -ForegroundColor DarkGray

Write-Host ""
Write-Host "🔍 VER SECRETOS EN VAULT UI:" -ForegroundColor Yellow
Write-Host "   Navegar a: http://localhost:8200/ui/" -ForegroundColor DarkGray
Write-Host "   Token: $VaultToken" -ForegroundColor DarkGray

Write-Host ""
Write-Host "📚 DOCUMENTACIÓN:" -ForegroundColor Yellow
Write-Host "   - VAULT_AUDIT_REPORT.md" -ForegroundColor DarkGray
Write-Host "   - SECRETS_MANAGEMENT_GUIDE.md" -ForegroundColor DarkGray

Write-Host ""
Write-Host "🛑 PARA DETENER VAULT:" -ForegroundColor Yellow
Write-Host "   docker stop paverbd-vault" -ForegroundColor DarkGray

Write-Host ""
exit 0
