# ============================================================================
#  PaverOS boot.ps1 — Arranque unificado del sistema completo
#  ADR-013, 2026-05-20
# ============================================================================
#
#  Arranca en orden:
#    1. SQL Server (verifica service running, lo arranca si parado)
#    2. Ollama (verifica proceso, lo arranca si parado, con OLLAMA_MODELS local)
#    3. Backend FastAPI (uvicorn en puerto 8012)
#    4. Frontend Vite (dev server en puerto 3001)
#    5. Smoke checks (cada componente debe responder)
#
#  Uso:
#    powershell -ExecutionPolicy Bypass -File F:\PaverOS\boot.ps1
#
#  Para producción (futuro): añadir verificación IME placa base (ADR-013 Fase C).
# ============================================================================

$ErrorActionPreference = "Continue"
$paveros_root = "F:\PaverOS"

Write-Host ""
Write-Host "================================" -ForegroundColor Cyan
Write-Host "  PaverOS BOOT — $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""

# ─── 1. SQL Server ───────────────────────────────────────────────────────────
Write-Host "[1/4] SQL Server" -ForegroundColor Yellow
try {
    $svc = Get-Service -Name 'MSSQLSERVER' -ErrorAction Stop
    if ($svc.Status -ne 'Running') {
        Write-Host "      iniciando..." -ForegroundColor Gray
        Start-Service MSSQLSERVER
        Start-Sleep -Seconds 5
    }
    Write-Host "      [OK] MSSQLSERVER $($svc.Status)" -ForegroundColor Green
} catch {
    Write-Host "      [WARN] no se pudo verificar/arrancar SQL Server: $_" -ForegroundColor Red
}

# Smoke BD
$bd_ok = $false
try {
    sqlcmd -S localhost -d PaverBD -E -Q "SELECT 1" -h-1 -W 2>&1 | Out-Null
    $bd_ok = ($LASTEXITCODE -eq 0)
    if ($bd_ok) { Write-Host "      [OK] PaverBD responde SELECT 1" -ForegroundColor Green }
    else { Write-Host "      [WARN] PaverBD no responde" -ForegroundColor Red }
} catch {
    Write-Host "      [WARN] sqlcmd no disponible" -ForegroundColor Red
}

# ─── 2. Ollama ───────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "[2/4] Ollama (modelos IA)" -ForegroundColor Yellow

# Asegurar OLLAMA_MODELS apunta a F:\PaverOS
$expected_ollama = "F:\PaverOS\ai\ollama\models"
$current_ollama = [System.Environment]::GetEnvironmentVariable("OLLAMA_MODELS", "User")
if ($current_ollama -ne $expected_ollama) {
    Write-Host "      Ajustando OLLAMA_MODELS: '$current_ollama' -> '$expected_ollama'" -ForegroundColor Gray
    [System.Environment]::SetEnvironmentVariable("OLLAMA_MODELS", $expected_ollama, "User")
    $env:OLLAMA_MODELS = $expected_ollama
}

$ollama_running = (Get-Process | Where-Object { $_.ProcessName -like "*ollama*" } | Measure-Object).Count
if ($ollama_running -eq 0) {
    Write-Host "      iniciando Ollama (modelos desde $expected_ollama)..." -ForegroundColor Gray
    $ollama_exe = "$env:LOCALAPPDATA\Programs\Ollama\ollama app.exe"
    if (Test-Path $ollama_exe) {
        Start-Process -FilePath $ollama_exe -WindowStyle Hidden
        Start-Sleep -Seconds 5
    } else {
        Write-Host "      [WARN] ollama app.exe no encontrado en $ollama_exe" -ForegroundColor Red
    }
}

# Smoke Ollama
try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:11434/api/tags" -UseBasicParsing -TimeoutSec 5
    $models = ($r.Content | ConvertFrom-Json).models
    Write-Host "      [OK] Ollama responde, $($models.Count) modelo(s) disponible(s)" -ForegroundColor Green
} catch {
    Write-Host "      [WARN] Ollama no responde en 11434" -ForegroundColor Red
}

# ─── 3. Backend FastAPI ──────────────────────────────────────────────────────
# Env vars Piper TTS (2026-05-27): speech_worker requiere piper.exe instalado
$env:SPEECH_PIPER_BIN = "F:\PaverOS\ai\piper\piper\piper.exe"
$env:SPEECH_PIPER_MODEL = "F:\PaverOS\ai\piper\voices\es_ES-davefx-medium.onnx"
$env:EMBEDDING_MODEL = "nomic-embed-text:latest"
$env:OLLAMA_MODELS = "F:\PaverOS\ai\ollama\models"

Write-Host ""
Write-Host "[3/4] Backend FastAPI (puerto 8012)" -ForegroundColor Yellow
$backend_running = (Get-NetTCPConnection -State Listen -LocalPort 8012 -ErrorAction SilentlyContinue | Measure-Object).Count  # FIX 2026-05-28 Bug 3 Haiku: -LocalPort 8012 filtro nativo (era pipe Where-Object escaneando TODA tabla TCP)
if ($backend_running -eq 0) {
    # FIX 2026-05-28 (Bug 1 inventario backend): limpiar __pycache__ para evitar
    # que bytecode obsoleto se cargue (visi_watcher pyc stale tras V486 schema rename).
    Write-Host "      limpiando __pycache__..." -ForegroundColor Gray
    Get-ChildItem -Path "$paveros_root\backend" -Recurse -Filter "__pycache__" -Directory -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "      arrancando backend..." -ForegroundColor Gray
    Start-Process -FilePath "powershell.exe" `
        -ArgumentList "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "$paveros_root\tooling\ops\restart-backend.ps1" `
        -WorkingDirectory $paveros_root `
        -WindowStyle Minimized | Out-Null
    # Esperar readiness
    $attempts = 0
    while ($attempts -lt 30) {
        Start-Sleep -Seconds 2
        try {
            $r = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -UseBasicParsing -TimeoutSec 2
            if ($r.StatusCode -eq 200) { break }
        } catch { }
        $attempts++
    }
}
try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -UseBasicParsing -TimeoutSec 5
    Write-Host "      [OK] Backend HTTP 200, $($r.Content)" -ForegroundColor Green
} catch {
    Write-Host "      [WARN] Backend no responde tras arrancar" -ForegroundColor Red
}

# ─── 4. Frontend Vite ────────────────────────────────────────────────────────
Write-Host ""
Write-Host '[4/4] Frontend Vite (puerto 3001)' -ForegroundColor Yellow
$frontend_running = (Get-NetTCPConnection -State Listen -LocalPort 3001 -ErrorAction SilentlyContinue | Measure-Object).Count  # FIX 2026-05-28 Bug 3 Haiku: -LocalPort 3001 filtro nativo
if ($frontend_running -eq 0) {
    Write-Host "      arrancando Vite dev (puede tardar 20s)..." -ForegroundColor Gray
    Start-Process -FilePath "cmd.exe" `
        -ArgumentList "/c", "cd /d $paveros_root\frontend && npm run dev > $paveros_root\frontend\dev.log 2>&1" `
        -WindowStyle Minimized | Out-Null
    # Polling readiness en lugar de sleep fijo (Vite tarda ~18s)
    $attempts = 0
    $vite_ready = $false
    while ($attempts -lt 30) {
        Start-Sleep -Seconds 2
        try {
            $r = Invoke-WebRequest -Uri "http://localhost:3001/" -UseBasicParsing -TimeoutSec 2
            if ($r.StatusCode -eq 200) { $vite_ready = $true; break }
        } catch { }
        $attempts++
    }
    if (-not $vite_ready) {
        Write-Host "      [FAIL] Vite no arranco tras 60s - ver F:\PaverOS\frontend\dev.log" -ForegroundColor Red
    }
}
try {
    $r = Invoke-WebRequest -Uri "http://localhost:3001/" -UseBasicParsing -TimeoutSec 5
    Write-Host "      [OK] Frontend Vite HTTP $($r.StatusCode), $($r.RawContentLength) bytes" -ForegroundColor Green
} catch {
    Write-Host "      [WARN] Frontend Vite no responde" -ForegroundColor Red
}

# ─── Resumen ─────────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "================================" -ForegroundColor Cyan
Write-Host "  PaverOS UP" -ForegroundColor Green
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Frontend:  http://localhost:3001/" -ForegroundColor White
Write-Host "  Backend:   http://127.0.0.1:8012/  (docs: /docs)" -ForegroundColor White
Write-Host "  Ollama:    http://127.0.0.1:11434/" -ForegroundColor White
Write-Host ""
Write-Host "  Para parar todo: F:\PaverOS\stop.ps1 (a redactar) o cerrar ventanas." -ForegroundColor Gray
Write-Host "  Acceso LAN:      http://192.168.0.31:3001/  (frontend escucha en 0.0.0.0)" -ForegroundColor Cyan
Write-Host ""
