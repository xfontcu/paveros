# ============================================================================
# WATCHDOG N2 — PaverOS (MEJ-21 / RUN_291 §6)
# Sonda cada ejecución (Task Scheduler cada 3 min): backend /health, SQL, disco.
# Email = notificación; BD = verdad (doctrina D5 panel 47 expertos):
# toda anomalía se registra en dbo.watchdog_log (se crea sola si falta).
# ============================================================================
$ErrorActionPreference = 'SilentlyContinue'
$logDir = "F:\PaverOS\GrupoPaver\logs"
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Force $logDir | Out-Null }
$logFile = Join-Path $logDir "watchdog-n2.log"
$ts = (Get-Date).ToUniversalTime().ToString("yyyy-MM-dd HH:mm:ss")
$issues = @()

# 1) Backend health
try {
    $h = Invoke-RestMethod -Uri "http://127.0.0.1:8012/health" -TimeoutSec 10
    if ($h.status -ne 'healthy' -or -not $h.db) { $issues += "BACKEND_DEGRADED status=$($h.status) db=$($h.db)" }
} catch { $issues += "BACKEND_DOWN $($_.Exception.Message)" }

# 2) SQL Server vivo + BD accesible
$sqlOk = sqlcmd -S localhost -d PaverBD_STAGING -E -Q "SET NOCOUNT ON; SELECT 1;" -h -1 -t 10 2>$null
if (-not $sqlOk -or $sqlOk.Trim() -ne '1') { $issues += "SQL_DOWN o BD inaccesible" }

# 3) Disco F: < 10% libre
$disk = Get-PSDrive F
if ($disk -and ($disk.Free / ($disk.Free + $disk.Used)) -lt 0.10) {
    $issues += "DISCO_F_BAJO $([math]::Round($disk.Free/1GB,1))GB libres"
}

# 4) Nginx sirviendo (TCP 443: el :80 hace 301+reset abrupto = falso positivo HTTP)
$tcp = New-Object Net.Sockets.TcpClient
try { $tcp.Connect('127.0.0.1', 443); if (-not $tcp.Connected) { $issues += "NGINX_NO_RESPONDE" } } catch { $issues += "NGINX_NO_RESPONDE" } finally { $tcp.Close() }

# Registro
if ($issues.Count -eq 0) {
    Add-Content $logFile "$ts OK"
} else {
    $msg = $issues -join ' | '
    Add-Content $logFile "$ts ALERTA: $msg"
    # BD = verdad: registrar la alerta
    $esc = $msg.Replace("'", "''")
    sqlcmd -S localhost -d PaverBD_STAGING -E -t 10 -Q "SET NOCOUNT ON; IF OBJECT_ID('dbo.watchdog_log') IS NULL CREATE TABLE dbo.watchdog_log (id INT IDENTITY PRIMARY KEY, logged_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), source VARCHAR(20) NOT NULL DEFAULT 'N2', message NVARCHAR(1000) NOT NULL); INSERT INTO dbo.watchdog_log (message) VALUES (N'$esc');" 2>$null
}

# Rotación simple: si el log pasa de 5 MB, archivar
$lf = Get-Item $logFile -ErrorAction SilentlyContinue
if ($lf -and $lf.Length -gt 5MB) { Move-Item $logFile "$logFile.$((Get-Date).ToString('yyyyMMddHHmm')).old" -Force }
