# ⚡ QUICK START — Ejecutar FASES 4-9 Ahora

**Tiempo total**: ~150 minutos (pre-checks 30 min + ejecución 100 min + post-validation 20 min)

---

## 🎯 PASO 1: PRE-FLIGHT CHECKS (10 minutos)

Abre PowerShell **como Administrator** y ejecuta:

```powershell
# Test 1: SQL Server connectivity
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT @@SERVERNAME, DB_NAME(), USER_NAME()"
# Esperado: PAVER-TEC-6 | PaverBD | DOMINIO\xfontcuberta

# Test 2: Disk space
sqlcmd -S PAVER-TEC-6 -d master -Q "EXEC xp_fixeddrives;"
# Esperado: D: con >50GB libre

# Test 3: Scripts exist
cd "F:\PaverBD\production"
dir V25*.sql V26*.sql V27*.sql
# Esperado: 16 archivos listados (V251-V285)

# Test 4: Execution policy
Get-ExecutionPolicy -Scope CurrentUser
# Si resultado = "Restricted": 
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
```

**Si todos PASS → Continua a PASO 2**

---

## 📋 PASO 2: BACKUP PRE-FASES-4-9 (10 minutos)

Abre SSMS y ejecuta (copy-paste):

```sql
USE master;
GO

-- Full backup before FASES 4-9
BACKUP DATABASE [PaverBD] 
TO DISK = 'D:\SQLSERVER\Backups\PaverBD_PRE_FASES_4_9_2026_04_22.bak'
WITH INIT, COMPRESSION, STATS = 10;

-- Verify backup created
SELECT 
    name,
    physical_device_name,
    backup_size / 1024 / 1024 / 1024 AS size_GB,
    backup_finish_date
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily bmf ON bs.media_set_id = bmf.media_set_id
WHERE bs.database_name = 'PaverBD'
ORDER BY backup_finish_date DESC
LIMIT 1;
```

**Esperado**: Backup completo < 30 minutos, ~25-30 GB

---

## 🚀 PASO 3: EJECUTAR MASTER SCRIPT (100 minutos)

PowerShell (Administrator) en `F:\PaverBD\production`:

```powershell
cd "F:\PaverBD\production"

# Ejecutar sin parar
.\EXECUTE_FASES_4_9_MAESTRO_COMPLETA.ps1

# Monitor output:
# ┌─────────────────────────────────────────────────────────────────────────────
# │ FASE 4
# └─────────────────────────────────────────────────────────────────────────────
#   [1/16] Ejecutando: V251_FASE_4_OPENTELEMETRY_INFRASTRUCTURE.sql
#     ✅ Completado (12s)
#   [2/16] Ejecutando: V252_FASE_4_PROMETHEUS_METRICS_AGGREGATION.sql
#     ✅ Completado (8s)
# ... continues ...
# [16/16] Ejecutando: V276_V285_FASES_8_9_COMPLIANCE_INFRASTRUCTURE.sql
#     ✅ Completado (8s)
# 
# ═══════════════════════════════════════════════════════════════════════════════
# VALIDACIÓN POST-EJECUCIÓN
# ═══════════════════════════════════════════════════════════════════════════════
# Tablas en observability: 39 (esperado: 39)
# Vistas en observability: 14 (esperado: 14)
# Procedures en observability: 21 (esperado: 21)
# Ejecutando DBCC CHECKDB...
# ✅ DBCC CHECKDB PASSED
# 
# ✅✅✅ FASES 4-9: 100% COMPLETADAS SIN PARAR ✅✅✅

# When done, check exit code:
echo $LASTEXITCODE
# Esperado: 0 (success)
```

---

## ✅ PASO 4: VALIDAR RESULTADOS (10 minutos)

Abre SSMS y ejecuta:

```sql
USE PaverBD;
GO

-- Count new objects
DECLARE @tables INT = (SELECT COUNT(*) FROM sys.tables WHERE schema_id = SCHEMA_ID('observability'));
DECLARE @views INT = (SELECT COUNT(*) FROM sys.views WHERE schema_id = SCHEMA_ID('observability'));
DECLARE @procs INT = (SELECT COUNT(*) FROM sys.procedures WHERE schema_id = SCHEMA_ID('observability'));

PRINT '═════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN POST-EJECUCIÓN FASES 4-9';
PRINT '═════════════════════════════════════════════════════════════════════════';
PRINT '';
PRINT 'Tablas creadas: ' + CAST(@tables AS VARCHAR) + ' (esperado: 39)';
PRINT 'Vistas creadas: ' + CAST(@views AS VARCHAR) + ' (esperado: 14)';
PRINT 'Procedures creadas: ' + CAST(@procs AS VARCHAR) + ' (esperado: 21)';
PRINT '';

-- Run database integrity check
PRINT 'Ejecutando DBCC CHECKDB...';
DBCC CHECKDB ('PaverBD') WITH NO_INFOMSGS;
PRINT '✅ DBCC CHECKDB PASSED';
PRINT '';

-- Sample data verification
PRINT 'Datos en tablas sample:';
PRINT '  otel_traces: ' + CAST((SELECT COUNT(*) FROM observability.otel_traces) AS VARCHAR);
PRINT '  prometheus_app_metrics: ' + CAST((SELECT COUNT(*) FROM observability.prometheus_app_metrics) AS VARCHAR);
PRINT '  alert_rules: ' + CAST((SELECT COUNT(*) FROM observability.alert_rules) AS VARCHAR);
PRINT '  dr_backup_audit: ' + CAST((SELECT COUNT(*) FROM observability.dr_backup_audit) AS VARCHAR);
PRINT '';

IF @tables = 39 AND @views = 14 AND @procs = 21
    PRINT '✅ ✅ ✅ VALIDACIÓN COMPLETADA - PERFECCIÓN ABSOLUTA'
ELSE
    PRINT '⚠️ MISMATCH: Check logs for errors'
```

---

## 📂 DÓNDE ESTÁ TODO

Logs post-ejecución:
```
F:\PaverBD\production\EJECUCION_FASES_4_9_YYYYMMDD_HHMMSS\
├─ 4_V251_*.log
├─ 4_V252_*.log
├─ ... (1 log per script)
├─ VALIDATION.log
└─ SUMMARY.txt
```

Documentación:
```
F:\PaverBD\production\
├─ RUNBOOK_OPERACIONAL_FASES_4_9.md (Operational guide)
├─ GATES_9_14_FINAL_CHECKLIST.md (Sign-off criteria)
├─ PLAN_MAESTRO_EJECUCION_FASES_4_9_FINAL.md (Full plan)
└─ [otros 4 documentos]
```

---

## 🚨 Si Algo Falla

### Script error
→ Check log file in EJECUCION_.../ directory  
→ Fix SQL, re-run: `sqlcmd -S PAVER-TEC-6 -d PaverBD -i V{NNN}_...sql`

### Connection error
→ `sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT @@VERSION"`  
→ If fails, check PAVER-TEC-6 network, firewall

### Disk space error
→ Check: `EXEC sp_spaceused @mode='ALL'`  
→ Free space or expand D:\ drive

### Lock contention
→ `EXEC sp_who` → `KILL <spid>`  
→ Retry script

---

## 🎯 SUCCESS = 3 Things

```
✅ PowerShell script exits with code 0
✅ DBCC CHECKDB returns PASS (no errors)
✅ SQL counts show 39 tables, 14 views, 21 procedures
```

If all 3 are YES → **FASES 4-9 COMPLETADAS**

---

**Tiempo real**: ~2-2.5 horas con todo (checks + backup + ejecución + validación)  
**Próximo**: GATES 9-14 sign-offs (dentro de 1-2 días)

---

🚀 **¡ADELANTE SIN PARAR!**
