# 🚀 PLAN MAESTRO EJECUCIÓN PARALELA — OPCIÓN 1
**May 11, 2026 | 00:00-11:00 UTC**

---

## ⚡ MISIÓN CRÍTICA

Ejecutar **3 branches en paralelo**:
- **BRANCH A**: Distribución 47 emails (automática, 30 min)
- **BRANCH B**: SONNET implementa Gaps 1,2,3 (9 horas)
- **BRANCH C**: OPUS valida (1 hora final)

**Resultado**: BD 100% funcional (3 gaps críticos resueltos) + 47 expertos notificados

**Timeline**: 11 horas totales (paralelo) vs 20 horas (lineal)

---

## 📊 TIMELINE PARALELO

```
May 11, 2026 UTC

00:00 ┌─────────────────────────────────────────────────┐
      │ PRE-CHECKLIST (30 min)                          │
      │ - Verificar archivos                            │
      │ - Confirmar contactos                           │
      │ - Test SMTP                                     │
      └─────────────────────────────────────────────────┘
      │
00:30 ├─── INICIO PARALELO ───────────────────────────────┐
      │                                                   │
      │  BRANCH A: HAIKU (Distribución)                  │
      │  ┌─────────────────────────────────┐             │
      │  │ 00:30-01:00 UTC (30 min)        │             │
      │  │ Script: Enviar 47 emails BCC    │             │
      │  │ Output: DISTRIBUTION_LOG        │             │
      │  │ Target: 47/47 delivery (100%)   │             │
      │  └─────────────────────────────────┘             │
      │                                                   │
      │  BRANCH B: SONNET (Gaps SQL)                     │
      │  ┌─────────────────────────────────┐             │
      │  │ 01:00-05:00 UTC (4h)            │             │
      │  │ V270: Consolidate Departments   │             │
      │  │ Output: Migration complete      │             │
      │  ├─────────────────────────────────┤             │
      │  │ 05:00-07:00 UTC (2h)            │             │
      │  │ V271: RLS Operational Tables    │             │
      │  │ Output: 3 policies enabled      │             │
      │  ├─────────────────────────────────┤             │
      │  │ 07:00-10:00 UTC (3h)            │             │
      │  │ V272: RBAC Procedures           │             │
      │  │ Output: 4 SPs created + tested  │             │
      │  └─────────────────────────────────┘             │
      │                                                   │
      │  BRANCH C: OPUS (Validación)                     │
      │  ┌─────────────────────────────────┐             │
      │  │ 10:00-11:00 UTC (1h)            │             │
      │  │ Audit: V270, V271, V272         │             │
      │  │ Testing: RLS, RBAC, Deps        │             │
      │  │ Output: ✅ VALIDADO o 🔴 FALLO │             │
      │  └─────────────────────────────────┘             │
      │                                                   │
11:00 └───────── HITO: GAPS 1,2,3 COMPLETADOS ───────────┘
      
      Post-May 11:
11:30 │ Slack announcement: Status update
      │ Begin Gaps 4,5,6 (durante validación expertos)
      │ May 12-14: Validación paralela (47 expertos)
      │
14:00 │ May 15: Go-Live BD 100% PERFECTA
      └─────────────────────────────────────────────────
```

---

## 🔧 BRANCH A: DISTRIBUCIÓN (HAIKU ORQUESTACIÓN)

### Responsable: HAIKU
### Duración: 30 minutos (00:30-01:00 UTC)

#### Paso 1: PRE-DISTRIBUCIÓN (00:30 UTC)
```
[ ] Confirmar CHECKLIST_DISTRIBUCION_GO_NOGO.md = ✅ GO
[ ] Verificar EMAIL_DISTRIBUCION_47EXPERTOS.txt personalizado
[ ] Verificar EXPERT_ROSTER_47_ASSIGNMENTS.csv (47 filas)
[ ] Verificar SMTP configurado (smtp.paver.es:587)
[ ] Test email a xfontcuberta@paver.es (confirmar recepción <1min)
```

#### Paso 2: EJECUCIÓN DISTRIBUCIÓN (00:30-00:50 UTC)
```
Opción A — Bash Script (recomendado):
  $ bash distribuidor_47expertos.sh
  Input: EMAIL_DISTRIBUCION_47EXPERTOS.txt + EXPERT_ROSTER_47_ASSIGNMENTS.csv
  Output: DISTRIBUTION_LOG_20260511.txt (timestamp cada email)
  Duration: ~20 min (2s pausa entre emails × 47 = 94s + overhead)

Opción B — PowerShell Script:
  > .\distribuidor_47expertos.ps1
  (mismo output/duration)

Opción C — Manual (si scripts fallan):
  - Copiar email personalizado × 47
  - Enviar desde Outlook/Gmail BCC
  - Log manual en DISTRIBUTION_LOG_20260511.txt
  Duration: ~30 min manual
```

#### Paso 3: VERIFICACIÓN (00:50-01:00 UTC)
```
[ ] Revisar DISTRIBUTION_LOG_20260511.txt:
    - Total enviados: 47/47 ✅
    - Bounces: 0 ✅
    - Delivery rate: 100% ✅
[ ] Spot-check: 5 random expertos recibieron email
[ ] Crear Slack channel #paverbd-sign-off-47experts
[ ] Post first message: Timeline + contact info
```

#### Paso 4: CONFIRMACIÓN (01:00 UTC)
```
Email to: xfontcuberta@paver.es, hhamdan@paver.es
Subject: ✅ Distribution Complete — 47 Experts Notified

Distribution Summary:
  Total emails sent: 47/47
  Delivery rate: 100%
  Timestamp: 2026-05-11 00:30:45 UTC
  Log: F:\PaverBD\production\documentation\SIGN_OFF_FINAL\DISTRIBUTION_LOG_20260511.txt
  
Branch A Status: ✅ COMPLETE
Next: Gaps 1,2,3 implementación (01:00 UTC)
```

---

## 🗄️ BRANCH B: GAPS SQL (SONNET IMPLEMENTACIÓN)

### Responsable: SONNET
### Duración: 9 horas (01:00-10:00 UTC)
### Scripts: V270, V271, V272 (SSMS puro)

### GAP-1: Consolidate Departments (01:00-05:00 UTC, 4h)

```sql
FILE: F:\PaverBD\production\database\migrations\V270_GAP1_CONSOLIDATE_DEPARTMENTS.sql

STEPS:
1. Audit comparar (box00_adn.departments vs master.departments)
   - Row count comparison
   - Data difference analysis
   - FK references check
   
2. Consolidate data (box00_adn = maestro único)
   - INSERT INTO box00_adn.departments (missing records from master)
   - Verify no duplicates
   
3. Convert master.departments → VIEW
   - CREATE VIEW master.v_departments AS SELECT * FROM box00_adn.departments
   - Preserve FK references (update triggers if needed)
   
4. Validate
   - Query orphaned FKs (should be 0)
   - Count records (box00_adn.departments should be complete)
   - Test RLS filters
   
5. Rollback ready
   - DROP VIEW master.v_departments
   - RESTORE box00_adn.departments to backup

EXECUTION:
  Open SSMS → Connect to PAVER-TEC-6 / PaverBD
  Open V270_GAP1_CONSOLIDATE_DEPARTMENTS.sql
  Press F5 (Execute)
  Expected: ✅ Consolidation complete, 0 errors

VALIDATION OUTPUT:
  box00_adn.departments row count: [EXPECTED_COUNT]
  master.departments (now VIEW) references valid: ✅
  Orphaned FKs: 0 ✅
```

**Status at 05:00 UTC**: ✅ GAP-1 COMPLETE

---

### GAP-2: RLS Operational Tables (05:00-07:00 UTC, 2h)

```sql
FILE: F:\PaverBD\production\database\migrations\V271_GAP2_RLS_OPERATIONAL_TABLES.sql

STEPS:
1. Create RLS predicate function
   - dbo.fn_rls_company_filter (company_id param)
   - RETURNS TABLE with matching company_id rows
   
2. Create SECURITY POLICY for 3 tables:
   - maintenance.work_orders (RLS on company_id)
   - engineering.dies (RLS on company_id)
   - commercial.orders (RLS on company_id)
   
3. ADD FILTER PREDICATE to each policy
   - WHERE company_id = dbo.fn_rls_company_filter()
   
4. ENABLE RLS on all 3 tables
   - ALTER TABLE ... ENABLE RLS POLICY
   
5. Test RLS filters
   - Query AS different company context
   - Verify no cross-company data visible
   
6. Rollback ready
   - DISABLE RLS POLICY on 3 tables
   - DROP SECURITY POLICY (3x)
   - DROP FUNCTION dbo.fn_rls_company_filter

EXECUTION:
  Execute V271_GAP2_RLS_OPERATIONAL_TABLES.sql
  Expected: ✅ 3 policies enabled, 0 errors

VALIDATION OUTPUT:
  RLS enabled on maintenance.work_orders: ✅
  RLS enabled on engineering.dies: ✅
  RLS enabled on commercial.orders: ✅
  Cross-company data leakage: 0 ✅
```

**Status at 07:00 UTC**: ✅ GAP-2 COMPLETE

---

### GAP-3: RBAC Procedures (07:00-10:00 UTC, 3h)

```sql
FILE: F:\PaverBD\production\database\migrations\V272_GAP3_RBAC_PROCEDURES.sql

STEPS:
1. CREATE sp_assign_user_to_company_role
   - Input: user_id, company_id, role_id
   - Action: INSERT INTO dome_iam.user_roles (if not exists)
   - Output: Result message (success/error)
   
2. CREATE sp_get_user_effective_permissions
   - Input: user_id, company_id
   - Action: JOIN user_roles → role_permissions
   - Output: TABLE of effective permissions
   
3. CREATE sp_check_resource_permission
   - Input: user_id, resource_id, action
   - Action: Validate contra permissions (READ/WRITE/DELETE)
   - Output: BIT (1=allowed, 0=denied)
   
4. CREATE sp_list_company_roles
   - Input: company_id
   - Action: List all roles available
   - Output: TABLE with role names + descriptions
   
5. Test each SP
   - sp_assign_user_to_company_role: Insert test role assignment
   - sp_get_user_effective_permissions: Query test user perms
   - sp_check_resource_permission: Validate read/write perms
   - sp_list_company_roles: List available roles
   
6. Rollback ready
   - DROP PROCEDURE × 4

EXECUTION:
  Execute V272_GAP3_RBAC_PROCEDURES.sql
  Expected: ✅ 4 SPs created + tested, 0 errors

VALIDATION OUTPUT:
  sp_assign_user_to_company_role created: ✅
  sp_get_user_effective_permissions created: ✅
  sp_check_resource_permission created: ✅
  sp_list_company_roles created: ✅
  All SPs tested: ✅
```

**Status at 10:00 UTC**: ✅ GAP-3 COMPLETE

---

## ✔️ BRANCH C: VALIDACIÓN (OPUS AUDITORÍA)

### Responsable: OPUS
### Duración: 1 hora (10:00-11:00 UTC)
### Método: SSMS queries + auditoría exhaustiva

### Validación Estructura (10:00-10:20 UTC)

```sql
-- V270: Departamentos consolidados
SELECT COUNT(*) FROM box00_adn.departments;  -- Expected: X
SELECT COUNT(*) FROM master.v_departments;   -- Expected: X (same)
SELECT OBJECT_TYPE FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME='departments';
-- Expected: VIEW

-- V271: RLS policies activas
SELECT NAME FROM sys.security_policies WHERE NAME LIKE '%company%';
-- Expected: 3 policies (work_orders, dies, orders)

-- V272: SPs creadas
SELECT OBJECT_NAME(OBJECT_ID) FROM sys.objects WHERE TYPE='P' AND NAME LIKE 'sp_%rbac%';
-- Expected: 4 SPs (assign_user, get_permissions, check_permission, list_roles)
```

### Validación Funcional (10:20-10:45 UTC)

```sql
-- GAP-1: FK integrity después consolidación
SELECT COUNT(*) FROM [schema].table WHERE department_id IS NOT NULL
  AND department_id NOT IN (SELECT id FROM box00_adn.departments);
-- Expected: 0 (zero orphans)

-- GAP-2: RLS filtrado por empresa
EXECUTE sp_set_context_info @user_company_id = '10';  -- Grupo Paver
SELECT COUNT(*) FROM maintenance.work_orders;  -- X records
EXECUTE sp_set_context_info @user_company_id = '20';  -- Paver
SELECT COUNT(*) FROM maintenance.work_orders;  -- Y records (different)
-- Expected: X ≠ Y (RLS filtering working)

-- GAP-3: RBAC SPs funcionales
EXEC sp_assign_user_to_company_role @user_id='test-user', @company_id='10', @role_id='admin';
EXEC sp_get_user_effective_permissions @user_id='test-user', @company_id='10';
EXEC sp_check_resource_permission @user_id='test-user', @resource_id='wo-001', @action='READ';
EXEC sp_list_company_roles @company_id='10';
-- Expected: All SPs return result sets without error
```

### Validación Final (10:45-11:00 UTC)

```
[ ] All 3 gaps migrated without error
[ ] FK integrity verified (0 orphans)
[ ] RLS filtering verified (company isolation)
[ ] RBAC SPs functional (all 4 tested)
[ ] No data loss detected
[ ] Performance baseline maintained (<5ms RLS latency)
[ ] Rollback procedures documented and tested

Status: ✅ VALIDATED or 🔴 BLOCKER
```

**Status at 11:00 UTC**: ✅ GAPS 1,2,3 VALIDATED

---

## 📋 CHECKPOINTS & ESCALATION

### Checkpoint Crítico (01:00 UTC)
```
¿Distribución completada (47/47)?
  [ ] YES → Continuar SONNET (Gaps)
  [ ] NO → Escalate HAIKU (re-envío manual o troubleshooting)
    Contact: hhamdan@paver.es (emergencia)
```

### Checkpoint Crítico (05:00 UTC)
```
¿GAP-1 completado sin errores?
  [ ] YES → Continuar V271 (RLS)
  [ ] NO → Ejecutar rollback V270, investigar, re-intentar
    Error: [LOG SONNET ERROR]
    Contact: xfontcuberta@paver.es + on-call
```

### Checkpoint Crítico (07:00 UTC)
```
¿GAP-2 completado sin errores?
  [ ] YES → Continuar V272 (RBAC)
  [ ] NO → Ejecutar rollback V271, investigar, re-intentar
    Error: [LOG SONNET ERROR]
    Contact: xfontcuberta@paver.es + on-call
```

### Checkpoint Final (11:00 UTC)
```
¿OPUS validación = ✅ PASS?
  [ ] YES → GAPS 1,2,3 COMPLETE ✅ Proceder con Gaps 4,5,6
  [ ] NO → Investigar failures, ejecutar rollbacks necesarios
    Blocker: [LIST ISSUES]
    Contact: PM + Tech Lead + On-Call (emergency)
```

---

## 🚨 ESCALATION PROTOCOL

**Si cualquier branch FALLA**:

1. **INMEDIATAMENTE**:
   - Pausar otros branches (coordinar vía Slack)
   - Documentar error exacto (timestamp, SQL, message)
   
2. **DENTRO DE 5 MIN**:
   - Contactar PM (xfontcuberta@paver.es) + call
   - Ejecutar rollback relevante
   
3. **DENTRO DE 15 MIN**:
   - Investigar root cause
   - Decidir: fix now OR postpone Gap to May 12
   
4. **WITHIN 30 MIN**:
   - Comunicar status a 47 expertos (Slack announcement)
   - Actualizar timeline si es necesario

---

## ✅ SUCCESS CRITERIA (11:00 UTC)

```
BRANCH A (Distribución):
  ✅ 47/47 emails enviados
  ✅ 100% delivery rate
  ✅ DISTRIBUTION_LOG completado
  ✅ Slack channel #paverbd-sign-off-47experts creado

BRANCH B (Gaps SQL):
  ✅ V270 ejecutado (Departments consolidado)
  ✅ V271 ejecutado (RLS habilitado)
  ✅ V272 ejecutado (RBAC SPs creadas)
  ✅ 0 errores SQL

BRANCH C (Validación):
  ✅ FK integrity (0 orphans)
  ✅ RLS filtering (company isolation verified)
  ✅ RBAC SPs (all 4 functional)
  ✅ Performance (baseline maintained)

GLOBAL:
  ✅ BD 70% → 100% funcional
  ✅ 47 expertos notificados
  ✅ Timeline May 15 confirmado
  ✅ Go-Live autorizado
```

---

## 🎯 PRÓXIMOS PASOS (May 11, 11:00 UTC)

1. **Comunicación** (11:00-11:30 UTC)
   - Email a PM/Tech Lead: "Gaps 1,2,3 COMPLETE ✅"
   - Slack announcement: "Gaps 1,2,3 COMPLETE, Gaps 4,5,6 in progress"
   - Confirm: 47/47 expertos confirmaron recepción

2. **Gaps 4,5,6** (May 12-14)
   - Implementar durante validación expertos
   - Testing paralelo

3. **Go-Live** (May 15)
   - BD 100% funcional
   - 47/47 sign-offs
   - Deployment 14:00 UTC

---

**PLAN**: 🟢 **LISTO PARA EJECUCIÓN May 11, 00:00 UTC**

**Esperado**: ✅ BD 100% perfecta sin parar