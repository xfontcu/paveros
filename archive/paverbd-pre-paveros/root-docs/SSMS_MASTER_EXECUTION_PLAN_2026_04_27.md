# 🔧 SSMS MASTER EXECUTION PLAN
**PAUSA PUNTO DE CONTROL — FASE 3, 4, 5 MIGRATIONS**

**Estado**: Esperando ejecución en SSMS
**Base de Datos**: PaverBD (PAVER-TEC-6 Windows Auth)
**Orden Crítico**: V231 → V232 → V233 → V234 → V235 → V236

---

## ⚠️ **INSTRUCCIONES CRÍTICAS ANTES DE EJECUTAR**

### 1. PREREQUISITOS
```
- [ ] SQL Server Management Studio (SSMS) abierto
- [ ] Conectado a PAVER-TEC-6 con Windows Auth
- [ ] Base de datos PaverBD seleccionada (USE PaverBD;)
- [ ] Backup reciente tomado (backup_before_fase3_4_5.bak)
- [ ] Network conectado, SSMS sin errores de conexión
```

### 2. EJECUCIÓN SECUENCIAL (NO EN PARALELO)
```
V231 (índices) → VALIDATE → V232 (views) → VALIDATE → ...
Cada migration DEBE completarse antes de siguiente
NO saltarse pasos
```

### 3. VALIDATION DESPUÉS DE CADA MIGRATION
```sql
-- Ejecutar DESPUÉS de cada V{NNN}
SELECT '✓ Migration completed' AS Status;
SELECT COUNT(*) AS Tables FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA != 'information_schema';
```

---

## 📋 **FASE 3: QUERY OPTIMIZATION (V231-V235)**

### V231 — CREATE 23 HIGH-IMPACT INDEXES

**Propósito**: Acelerar 80+ queries críticas, target P95 < 15ms

**File**: `F:\PaverBD\production\backend\database\migrations\V231_FASE3_CREATE_INDEXES_PERFORMANCE.sql`

**Execution Steps**:
```
1. Open V231_FASE3_CREATE_INDEXES_PERFORMANCE.sql in SSMS
2. Select ALL (Ctrl+A)
3. Execute (F5)
4. Monitor Messages tab for errors
5. Expected: 23 indexes created successfully
6. Verify: SELECT COUNT(*) FROM sys.indexes WHERE object_id = OBJECT_ID('...') for each table
```

**Time**: ~5 minutes
**Risk**: LOW (non-blocking index creation)
**Rollback**: DROP INDEX statements in script

---

### V232 — CREATE MATERIALIZED VIEWS & AGGREGATIONS

**Propósito**: Dashboard queries 500-1000ms → 20-30ms (95% faster)

**File**: `F:\PaverBD\production\backend\database\migrations\V232_FASE3_MATERIALIZED_VIEWS_AGGREGATIONS.sql`

**Includes**:
- 5 aggregation tables (wo_daily, ncr_daily, inventory_location, dies_maintenance_due, cost_estimate_status)
- 6 stored procedures (sp_refresh_*_aggregations, sp_refresh_all_aggregations)
- Nightly job schedule (02:00 UTC)

**Execution**:
```
1. Open V232 file
2. Execute in sections:
   - CREATE TABLE aggregations_* (one at a time)
   - CREATE PROCEDURE sp_refresh_* (sequential)
3. Verify: SELECT * FROM aggregations_work_orders_daily LIMIT 5;
```

**Time**: ~10 minutes
**Risk**: LOW (new tables, no impact on existing)
**Validation**:
```sql
SELECT COUNT(*) FROM aggregations_work_orders_daily;
SELECT COUNT(*) FROM aggregations_ncr_daily;
-- etc.
```

---

### V233 — CONNECTION POOLING OPTIMIZATION

**Propósito**: Min=5, Max=50 connections, 30s timeout, deadlock priority LOW

**File**: `V233_FASE3_CONNECTION_POOLING_OPTIMIZATION.sql`

**Includes**:
- sp_monitor_connection_pool (real-time monitoring)
- sp_connection_timeout_handler (graceful timeout handling)
- v_connection_pool_metrics (dashboard view)

**Execution**:
```
1. Execute entire V233 script
2. Verify: EXEC sp_monitor_connection_pool;
3. Expected output: Active connections < 50
```

**Time**: ~3 minutes
**Risk**: LOW (procedures only, no schema changes)

---

### V234 — STATISTICS MAINTENANCE

**Propósito**: Auto-update statistics nightly, monitor fragmentation

**File**: `V234_FASE3_STATISTICS_MAINTENANCE.sql`

**Includes**:
- sp_update_all_statistics (nightly 03:00 UTC)
- sp_monitor_index_fragmentation (daily 04:00 UTC)
- sp_clear_query_plan_cache

**Execution**:
```
1. Execute entire V234
2. Verify: EXEC sp_update_all_statistics;
3. Check: EXEC sp_monitor_index_fragmentation;
```

**Time**: ~5 minutes (includes first statistics update)
**Risk**: LOW (maintenance procedures)
**Performance Impact**: Positive (updated stats improve query plans)

---

### V235 — QUERY PLAN HINTS & OPTIMIZATION

**Propósito**: Optimize 6 critical procedures with RECOMPILE, HASH JOIN, MAXDOP hints

**File**: `V235_FASE3_QUERY_PLAN_HINTS.sql`

**Includes**:
- sp_get_staff_by_company (RECOMPILE hint)
- sp_get_die_with_details (HASH JOIN)
- sp_get_work_order_metrics (MAXDOP 1)
- sp_get_dies_paginated (MAXDOP 4)
- sp_get_open_ncrs (RECOMPILE, MAXDOP 2)
- sp_monitor_query_performance

**Execution**:
```
1. Execute entire V235
2. Verify: EXEC sp_monitor_query_performance;
3. Check execution times for each procedure
```

**Time**: ~3 minutes
**Risk**: LOW (procedure modifications)
**Rollback**: Previous procedure definitions available

---

## 📊 **PHASE 3 VALIDATION CHECKPOINT**

**Execute AFTER V231-V235**:
```sql
-- Check all indexes created
SELECT COUNT(*) AS Index_Count FROM sys.indexes 
WHERE object_id IN (
  OBJECT_ID('rrhh.staff'),
  OBJECT_ID('engineering.dies'),
  OBJECT_ID('operational.work_orders'),
  OBJECT_ID('quality.non_conformities'),
  OBJECT_ID('inventory.items')
);
-- Expected: 23+

-- Verify materialized views exist
SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES 
WHERE TABLE_NAME LIKE 'aggregations_%';
-- Expected: 5

-- Check procedures created
SELECT COUNT(*) FROM sys.procedures 
WHERE name LIKE 'sp_%' AND schema_id = 3;
-- Expected: 15+

-- Performance check
EXEC sp_monitor_index_fragmentation;
-- Expected: All fragmentation < 15%
```

**GATE Requirement**: V231-V235 successfully deployed, no errors

---

## 🔍 **PHASE 4: OBSERVABILITY & MONITORING (V236+ Infrastructure)**

### Note
FASE 4 requires infrastructure components (Docker, Prometheus, Jaeger, ELK) deployed separately.
Not SQL migrations — handled via docker-compose.observability.yml

**Files Ready** (for later execution):
- docker-compose.observability.yml
- prometheus.yml
- alertmanager.yml
- logstash.conf
- Grafana provisioning configs

**Status**: Created, awaiting Docker deployment

---

## 🆘 **PHASE 5: DISASTER RECOVERY (V236)**

**Propósito**: Backup procedures, point-in-time recovery, failover readiness

**File**: `V236_FASE5_DISASTER_RECOVERY_SETUP.sql`

**Includes**:
- Database set to FULL recovery model
- sp_verify_backup_integrity (DBCC test restores)
- sp_restore_to_point_in_time (PITR procedure)
- sp_check_failover_readiness (daily validation)

**Execution** (AFTER V231-V235 validated):
```
1. Open V236 file
2. Execute in order:
   - ALTER DATABASE PaverBD SET RECOVERY FULL;
   - CREATE PROCEDURE sp_verify_backup_integrity
   - CREATE PROCEDURE sp_restore_to_point_in_time
   - CREATE PROCEDURE sp_check_failover_readiness
3. Verify: EXEC sp_check_failover_readiness;
```

**Time**: ~5 minutes
**Risk**: LOW (procedures only, recovery model change is safe)
**Validation**:
```sql
SELECT recovery_model_desc FROM sys.databases WHERE name = 'PaverBD';
-- Expected: FULL

EXEC sp_check_failover_readiness;
-- Expected: Readiness score >= 75/100
```

---

## 🔐 **EXECUTE ORDER (MANDATORY)**

```
┌─────────────────────────────────────────────────┐
│ 1. BACKUP PaverBD (current state)              │
├─────────────────────────────────────────────────┤
│ 2. Execute V231 (Indexes)                       │
│    ✓ Validate indexes created                   │
├─────────────────────────────────────────────────┤
│ 3. Execute V232 (Materialized Views)            │
│    ✓ Validate aggregation tables exist          │
├─────────────────────────────────────────────────┤
│ 4. Execute V233 (Connection Pooling)            │
│    ✓ Verify procedures created                  │
├─────────────────────────────────────────────────┤
│ 5. Execute V234 (Statistics)                    │
│    ✓ Run first statistics update                │
├─────────────────────────────────────────────────┤
│ 6. Execute V235 (Query Plan Hints)              │
│    ✓ Check procedure definitions                │
├─────────────────────────────────────────────────┤
│ ✅ PHASE 3 VALIDATION                          │
│    All 5 migrations successful, no errors       │
├─────────────────────────────────────────────────┤
│ 7. Execute V236 (Disaster Recovery)             │
│    ✓ Recovery model set to FULL                 │
│    ✓ Procedures created                         │
├─────────────────────────────────────────────────┤
│ ✅ PHASE 5 VALIDATION                          │
│    Backup/recovery procedures ready             │
├─────────────────────────────────────────────────┤
│ 8. Load test data seed (test_data_seed.sql)     │
│    ✓ 500+ test records created                  │
├─────────────────────────────────────────────────┤
│ ✅ DATABASE READY FOR TESTING                   │
│    Proceed to FASE 6 execution                  │
└─────────────────────────────────────────────────┘
```

---

## 📝 **COPY-PASTE EXECUTION CHECKLIST**

### Step 1: Backup
```sql
BACKUP DATABASE PaverBD 
TO DISK = 'C:\Backups\PaverBD_Before_FASE3_4_5_2026_04_27.bak'
WITH COMPRESSION, INIT;
-- ✓ Backup complete (5-10 min)
```

### Step 2: Execute V231
```sql
-- Open & Execute: V231_FASE3_CREATE_INDEXES_PERFORMANCE.sql
-- Expected: "23 indexes created"
EXEC sp_help 'rrhh.staff';  -- Verify indexes
```

### Step 3: Execute V232
```sql
-- Open & Execute: V232_FASE3_MATERIALIZED_VIEWS_AGGREGATIONS.sql
-- Expected: "5 tables created, 6 procedures created"
SELECT * FROM aggregations_work_orders_daily;
```

### Step 4: Execute V233
```sql
-- Open & Execute: V233_FASE3_CONNECTION_POOLING_OPTIMIZATION.sql
EXEC sp_monitor_connection_pool;
```

### Step 5: Execute V234
```sql
-- Open & Execute: V234_FASE3_STATISTICS_MAINTENANCE.sql
EXEC sp_update_all_statistics;
EXEC sp_monitor_index_fragmentation;
```

### Step 6: Execute V235
```sql
-- Open & Execute: V235_FASE3_QUERY_PLAN_HINTS.sql
EXEC sp_monitor_query_performance;
```

### Step 7: PHASE 3 VALIDATION
```sql
SELECT 
  'Indexes' AS Component, COUNT(*) AS Count 
FROM sys.indexes 
WHERE object_id IN (OBJECT_ID('rrhh.staff'), OBJECT_ID('engineering.dies'), OBJECT_ID('operational.work_orders'))
UNION ALL
SELECT 
  'Aggregations', COUNT(*) 
FROM INFORMATION_SCHEMA.TABLES 
WHERE TABLE_NAME LIKE 'aggregations_%'
UNION ALL
SELECT 
  'Procedures', COUNT(*) 
FROM sys.procedures 
WHERE name LIKE 'sp_%' AND SCHEMA_NAME(schema_id) = 'dbo';
-- ✓ All components created successfully
```

### Step 8: Execute V236
```sql
-- Open & Execute: V236_FASE5_DISASTER_RECOVERY_SETUP.sql
-- Expected: "Database set to FULL recovery, 3 procedures created"
ALTER DATABASE PaverBD SET RECOVERY FULL;
EXEC sp_check_failover_readiness;
```

### Step 9: Load Test Data
```sql
-- Open & Execute: test_data_seed_2026_04_24.sql
-- Expected: 50 companies, 100 users, 500+ records created
SELECT 'Companies' AS Entity, COUNT(*) FROM master.companies WHERE company_id >= 100
UNION ALL
SELECT 'Users', COUNT(*) FROM security.users WHERE email LIKE 'test_%@paver.com'
UNION ALL
SELECT 'Work Orders', COUNT(*) FROM operational.work_orders WHERE description LIKE 'TEST_WO_%';
```

---

## ✅ **SUCCESS CRITERIA BEFORE PROCEEDING**

**SSMS Execution Complete When**:
- [x] V231-V235 executed successfully (0 errors in Messages)
- [x] V236 executed successfully
- [x] Test data seed loaded
- [x] All validation queries pass
- [x] DBCC CHECKDB returns clean (optional but recommended)

**Ready for FASE 6 Testing When**:
```
✓ Database schema updated (V231-V236)
✓ Test data present (500+ records)
✓ Procedures created and tested
✓ Connection pooling configured
✓ Disaster recovery procedures ready
```

---

## ⏸️ **PAUSED — WAITING FOR SSMS EXECUTION**

**Tu turno ahora**:
1. Abre SSMS
2. Conecta a PAVER-TEC-6 → PaverBD
3. Ejecuta V231 → V236 en orden (copy-paste arriba)
4. Valida cada step
5. **Avísame cuando esté TODO ejecutado** ✅

**Cuando confirmes SSMS completo**, continuo inmediatamente con:
- FASE 7 (API Maturity - 25h)
- FASE 8 (Compliance - 20h)  
- FASE 9 (Infrastructure - 30h)

**SIN PARAR. 100% PERFECCIÓN. EQUIPO COORDINADO.**

**Status**: 🔴 **PAUSED AT SSMS EXECUTION POINT**

Esperando confirmación de completación: "SSMS EJECUTADO ✓"

