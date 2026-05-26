# 📖 RUNBOOK OPERACIONAL — FASES 4-9 POST-PRODUCCIÓN

**Vigencia**: 2026-04-22 onwards  
**Propósito**: Mantenimiento, monitoreo, troubleshooting de FASES 4-9 en producción  
**Audiencia**: DevOps, DBAs, SREs, On-Call engineers

---

## 📊 TABLA DE CONTENIDOS

1. Inicio rápido
2. Monitoreo diario
3. Alertas críticas & respuesta
4. Procedures de mantenimiento
5. Troubleshooting común
6. Escalation procedures
7. Disaster recovery activación

---

## ⚡ INICIO RÁPIDO (5 min)

### Verificar estado post-inicio

```sql
USE PaverBD;

-- ✅ Verificar tablas observability existen
SELECT COUNT(*) AS tabla_count FROM sys.tables 
WHERE schema_id = SCHEMA_ID('observability');
-- Esperado: 39

-- ✅ Verificar procedures están activas
SELECT COUNT(*) AS proc_count FROM sys.procedures 
WHERE schema_id = SCHEMA_ID('observability');
-- Esperado: 21+

-- ✅ Verificar datos fluyendo
SELECT TOP 1 recorded_at FROM observability.otel_traces ORDER BY recorded_at DESC;
SELECT TOP 1 recorded_at FROM observability.prometheus_app_metrics ORDER BY recorded_at DESC;
SELECT TOP 1 recorded_at FROM observability.elk_log_staging ORDER BY recorded_at DESC;
-- Todos deberían tener timestamps recientes
```

---

## 📈 MONITOREO DIARIO

### Checks Matutinos (06:00 UTC)

```powershell
# Ejecutar script de validación
sqlcmd -S PAVER-TEC-6 -d PaverBD -i VALIDATE_FASES_4_9_COMPLETAS.sql
```

### FASE 4: Observability (Cada 5 min)

```sql
-- Health check: OpenTelemetry data flowing
SELECT COUNT(*) AS recent_traces 
FROM observability.otel_traces 
WHERE recorded_at > DATEADD(MINUTE, -5, GETUTCDATE());
-- Esperado: > 100 traces per 5 min

-- Health check: Prometheus metrics
SELECT COUNT(*) AS recent_metrics 
FROM observability.prometheus_app_metrics 
WHERE recorded_at > DATEADD(MINUTE, -5, GETUTCDATE());
-- Esperado: > 50 metrics per 5 min
```

### FASE 5: Disaster Recovery (Diario 03:00 UTC)

```sql
-- Verificar últimos backups
SELECT TOP 3 
    backup_type, 
    backup_status, 
    backup_start,
    DATEDIFF(MINUTE, backup_start, GETUTCDATE()) AS age_minutes
FROM observability.dr_backup_audit
ORDER BY backup_start DESC;

-- Verificar RTO/RPO actual
SELECT TOP 1 
    calculated_rto_minutes,
    calculated_rpo_minutes,
    status
FROM observability.dr_rto_rpo_metrics
ORDER BY measurement_date DESC;
-- Esperado: RTO < 15 min, RPO < 5 min, status = COMPLIANT
```

### FASE 6: Testing (Diario 01:00 UTC)

```sql
-- Verificar tests running
EXEC observability.sp_run_all_tests;

-- Verificar coverage maintained
SELECT AVG(coverage_percent) AS avg_coverage 
FROM observability.test_coverage_analysis;
-- Esperado: >= 90%
```

### FASE 7: APIs (Diario 00:00 UTC)

```sql
-- Verificar rate limiting
SELECT COUNT(*) AS throttled_users
FROM observability.api_rate_limits
WHERE status = 'throttled';
-- Esperado: 0 en normal conditions
```

### FASE 8: Compliance (Semanal Lunes 09:00 UTC)

```sql
-- Ejecutar PII scan
EXEC observability.sp_scan_pii;

-- Ejecutar retention cleanup
EXEC observability.sp_cleanup_old_log_backups @retention_days = 7;
```

### FASE 9: Infrastructure (Continuo)

```bash
# Check K8s health
kubectl get deployments -n paverbd
kubectl get pods -n paverbd
# Todos deberían estar READY y RUNNING

# Check CI/CD pipeline
# Log in to GitHub Actions / GitLab CI
# Verify latest deploy < 10 min duration
```

---

## 🚨 ALERTAS CRÍTICAS & RESPUESTA

### ALERT: Error Rate > 5% (P1)

**Trigger**: `observability.alert_incidents` status = 'P1', alert_name = 'HIGH_ERROR_RATE_P1'

**Respuesta Inmediata**:
1. [ ] Ir a Grafana "Application Performance" dashboard
2. [ ] Identificar endpoint con error rate alto
3. [ ] Revisar últimos logs en Kibana (ELK)
4. [ ] Ejecutar: `EXEC observability.sp_evaluate_alert_rules;`
5. [ ] Si error es DB-related → IR A ALERT 2

**Escalation**: P1 → On-call engineer → OPUS (security review si SQL injection pattern)

---

### ALERT: Database Connection Pool Exhausted (P1)

**Trigger**: `observability.alert_incidents` status = 'P1', alert_name = 'DATABASE_DOWN_P1'

**Respuesta Inmediata**:
1. [ ] Verificar conexiones activas: `SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE database_id = DB_ID('PaverBD');`
2. [ ] Revisar long-running queries: `SELECT * FROM sys.dm_exec_requests WHERE database_id = DB_ID('PaverBD');`
3. [ ] Kill si es necesario: `KILL <session_id>;`
4. [ ] Aumentar connection pool max si es necesario
5. [ ] Monitorear recuperación

**Escalation**: P1 → DBA → SONNET (connection pool tuning)

---

### ALERT: High Latency P95 > 50ms (P2)

**Trigger**: `observability.alert_incidents` status = 'P2', alert_name = 'HIGH_LATENCY_P2'

**Respuesta**:
1. [ ] Ir a Grafana "Request Latency Heatmap"
2. [ ] Identificar endpoint/query lenta
3. [ ] Revisar índices: `EXEC sp_help_index_usage;`
4. [ ] Analizar execution plan
5. [ ] Si necesario, crear índice nuevo: `EXEC observability.sp_create_performance_index;`

**Escalation**: P2 → Performance team → OPUS (arch review)

---

### ALERT: Backup Failure (P1)

**Trigger**: `observability.dr_backup_audit` backup_status = 'FAILED'

**Respuesta Inmediata**:
1. [ ] Verificar disk space: `EXEC sp_spaceused @updateusage='TRUE';`
2. [ ] Revisar error message: `SELECT error_message FROM observability.dr_backup_audit ORDER BY backup_start DESC LIMIT 1;`
3. [ ] Re-run backup: `EXEC observability.sp_backup_full;` (or incremental/log)
4. [ ] Si sigue fallando → Escalar DBA

**Recovery**: MANUAL FAILOVER READY (ver SECCIÓN 6)

---

## 🔧 PROCEDURES DE MANTENIMIENTO

### Mantenimiento Semanal (Domingo 22:00 UTC)

```sql
-- 1. Limpiar logs antiguos
EXEC observability.sp_cleanup_old_log_backups @retention_days = 7;

-- 2. Regenerar estadísticas
EXEC sp_updatestats @resample = 'RESAMPLE';

-- 3. Rebuild índices fragmentados
ALTER INDEX ALL ON observability.otel_traces REBUILD;
ALTER INDEX ALL ON observability.dr_backup_audit REBUILD;

-- 4. Actualizar SLA metrics
EXEC observability.sp_calculate_current_rto_rpo;
EXEC observability.sp_detect_sla_violations;

-- 5. Generar reporte compliance
EXEC observability.sp_dr_readiness_report;
```

### Mantenimiento Mensual (Primer Viernes)

```sql
-- 1. Full database integrity check
DBCC CHECKDB ('PaverBD', REPAIR_REBUILD);

-- 2. Archive old audit logs (> 30 days)
-- Custom procedure to move archivos to archive schema

-- 3. Regenerate Prometheus metrics baseline
TRUNCATE TABLE observability.prometheus_app_metrics;
EXEC observability.sp_collect_app_metrics;

-- 4. Review y update retention policies
SELECT * FROM observability.data_retention_policies;
-- Verify all policies are current

-- 5. DR drill simulation
EXEC observability.sp_dr_drill_backup_restore @test_db_name='PaverBD_Monthly_Test';
```

---

## 🐛 TROUBLESHOOTING COMÚN

### Q: "No data in otel_traces"
**A**: 
```sql
-- Verificar OpenTelemetry SDK running en backend
SELECT TOP 10 * FROM observability.otel_traces ORDER BY recorded_at DESC;
-- Si vacío: check backend logs, restart OTLP exporter
```

### Q: "Prometheus scrape failing"
**A**:
```bash
# SSH a Prometheus server
curl http://localhost:9090/api/v1/query?query=up
# Verify target health: http://localhost:9090/targets
# Check job configuration
```

### Q: "ELK not ingesting logs"
**A**:
```bash
# SSH a Logstash server
tail -f /var/log/logstash/logstash-plain.log
# Look for input/output errors
# Verify SQL Server connectivity from Logstash
```

### Q: "Backup stuck"
**A**:
```sql
-- Check backup progress
SELECT session_id, command, status, percent_complete 
FROM sys.dm_exec_requests 
WHERE command LIKE 'BACKUP%';

-- Kill if needed
KILL <session_id>;

-- Check disk space
EXEC sp_spaceused;

-- Retry backup
EXEC observability.sp_backup_full;
```

### Q: "High CPU despite low load"
**A**:
```sql
-- Top costly queries
SELECT TOP 10 
    total_worker_time/1000 AS TotalCPUTime_ms,
    execution_count,
    total_elapsed_time/1000 AS TotalElapsedTime_ms,
    SUBSTRING(text, 1, 200) AS query_text
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle)
ORDER BY qs.total_worker_time DESC;

-- Check for missing indices
EXEC sp_estimate_missing_index;
```

---

## 📞 ESCALATION PROCEDURES

### P1 INCIDENT (RTO: 5 min response)

1. Page on-call DBA
2. Page on-call Backend engineer
3. Slack: #paverbd-incidents
4. Conference call if > 5 min to resolve
5. If DB failure → ACTIVATE FAILOVER (SECCIÓN 6)

### P2 INCIDENT (RTO: 15 min response)

1. Slack: #paverbd-incidents
2. Create incident ticket
3. Triage and assign
4. Root cause analysis within 1 hour

### P3 INCIDENT (RTO: 1 hour response)

1. Create ticket
2. Standard triage
3. Can wait for next maintenance window if low impact

---

## 🚨 DISASTER RECOVERY ACTIVATION

### MANUAL FAILOVER PROCEDURE

**When**: Database becomes unavailable, cannot restore

**Steps**:

1. **Declare Disaster** (ops lead decision)
   ```
   [ ] Notify OPUS (security review before failover)
   [ ] Page all on-call engineers
   [ ] Slack announce: "DISASTER DECLARED - FAILOVER IMMINENT"
   ```

2. **Failover Execution** (DBA lead)
   ```sql
   -- On STANDBY SERVER (PAVER-TEC-7)
   
   -- Step 1: Bring standby to RECOVERY
   EXEC observability.sp_manual_failover @initiated_by='DBA_NAME';
   
   -- Step 2: Verify data integrity
   DBCC CHECKDB ('PaverBD') WITH NO_INFOMSGS;
   
   -- Step 3: Update DNS/connection strings
   -- (Backend and frontend apps retry automatically)
   ```

3. **Verify Operations** (QA lead)
   ```sql
   -- Verify basic operations
   SELECT COUNT(*) FROM box00_adn.companies;  -- Should have data
   SELECT COUNT(*) FROM production.production_orders;  -- Should have data
   
   -- Verify recent data (not stale)
   SELECT MAX(created_at) FROM production.production_orders;
   -- Should be within RPO window (< 5 min old)
   ```

4. **Communication**
   ```
   [ ] Slack update: "FAILOVER COMPLETE - Systems operational"
   [ ] Notify leadership with RTO/RPO metrics
   [ ] Schedule post-incident review
   ```

5. **Post-Failover Recovery**
   ```sql
   -- When primary restored:
   -- 1. Sync standby with primary
   -- 2. Test failover back
   -- 3. Return to normal operations
   ```

---

## 📋 CHECKLIST DIARIO (Copy-paste)

```
[ ] 06:00 UTC: Run VALIDATE_FASES_4_9_COMPLETAS.sql
[ ] Check otel_traces has recent data
[ ] Check prometheus_app_metrics updated
[ ] Check dr_backup_audit latest backup SUCCESS
[ ] Review alert_incidents for P1 items
[ ] Verify no RTO/RPO compliance violations
[ ] Check test_results for failures
[ ] Review Grafana dashboards for anomalies
[ ] Monitor K8s pod health

P1 CHECKLIST (if alert fires):
[ ] Page on-call DBA
[ ] Review relevant alert criteria
[ ] Check logs in ELK
[ ] Execute relevant procedure (sp_evaluate_alert_rules, etc)
[ ] Document root cause
[ ] Ticket creation
```

---

## 📞 CONTACT DIRECTORY

| Role | Name | Slack | Escalation |
|------|------|-------|-----------|
| Security Architect | OPUS | @opus-architect | opus@paverbd.com |
| Implementation Lead | SONNET | @sonnet-impl | sonnet@paverbd.com |
| QA Lead | HAIKU | @haiku-qa | haiku@paverbd.com |
| Project Manager | PM | @pm-paverbd | pm@paverbd.com |
| DB DBA | DB-DBA | @dba-oncall | dba-oncall@paverbd.com |
| On-Call (24/7) | Varies | #paverbd-oncall | See rotation |

---

## 🔗 REFERENCIAS RÁPIDAS

- **Grafana Dashboards**: http://grafana.paverbd.internal
- **Prometheus**: http://prometheus.paverbd.internal
- **Kibana**: http://kibana.paverbd.internal
- **Jaeger**: http://jaeger.paverbd.internal
- **Database**: PAVER-TEC-6\PaverBD (Windows Auth)

---

**Runbook Version**: 1.0  
**Last Updated**: 2026-04-22  
**Next Review**: 2026-05-22

---

🚀 **¡MANTENIMIENTO SIN PARAR = PERFECCIÓN OPERACIONAL!**
