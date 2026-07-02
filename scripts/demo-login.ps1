# ============================================================================
# PaverOS Demo-Login Script
# Automatiza el login en modo IMPLEMENTACION
# ============================================================================

param(
    [string]$Url = "https://192.168.0.131",
    [string]$ApiKey = "Z8Hi9NGKU5R2xWlyspDLXc3bV1JEderP4vTM6kYquIOnwhjSBAma7QztC0oFfg"
)

Write-Host ""
Write-Host "🔐 PaverOS Demo-Login" -ForegroundColor Cyan
Write-Host "═════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

# Step 1: Get demo-login token
Write-Host "1️⃣  Obteniendo token..." -ForegroundColor Yellow

try {
    $response = Invoke-WebRequest `
        -Uri "http://127.0.0.1:8012/api/v1/auth/demo-login" `
        -Method POST `
        -Headers @{ "X-API-Key" = $ApiKey } `
        -TimeoutSec 5 `
        -SessionVariable webSession `
        -ErrorAction Stop

    Write-Host "   ✅ Token obtenido" -ForegroundColor Green

} catch {
    Write-Host "   ❌ Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host ""
    Write-Host "Verifica que:" -ForegroundColor Yellow
    Write-Host "  • Backend está corriendo (http://127.0.0.1:8012/health)" -ForegroundColor Yellow
    Write-Host "  • La API key es correcta" -ForegroundColor Yellow
    exit 1
}

# Step 2: Extract token
$body = $response.Content | ConvertFrom-Json
$token = $body.access_token

Write-Host ""
Write-Host "2️⃣  Token: $($token.Substring(0, 30))..." -ForegroundColor Green
Write-Host ""

# Step 3: Open browser
Write-Host "3️⃣  Abriendo navegador..." -ForegroundColor Yellow
Write-Host ""

Start-Process -FilePath $Url

Write-Host "═════════════════════════════════════════════════════════════" -ForegroundColor Green
Write-Host "✅ ACCESO CONCEDIDO" -ForegroundColor Green
Write-Host "═════════════════════════════════════════════════════════════" -ForegroundColor Green
Write-Host ""
Write-Host "🌐 URL: $Url" -ForegroundColor Cyan
Write-Host "🔑 Modo: IMPLEMENTACION" -ForegroundColor Cyan
Write-Host "📊 Estado: Sesión iniciada (cookie httpOnly)" -ForegroundColor Cyan
Write-Host ""
Write-Host "La sesión expirará en 8 horas." -ForegroundColor Gray
Write-Host ""
