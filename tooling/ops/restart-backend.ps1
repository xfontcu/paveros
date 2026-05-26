# restart-backend.ps1 - Detiene cualquier backend en puerto 8012 y arranca uno limpio
#
# Uso:   .\restart-backend.ps1
# Stop:  Ctrl+C en esta ventana (cuando este corriendo)
#
# v2 (2026-05-19): kill agresivo con verificacion real de muerte por polling.
#   - Stop-Process -Force NO siempre mata uvicorn con workers ocupados
#   - taskkill /F /T mata el arbol completo (incluye child threads)
#   - Loop de polling hasta confirmar puerto libre (timeout 30s)
#
# Sin caracteres especiales (PowerShell 5.1 sin BOM).

$ErrorActionPreference = "Stop"
$BackendDir = "F:\PaverOS\backend"
$Port = 8012
$MaxWaitSeconds = 30

Write-Host "================================" -ForegroundColor Cyan
Write-Host "  PaverOS Backend RESTART v2" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""

# Funcion helper: lista PIDs escuchando en $Port
function Get-PortPids {
    param([int]$Port)
    $conns = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -eq $Port }
    if ($conns) {
        return $conns | Select-Object -ExpandProperty OwningProcess -Unique
    }
    return @()
}

# Paso 1: localizar PIDs en $Port
$pids = Get-PortPids -Port $Port

if ($pids.Count -eq 0) {
    Write-Host "Puerto $Port libre. No hay backend previo." -ForegroundColor Green
    Write-Host ""
} else {
    Write-Host "PIDs escuchando en puerto ${Port}: $($pids -join ', ')" -ForegroundColor Yellow

    # Paso 2: intento 1 - Stop-Process -Force
    foreach ($procId in $pids) {
        $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
        if ($proc) {
            Write-Host "  Stop-Process -Force PID $procId ($($proc.Name))" -ForegroundColor Yellow
            Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue
        }
    }

    Start-Sleep -Seconds 2

    # Paso 3: intento 2 - taskkill /F /T (mata arbol completo)
    $remainingPids = Get-PortPids -Port $Port
    if ($remainingPids.Count -gt 0) {
        Write-Host "  Stop-Process no fue suficiente. Probando taskkill /F /T..." -ForegroundColor Yellow
        foreach ($procId in $remainingPids) {
            Write-Host "  taskkill /F /T /PID $procId" -ForegroundColor Yellow
            & taskkill.exe /F /T /PID $procId 2>&1 | Out-Null
        }
        Start-Sleep -Seconds 2
    }

    # Paso 4: polling hasta confirmar puerto libre (max 30s)
    Write-Host "  Esperando confirmacion de liberacion del puerto..." -ForegroundColor Gray
    $elapsed = 0
    while ($elapsed -lt $MaxWaitSeconds) {
        $currentPids = Get-PortPids -Port $Port
        if ($currentPids.Count -eq 0) {
            Write-Host "  Puerto $Port libre tras ${elapsed}s" -ForegroundColor Green
            break
        }
        Start-Sleep -Seconds 1
        $elapsed += 1
    }

    # Paso 5: si tras max wait sigue ocupado, error
    $finalPids = Get-PortPids -Port $Port
    if ($finalPids.Count -gt 0) {
        Write-Host ""
        Write-Host "ERROR: Puerto $Port sigue ocupado tras ${MaxWaitSeconds}s." -ForegroundColor Red
        Write-Host "PIDs residuales: $($finalPids -join ', ')" -ForegroundColor Red
        Write-Host "Probable causa: procesos pertenecen a SYSTEM o sesion distinta." -ForegroundColor Red
        Write-Host "Solucion: ejecutar este script como Administrador." -ForegroundColor Red
        exit 1
    }
}

# Paso 6: arrancar uvicorn en foreground
Write-Host ""
Write-Host "================================" -ForegroundColor Cyan
Write-Host "  Arrancando backend nuevo" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Directorio: $BackendDir"
Write-Host "Puerto:     $Port"
Write-Host "Para parar: Ctrl+C en esta ventana"
Write-Host ""

Set-Location $BackendDir
python -m uvicorn app.main:app --host 127.0.0.1 --port $Port
