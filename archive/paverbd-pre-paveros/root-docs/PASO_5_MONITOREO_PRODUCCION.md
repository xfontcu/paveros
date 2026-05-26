# 5️⃣ MONITOREO PRODUCCIÓN — DASHBOARD + ALERTAS

**Status**: 📋 PENDIENTE  
**Duración estimada**: 30 minutos setup + ongoing monitoring  
**Expert**: DevOps + Security Team

---

## 🎯 OBJETIVO

Monitorear en tiempo real:
- ✅ Biometric authentication events
- ✅ Cloning attempts (ALERTAS CRÍTICAS)
- ✅ Performance metrics (P95 latency, CPU, throughput)
- ✅ Database health (connections, locks, growth)
- ✅ Frontend errors (console, network failures)

---

## COMPONENTE 1: BiometricAuditDashboard (Frontend)

### Setup

**Archivo**: `src/pages/BiometricAuditDashboard.tsx`

```tsx
// Características:
// - Tabla real-time de eventos biometric_audit_log
// - Refresh automático cada 5 segundos
// - Filtros: event_type, result, date range
// - Highlighting de fallos (color rojo)
// - Security alerts section para CLONING_ATTEMPT
```

### Acceso

```
URL: https://paverbd.com/biometric/audit
Acceso: Solo Security Team + Admins (RLS enforced)
```

### Métricas mostradas

| Métrica | Descripción | Alerta |
|---------|------------|--------|
| **Total Events** | Count de eventos en últimas 24h | > 10K → escalate |
| **Success Rate** | % de eventos success | < 98% → warning |
| **Cloning Attempts** | CLONING_ATTEMPT events | > 0 → CRÍTICO |
| **Failed Auth** | authenticate result=failure | > 5% → warning |
| **Last Event** | Timestamp del evento más reciente | > 1min desfasado → alert |

---

## COMPONENTE 2: Real-Time Alerts (Backend)

### Archivo: `src/services/biometricAlerts.ts`

```typescript
// Polling service: cada 30 segundos
// Query: SELECT * FROM biometric_audit_log WHERE result='failure' AND timestamp > DATEADD(minute, -1, GETDATE())

// Si CLONING_ATTEMPT detectado:
// → POST /alerts/critical
// → Email security@paverbd.com
// → Slack #security-alerts
// → Block user account (opcional)
```

### Alertas configuradas

```
CRÍTICAS (Respuesta inmediata):
- CLONING_ATTEMPT: Activado en el acto
- Multiple failed auth (> 3 en 5 min): Posible ataque
- RLS predicate error: Seguridad comprometida

WARNINGS (Revisar en próxima hora):
- Performance degradation (P95 > 150ms)
- High error rate (> 5%)
- DB connection pool exhausted

INFO (Loguear):
- Successful authentications
- Enrollment events
- Revocation events
```

---

## COMPONENTE 3: SQL Server Extended Events Monitoring

### Setup Extended Events

**Archivo**: `F:\PaverBD\production\EXTENDED_EVENTS_MONITORING_SETUP.sql`

```sql
-- EVENT 1: Audit Trigger Monitoring
CREATE EVENT SESSION audit_trigger_monitoring ON SERVER
ADD EVENT sqlserver.sql_statement_completed (
    ACTION (sqlserver.client_app_name, sqlserver.server_principal_name)
    WHERE (database_id = DB_ID('PaverBD') AND object_name LIKE 'trg_%')
)
ADD TARGET package0.event_file (
    SET filename = 'F:\PaverBD\logs\audit_trigger_monitoring.xel',
    max_file_size = 100  -- 100 MB
)
WITH (STARTUP_STATE = ON)

-- EVENT 2: RLS Predicate Monitoring
CREATE EVENT SESSION rls_filter_monitoring ON SERVER
ADD EVENT sqlserver.rls_predicate_evaluation (
    ACTION (sqlserver.database_name, sqlserver.client_app_name)
)
ADD TARGET package0.event_file (
    SET filename = 'F:\PaverBD\logs\rls_filter_monitoring.xel'
)
WITH (STARTUP_STATE = ON)

-- EVENT 3: Biometric Audit Log Insert Performance
CREATE EVENT SESSION biometric_audit_log_perf ON SERVER
ADD EVENT sqlserver.sql_statement_completed (
    WHERE object_name = 'biometric_audit_log' AND statement LIKE 'INSERT%'
)
ADD TARGET package0.event_file (
    SET filename = 'F:\PaverBD\logs\biometric_audit_perf.xel'
)
WITH (STARTUP_STATE = ON)
```

### Monitoreo de Extended Events

```bash
# En SQL Server Management Studio:
# 1. Object Explorer → Management → Extended Events → Sessions
# 2. Right-click audit_trigger_monitoring → Watch Live Data
# 3. Observar eventos en tiempo real

# O vía T-SQL:
SELECT
    event_data.value('(event/@name)[1]', 'varchar(50)') as event_name,
    event_data.value('(event/@timestamp)[1]', 'datetime2') as timestamp,
    event_data.value('(event/data[@name="duration"]/value)[1]', 'int') as duration_ms
FROM (
    SELECT CAST(event_data AS XML) as event_data
    FROM sys.dm_xe_session_events
) AS data
ORDER BY timestamp DESC
```

---

## COMPONENTE 4: Prometheus Metrics (DevOps)

### Setup Prometheus Scraper

**Archivo**: `backend/prometheus_exporter.py`

```python
from prometheus_client import Counter, Histogram, Gauge
from fastapi import FastAPI

app = FastAPI()

# MÉTRICAS BIOMÉTRICAS
biometric_enrollments = Counter(
    'paverbd_biometric_enrollments_total',
    'Total biometric enrollments',
    ['status']  # success, failure
)

biometric_authentications = Counter(
    'paverbd_biometric_authentications_total',
    'Total biometric authentications',
    ['status']
)

biometric_cloning_attempts = Counter(
    'paverbd_biometric_cloning_attempts_total',
    'Cloning attempts detected'
)

auth_latency = Histogram(
    'paverbd_auth_latency_ms',
    'Authentication latency in milliseconds',
    buckets=[10, 25, 50, 100, 250, 500, 1000]
)

rls_query_latency = Histogram(
    'paverbd_rls_query_latency_ms',
    'RLS query latency in milliseconds',
    buckets=[5, 10, 25, 50, 100, 200]
)

# MÉTRICAS DE DATABASE
db_connections_active = Gauge(
    'paverbd_db_connections_active',
    'Active database connections'
)

biometric_audit_log_size = Gauge(
    'paverbd_biometric_audit_log_size',
    'Size of biometric_audit_log in rows'
)

# Endpoint Prometheus
@app.get("/metrics")
async def metrics():
    # Actualizar gauges
    active_conns = get_active_connections()  # DB query
    log_size = get_audit_log_size()  # DB query

    db_connections_active.set(active_conns)
    biometric_audit_log_size.set(log_size)

    return generate_latest()  # Prometheus format
```

### Alertas Prometheus

**Archivo**: `prometheus/alerting_rules.yml`

```yaml
groups:
  - name: paverbd_biometric_alerts
    rules:
      - alert: CloningAttemptDetected
        expr: rate(paverbd_biometric_cloning_attempts_total[5m]) > 0
        for: 1m
        annotations:
          summary: "Cloning attempt detected"
          severity: "critical"

      - alert: HighAuthFailureRate
        expr: (
          rate(paverbd_biometric_authentications_total{status="failure"}[5m]) /
          rate(paverbd_biometric_authentications_total[5m])
        ) > 0.05
        for: 5m
        annotations:
          summary: "Auth failure rate > 5%"
          severity: "warning"

      - alert: HighAuthLatency
        expr: histogram_quantile(0.95, paverbd_auth_latency_ms) > 150
        for: 5m
        annotations:
          summary: "P95 auth latency > 150ms"
          severity: "warning"

      - alert: BiometricAuditLogGrowth
        expr: paverbd_biometric_audit_log_size > 1000000
        annotations:
          summary: "biometric_audit_log > 1M rows (archival needed)"
          severity: "warning"
```

---

## COMPONENTE 5: Grafana Dashboard

### Panels a crear

**Panel 1: Biometric Events Today (Last 24h)**

```
Query: SELECT COUNT(*) FROM biometric_audit_log WHERE timestamp >= DATEADD(day, -1, GETDATE())
Type: Graph (línea temporal)
Color: Rojo si > 10K events
```

**Panel 2: Cloning Attempts Alert**

```
Query: SELECT COUNT(*) FROM biometric_audit_log WHERE failure_reason LIKE '%CLONING%'
Type: Stat (número grande)
Threshold: 0 = rojo/crítico, alertar inmediatamente
```

**Panel 3: Authentication Success Rate**

```
Query: 
  success_count = COUNT(*) WHERE result = 'success'
  total_count = COUNT(*)
  rate = success_count / total_count * 100

Type: Gauge
Range: 0-100%
Target: >= 98%
```

**Panel 4: P95 Latency (Auth Endpoint)**

```
Query: SELECT PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY latency_ms)
       FROM biometric_audit_log
Type: Graph
Threshold: 100ms = rojo, > 150ms = crítico
```

**Panel 5: RLS Query Performance**

```
Query: SELECT AVG(latency_ms) FROM rls_performance_log
Type: Graph
Threshold: 50ms = warn, 100ms = critical
```

**Panel 6: Active DB Connections**

```
Query: SELECT COUNT(*) FROM sys.dm_exec_sessions
Type: Gauge
Max: 50 (pool size)
Alert: > 40 = warning
```

---

## COMPONENTE 6: Alerting Channels

### Email Alerts

```
TO: security@paverbd.com
Triggers: CLONING_ATTEMPT, High failure rate, RLS errors
Template:
  Subject: 🚨 PAVERBD Security Alert: [Alert Type]
  Body: 
    Alert: [description]
    Timestamp: [time]
    User: [staff_id]
    Event: [event details]
    Action Required: [escalation steps]
```

### Slack Integration

```
Channel: #paverbd-security
Webhook: https://hooks.slack.com/services/...
Message Template:
  :rotating_light: *CRITICAL ALERT*
  *Type*: Cloning Attempt
  *User*: test@paverbd.com
  *Count*: 3 attempts in last 5 minutes
  *Action*: Account locked, security team notified
```

### PagerDuty Escalation

```
For CRITICAL alerts (Cloning, RLS breach):
1. Trigger PagerDuty incident
2. Assign to on-call security engineer
3. Auto-escalate to security manager after 15 min
4. SMS notification
```

---

## OPERACIONAL: Daily Health Check

### Checklist (Diario, 09:00 UTC)

```bash
# PASO 1: Verificar logs de la noche anterior
SELECT TOP 10 * FROM dbo.biometric_audit_log
WHERE CAST(timestamp AS DATE) = CAST(GETDATE() AS DATE) - 1
ORDER BY timestamp DESC

# PASO 2: Verificar cloning attempts
SELECT COUNT(*) FROM dbo.biometric_audit_log
WHERE failure_reason LIKE '%CLONING%' AND CAST(timestamp AS DATE) = CAST(GETDATE() AS DATE) - 1
-- Resultado esperado: 0

# PASO 3: Verificar performance
SELECT 
    event_type,
    COUNT(*) as count,
    AVG(DATEDIFF(MILLISECOND, created_at, GETDATE())) as avg_latency_ms
FROM dbo.biometric_audit_log
WHERE CAST(timestamp AS DATE) = CAST(GETDATE() AS DATE) - 1
GROUP BY event_type

# PASO 4: Verificar tamaño audit_log
SELECT 
    COUNT(*) as row_count,
    CONVERT(DECIMAL(10,2), SUM(DATALENGTH(*)) / 1024.0 / 1024.0) as size_mb
FROM dbo.biometric_audit_log

-- Alerta si > 10M rows (considerar archival)
```

### Checklist (Semanal, Viernes 17:00 UTC)

```
- [ ] Review security alerts (Slack, email)
- [ ] Verify RLS policies haven't been modified
- [ ] Check performance trends (latency, throughput)
- [ ] Audit biometric_audit_log size (archival if > 10M rows)
- [ ] Verify backups are running (FULL, DIFF, LOG)
- [ ] Test disaster recovery procedure
- [ ] Send summary report to management
```

---

## ARCHIVAL STRATEGY

### Cuando biometric_audit_log > 10M rows

```sql
-- PASO 1: Crear tabla archivo
CREATE TABLE dbo.biometric_audit_log_archive_2026_Q1 AS
SELECT * FROM dbo.biometric_audit_log
WHERE YEAR(timestamp) = 2026 AND QUARTER(timestamp) <= 1

-- PASO 2: Crear índices en archivo
CREATE CLUSTERED INDEX idx_archive_timestamp
ON dbo.biometric_audit_log_archive_2026_Q1 (timestamp)

-- PASO 3: Backup archivo
BACKUP TABLE dbo.biometric_audit_log_archive_2026_Q1
TO DISK = 'F:\backups\biometric_audit_log_2026_Q1.bak'

-- PASO 4: Eliminar registros antiguos de tabla principal
DELETE FROM dbo.biometric_audit_log
WHERE YEAR(timestamp) = 2026 AND QUARTER(timestamp) <= 1
-- (Tabla principal se mantiene < 1M rows para performance)

-- PASO 5: Archivado a Azure Storage (long-term retention)
EXEC sp_polybase_schedule_archive @table = 'biometric_audit_log_archive_2026_Q1'
```

---

## INCIDENT RESPONSE

### Escenario 1: Cloning Attempt Detectado

```
Trigger: CLONING_ATTEMPT event en biometric_audit_log

Immediate Actions (0-5 min):
1. PagerDuty alert → on-call security engineer
2. Slack notification → #paverbd-security
3. Block user account (automatic via trigger)
4. Notify user via email: "Unusual activity detected"

Investigación (5-30 min):
1. Query biometric_audit_log para el usuario
2. Verificar si hay múltiples dispositivos
3. Verificar IP addresses y locations
4. Correlate con incidents previos

Resolution (30-120 min):
1. Si falso positivo: unblock cuenta
2. Si ataque real: 
   - Force password change
   - Require re-enrollment biometría
   - Security audit para usuario
3. Document incident en SIEM
```

### Escenario 2: RLS Breach Detectado

```
Trigger: User A ve datos de User B (RLS predicate falla)

Immediate Actions (0-5 min):
1. CRITICAL alert → PagerDuty
2. Disable affected user account
3. Take database offline (si breach severo)
4. Notify CISO

Investigación:
1. Query dbo.validacion_final_norms_prompts para RLS test
2. Verificar SESSION_CONTEXT values
3. Revisar RLS policies (no han sido modificadas?)
4. Check query_store para sospechosos

Resolution:
1. Revert RLS policies a última versión conocida buena
2. Ejecutar VALIDACION_FINAL tests
3. Audit queries ejecutadas por usuario
4. Incident report a management
```

---

## SIGN-OFF MONITOREO

| Componente | Setup | Tested | Status |
|-----------|-------|--------|--------|
| BiometricAuditDashboard | ☐ | ☐ | ☐ Production |
| Real-time Alerts | ☐ | ☐ | ☐ Production |
| Extended Events | ☐ | ☐ | ☐ Monitoring |
| Prometheus Metrics | ☐ | ☐ | ☐ Grafana |
| Email/Slack Alerts | ☐ | ☐ | ☐ Active |
| Incident Response | ☐ | ☐ | ☐ Documented |

---

## PRÓXIMO PASO

✅ Completar PASO 5 (Monitoreo)  
↓  
▶️ **DEPLOYMENT COMPLETADO** — Proceder a producción

---

## CONTACTOS ESCALATION

| Rol | Email | Slack | On-Call |
|-----|-------|-------|---------|
| **Security Lead** | security@paverbd.com | @security-lead | PagerDuty |
| **DBA Lead** | dba@paverbd.com | @dba-lead | PagerDuty |
| **Backend Lead** | backend@paverbd.com | @backend-lead | PagerDuty |
| **DevOps Lead** | devops@paverbd.com | @devops-lead | PagerDuty |
| **CISO** | ciso@paverbd.com | @ciso | Always on-call |
