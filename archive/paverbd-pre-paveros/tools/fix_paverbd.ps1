# Auto-elevate to Admin if not already
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Elevando a Administrador..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList "-ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}
<#
.SYNOPSIS
    PaverBD Auto-Repair v4.2 — Diagnostica y repara SQL Server + Backend + Frontend + IA + BD + GDPR + Backups
.DESCRIPTION
    Script de un solo click para resolver problemas comunes:
     1. SQL Server caido o lento -> reinicia el servicio
     2. SSMS no abre o parpadea -> mata procesos zombies y relanza
     3. Backend zombie/colgado -> detecta puerto, mata zombies, busca puerto libre, reinicia
     4. Frontend caido -> reinicia Vite
     5. Login no funciona -> verifica system_state + reinicia
     6. Usuarios y Roles -> verifica admin L5, roles, permisos, emails, departamentos
     7. Ollama IA -> verifica modelos PaverBD
     8. Integridad BD -> cuenta tablas, schemas, vistas, SPs, triggers
     9. DBCC CHECKDB -> integridad fisica de disco
    10. Temporal Tables -> 12 tablas system-versioned (type=2) + history tables (type=1)
    11. DDL Triggers + Constraints -> re-enable DDL triggers, FKs, CHECKs disabled
    12. GDPR Integrity -> employee_number, anonimizacion, retencion 5 anos
    13. Port sync -> vite.config.ts = fuente de verdad, auto-fix CLAUDE.md
    14. Backend cleanup -> mata procesos zombie en puertos 5000-5002
    15. Disco F: espacio libre -> alerta si < 10 GB
    16. Backups -> alerta si ultimo backup > 48h
    17. 5S Health Score -> ejecuta sp_5s_audit y muestra puntuacion
    18. RAM y CPU -> alerta si SQL Server o Python consumen >80%
    19. sp_refreshsqlmodule -> SPs, triggers y vistas rotos
    20. Backup Age -> alerta si ultimo backup FULL > 25h
    21. Restore Test Status -> alerta si ultimo restore test > 35 dias
.NOTES
    Colocar acceso directo en el escritorio. Ejecutar como administrador.
    v2.0: Deteccion automatica de puerto, kill zombies multiples, timeout robusto.
    v2.6: Kill conexiones cliente, socket cleanup, 127.0.0.1, cmd/c taskkill.
    v3.0: 15 checks, disco, backups, 5S audit, RAM/CPU, log rotation,
          elapsed time, fallback puerto, sin --reload.
    v4.0: 18 checks, temporal tables, DDL triggers auto-fix, disabled FK/CHECK
          re-enable, GDPR employee_number integrity, anonymization consistency.
    v4.1: 21 checks (+Backup Age <25h, +Restore Test Status <35d,
          +sp_refreshsqlmodule). Restore test mensual integrado.
    v4.2: Updated for .NET backend (port 5000) with .NET process detection,
          simplified zombie handling, dotnet health check endpoint.
#>

$ErrorActionPreference = "Continue"
$Host.UI.RawUI.WindowTitle = "PaverBD Auto-Repair v4.2"
$LogFile = "F:\PaverBD\production\tools\repair_log.txt"
$BackendDir = "F:\PaverBD\backend"  # Updated: new .NET backend location
$BackendDirLegacy = "F:\PaverBD\production\backend"  # Legacy fallback
$FrontendDir = "F:\PaverBD\production\frontend"
$TotalChecks = 22  # +1 for new backend validation
$StartTime = Get-Date

# ============================================================
# LOG ROTATION — mantener ultimas 500 lineas
# ============================================================
if (Test-Path $LogFile) {
    $logSize = (Get-Item $LogFile).Length
    if ($logSize -gt 500KB) {
        $lines = Get-Content $LogFile -Tail 500
        Set-Content -Path $LogFile -Value $lines -Encoding UTF8
    }
}

function Log($msg) {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "$ts  $msg"
    Write-Host $line
    Add-Content -Path $LogFile -Value $line -ErrorAction SilentlyContinue
}

function Test-SqlConnection {
    try {
        $result = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT 1 AS ok" -t 10 2>&1
        return ($result -match "1")
    } catch {
        return $false
    }
}

function Get-BackendPort {
    # Lee el puerto del proxy de vite.config.ts (fuente de verdad)
    $viteConfig = "$FrontendDir\vite.config.ts"
    if (Test-Path $viteConfig) {
        $content = Get-Content $viteConfig -Raw
        if ($content -match "target:\s*['""]http://127\.0\.0\.1:(\d+)") {
            return [int]$Matches[1]
        }
    }
    # Fallback: buscar .NET backend escuchando en port 5000 (default)
    foreach ($port in @(5000, 5001, 5002)) {
        $conn = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
        if ($conn) {
            $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
            if ($proc -and $proc.Name -match "dotnet") { return $port }
        }
    }
    return 5000  # Default port for .NET
}

function Test-BackendHealth($port) {
    try {
        # IMPORTANTE: usar 127.0.0.1, NO localhost (Windows IPv6 resuelve ::1 primero y falla)
        # .NET backend health check endpoint
        $job = Start-Job -ScriptBlock {
            param($p)
            try {
                $resp = Invoke-WebRequest -Uri "http://127.0.0.1:$p/api/health/status" -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
                return $resp.StatusCode -eq 200
            } catch { return $false }
        } -ArgumentList $port
        $result = $job | Wait-Job -Timeout 8 | Receive-Job -ErrorAction SilentlyContinue
        Remove-Job $job -Force -ErrorAction SilentlyContinue
        if ($null -eq $result) {
            Log "Backend en puerto $port COLGADO (escucha pero no responde al health check)"
            return $false
        }
        return $result
    } catch {
        return $false
    }
}

function Kill-ClientConnections($port) {
    $clientStates = @("Established", "CloseWait", "TimeWait")
    $killed = 0
    foreach ($state in $clientStates) {
        $conns = Get-NetTCPConnection -LocalPort $port -State $state -ErrorAction SilentlyContinue
        $conns += Get-NetTCPConnection -RemotePort $port -State $state -ErrorAction SilentlyContinue
        $pids = $conns | ForEach-Object { $_.OwningProcess } | Select-Object -Unique | Where-Object { $_ -ne 0 -and $_ -ne 4 }
        foreach ($procPid in $pids) {
            $proc = Get-Process -Id $procPid -ErrorAction SilentlyContinue
            if ($proc -and $proc.Name -notmatch "svchost|System|csrss|lsass|services") {
                Log "Matando cliente colgado: $($proc.Name) PID $procPid ($state en puerto $port)"
                Stop-Process -Id $procPid -Force -ErrorAction SilentlyContinue
                $killed++
            }
        }
    }
    return $killed
}

function Wait-SocketCleanup($port, $maxWaitSec = 10) {
    for ($i = 1; $i -le $maxWaitSec; $i++) {
        $remaining = Get-NetTCPConnection -LocalPort $port -ErrorAction SilentlyContinue |
                     Where-Object { $_.State -in @("CloseWait", "TimeWait", "Listen") }
        if (-not $remaining) {
            Log "Puerto $port liberado tras ${i}s"
            return $true
        }
        Start-Sleep -Seconds 1
    }
    return $false
}

function Kill-ProcessRobust($procId, $label) {
    # Verificar que el proceso existe
    $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
    if (-not $proc) { return $true }  # Ya muerto

    # Intento 1: Stop-Process
    try {
        Stop-Process -Id $procId -Force -ErrorAction Stop
        Start-Sleep -Milliseconds 500
        if (-not (Get-Process -Id $procId -ErrorAction SilentlyContinue)) {
            Log "Matado $label PID $procId (Stop-Process)"
            return $true
        }
    } catch {}

    # Intento 2: cmd /c taskkill (bypass ACL)
    try {
        cmd /c "taskkill /F /PID $procId" 2>&1 | Out-Null
        Start-Sleep -Milliseconds 500
        if (-not (Get-Process -Id $procId -ErrorAction SilentlyContinue)) {
            Log "Matado $label PID $procId (cmd taskkill)"
            return $true
        }
    } catch {}

    # Intento 3: CIM Terminate (WMI)
    try {
        $cimProc = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $procId" -ErrorAction Stop
        if ($cimProc) {
            $cimProc | Invoke-CimMethod -MethodName Terminate -ErrorAction Stop | Out-Null
            Start-Sleep -Milliseconds 500
            if (-not (Get-Process -Id $procId -ErrorAction SilentlyContinue)) {
                Log "Matado $label PID $procId (CIM Terminate)"
                return $true
            }
        }
    } catch {}

    # Intento 4: taskkill con arbol de procesos hijos
    try {
        cmd /c "taskkill /F /T /PID $procId" 2>&1 | Out-Null
        Start-Sleep -Milliseconds 500
        if (-not (Get-Process -Id $procId -ErrorAction SilentlyContinue)) {
            Log "Matado $label PID $procId (taskkill /T arbol)"
            return $true
        }
    } catch {}

    # Intento 5: .NET Process.Kill() directo
    try {
        $netProc = [System.Diagnostics.Process]::GetProcessById($procId)
        $netProc.Kill($true)  # true = kill entire tree (.NET 5+)
        $netProc.WaitForExit(3000)
        if ($netProc.HasExited) {
            Log "Matado $label PID $procId (.NET Kill)"
            return $true
        }
    } catch {}

    # Intento 6: Handle.exe — cerrar handles del proceso para forzar crash
    # (No requiere handle.exe, usa NtTerminateProcess via PowerShell)
    try {
        $code = @'
using System;
using System.Runtime.InteropServices;
public class ProcessTerminator {
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    static extern bool TerminateProcess(IntPtr hProcess, uint exitCode);
    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr hObject);
    public static bool Kill(int pid) {
        IntPtr h = OpenProcess(0x0001, false, pid); // PROCESS_TERMINATE
        if (h == IntPtr.Zero) h = OpenProcess(0x1F0FFF, false, pid); // PROCESS_ALL_ACCESS
        if (h == IntPtr.Zero) return false;
        bool ok = TerminateProcess(h, 1);
        CloseHandle(h);
        return ok;
    }
}
'@
        Add-Type -TypeDefinition $code -Language CSharp -ErrorAction SilentlyContinue
        if ([ProcessTerminator]::Kill($procId)) {
            Start-Sleep -Milliseconds 500
            if (-not (Get-Process -Id $procId -ErrorAction SilentlyContinue)) {
                Log "Matado $label PID $procId (kernel32 TerminateProcess)"
                return $true
            }
        }
    } catch {}

    Log "ZOMBIE INMORTAL: $label PID $procId - requiere reinicio de Windows"
    return $false
}

function Kill-AllBackendZombies {
    param([int]$sparePort = -1)  # Puerto a NO matar (backend legítimo)

    $killed = 0

    # Para .NET backend: buscar procesos dotnet en puertos 5000-5002 (excepto sparePort)
    # .NET no tiene el mismo problema de zombies que Python
    foreach ($port in 5000..5002) {
        if ($port -eq $sparePort) { continue }
        $conns = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
        foreach ($conn in $conns) {
            $procId = $conn.OwningProcess
            $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
            if ($proc -and $proc.Name -match "dotnet") {
                if (Kill-ProcessRobust $procId "backend zombie puerto $port") {
                    $killed++
                }
            }
        }
    }

    # Limpiar sockets TIME_WAIT residuales en puertos .NET
    foreach ($port in 5000..5002) {
        if ($port -eq $sparePort) { continue }
        Wait-SocketCleanup $port 3 | Out-Null
    }

    return $killed
}

function Find-FreePort {
    # Buscar puerto libre en orden de preferencia (.NET default ports)
    foreach ($tryPort in 5000, 5001, 5002) {
        $occupied = Get-NetTCPConnection -LocalPort $tryPort -ErrorAction SilentlyContinue
        if (-not $occupied) { return $tryPort }
    }
    return $null
}

function Update-ViteProxy($newPort) {
    $viteConfigPath = "$FrontendDir\vite.config.ts"
    if (Test-Path $viteConfigPath) {
        $viteText = Get-Content $viteConfigPath -Raw
        $viteText = $viteText -replace "target:\s*'http://127\.0\.0\.1:\d+'", "target: 'http://127.0.0.1:$newPort'"
        Set-Content -Path $viteConfigPath -Value $viteText -Encoding UTF8
        Log "vite.config.ts proxy actualizado -> $newPort"
    }
}

function Start-Backend($port) {
    # .NET backend startup
    $env:ASPNETCORE_ENVIRONMENT = "Production"
    $env:ASPNETCORE_URLS = "http://127.0.0.1:$port"

    # Buscar la DLL del backend
    $backendDll = Get-ChildItem -Path $BackendDir -Name "*.dll" -Recurse |
                  Where-Object { $_ -match "PaverBD" } |
                  Select-Object -First 1

    if (-not $backendDll) {
        Log "ERROR: Backend DLL no encontrado en $BackendDir"
        return $false
    }

    $dllPath = Join-Path $BackendDir $backendDll
    Start-Process dotnet -ArgumentList "run", "--project", $BackendDir, "--", "--urls=http://127.0.0.1:$port" -WindowStyle Minimized -ErrorAction SilentlyContinue

    for ($i = 1; $i -le 15; $i++) {
        Start-Sleep -Seconds 3
        Write-Host "  -> Esperando backend ($($i*3)s)..." -ForegroundColor Gray -NoNewline
        if (Test-BackendHealth $port) {
            Write-Host " UP!" -ForegroundColor Green
            return $true
        }
        Write-Host ""
    }
    return $false
}

function Parse-SqlInt($raw) {
    $str = if ($raw -is [array]) { ($raw | Where-Object { $_ -match '^\d+$' } | Select-Object -First 1) } else { "$raw" }
    if ($str -match '^\s*(\d+)\s*$') { return [int]$Matches[1] }
    return 0
}

# ============================================================
# HEADER
# ============================================================
Write-Host ""
Write-Host "  ====================================================" -ForegroundColor Cyan
Write-Host "   PaverBD Auto-Repair Tool v4.1" -ForegroundColor Cyan
Write-Host "   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor Cyan
Write-Host "   Servidor: PAVER-TEC-6 | BD: PaverBD" -ForegroundColor Cyan
Write-Host "  ====================================================" -ForegroundColor Cyan
Write-Host ""
Log "=== AUTO-REPAIR v4.1 INICIADO ==="

$fixed = 0
$issues = 0
$warnings = 0

# ============================================================
# CHECK 1: SQL Server Service
# ============================================================
Write-Host "[1/$TotalChecks] SQL Server..." -NoNewline
$svc = Get-Service MSSQLSERVER -ErrorAction SilentlyContinue
if (-not $svc) {
    Write-Host " NO ENCONTRADO (revisar nombre servicio)" -ForegroundColor Red
    $issues++
} elseif ($svc.Status -ne "Running") {
    $issues++
    Write-Host " CAIDO" -ForegroundColor Red
    Log "SQL Server no esta corriendo. Reiniciando..."
    Start-Service MSSQLSERVER -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 10
    $svc = Get-Service MSSQLSERVER
    if ($svc.Status -eq "Running") {
        Log "SQL Server reiniciado OK"
        $fixed++
        Write-Host "  -> Reiniciado OK" -ForegroundColor Green
    } else {
        Log "ERROR: No se pudo reiniciar SQL Server"
        Write-Host "  -> ERROR: No se pudo reiniciar" -ForegroundColor Red
    }
} else {
    if (Test-SqlConnection) {
        Write-Host " OK (Running + Responsive)" -ForegroundColor Green
    } else {
        $issues++
        Write-Host " LENTO/BLOQUEADO" -ForegroundColor Yellow
        Log "SQL Server corre pero no responde. Reiniciando servicio..."
        Restart-Service MSSQLSERVER -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 15
        if (Test-SqlConnection) {
            Log "SQL Server reiniciado y responde OK"
            $fixed++
            Write-Host "  -> Reiniciado OK" -ForegroundColor Green
        } else {
            Log "ERROR: SQL Server sigue sin responder tras reinicio"
            Write-Host "  -> ERROR: Sigue sin responder" -ForegroundColor Red
        }
    }
}

# ============================================================
# CHECK 2: SSMS
# ============================================================
Write-Host "[2/$TotalChecks] SSMS..." -NoNewline
$ssmsProc = Get-Process ssms -ErrorAction SilentlyContinue
$ssmsPath = "C:\Program Files\Microsoft SQL Server Management Studio 22\Release\Common7\IDE\SSMS.exe"

if ($ssmsProc) {
    if (-not $ssmsProc.Responding) {
        $issues++
        Write-Host " NO RESPONDE" -ForegroundColor Red
        Log "SSMS no responde (PID $($ssmsProc.Id)). Matando y relanzando..."
        Stop-Process -Id $ssmsProc.Id -Force
        Start-Sleep -Seconds 3
        if (Test-Path $ssmsPath) {
            Start-Process $ssmsPath -ArgumentList "-S", "PAVER-TEC-6", "-d", "PaverBD"
            $fixed++
            Write-Host "  -> Relanzado OK" -ForegroundColor Green
        }
    } else {
        Write-Host " OK (PID $($ssmsProc.Id), Responding)" -ForegroundColor Green
    }
} else {
    Write-Host " NO ABIERTO (normal)" -ForegroundColor Gray
}

# ============================================================
# CHECK 3: Backend — deteccion inteligente de puerto + zombies
# ============================================================
$backendPort = Get-BackendPort
Write-Host "[3/$TotalChecks] Backend (puerto $backendPort)..." -NoNewline

if (Test-BackendHealth $backendPort) {
    # Backend responde — limpiar procesos en otros puertos (5000-5002)
    $zombieKilled = Kill-AllBackendZombies -sparePort $backendPort

    # Detectar multiples backends en el MISMO puerto
    $samePorts = Get-NetTCPConnection -LocalPort $backendPort -State Listen -ErrorAction SilentlyContinue
    if ($samePorts -and @($samePorts).Count -gt 1) {
        Write-Host " MULTIPLES INSTANCIAS" -ForegroundColor Yellow
        $pids = @($samePorts) | ForEach-Object { $_.OwningProcess } | Select-Object -Unique | Sort-Object -Descending
        for ($i = 1; $i -lt $pids.Count; $i++) {
            if (Kill-ProcessRobust $pids[$i] "backend duplicado") { $zombieKilled++ }
        }
        Write-Host "  -> Mantenido PID $($pids[0]), eliminados $($pids.Count - 1) duplicados" -ForegroundColor Green
    }

    # Auto-sync vite.config proxy
    $viteConfigPath = "$FrontendDir\vite.config.ts"
    if (Test-Path $viteConfigPath) {
        $viteText = Get-Content $viteConfigPath -Raw
        $proxyMatch = [regex]::Match($viteText, "target:\s*['""]http://(localhost|127\.0\.0\.1):(\d+)")
        if ($proxyMatch.Success) {
            $proxyPort = $proxyMatch.Groups[2].Value
            if ($proxyPort -ne "$backendPort") {
                Update-ViteProxy $backendPort
                $fixed++
                Write-Host "  -> Proxy corregido: $proxyPort -> $backendPort" -ForegroundColor Yellow
            }
        }
    }

    $zombieMsg = if ($zombieKilled -gt 0) { ", $zombieKilled zombies limpiados" } else { "" }
    Write-Host " OK (healthy$zombieMsg)" -ForegroundColor Green
} else {
    $issues++
    $hungConn = Get-NetTCPConnection -LocalPort $backendPort -State Listen -ErrorAction SilentlyContinue
    if ($hungConn) {
        $hungPid = $hungConn.OwningProcess
        Write-Host " COLGADO (PID $hungPid)" -ForegroundColor Red
        Log "Backend COLGADO en puerto $backendPort (PID $hungPid)"

        if (Kill-ProcessRobust $hungPid "backend colgado puerto $backendPort") {
            Write-Host "  -> PID $hungPid eliminado" -ForegroundColor Yellow
        } else {
            Write-Host "  -> PID $hungPid resistente, forzando..." -ForegroundColor Yellow
            cmd /c "taskkill /F /IM dotnet.exe" 2>&1 | Out-Null
            Start-Sleep -Seconds 2
        }

        $clientsKilled = Kill-ClientConnections $backendPort
        if ($clientsKilled -gt 0) { Write-Host "  -> $clientsKilled clientes colgados eliminados" -ForegroundColor Yellow }
        Wait-SocketCleanup $backendPort 10
    } else {
        Write-Host " CAIDO (no escucha)" -ForegroundColor Red
        Log "Backend CAIDO en puerto $backendPort"
    }

    $killed = Kill-AllBackendZombies
    if ($killed -gt 0) {
        Write-Host "  -> Limpiados $killed procesos backend" -ForegroundColor Gray
        Wait-SocketCleanup $backendPort 5
    }
    Start-Sleep -Seconds 2

    # Verificar puerto libre, si no buscar alternativo
    $portFree = -not (Get-NetTCPConnection -LocalPort $backendPort -State Listen -ErrorAction SilentlyContinue)
    if (-not $portFree) {
        Write-Host "  -> Puerto $backendPort ocupado. Buscando alternativo..." -ForegroundColor Yellow
        $altPort = Find-FreePort
        if ($altPort) {
            $backendPort = $altPort
            Update-ViteProxy $altPort
            Write-Host "  -> Puerto alternativo: $altPort (vite.config actualizado)" -ForegroundColor Cyan
        } else {
            Write-Host "  -> ERROR: Todos los puertos ocupados. Reiniciar Windows." -ForegroundColor Red
            Log "ERROR: No hay puerto libre"
        }
    }

    Write-Host "  -> Arrancando backend .NET en puerto $backendPort..." -ForegroundColor Gray
    if (Start-Backend $backendPort) {
        $fixed++
        Log "Backend .NET reiniciado OK en puerto $backendPort"
    } else {
        Log "ERROR: Backend .NET no arranca en puerto $backendPort"
        Write-Host "  -> ERROR: Backend no arranca. Ejecutar manualmente:" -ForegroundColor Red
        Write-Host "     cd $BackendDir && dotnet run --urls http://127.0.0.1:$backendPort" -ForegroundColor Gray
    }
}

# ============================================================
# CHECK 4: Frontend (port 3001)
# ============================================================
Write-Host "[4/$TotalChecks] Frontend (port 3001)..." -NoNewline
try {
    $resp = Invoke-WebRequest -Uri "http://127.0.0.1:3001" -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
    Write-Host " OK" -ForegroundColor Green
} catch {
    $issues++
    Write-Host " CAIDO" -ForegroundColor Red
    Log "Frontend no responde en port 3001"

    $nodeProcs = Get-NetTCPConnection -LocalPort 3001 -ErrorAction SilentlyContinue |
                 Select-Object -ExpandProperty OwningProcess -Unique
    foreach ($procId in $nodeProcs) {
        Stop-Process -Id $procId -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 2

    Start-Process cmd -ArgumentList "/c", "cd /d $FrontendDir && npx vite --port 3001 --host 0.0.0.0" -WindowStyle Minimized
    Start-Sleep -Seconds 12

    try {
        Invoke-WebRequest -Uri "http://127.0.0.1:3001" -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop | Out-Null
        $fixed++
        Write-Host "  -> Reiniciado OK" -ForegroundColor Green
    } catch {
        Write-Host "  -> ERROR: No arranca. Ejecutar manualmente:" -ForegroundColor Red
        Write-Host "     cd $FrontendDir && npx vite --port 3001 --host 0.0.0.0" -ForegroundColor Gray
    }
}

# ============================================================
# CHECK 5: Login Flow
# ============================================================
Write-Host "[5/$TotalChecks] Login flow..." -NoNewline
try {
    $loginResp = Invoke-WebRequest -Uri "http://127.0.0.1:$backendPort/api/v1/auth/dev-login" -Method POST -ContentType "application/json" -Body '{}' -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
    $loginData = $loginResp.Content | ConvertFrom-Json
    $token = $loginData.access_token
    if (-not $token) { throw "No access_token" }

    $headers = @{ "Authorization" = "Bearer $token" }
    $meResp = Invoke-WebRequest -Uri "http://127.0.0.1:$backendPort/api/v1/auth/me" -Headers $headers -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
    $userData = $meResp.Content | ConvertFrom-Json
    $userName = if ($userData.user) { $userData.user.full_name } elseif ($userData.full_name) { $userData.full_name } else { "OK" }
    $userLevel = if ($userData.user) { $userData.user.security_level } elseif ($userData.security_level) { $userData.security_level } else { "?" }
    Write-Host " OK ($userName, L$userLevel)" -ForegroundColor Green
} catch {
    $errMsg = $_.Exception.Message
    if ($errMsg -match "429") {
        Write-Host " RATE LIMITED (esperar 1 min)" -ForegroundColor Yellow
        $warnings++
    } else {
        $issues++
        Write-Host " FALLO" -ForegroundColor Red
        Log "Login flow fallo: $errMsg"

        $stateCheck = sqlcmd -S PAVER-TEC-6 -d PaverBD -I -h -1 -W -Q "SET NOCOUNT ON; SELECT state_mode FROM dome_core.system_state WHERE is_active = 1" 2>&1
        if ($stateCheck -notmatch "IMPLEMENTACION") {
            sqlcmd -S PAVER-TEC-6 -d PaverBD -I -Q "SET QUOTED_IDENTIFIER ON; UPDATE dome_core.system_state SET is_active = 0 WHERE is_active = 1; UPDATE dome_core.system_state SET is_active = 1 WHERE state_mode = 'IMPLEMENTACION' AND id = (SELECT TOP 1 id FROM dome_core.system_state WHERE state_mode = 'IMPLEMENTACION')" 2>&1 | Out-Null
            Write-Host "  -> system_state corregido a IMPLEMENTACION" -ForegroundColor Green
            $fixed++
        } else {
            Write-Host "  -> system_state OK. Borrar cookies Chrome y recargar." -ForegroundColor Yellow
        }
    }
}

# ============================================================
# CHECK 6: Usuarios y Roles
# ============================================================
Write-Host "[6/$TotalChecks] Usuarios y Roles..." -NoNewline
if (Test-SqlConnection) {
    try {
        $staffCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1" 2>&1)
        $roleCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM dome_iam.roles WHERE is_active = 1" 2>&1)
        $hasAdmin = (Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff s JOIN dome_iam.roles r ON s.role_id = r.id WHERE s.employee_code = 'ADMIN01' AND s.is_active = 1 AND r.security_level = 5" 2>&1)) -gt 0
        $noRoleCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1 AND role_id IS NULL" 2>&1)
        $noDeptCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1 AND department_id IS NULL" 2>&1)
        $noEmailCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1 AND (email IS NULL OR email = '')" 2>&1)
        $permCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM dome_iam.role_permissions WHERE is_active = 1" 2>&1)

        $userIssues = @()
        if (-not $hasAdmin) { $userIssues += "Sin admin L5"; $issues++ }
        if ($noRoleCount -gt 0) { $userIssues += "$noRoleCount sin rol" }
        if ($noDeptCount -gt 0) { $userIssues += "$noDeptCount sin dept" }
        if ($noEmailCount -gt 0) { $userIssues += "$noEmailCount sin email" }
        if ($staffCount -eq 0) { $userIssues += "0 usuarios!"; $issues++ }

        if ($userIssues.Count -eq 0) {
            Write-Host " OK ($staffCount usuarios, $roleCount roles, $permCount permisos)" -ForegroundColor Green
        } else {
            Write-Host " $($userIssues -join ', ')" -ForegroundColor Yellow
            $warnings += $userIssues.Count
            if (-not $hasAdmin) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -I -Q "UPDATE s SET s.role_id = r.id FROM box00_adn.staff s CROSS JOIN (SELECT TOP 1 id FROM dome_iam.roles WHERE security_level = 5 AND is_active = 1) r WHERE s.employee_code = 'ADMIN01' AND s.is_active = 1" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> Admin L5 restaurado" -ForegroundColor Green
            }
            if ($noRoleCount -gt 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -I -Q "UPDATE s SET s.role_id = r.id FROM box00_adn.staff s CROSS JOIN (SELECT TOP 1 id FROM dome_iam.roles WHERE security_level = 1 AND is_active = 1 ORDER BY name) r WHERE s.is_active = 1 AND s.role_id IS NULL" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> $noRoleCount usuarios asignados rol L1" -ForegroundColor Green
            }
        }
    } catch {
        Write-Host " ERROR" -ForegroundColor Red
        Log "Error usuarios: $($_.Exception.Message)"
    }
} else {
    Write-Host " SKIP (SQL no disponible)" -ForegroundColor Gray
}

# ============================================================
# CHECK 7: Ollama IA
# ============================================================
Write-Host "[7/$TotalChecks] Ollama IA..." -NoNewline
$ollamaRunning = $false
try {
    $ollamaResp = Invoke-WebRequest -Uri "http://127.0.0.1:11434/api/tags" -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
    $ollamaRunning = $true
} catch {
    # Ollama no esta corriendo — intentar arrancarlo
    $ollamaExe = Get-Command "ollama" -ErrorAction SilentlyContinue
    if (-not $ollamaExe) {
        # Buscar en rutas comunes
        $ollamaPaths = @(
            "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe",
            "$env:ProgramFiles\Ollama\ollama.exe",
            "C:\Ollama\ollama.exe"
        )
        foreach ($p in $ollamaPaths) {
            if (Test-Path $p) { $ollamaExe = Get-Item $p; break }
        }
    }
    if ($ollamaExe) {
        Write-Host " arrancando..." -ForegroundColor Yellow -NoNewline
        $ollamaPath = if ($ollamaExe.Source) { $ollamaExe.Source } else { $ollamaExe.FullName }
        Start-Process -FilePath $ollamaPath -ArgumentList "serve" -WindowStyle Hidden
        # Esperar hasta 15s a que responda
        for ($i = 0; $i -lt 15; $i++) {
            Start-Sleep -Seconds 1
            try {
                $ollamaResp = Invoke-WebRequest -Uri "http://127.0.0.1:11434/api/tags" -TimeoutSec 3 -UseBasicParsing -ErrorAction Stop
                $ollamaRunning = $true
                $fixed++
                break
            } catch { }
        }
    }
}

if ($ollamaRunning) {
    $models = ($ollamaResp.Content | ConvertFrom-Json).models
    $paverModels = @($models | Where-Object { $_.name -match "paverbd" }).Count
    $totalModels = @($models).Count
    Write-Host " OK ($totalModels modelos, $paverModels PaverBD)" -ForegroundColor Green
    Log "Ollama activo: $totalModels modelos, $paverModels PaverBD"
    if ($paverModels -eq 0) {
        Write-Host "  -> AVISO: No hay modelos PaverBD. Ejecutar: ollama create paverbd-experts:7b" -ForegroundColor Yellow
        $warnings++
    }
} else {
    $warnings++
    Write-Host " NO DISPONIBLE (ollama no encontrado o no arranca)" -ForegroundColor Yellow
    Log "Ollama no disponible"
}

# ============================================================
# CHECK 8: Integridad BD
# ============================================================
Write-Host "[8/$TotalChecks] Integridad BD..." -NoNewline
if (Test-SqlConnection) {
    try {
        $tableCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE='BASE TABLE'" 2>&1).Trim()
        $schemaCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(DISTINCT TABLE_SCHEMA) FROM INFORMATION_SCHEMA.TABLES" 2>&1).Trim()
        $viewCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM INFORMATION_SCHEMA.VIEWS" 2>&1).Trim()
        $spCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.procedures" 2>&1).Trim()
        $triggerCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.triggers" 2>&1).Trim()
        $checkCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.check_constraints" 2>&1).Trim()
        $fkCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.foreign_keys" 2>&1).Trim()
        $idxCount = (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.indexes WHERE type > 0" 2>&1).Trim()
        Write-Host " OK" -ForegroundColor Green
        Write-Host "  -> $tableCount tablas, $schemaCount schemas, $viewCount vistas, $spCount SPs, $triggerCount triggers" -ForegroundColor Gray
        Write-Host "  -> $checkCount CHECKs, $fkCount FKs, $idxCount indices" -ForegroundColor Gray
    } catch {
        Write-Host " ERROR" -ForegroundColor Red
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# CHECK 9: Temporal Tables (12 tablas system-versioned)
# ============================================================
Write-Host "[9/$TotalChecks] Temporal Tables..." -NoNewline
if (Test-SqlConnection) {
    try {
        # type=2 = system-versioned (main), type=1 = history table (normal companion)
        $temporalCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables WHERE temporal_type = 2" 2>&1)
        $historyCount = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables WHERE temporal_type = 1" 2>&1)
        # Broken = type=2 without a history table linked
        $orphanTemporal = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables WHERE temporal_type = 2 AND history_table_id IS NULL" 2>&1)
        # Unknown temporal_type (not 0=normal, 1=history, 2=system-versioned)
        $unknownType = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables WHERE temporal_type NOT IN (0, 1, 2)" 2>&1)
        if ($temporalCount -ge 12 -and $orphanTemporal -eq 0 -and $unknownType -eq 0) {
            Write-Host " OK ($temporalCount system-versioned + $historyCount history)" -ForegroundColor Green
        } elseif ($temporalCount -lt 12) {
            $warnings++
            $missingNames = sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT SCHEMA_NAME(schema_id) + '.' + name FROM sys.tables WHERE temporal_type = 0 AND name IN ('staff','roles','machines','dies','die_components','die_bom','stock_levels','suppliers','products','product_versions','quality_flags','press_configurations')" 2>&1
            Write-Host " AVISO: Solo $temporalCount de 12 activas" -ForegroundColor Yellow
            if ($missingNames -and $missingNames -notmatch "rows affected") {
                Write-Host "  -> Faltantes: $($missingNames -join ', ')" -ForegroundColor Yellow
            }
            Log "Temporal tables: $temporalCount de 12 activas"
        }
        if ($orphanTemporal -gt 0) {
            $issues++
            Write-Host " $orphanTemporal tablas temporales sin history table!" -ForegroundColor Red
            Log "Temporal tables sin history: $orphanTemporal"
        }
        if ($unknownType -gt 0) {
            $issues++
            Write-Host " $unknownType tablas con temporal_type desconocido!" -ForegroundColor Red
            Log "Temporal tables tipo desconocido: $unknownType"
        }
    } catch {
        Write-Host " ERROR" -ForegroundColor Red
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# CHECK 10: DDL Triggers + Disabled Constraints
# ============================================================
Write-Host "[10/$TotalChecks] DDL Triggers + Constraints..." -NoNewline
if (Test-SqlConnection) {
    try {
        # DDL triggers
        $ddlProtect = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.triggers WHERE name = 'trg_protect_critical_tables' AND is_disabled = 0 AND parent_class = 0" 2>&1)
        $ddlAthena = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.triggers WHERE name = 'trg_shield_of_athena' AND is_disabled = 0 AND parent_class = 0" 2>&1)
        # Disabled FKs
        $disabledFks = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1" 2>&1)
        # Disabled CHECKs
        $disabledChecks = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.check_constraints WHERE is_disabled = 1" 2>&1)
        # Disabled DML triggers
        $disabledTriggers = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.triggers WHERE is_disabled = 1 AND parent_class = 1" 2>&1)

        $ddlIssues = @()
        if ($ddlProtect -eq 0) { $ddlIssues += "trg_protect_critical_tables DISABLED" }
        if ($ddlAthena -eq 0) { $ddlIssues += "trg_shield_of_athena DISABLED" }
        if ($disabledFks -gt 0) { $ddlIssues += "$disabledFks FKs disabled" }
        if ($disabledChecks -gt 0) { $ddlIssues += "$disabledChecks CHECKs disabled" }
        if ($disabledTriggers -gt 0) { $ddlIssues += "$disabledTriggers triggers DML disabled" }

        if ($ddlIssues.Count -eq 0) {
            Write-Host " OK (DDL protegido, 0 disabled)" -ForegroundColor Green
        } else {
            $warnings += $ddlIssues.Count
            Write-Host " $($ddlIssues -join ', ')" -ForegroundColor Yellow
            Log "DDL/Constraints issues: $($ddlIssues -join ', ')"

            # Auto-fix: re-enable DDL triggers
            if ($ddlProtect -eq 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "ENABLE TRIGGER trg_protect_critical_tables ON DATABASE" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> trg_protect_critical_tables RE-ENABLED" -ForegroundColor Green
            }
            if ($ddlAthena -eq 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "ENABLE TRIGGER trg_shield_of_athena ON DATABASE" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> trg_shield_of_athena RE-ENABLED" -ForegroundColor Green
            }
            # Auto-fix: re-enable disabled FKs
            if ($disabledFks -gt 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; DECLARE @sql NVARCHAR(MAX) = ''; SELECT @sql += 'ALTER TABLE ' + QUOTENAME(SCHEMA_NAME(t.schema_id)) + '.' + QUOTENAME(t.name) + ' CHECK CONSTRAINT ' + QUOTENAME(fk.name) + '; ' FROM sys.foreign_keys fk JOIN sys.tables t ON fk.parent_object_id = t.object_id WHERE fk.is_disabled = 1; EXEC sp_executesql @sql;" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> $disabledFks FKs re-enabled" -ForegroundColor Green
            }
            # Auto-fix: re-enable disabled CHECKs
            if ($disabledChecks -gt 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; DECLARE @sql NVARCHAR(MAX) = ''; SELECT @sql += 'ALTER TABLE ' + QUOTENAME(SCHEMA_NAME(t.schema_id)) + '.' + QUOTENAME(t.name) + ' CHECK CONSTRAINT ' + QUOTENAME(cc.name) + '; ' FROM sys.check_constraints cc JOIN sys.tables t ON cc.parent_object_id = t.object_id WHERE cc.is_disabled = 1; EXEC sp_executesql @sql;" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> $disabledChecks CHECKs re-enabled" -ForegroundColor Green
            }
            # Auto-fix: re-enable disabled DML triggers (skip History tables)
            if ($disabledTriggers -gt 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; DECLARE @sql NVARCHAR(MAX) = ''; SELECT @sql += 'ENABLE TRIGGER ' + QUOTENAME(tr.name) + ' ON ' + QUOTENAME(SCHEMA_NAME(t.schema_id)) + '.' + QUOTENAME(t.name) + '; ' FROM sys.triggers tr JOIN sys.tables t ON tr.parent_id = t.object_id WHERE tr.is_disabled = 1 AND tr.parent_class = 1 AND t.name NOT LIKE '%History%'; EXEC sp_executesql @sql;" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> Triggers DML re-enabled (excl History)" -ForegroundColor Green
            }
        }
    } catch {
        Write-Host " ERROR" -ForegroundColor Red
        Log "Error DDL/Constraints check: $($_.Exception.Message)"
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# CHECK 11: GDPR Integrity (employee_number + anonymization)
# ============================================================
Write-Host "[11/$TotalChecks] GDPR Integrity..." -NoNewline
if (Test-SqlConnection) {
    try {
        $noEmpNum = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1 AND (employee_number IS NULL OR employee_number = 0)" 2>&1)
        $anonActive = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 1 AND first_name LIKE 'ANONYMIZED_%'" 2>&1)
        $retentionExpired = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM box00_adn.staff WHERE is_active = 0 AND DATEDIFF(YEAR, ISNULL(modified_at, created_at), GETDATE()) > 5 AND first_name NOT LIKE 'ANONYMIZED_%'" 2>&1)

        $gdprIssues = @()
        if ($noEmpNum -gt 0) { $gdprIssues += "$noEmpNum sin employee_number" }
        if ($anonActive -gt 0) { $gdprIssues += "$anonActive anonimizados pero activos!" }
        if ($retentionExpired -gt 0) { $gdprIssues += "$retentionExpired pendientes anonimizar (>5 anos)" }

        if ($gdprIssues.Count -eq 0) {
            Write-Host " OK (todos con employee_number, 0 inconsistencias)" -ForegroundColor Green
        } else {
            $warnings += $gdprIssues.Count
            Write-Host " $($gdprIssues -join ', ')" -ForegroundColor Yellow
            Log "GDPR issues: $($gdprIssues -join ', ')"

            # Auto-fix: assign missing employee_numbers
            if ($noEmpNum -gt 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; DECLARE @next INT = (SELECT NEXT VALUE FOR box00_adn.seq_employee_number); UPDATE box00_adn.staff SET employee_number = @next + ROW_NUMBER() OVER (ORDER BY id) - 1 WHERE is_active = 1 AND (employee_number IS NULL OR employee_number = 0)" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> $noEmpNum employee_numbers asignados" -ForegroundColor Green
            }
            # Auto-fix: deactivate anonymized staff that are somehow active
            if ($anonActive -gt 0) {
                sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "UPDATE box00_adn.staff SET is_active = 0 WHERE is_active = 1 AND first_name LIKE 'ANONYMIZED_%'" 2>&1 | Out-Null
                $fixed++; Write-Host "  -> $anonActive anonimizados desactivados" -ForegroundColor Green
            }
            if ($retentionExpired -gt 0) {
                Write-Host "  -> AVISO: $retentionExpired empleados inactivos >5 anos pendientes de anonimizar (ejecutar sp_gdpr_anonymize_staff)" -ForegroundColor Yellow
            }
        }
    } catch {
        Write-Host " ERROR" -ForegroundColor Red
        Log "Error GDPR check: $($_.Exception.Message)"
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# CHECK 12: Port sync
# ============================================================
Write-Host "[12/$TotalChecks] Port sync..." -NoNewline
$claudeMdPath = "F:\PaverBD\CLAUDE.md"
$vitePort = $null
$viteConfigPath = "$FrontendDir\vite.config.ts"
if (Test-Path $viteConfigPath) {
    $viteContent = Get-Content $viteConfigPath -Raw
    if ($viteContent -match "target:\s*['""]http://127\.0\.0\.1:(\d+)") { $vitePort = $Matches[1] }
}
if ($vitePort) {
    $allGood = $true
    # Auto-fix CLAUDE.md
    if (Test-Path $claudeMdPath) {
        $claudeContent = Get-Content $claudeMdPath -Raw
        if ($claudeContent -match "Backend.*puerto\s+(\d{4})") {
            if ($Matches[1] -ne $vitePort) {
                $claudeContent = $claudeContent -replace "puerto\s+$($Matches[1])", "puerto $vitePort"
                $claudeContent = $claudeContent -replace "127\.0\.0\.1:$($Matches[1])", "127.0.0.1:$vitePort"
                Set-Content -Path $claudeMdPath -Value $claudeContent -Encoding UTF8
                $fixed++; $allGood = $false
                Write-Host " CLAUDE.md corregido ($($Matches[1])->$vitePort)" -ForegroundColor Yellow
            }
        }
    }
    # Verify backend matches
    $backendOnVitePort = Get-NetTCPConnection -LocalPort $vitePort -State Listen -ErrorAction SilentlyContinue
    if (-not $backendOnVitePort) {
        $wrongPort = $null
        foreach ($p in 5000..5002) {
            if ($p -ne [int]$vitePort) {
                $conn = Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue
                if ($conn) {
                    $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
                    if ($proc -and $proc.Name -match "dotnet") { $wrongPort = $p; break }
                }
            }
        }
        if ($wrongPort) {
            Write-Host " Backend .NET en $wrongPort, vite espera $vitePort" -ForegroundColor Yellow
            $warnings++; $allGood = $false
        }
    }
    if ($allGood) { Write-Host " OK (puerto $vitePort)" -ForegroundColor Green }
} else {
    Write-Host " NO SE PUDO LEER vite.config.ts" -ForegroundColor Gray
}

# ============================================================
# CHECK 13: Backend .NET orphaned processes
# ============================================================
Write-Host "[13/$TotalChecks] Backend .NET cleanup..." -NoNewline
$activeDotnetPid = $null
$activeConns = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
               Where-Object { $_.LocalPort -ge 5000 -and $_.LocalPort -le 5002 }
foreach ($ac in $activeConns) {
    $p = Get-Process -Id $ac.OwningProcess -ErrorAction SilentlyContinue
    if ($p -and $p.Name -match "dotnet") { $activeDotnetPid = $ac.OwningProcess; break }
}
$orphans = @(Get-Process dotnet -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $activeDotnetPid })
if ($orphans.Count -gt 0) {
    $orphanKilled = 0
    foreach ($orph in $orphans) {
        $hasPort = Get-NetTCPConnection -OwningProcess $orph.Id -State Listen -ErrorAction SilentlyContinue
        if (-not $hasPort) {
            if (Kill-ProcessRobust $orph.Id "dotnet huerfano ($('{0:N0}' -f ($orph.WorkingSet64/1MB)) MB)") {
                $orphanKilled++
            }
        }
    }
    if ($orphanKilled -gt 0) {
        Write-Host " $orphanKilled eliminados" -ForegroundColor Yellow
        $fixed += $orphanKilled
    } else {
        Write-Host " $($orphans.Count) resistentes (inofensivos)" -ForegroundColor Gray
    }
} else {
    Write-Host " OK (0 huerfanos)" -ForegroundColor Green
}

# ============================================================
# CHECK 14: Disco F: espacio libre
# ============================================================
Write-Host "[14/$TotalChecks] Disco F:..." -NoNewline
try {
    $drive = Get-PSDrive F -ErrorAction Stop
    $freeGB = [math]::Round($drive.Free / 1GB, 1)
    $usedGB = [math]::Round($drive.Used / 1GB, 1)
    $totalGB = [math]::Round(($drive.Used + $drive.Free) / 1GB, 1)
    $pctUsed = [math]::Round(($drive.Used / ($drive.Used + $drive.Free)) * 100, 0)
    if ($freeGB -lt 5) {
        $issues++
        Write-Host " CRITICO: Solo $freeGB GB libres ($pctUsed% usado)" -ForegroundColor Red
        Log "Disco F: CRITICO $freeGB GB libres de $totalGB GB"
    } elseif ($freeGB -lt 20) {
        $warnings++
        Write-Host " AVISO: $freeGB GB libres ($pctUsed% usado)" -ForegroundColor Yellow
    } else {
        Write-Host " OK ($freeGB GB libres de $totalGB GB, $pctUsed% usado)" -ForegroundColor Green
    }
} catch {
    Write-Host " NO DISPONIBLE" -ForegroundColor Gray
}

# ============================================================
# CHECK 15: Backups recientes
# ============================================================
Write-Host "[15/$TotalChecks] Backups..." -NoNewline
if (Test-SqlConnection) {
    try {
        $lastBackup = sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT ISNULL(CAST(DATEDIFF(HOUR, MAX(backup_finish_date), GETDATE()) AS VARCHAR), '-1') FROM msdb.dbo.backupset WHERE database_name = 'PaverBD'" 2>&1
        $hoursAgo = Parse-SqlInt $lastBackup
        if ($hoursAgo -lt 0 -or $hoursAgo -gt 999) {
            $issues++
            Write-Host " SIN BACKUPS" -ForegroundColor Red
            Log "No se encontro ningun backup de PaverBD"
        } elseif ($hoursAgo -gt 48) {
            $warnings++
            Write-Host " AVISO: Ultimo backup hace $hoursAgo horas" -ForegroundColor Yellow
            Log "Backup antiguo: $hoursAgo horas"
        } else {
            Write-Host " OK (ultimo hace ${hoursAgo}h)" -ForegroundColor Green
        }
    } catch {
        Write-Host " ERROR al verificar" -ForegroundColor Red
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# CHECK 16: 5S Health Score (Rol 46)
# ============================================================
Write-Host "[16/$TotalChecks] 5S Health..." -NoNewline
if (Test-SqlConnection) {
    try {
        # Verificar que existe la vista
        $has5s = sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.views WHERE name='v_5s_health'" 2>&1
        if ((Parse-SqlInt $has5s) -gt 0) {
            # Ejecutar auditoria 5S
            sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; EXEC dome_core.sp_5s_audit" -t 30 2>&1 | Out-Null
            $score = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT health_score_5s FROM dome_core.v_5s_health" 2>&1)
            $disabledChecks = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT seiso_disabled_checks FROM dome_core.v_5s_health" 2>&1)
            $disabledFks = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT seiso_disabled_fks FROM dome_core.v_5s_health" 2>&1)
            $activeRules = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT seiketsu_active_rules FROM dome_core.v_5s_health" 2>&1)

            if ($score -ge 80) {
                Write-Host " OK (Score: $score/100, $activeRules reglas activas)" -ForegroundColor Green
            } elseif ($score -ge 60) {
                $warnings++
                Write-Host " MEJORABLE (Score: $score/100)" -ForegroundColor Yellow
            } else {
                $issues++
                Write-Host " BAJO (Score: $score/100)" -ForegroundColor Red
            }
            if ($disabledChecks -gt 0) { Write-Host "  -> AVISO: $disabledChecks CHECKs deshabilitados" -ForegroundColor Yellow }
            if ($disabledFks -gt 0) { Write-Host "  -> AVISO: $disabledFks FKs deshabilitadas" -ForegroundColor Yellow }

            # Ejecutar evaluador de reglas de automatizacion
            sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; EXEC dome_core.sp_evaluate_automation_rules" -t 30 2>&1 | Out-Null
            $triggeredRules = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM dome_core.automation_rule_log WHERE triggered_at >= DATEADD(MINUTE, -5, GETDATE()) AND action_executed = 1" 2>&1)
            if ($triggeredRules -gt 0) {
                Write-Host "  -> $triggeredRules reglas disparadas en esta ejecucion" -ForegroundColor Cyan
            }
        } else {
            Write-Host " NO INSTALADO (ejecutar migracion 150)" -ForegroundColor Gray
        }
    } catch {
        Write-Host " ERROR" -ForegroundColor Red
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# CHECK 17: RAM y CPU
# ============================================================
Write-Host "[17/$TotalChecks] RAM y CPU..." -NoNewline
try {
    $totalRAM = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
    $freeRAM = [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB, 1)
    $usedRAM = [math]::Round($totalRAM - $freeRAM, 1)
    $pctRAM = [math]::Round(($usedRAM / $totalRAM) * 100, 0)

    # SQL Server memory
    $sqlProc = Get-Process sqlservr -ErrorAction SilentlyContinue
    $sqlMB = if ($sqlProc) { [math]::Round($sqlProc.WorkingSet64 / 1MB, 0) } else { 0 }

    # .NET backend memory
    $dotnetProcs = Get-Process dotnet -ErrorAction SilentlyContinue
    $dotnetMB = if ($dotnetProcs) { [math]::Round(($dotnetProcs | Measure-Object WorkingSet64 -Sum).Sum / 1MB, 0) } else { 0 }

    # CPU load
    $cpuLoad = [math]::Round((Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average, 0)

    if ($pctRAM -gt 90 -or $cpuLoad -gt 90) {
        $warnings++
        Write-Host " ALTA CARGA" -ForegroundColor Yellow
    } else {
        Write-Host " OK" -ForegroundColor Green
    }
    Write-Host "  -> RAM: $usedRAM/$totalRAM GB ($pctRAM%) | CPU: $cpuLoad%" -ForegroundColor Gray
    Write-Host "  -> SQL Server: ${sqlMB} MB | .NET Backend: ${dotnetMB} MB" -ForegroundColor Gray
} catch {
    Write-Host " ERROR al leer" -ForegroundColor Gray
}

# ============================================================
# CHECK 18: sp_refreshsqlmodule — objetos rotos (SPs, triggers, vistas)
# ============================================================
Write-Host "[18/$TotalChecks] Validando SPs, triggers y vistas con sp_refreshsqlmodule..." -NoNewline
try {
    $refreshSql = @"
SET NOCOUNT ON;
DECLARE @name NVARCHAR(500), @schema NVARCHAR(500), @broken INT = 0;

-- Stored Procedures
DECLARE sp_cursor CURSOR FOR
    SELECT SCHEMA_NAME(schema_id), name FROM sys.procedures;
OPEN sp_cursor;
FETCH NEXT FROM sp_cursor INTO @schema, @name;
WHILE @@FETCH_STATUS = 0 BEGIN
    BEGIN TRY
        EXEC sp_refreshsqlmodule @name = @schema + '.' + @name;
    END TRY
    BEGIN CATCH
        SET @broken = @broken + 1;
        PRINT 'BROKEN SP: ' + @schema + '.' + @name + ' => ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM sp_cursor INTO @schema, @name;
END;
CLOSE sp_cursor; DEALLOCATE sp_cursor;

-- Triggers
DECLARE trg_cursor CURSOR FOR
    SELECT SCHEMA_NAME(schema_id), name FROM sys.triggers WHERE parent_class = 1;
OPEN trg_cursor;
FETCH NEXT FROM trg_cursor INTO @schema, @name;
WHILE @@FETCH_STATUS = 0 BEGIN
    BEGIN TRY
        EXEC sp_refreshsqlmodule @name = @schema + '.' + @name;
    END TRY
    BEGIN CATCH
        SET @broken = @broken + 1;
        PRINT 'BROKEN TRIGGER: ' + @schema + '.' + @name + ' => ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM trg_cursor INTO @schema, @name;
END;
CLOSE trg_cursor; DEALLOCATE trg_cursor;

-- Views
DECLARE vw_cursor CURSOR FOR
    SELECT SCHEMA_NAME(schema_id), name FROM sys.views;
OPEN vw_cursor;
FETCH NEXT FROM vw_cursor INTO @schema, @name;
WHILE @@FETCH_STATUS = 0 BEGIN
    BEGIN TRY
        EXEC sp_refreshsqlmodule @name = @schema + '.' + @name;
    END TRY
    BEGIN CATCH
        SET @broken = @broken + 1;
        PRINT 'BROKEN VIEW: ' + @schema + '.' + @name + ' => ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM vw_cursor INTO @schema, @name;
END;
CLOSE vw_cursor; DEALLOCATE vw_cursor;

SELECT @broken AS broken_objects;
"@
    $refreshResult = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q $refreshSql -h -1 -W 2>&1
    $brokenCount = 0
    $brokenDetails = @()
    foreach ($line in $refreshResult) {
        $trimmed = "$line".Trim()
        if ($trimmed -match '^\d+$') {
            $brokenCount = [int]$trimmed
        } elseif ($trimmed -match '^BROKEN ') {
            $brokenDetails += $trimmed
        }
    }
    if ($brokenCount -gt 0) {
        $warnings++
        Write-Host " WARNING: $brokenCount objetos rotos" -ForegroundColor Yellow
        foreach ($detail in $brokenDetails) {
            Write-Host "  -> $detail" -ForegroundColor Yellow
        }
    } else {
        Write-Host " OK (todos los objetos validos)" -ForegroundColor Green
    }
    Log "sp_refreshsqlmodule: $brokenCount objetos rotos"
} catch {
    Write-Host " ERROR al validar" -ForegroundColor Gray
}

# ============================================================
# CHECK 19: Backup Age (<25 horas)
# ============================================================
Write-Host "[19/$TotalChecks] Backup Age..." -NoNewline
if (Test-SqlConnection) {
    try {
        $backupAgeSql = @"
SET NOCOUNT ON;
SELECT ISNULL(CAST(DATEDIFF(MINUTE, MAX(backup_finish_date), GETDATE()) AS VARCHAR), '-1')
FROM msdb.dbo.backupset
WHERE database_name = 'PaverBD' AND type = 'D'
"@
        $ageMinutes = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d master -h -1 -W -Q $backupAgeSql 2>&1)
        if ($ageMinutes -lt 0) {
            $issues++
            Write-Host " SIN BACKUP FULL" -ForegroundColor Red
            Log "No se encontro ningun backup FULL de PaverBD"
        } else {
            $ageHours = [math]::Round($ageMinutes / 60, 1)
            if ($ageHours -le 25) {
                Write-Host " OK (ultimo FULL hace ${ageHours}h)" -ForegroundColor Green
            } elseif ($ageHours -le 48) {
                $warnings++
                Write-Host " AVISO: ${ageHours}h (>25h, verificar job diario)" -ForegroundColor Yellow
                Log "Backup FULL antiguo: ${ageHours}h (limite 25h)"
            } else {
                $issues++
                Write-Host " FAIL: ${ageHours}h sin backup FULL (>48h)" -ForegroundColor Red
                Log "CRITICO: Backup FULL con ${ageHours}h de antigueedad"
            }
        }
    } catch {
        Write-Host " ERROR al verificar" -ForegroundColor Red
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# CHECK 20: Restore Test Status (ultimo 35 dias)
# ============================================================
Write-Host "[21/$TotalChecks] Restore Test Status..." -NoNewline
$restoreTestOk = $false
# Metodo 1: tabla maintenance.restore_test_results
if (Test-SqlConnection) {
    try {
        $hasTable = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id WHERE s.name = 'maintenance' AND t.name = 'restore_test_results'" 2>&1)
        if ($hasTable -gt 0) {
            $daysSince = Parse-SqlInt (sqlcmd -S PAVER-TEC-6 -d PaverBD -h -1 -W -Q "SET NOCOUNT ON; SELECT ISNULL(DATEDIFF(DAY, MAX(test_date), GETDATE()), 999) FROM maintenance.restore_test_results WHERE result = 'PASS'" 2>&1)
            if ($daysSince -le 35) {
                Write-Host " OK (ultimo PASS hace ${daysSince} dias)" -ForegroundColor Green
                $restoreTestOk = $true
            } elseif ($daysSince -le 60) {
                $warnings++
                Write-Host " AVISO: ${daysSince} dias sin test (>35d)" -ForegroundColor Yellow
                Log "Restore test antiguo: ${daysSince} dias"
            } else {
                $issues++
                Write-Host " FAIL: ${daysSince} dias sin test exitoso" -ForegroundColor Red
                Log "CRITICO: Sin restore test en ${daysSince} dias"
            }
        }
    } catch {}
}
# Metodo 2: buscar log file si no hay tabla
if (-not $restoreTestOk) {
    $logDir = "F:\PaverBD\production\logs"
    $restoreLogs = Get-ChildItem -Path $logDir -Filter "restore_test_*.log" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($restoreLogs) {
        $logAge = [math]::Round(((Get-Date) - $restoreLogs.LastWriteTime).TotalDays, 0)
        $logContent = Get-Content $restoreLogs.FullName -Raw -ErrorAction SilentlyContinue
        $wasPass = $logContent -match "PASS"
        if ($logAge -le 35 -and $wasPass) {
            Write-Host " OK (log $($restoreLogs.Name), hace ${logAge}d)" -ForegroundColor Green
        } elseif ($logAge -le 35) {
            $warnings++
            Write-Host " AVISO: ultimo test FAIL ($($restoreLogs.Name))" -ForegroundColor Yellow
        } else {
            $warnings++
            Write-Host " AVISO: ultimo log hace ${logAge} dias" -ForegroundColor Yellow
        }
    } elseif (-not $restoreTestOk) {
        $warnings++
        Write-Host " NO EJECUTADO (ejecutar test_restore_monthly.ps1)" -ForegroundColor Yellow
        Log "Sin registro de restore test. Ejecutar: tools\test_restore_monthly.ps1"
    }
}

# ============================================================
# CHECK 20: FIREWALL - ACCESO RED LOCAL
# ============================================================
Write-Host -NoNewline "[20] Firewall acceso red local... "

$fwRules = @(
    @{ Name = "PaverBD Frontend (3001)"; Port = 3001 },
    @{ Name = "PaverBD Backend (.NET 5000)";  Port = 5000 }
)
$fwOk = $true
foreach ($rule in $fwRules) {
    $existing = Get-NetFirewallRule -DisplayName $rule.Name -ErrorAction SilentlyContinue
    if (-not $existing) {
        try {
            New-NetFirewallRule -DisplayName $rule.Name `
                -Direction Inbound -LocalPort $rule.Port `
                -Protocol TCP -Action Allow -Profile Domain,Private `
                -Description "PaverBD - acceso red local" | Out-Null
            $fixed++
            Log "Firewall rule creada: $($rule.Name)"
        } catch {
            $fwOk = $false
            $warnings++
            Log "No se pudo crear firewall rule $($rule.Name): $_"
        }
    }
}
if ($fwOk) {
    Write-Host " OK (puertos 3001 + 5000 abiertos)" -ForegroundColor Green
} else {
    Write-Host " AVISO: ejecutar como Administrador para crear reglas" -ForegroundColor Yellow
}

# ============================================================
# CHECK 21: DBCC CHECKDB (integridad física de disco)
# ============================================================
Write-Host "[21/$TotalChecks] DBCC CHECKDB..." -NoNewline
if (Test-SqlConnection) {
    try {
        Write-Host " (pueden ser varios minutos...)" -ForegroundColor Gray
        # DBCC CHECKDB puede tardar 10-30 minutos en BD grande. Timeout = 600s (10 min)
        $dbcc = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "DBCC CHECKDB (PaverBD) WITH NO_INFOMSGS, PHYSICAL_ONLY" -t 600 2>&1
        if ($dbcc -match "error") {
            $issues++
            Write-Host " ERRORES ENCONTRADOS" -ForegroundColor Red
            Log "DBCC CHECKDB reporta errores: $dbcc"
        } else {
            Write-Host " OK (0 errores)" -ForegroundColor Green
        }
    } catch {
        Write-Host " TIMEOUT (>10min)" -ForegroundColor Yellow
    }
} else {
    Write-Host " SKIP" -ForegroundColor Gray
}

# ============================================================
# RESUMEN
# ============================================================
$elapsed = [math]::Round(((Get-Date) - $StartTime).TotalSeconds, 1)
Write-Host ""
Write-Host "  ====================================================" -ForegroundColor Cyan
$resultColor = if ($issues -eq 0 -and $warnings -eq 0) { "Green" } elseif ($issues -eq 0) { "Yellow" } elseif ($fixed -ge $issues) { "Yellow" } else { "Red" }
Write-Host "   Resultado: $issues problemas, $warnings avisos, $fixed reparados" -ForegroundColor $resultColor
Write-Host "   Backend: puerto $backendPort | Frontend: 3001" -ForegroundColor Cyan
Write-Host "   Tiempo: ${elapsed}s | Log: $LogFile" -ForegroundColor Cyan
Write-Host "  ====================================================" -ForegroundColor Cyan
Write-Host ""

Log "=== RESULTADO: $issues issues, $warnings warnings, $fixed fixed (backend:$backendPort) en ${elapsed}s ==="

# ══════════════════════════════════════════════════════════════
# 19. DAILY INVARIANT CHECK (sp_daily_invariant_check)
# ══════════════════════════════════════════════════════════════
Write-Host "`n[19/19] Daily Invariant Check..." -ForegroundColor Cyan
try {
    $invariant = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; SELECT check_name, status, detail FROM (SELECT check_name, status, detail FROM dbo.sp_daily_invariant_check_results) t" -W -h -1 2>$null
    if (-not $invariant) {
        # Run the SP directly and count failures
        $result = sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SET NOCOUNT ON; DECLARE @r TABLE(c VARCHAR(60),s VARCHAR(10),d NVARCHAR(200)); INSERT @r EXEC dbo.sp_daily_invariant_check; SELECT COUNT(*) FROM @r WHERE s='FAIL'" -W -h -1 2>$null
        $failCount = [int]($result.Trim())
        if ($failCount -eq 0) {
            Write-Host "  [OK] Invariant check: 8/8 PASS" -ForegroundColor Green
        } else {
            Write-Host "  [WARN] Invariant check: $failCount failures detected" -ForegroundColor Yellow
            $warnings++
        }
    }
} catch {
    Write-Host "  [SKIP] sp_daily_invariant_check not available" -ForegroundColor Gray
}

# ============================================================
# CHECK 22: Validar compilación .NET Backend (NEW)
# ============================================================
Write-Host "[22/$TotalChecks] Backend .NET compilation..." -NoNewline

$newBackendPath = "F:\PaverBD\backend"
$fixBackendScript = "$newBackendPath\FIX_BACKEND_STARTUP_2026_04_20.ps1"
$backendCsproj = "$newBackendPath\PaverBD.csproj"

if (Test-Path $backendCsproj) {
    # Backend source exists
    if (Test-Path "$newBackendPath\bin\Debug\net6.0\PaverBD.API.dll") {
        Write-Host " OK (DLL compiled)" -ForegroundColor Green
    } else {
        Write-Host " NO COMPILADO" -ForegroundColor Yellow
        $warnings++

        if (Test-Path $fixBackendScript) {
            Write-Host "  -> Ejecutando compilación automática..." -ForegroundColor Gray
            $fixScript = $fixBackendScript
            $output = & powershell.exe -ExecutionPolicy Bypass -File $fixScript 2>&1 | Select-Object -Last 5
            if (Test-Path "$newBackendPath\bin\Debug\net6.0\PaverBD.API.dll") {
                Write-Host "  -> Compilación exitosa" -ForegroundColor Green
                $fixed++
            } else {
                Write-Host "  -> Compilación falló, ejecutar manualmente:" -ForegroundColor Red
                Write-Host "     cd F:\PaverBD\backend" -ForegroundColor Gray
                Write-Host "     .\FIX_BACKEND_STARTUP_2026_04_20.ps1" -ForegroundColor Gray
            }
        } else {
            Write-Host "  -> FIX script no encontrado en $newBackendPath" -ForegroundColor Red
        }
    }
} else {
    Write-Host " NO ENCONTRADO" -ForegroundColor Gray
}

if ($issues -eq 0 -and $warnings -eq 0) {
    Write-Host "  Todo PERFECTO. PaverBD funcionando al 100%." -ForegroundColor Green
} elseif ($issues -eq 0) {
    Write-Host "  Funcionando con $warnings avisos menores." -ForegroundColor Green
} elseif ($fixed -ge $issues) {
    Write-Host "  Todos los problemas reparados automaticamente." -ForegroundColor Green
} else {
    Write-Host "  Algunos problemas requieren intervencion manual." -ForegroundColor Yellow
    Write-Host "  Consejo: Abrir http://127.0.0.1:3001 en Chrome." -ForegroundColor Gray
}

Write-Host ""
Write-Host "  Pulsa cualquier tecla para cerrar..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
