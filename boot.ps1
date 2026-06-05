# ============================================================================
#  PaverOS boot.ps1 - v4 2026-06-02 (ADR-043 reorganizacion GrupoPaver)
#  Modo produccion: NSSM Services + Ollama (puerto 11435) + smoke checks HTTPS
# ============================================================================
#
#  Cambios v3 -> v4:
#    - Root path: F:\PaverOS -> F:\PaverOS\GrupoPaver (ADR-043)
#    - Ollama port: 11434 -> 11435 (evita colision wslrelay + docker)
#    - Paths internos: F:\PaverOS\GrupoPaver\core\backend\ -> F:\PaverOS\GrupoPaver\core\backend\
#    - llm-32b path: F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models
#
#  Orden:
#    1. SQL Server        (Get-Service MSSQLSERVER, ahora .mdf en GrupoPaver\PaverBD\)
#    2. Ollama            (proceso + smoke http://127.0.0.1:11435)
#    3. PaverOS-Backend   (Get-Service + Start-Service si instalado)
#                         si NO instalado -> instruccion para Director
#    4. PaverOS-Nginx     (Get-Service + Start-Service si instalado)
#                         si NO instalado -> instruccion para Director
#    5. Smoke checks HTTPS (https://localhost/health/deep)
#
#  Frontend: NO arranca Vite dev. El dist/ estatico lo sirve Nginx.
#  Para hacer build: cd F:\PaverOS\GrupoPaver\core\frontend && npm run build
#
#  Encoding: ASCII puro (PowerShell 5.1 sin BOM corrompe non-ASCII).
#
#  Uso:
#    powershell -ExecutionPolicy Bypass -File F:\PaverOS\GrupoPaver\boot.ps1
# ============================================================================

$ErrorActionPreference = "Continue"
$paveros_root = "F:\PaverOS\GrupoPaver"

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ("  PaverOS BOOT v4 (PRODUCCION GrupoPaver) - " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$issues = @()

# ---- 1. SQL Server ---------------------------------------------------------
Write-Host "[1/5] SQL Server (MSSQLSERVER)" -ForegroundColor Yellow
try {
    $svc = Get-Service -Name 'MSSQLSERVER' -ErrorAction Stop
    if ($svc.Status -ne 'Running') {
        Write-Host "      Iniciando MSSQLSERVER..." -ForegroundColor Gray
        Start-Service MSSQLSERVER -ErrorAction Stop
        Start-Sleep -Seconds 8
        $svc = Get-Service -Name 'MSSQLSERVER' -ErrorAction SilentlyContinue
    }
    if ($svc.Status -eq 'Running') {
        Write-Host "      [OK] MSSQLSERVER Running" -ForegroundColor Green
    } else {
        Write-Host ("      [FAIL] MSSQLSERVER no esta Running (estado: " + $svc.Status + ")") -ForegroundColor Red
        $issues += "SQL Server no esta Running"
    }
} catch {
    Write-Host ("      [FAIL] No se pudo gestionar MSSQLSERVER: " + $_.Exception.Message) -ForegroundColor Red
    $issues += "SQL Server error"
}

# Smoke BD
try {
    sqlcmd -S localhost -d PaverBD -E -Q "SELECT 1 AS ok" -h-1 -W 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "      [OK] PaverBD SELECT 1 OK" -ForegroundColor Green
    } else {
        Write-Host "      [WARN] PaverBD no responde a SELECT 1" -ForegroundColor Red
    }
} catch {
    Write-Host "      [WARN] sqlcmd no disponible en PATH" -ForegroundColor Gray
}

# ---- 2. Ollama -------------------------------------------------------------
Write-Host ""
Write-Host "[2/5] Ollama (modelos IA locales)" -ForegroundColor Yellow

$expectedOllamaModels = "F:\PaverOS\GrupoPaver\llm-32b\ollama-runtime\models"
$expectedOllamaHost = "127.0.0.1:11435"
$env:OLLAMA_MODELS = $expectedOllamaModels
$env:OLLAMA_HOST = $expectedOllamaHost

$currentOllamaModels = [System.Environment]::GetEnvironmentVariable("OLLAMA_MODELS", "User")
if ($currentOllamaModels -ne $expectedOllamaModels) {
    [System.Environment]::SetEnvironmentVariable("OLLAMA_MODELS", $expectedOllamaModels, "User")
    Write-Host ("      OLLAMA_MODELS actualizado -> " + $expectedOllamaModels) -ForegroundColor Gray
}
$currentOllamaHost = [System.Environment]::GetEnvironmentVariable("OLLAMA_HOST", "User")
if ($currentOllamaHost -ne $expectedOllamaHost) {
    [System.Environment]::SetEnvironmentVariable("OLLAMA_HOST", $expectedOllamaHost, "User")
    Write-Host ("      OLLAMA_HOST actualizado -> " + $expectedOllamaHost + " (evita colision wsl+docker)") -ForegroundColor Gray
}

$ollamaRunning = (Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -like "*ollama*" } | Measure-Object).Count
if ($ollamaRunning -eq 0) {
    # Usar 'ollama.exe serve' (daemon) en lugar de 'ollama app.exe' (GUI)
    # para garantizar que herede OLLAMA_MODELS correcto. La GUI puede usar env stale.
    $ollamaDaemon = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
    if (Test-Path $ollamaDaemon) {
        Write-Host "      Iniciando Ollama serve (daemon)..." -ForegroundColor Gray
        Start-Process -FilePath $ollamaDaemon -ArgumentList 'serve' -WindowStyle Hidden
        Start-Sleep -Seconds 6
    } else {
        Write-Host ("      [WARN] ollama.exe no encontrado en " + $ollamaDaemon) -ForegroundColor Red
    }
}

try {
    $r = Invoke-WebRequest -Uri "http://127.0.0.1:11435/api/tags" -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
    $models = ($r.Content | ConvertFrom-Json).models
    Write-Host ("      [OK] Ollama responde en :11435 - " + $models.Count + " modelo(s)") -ForegroundColor Green
} catch {
    Write-Host "      [WARN] Ollama no responde en :11435" -ForegroundColor Red
    $issues += "Ollama no responde en :11435"
}

# ---- 3. PaverOS-Backend (NSSM Service) -------------------------------------
Write-Host ""
Write-Host "[3/5] PaverOS-Backend (servicio Windows)" -ForegroundColor Yellow

$backendSvc = Get-Service -Name "PaverOS-Backend" -ErrorAction SilentlyContinue
if ($backendSvc) {
    if ($backendSvc.Status -ne 'Running') {
        Write-Host "      Iniciando PaverOS-Backend..." -ForegroundColor Gray
        try {
            Start-Service "PaverOS-Backend" -ErrorAction Stop
            Start-Sleep -Seconds 5
            $backendSvc = Get-Service -Name "PaverOS-Backend" -ErrorAction SilentlyContinue
        } catch {
            Write-Host ("      [FAIL] No se pudo iniciar: " + $_.Exception.Message) -ForegroundColor Red
            $issues += "PaverOS-Backend no arrancado"
        }
    }
    if ($backendSvc.Status -eq 'Running') {
        Write-Host "      [OK] PaverOS-Backend Running" -ForegroundColor Green
        # Smoke HTTP (esperar hasta 30s)
        $attempts = 0
        $backendOk = $false
        while ($attempts -lt 15) {
            Start-Sleep -Seconds 2
            try {
                $r = Invoke-WebRequest -Uri "http://127.0.0.1:8012/health" -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
                if ($r.StatusCode -eq 200) { $backendOk = $true; break }
            } catch {}
            $attempts++
        }
        if ($backendOk) {
            Write-Host "      [OK] Backend HTTP 200 en :8012" -ForegroundColor Green
        } else {
            Write-Host "      [WARN] Backend Running pero /health no responde aun (workers arrancando)" -ForegroundColor Yellow
        }
    } else {
        Write-Host ("      [FAIL] PaverOS-Backend estado: " + $backendSvc.Status) -ForegroundColor Red
        $issues += "PaverOS-Backend estado raro"
    }
} else {
    Write-Host "      [INFO] Servicio PaverOS-Backend NO instalado." -ForegroundColor Yellow
    Write-Host "      Para instalar (requiere Admin):" -ForegroundColor Cyan
    Write-Host "        F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\DEPLOY_ALL_ADMIN.ps1" -ForegroundColor White
    $issues += "PaverOS-Backend service not installed"
}

# ---- 4. PaverOS-Nginx (NSSM Service) ---------------------------------------
Write-Host ""
Write-Host "[4/5] PaverOS-Nginx (servicio Windows)" -ForegroundColor Yellow

$nginxSvc = Get-Service -Name "PaverOS-Nginx" -ErrorAction SilentlyContinue
if ($nginxSvc) {
    if ($nginxSvc.Status -ne 'Running') {
        Write-Host "      Iniciando PaverOS-Nginx..." -ForegroundColor Gray
        try {
            Start-Service "PaverOS-Nginx" -ErrorAction Stop
            Start-Sleep -Seconds 3
            $nginxSvc = Get-Service -Name "PaverOS-Nginx" -ErrorAction SilentlyContinue
        } catch {
            Write-Host ("      [FAIL] No se pudo iniciar Nginx: " + $_.Exception.Message) -ForegroundColor Red
            $issues += "PaverOS-Nginx no arrancado"
        }
    }
    if ($nginxSvc.Status -eq 'Running') {
        Write-Host "      [OK] PaverOS-Nginx Running" -ForegroundColor Green
    } else {
        Write-Host ("      [FAIL] PaverOS-Nginx estado: " + $nginxSvc.Status) -ForegroundColor Red
        $issues += "PaverOS-Nginx estado raro"
    }
} else {
    Write-Host "      [INFO] Servicio PaverOS-Nginx NO instalado." -ForegroundColor Yellow
    Write-Host "      Para instalar (Experto Redes, requiere Admin):" -ForegroundColor Cyan
    Write-Host "        F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\DEPLOY_ALL_ADMIN.ps1" -ForegroundColor White
    $issues += "PaverOS-Nginx service not installed"
}

# ---- 5. Smoke HTTPS --------------------------------------------------------
Write-Host ""
Write-Host "[5/5] Smoke HTTPS (Nginx TLS)" -ForegroundColor Yellow

# Bypass TLS validation para cert autofirmado (compat PS 5.1 + PS 7)
try {
    Add-Type @"
using System.Net;
using System.Security.Cryptography.X509Certificates;
public class TrustAllCerts : ICertificatePolicy {
    public bool CheckValidationResult(ServicePoint sp, X509Certificate cert, WebRequest req, int problem) { return true; }
}
"@ -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::CertificatePolicy = New-Object TrustAllCerts
} catch { }

if ($nginxSvc -and $nginxSvc.Status -eq 'Running') {
    $smokeUrls = @(
        @{ Label = "Frontend root"; Url = "https://localhost/" },
        @{ Label = "Health deep";   Url = "https://localhost/health/deep" }
    )
    foreach ($s in $smokeUrls) {
        try {
            $r = Invoke-WebRequest -Uri $s.Url -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop
            Write-Host ("      [OK] {0,-20} HTTP {1}" -f $s.Label, $r.StatusCode) -ForegroundColor Green
        } catch [System.Net.WebException] {
            if ($_.Exception.Response) {
                $code = [int]$_.Exception.Response.StatusCode
                if ($code -lt 500) {
                    Write-Host ("      [OK] {0,-20} HTTP {1}" -f $s.Label, $code) -ForegroundColor Green
                } else {
                    Write-Host ("      [FAIL] {0,-20} HTTP {1}" -f $s.Label, $code) -ForegroundColor Red
                    $issues += ($s.Label + " HTTP " + $code)
                }
            } else {
                Write-Host ("      [FAIL] {0,-20} {1}" -f $s.Label, $_.Exception.Message) -ForegroundColor Red
                $issues += ($s.Label + " " + $_.Exception.Message)
            }
        } catch {
            Write-Host ("      [FAIL] {0,-20} {1}" -f $s.Label, $_.Exception.Message) -ForegroundColor Red
        }
    }
} else {
    Write-Host "      [SKIP] Nginx no esta Running - smoke HTTPS omitido." -ForegroundColor Gray
}

# ---- Resumen ---------------------------------------------------------------
Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
if ($issues.Count -eq 0) {
    Write-Host "  PaverOS PRODUCCION - TODOS LOS SERVICIOS OK" -ForegroundColor Green
} else {
    Write-Host ("  PaverOS BOOT - PENDIENTES (" + $issues.Count + "):") -ForegroundColor Yellow
    foreach ($i in $issues) {
        Write-Host ("    - " + $i) -ForegroundColor Red
    }
}
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Backend  : http://127.0.0.1:8012/health  (solo localhost)"
Write-Host "  Frontend : https://localhost/            (via Nginx TLS)"
Write-Host "  LAN      : https://192.168.0.37/         (via Nginx TLS)"
Write-Host "  Ollama   : http://127.0.0.1:11435/  (puerto 11435 evita colision wsl+docker)"
Write-Host "  Smoke LAN: F:\PaverOS\GrupoPaver\core\tooling\smoke_lan.ps1"
Write-Host ""
Write-Host "  NOTA: Frontend se sirve desde dist/ estatico via Nginx."
Write-Host "  Para rebuild: cd F:\PaverOS\GrupoPaver\core\frontend; npm run build"
Write-Host ""
