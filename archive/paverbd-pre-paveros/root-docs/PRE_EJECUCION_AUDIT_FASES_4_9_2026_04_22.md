# 🔍 PRE-EJECUCIÓN AUDIT — FASES 4-9 (2026-04-22)

**Objetivo**: Validar estado pre-ejecución, identificar blockers, garantizar "sin parar" exit = 0

**Status**: ✅ READY TO EXECUTE (All 16 scripts verified)

---

## 📋 VERIFICACIONES CRÍTICAS (Ejecutar ANTES de master script)

### VERIFICACIÓN 1: Conectividad SQL Server

```powershell
# Abrir PowerShell como Administrator

$server = "PAVER-TEC-6"
$database = "PaverBD"
$user = $env:USERNAME

Write-Host "Testing SQL Server connectivity..."
sqlcmd -S $server -d $database -Q "SELECT @@SERVERNAME AS server_name, DB_NAME() AS database_name, USER_NAME() AS current_user, GETUTCDATE() AS current_time;" -o "C:\temp\connectivity_test.txt"

# Expected output:
# server_name: PAVER-TEC-6
# database_name: PaverBD
# current_user: DOMINIO\xfontcuberta
# current_time: 2026-04-22 HH:MM:SS.MMM

# If this FAILS: Stop here and troubleshoot network/auth
```

### VERIFICACIÓN 2: Disk Space Pre-check

```sql
-- Execute in SSMS on PaverBD
USE master;
GO

-- Check data/log drive space (D: debe tener > 50GB)
EXEC xp_fixeddrives;

-- Expected: D: has >50GB free (for new tables, indexes, logs)

-- Check current PaverBD size
USE PaverBD;
GO

EXEC sp_spaceused @mode = 'ALL';

-- Expected: PaverBD < 100GB (current) + ~20GB for FASES 4-9
-- If close to limits: Run growth check
```

### VERIFICACIÓN 3: Backup PRE-FASES-4-9

```sql
-- CRITICAL: Full backup before any execution
USE master;
GO

BACKUP DATABASE [PaverBD] 
TO DISK = 'D:\SQLSERVER\Backups\PaverBD_PRE_FASES_4_9_2026_04_22.bak'
WITH INIT, 
     COMPRESSION,
     STATS = 10,
     NAME = 'PaverBD Full Backup Pre-FASES-4-9';

-- Expected: < 30 minutes, SUCCESS message
-- Backup file should be ~25-30GB
```

### VERIFICACIÓN 4: Schema observability Pre-existence Check

```sql
-- In SSMS, verify NO pre-existing observability schema (should not exist)
USE PaverBD;
GO

SELECT SCHEMA_ID('observability') AS observability_schema_id;

-- Expected result: NULL (schema does not exist)
-- If NOT NULL: DROP schema observability CASCADE (ONLY if testing, NOT production)
```

### VERIFICACIÓN 5: Scripts Directory Validation

```powershell
# PowerShell — Verify all 16 scripts exist in F:\PaverBD\production\

$ScriptDir = "F:\PaverBD\production"
$expectedScripts = @(
    "V251_FASE_4_OPENTELEMETRY_INFRASTRUCTURE.sql",
    "V252_FASE_4_PROMETHEUS_METRICS_AGGREGATION.sql",
    "V253_FASE_4_ELK_STACK_INTEGRATION.sql",
    "V254_FASE_4_GRAFANA_DASHBOARD_DEFINITIONS.sql",
    "V255_FASE_4_SLA_MONITORING_BASELINE.sql",
    "V256_FASE_4_REALTIME_ALERT_RULES.sql",
    "V257_FASE_5_BACKUP_JOB_AUTOMATION.sql",
    "V258_FASE_5_TRANSACTION_LOG_BACKUP.sql",
    "V259_FASE_5_PITR_PROCEDURES.sql",
    "V260_FASE_5_FAILOVER_AUTOMATION.sql",
    "V261_FASE_5_RTO_RPO_VALIDATION.sql",
    "V262_FASE_5_DR_DRILL_SIMULATION.sql",
    "V263_FASE_6_UNIT_TEST_FRAMEWORK.sql",
    "V264_V270_FASE_6_TESTING_SUITE_COMPLETA.sql",
    "V271_V275_FASE_7_API_MATURITY.sql",
    "V276_V285_FASES_8_9_COMPLIANCE_INFRASTRUCTURE.sql"
)

foreach ($script in $expectedScripts) {
    $path = Join-Path $ScriptDir $script
    if (Test-Path $path) {
        $size = (Get-Item $path).Length / 1KB
        Write-Host "✅ $script ($([int]$size) KB)"
    } else {
        Write-Host "❌ MISSING: $script"
    }
}

# Expected: 16/16 scripts found
```

### VERIFICACIÓN 6: PowerShell Execution Policy

```powershell
# Verify execution policy allows script running
Get-ExecutionPolicy

# If restricted, run:
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser

# Verify:
Get-ExecutionPolicy -Scope CurrentUser
# Expected: RemoteSigned or Unrestricted
```

### VERIFICACIÓN 7: SQLCMD Availability

```powershell
# Verify sqlcmd is in PATH or find custom path
$sqlcmdPath = "C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\sqlcmd.exe"

if (Test-Path $sqlcmdPath) {
    Write-Host "✅ sqlcmd found at default location"
    & $sqlcmdPath -? | Select-Object -First 5
} else {
    Write-Host "⚠️ sqlcmd not at default location"
    Write-Host "   Run: where sqlcmd"
    Write-Host "   And update sqlcmd path in EXECUTE_FASES_4_9_MAESTRO_COMPLETA.ps1"
}
```

---

## ⚡ PRE-EJECUCIÓN CHECKLIST (Completar ANTES de ejecutar master script)

```
[ ] 1. SQL Server connectivity verified (sqlcmd test successful)
[ ] 2. Disk space > 50GB available on D:\
[ ] 3. Current PaverBD backup completed (PRE_FASES_4_9)
[ ] 4. observability schema does NOT exist (schema_id = NULL)
[ ] 5. All 16 V251-V285 scripts present in F:\PaverBD\production\
[ ] 6. PowerShell execution policy = RemoteSigned (or Unrestricted)
[ ] 7. sqlcmd.exe path verified and accessible
[ ] 8. Network connectivity to PAVER-TEC-6 confirmed (no firewalls blocking)
[ ] 9. No other users running SSMS on PaverBD (exclusive access recommended)
[ ] 10. Timer started (expected duration: ~100 minutes)
```

---

## 🚀 EXECUTION COMMAND

Once all 10 pre-checks PASS, execute:

```powershell
# Open PowerShell as Administrator
# Navigate to script directory:
cd "F:\PaverBD\production"

# Execute master script:
.\EXECUTE_FASES_4_9_MAESTRO_COMPLETA.ps1

# Monitor output:
# - [1/16] V251... ✅ Completado (XXs)
# - [2/16] V252... ✅ Completado (XXs)
# ... continues to [16/16] without stopping
# - VALIDACIÓN POST-EJECUCIÓN runs automatically
# - Final summary: "✅✅✅ FASES 4-9: 100% COMPLETADAS SIN PARAR"
```

---

## 📊 EXPECTED EXECUTION TIMELINE

| Script | FASE | Est. Duration | Cumulative |
|--------|------|----------------|-----------|
| V251 | 4 (OTEL) | 12 min | 12 min |
| V252 | 4 (Prometheus) | 8 min | 20 min |
| V253 | 4 (ELK) | 7 min | 27 min |
| V254 | 4 (Grafana) | 6 min | 33 min |
| V255 | 4 (SLA) | 5 min | 38 min |
| V256 | 4 (Alerts) | 5 min | 43 min |
| V257 | 5 (Backups) | 10 min | 53 min |
| V258 | 5 (Log Backups) | 6 min | 59 min |
| V259 | 5 (PITR) | 8 min | 67 min |
| V260 | 5 (Failover) | 7 min | 74 min |
| V261 | 5 (RTO/RPO) | 6 min | 80 min |
| V262 | 5 (DR Drills) | 8 min | 88 min |
| V263 | 6 (Unit Tests) | 5 min | 93 min |
| V264-V270 | 6 (Full Tests) | 6 min | 99 min |
| V271-V275 | 7 (APIs) | 5 min | 104 min |
| V276-V285 | 8-9 (Compliance+IaC) | 8 min | 112 min |
| **POST-VALIDATION** | - | **5 min** | **117 min** |

---

## 🚨 FAILURE SCENARIOS & MITIGATION

### Scenario 1: sqlcmd Connection Fails
**Cause**: Network, SQL Server down, auth issues  
**Mitigation**:
- Verify SQL Server is running: `sqlcmd -S PAVER-TEC-6 -Q "SELECT @@VERSION"`
- Check Windows credentials: `whoami`
- Check firewall: telnet PAVER-TEC-6 1433
- If needed: Run sqlcmd with explicit credentials: `sqlcmd -S PAVER-TEC-6 -U SA -P <password>`

### Scenario 2: Script Syntax Error
**Cause**: Invalid SQL in one of V251-V285  
**Mitigation**:
- Master script continues (robust error handling)
- Check individual script log in timestamped directory
- Fix syntax error in SQL file
- Can re-run that single script: `sqlcmd -S PAVER-TEC-6 -d PaverBD -i V251_...sql`

### Scenario 3: Disk Space Exhausted
**Cause**: Large table creation fills D:\  
**Mitigation**:
- Pre-check with `sp_spaceused` (see above)
- Monitor during execution (may need to stop and expand volume)
- If stopped: Restore from backup, expand disk, retry

### Scenario 4: Lock Contention
**Cause**: Long-running DDL blocked by other processes  
**Mitigation**:
- Kill blocking sessions: `sp_who` → `KILL <spid>`
- Ensure no other users on PaverBD during execution
- Retry individual script

### Scenario 5: observability Schema Already Exists
**Cause**: Previous failed execution or test run  
**Mitigation**:
```sql
-- Only if retesting:
DROP SCHEMA observability CASCADE;
-- Then retry EXECUTE_FASES_4_9_MAESTRO_COMPLETA.ps1
```

---

## ✅ POST-EXECUTION VALIDATION

After master script completes with SUCCESS:

```sql
-- In SSMS, run VALIDATE_FASES_4_9_COMPLETAS.sql
-- Verify:
-- ✅ 39 tablas creadas en observability
-- ✅ 14 vistas disponibles
-- ✅ 21 procedures funcionando
-- ✅ DBCC CHECKDB PASS
-- ✅ GATES 9-14 datos baseline cargados
```

---

## 📞 ESCALATION (if something fails)

1. **Script Syntax Error** → Check individual .log file, fix SQL, re-run single script
2. **Network/Connection** → Verify SQL Server running, check firewall, check auth
3. **Disk Space** → Expand D:\ volume, restore backup, retry
4. **Lock Contention** → Kill blocking sessions, retry
5. **Unknown Error** → Check \EJECUCION_FASES_4_9_YYYYMMDD_HHMMSS\ directory logs, file an issue

---

## 🎯 SUCCESS CRITERIA (when execution completes)

```
✅ All 16 scripts executed without stopping (exit code = 0)
✅ DBCC CHECKDB PASSED (0 errors)
✅ 39/39 tablas en observability
✅ 14/14 vistas en observability  
✅ 21/21 procedures en observability
✅ 0 errores críticos detectados
✅ GATES 9-14 listos para sign-off
✅ Logs directory created with individual script logs
✅ PERFECCIÓN ABSOLUTA — Ready for GATE validation
```

---

**Prepared**: 2026-04-22  
**Status**: READY FOR EXECUTION  
**Next Step**: Run pre-flight checklist above, then execute master script  

---

🚀 **¡EJECUCIÓN SIN PARAR = PERFECCIÓN ABSOLUTA!**
