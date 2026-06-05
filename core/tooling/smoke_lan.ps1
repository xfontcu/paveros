# =============================================================================
#  PaverOS Smoke LAN - 2026-06-01
#  Comprueba que la maquina Hub (192.168.0.37) responde correctamente
#  desde cualquier maquina de la red local (o desde el propio Hub).
#
#  Uso:
#    powershell -ExecutionPolicy Bypass -File "F:\PaverOS\GrupoPaver\core\tooling\smoke_lan.ps1"
#    powershell -ExecutionPolicy Bypass -File "\\192.168.0.37\PaverOS\tooling\smoke_lan.ps1"
#
#  Checks:
#    1. HTTPS frontend           https://192.168.0.37/
#    2. HTTPS API system-mode    https://192.168.0.37/api/v1/auth/system-mode
#    3. Backend directo (local)  http://127.0.0.1:8012/health  (si se corre en Hub)
# =============================================================================

$ErrorActionPreference = "Continue"

$HUB_IP    = "192.168.0.37"
$TIMEOUT_S = 10

$checks = @(
    @{ Label = "Frontend HTTPS";       Url = "https://$HUB_IP/";                               ExpectCode = 200 },
    @{ Label = "API system-mode";      Url = "https://$HUB_IP/api/v1/auth/system-mode";        ExpectCode = @(200, 401, 403) },
    @{ Label = "Backend local /health"; Url = "http://127.0.0.1:8012/health";                   ExpectCode = 200; LocalOnly = $true }
)

$allOk = $true

Write-Host ""
Write-Host ("=== PaverOS Smoke LAN - " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + " ===") -ForegroundColor Cyan
Write-Host "    Hub: $HUB_IP"
Write-Host ""

foreach ($check in $checks) {
    # Saltar checks LocalOnly si no somos el Hub
    if ($check.LocalOnly) {
        $localIps = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue).IPAddress
        if ($localIps -notcontains $HUB_IP) {
            Write-Host ("  [SKIP] " + $check.Label + " - solo en Hub (" + $HUB_IP + ")") -ForegroundColor Gray
            continue
        }
    }

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $status = 0
    $err    = $null

    try {
        $resp = Invoke-WebRequest `
            -Uri $check.Url `
            -UseBasicParsing `
            -TimeoutSec $TIMEOUT_S `
            -SkipCertificateCheck `
            -ErrorAction Stop
        $status = $resp.StatusCode
    } catch [System.Net.WebException] {
        if ($_.Exception.Response) {
            $status = [int]$_.Exception.Response.StatusCode
        } else {
            $err = $_.Exception.Message
        }
    } catch {
        $err = $_.Exception.Message
    }
    $sw.Stop()
    $ms = $sw.ElapsedMilliseconds

    $expected = $check.ExpectCode
    $ok = if ($err) { $false } elseif ($expected -is [array]) { $expected -contains $status } else { $status -eq $expected }

    if ($ok) {
        Write-Host ("  [OK]   {0,-28} HTTP {1}  {2}ms" -f $check.Label, $status, $ms) -ForegroundColor Green
    } else {
        $detail = if ($err) { "ERROR: $err" } else { "HTTP $status" }
        Write-Host ("  [FAIL] {0,-28} {1}  {2}ms" -f $check.Label, $detail, $ms) -ForegroundColor Red
        $allOk = $false
    }
}

Write-Host ""
if ($allOk) {
    Write-Host "  RESULTADO: PASS - todos los checks OK" -ForegroundColor Green
} else {
    Write-Host ("  RESULTADO: FAIL - revisar servicios en Hub " + $HUB_IP) -ForegroundColor Red
    Write-Host ""
    Write-Host "  Diagnostico rapido (ejecutar en Hub como Admin):" -ForegroundColor Yellow
    Write-Host "    Get-Service PaverOS-Backend, PaverOS-Nginx"
    Write-Host "    Get-Content F:\PaverOS\GrupoPaver\logs\backend-service.err.log -Tail 30"
    Write-Host "    Get-Content F:\PaverOS\GrupoPaver\logs\watchdog.log -Tail 20"
}
Write-Host ""
