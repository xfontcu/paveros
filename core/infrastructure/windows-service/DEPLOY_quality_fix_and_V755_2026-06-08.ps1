<#
  DEPLOY_quality_fix_and_V755_2026-06-08.ps1
  ------------------------------------------------------------------
  Despliega DOS cambios (ejecutar ELEVADO):
    1) Backend: fix bug NameError en las 8 creaciones de quality_advanced.py
       (current_user -> user). Requiere reinicio de PaverOS-Backend.
    2) BD: migracion V755 (pre-auditoria honesta: "falta info" != error;
       cuenta solo evidencia completada/aprobada).

  Hace: backup -> V755 -> reinicio backend -> espera /health -> ejecuta
  el motor de pre-auditoria y muestra el resultado.

  Idempotente y seguro. El "storm" de arranque del backend (2-3 min) es normal.
#>
[CmdletBinding()]
param(
  [string]$Server   = 'localhost',
  [string]$Database = 'PaverBD',
  [string]$RepoRoot = 'F:\PaverOS\GrupoPaver',
  [string]$BackupDir= 'F:\PaverOS\backups'
)
$ErrorActionPreference = 'Stop'
function Step($m){ Write-Host "`n=== $m ===" -ForegroundColor Cyan }

$cs = "Server=$Server;Database=$Database;Integrated Security=True;TrustServerCertificate=True;Connect Timeout=60"
function Exec-Sql([string]$sql,[int]$timeout=600){
  $cn=New-Object System.Data.SqlClient.SqlConnection $cs; $cn.Open()
  try { $c=$cn.CreateCommand(); $c.CommandTimeout=$timeout; $c.CommandText=$sql; [void]$c.ExecuteNonQuery() } finally { $cn.Close() }
}
function Query-Sql([string]$sql,[int]$timeout=120){
  $cn=New-Object System.Data.SqlClient.SqlConnection $cs; $cn.Open()
  try { $c=$cn.CreateCommand(); $c.CommandTimeout=$timeout; $c.CommandText=$sql
        $da=New-Object System.Data.SqlClient.SqlDataAdapter $c; $dt=New-Object System.Data.DataTable; [void]$da.Fill($dt); ,$dt } finally { $cn.Close() }
}

# ---------------------------------------------------------------- 1) BACKUP
Step "1/5 Backup de $Database"
if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
$stamp = Get-Date -Format 'yyyy-MM-dd_HHmm'
$bak = Join-Path $BackupDir "PaverBD_preV755_$stamp.bak"
Exec-Sql "BACKUP DATABASE [$Database] TO DISK = N'$bak' WITH INIT, COMPRESSION, STATS=10, NAME=N'preV755 $stamp'" 1200
Exec-Sql "RESTORE VERIFYONLY FROM DISK = N'$bak'" 600
Write-Host "Backup OK + VERIFYONLY: $bak" -ForegroundColor Green

# ---------------------------------------------------------------- 2) V755
Step "2/5 Migracion V755 (pre-auditoria honesta)"
$v755 = Join-Path $RepoRoot 'core\database\migrations\V755_preaudit_honest_pending_not_error.sql'
if (-not (Test-Path $v755)) { throw "No encuentro V755 en $v755" }
$sql755 = Get-Content -Raw -LiteralPath $v755
Exec-Sql $sql755 600
$reg = Query-Sql "SELECT version, script_name FROM dbo.migration_history WHERE version='755'"
if ($reg.Rows.Count -eq 1) { Write-Host "V755 aplicada y registrada." -ForegroundColor Green } else { throw "V755 no quedo registrada" }

# ---------------------------------------------------------------- 3) REINICIO BACKEND (carga el fix de quality_advanced.py)
Step "3/5 Reinicio servicio PaverOS-Backend"
Restart-Service -Name 'PaverOS-Backend' -Force
Write-Host "Servicio reiniciado. Esperando /health (storm de arranque 2-3 min, normal)..." -ForegroundColor Yellow

# ---------------------------------------------------------------- 4) ESPERAR /health
Step "4/5 Esperar a que el backend responda en 8012"
$ok=$false
for($i=1;$i -le 40;$i++){
  try {
    $r = Invoke-WebRequest -Uri 'http://localhost:8012/health' -UseBasicParsing -TimeoutSec 10
    if ($r.StatusCode -eq 200 -and ($r.Content -match '"db":true')) { $ok=$true; Write-Host "/health OK: $($r.Content)" -ForegroundColor Green; break }
  } catch { }
  Start-Sleep -Seconds 10
}
if (-not $ok) { Write-Warning "El backend aun no responde 200/db:true tras ~7 min. Revisar logs\backend-service.out.log" }

# ---------------------------------------------------------------- 5) EJECUTAR MOTOR PRE-AUDITORIA
Step "5/5 Ejecutar motor de pre-auditoria (declarado vs real, ahora honesto)"
Exec-Sql "EXEC compliance.sp_run_preaudit @run_by=N'DEPLOY_V755'" 300
$res = Query-Sql "SELECT rule_code, severity, last_status, last_violations FROM ai.norm_rules WHERE rule_code LIKE 'PA-%' ORDER BY rule_code"
$res | Format-Table -AutoSize
Write-Host "`nLeyenda: last_status PASS = evidencia completa | GAP = PENDIENTE/falta informacion (no es error) | ERROR = fallo tecnico del check." -ForegroundColor Cyan
Write-Host "DESPLIEGUE COMPLETADO." -ForegroundColor Green
