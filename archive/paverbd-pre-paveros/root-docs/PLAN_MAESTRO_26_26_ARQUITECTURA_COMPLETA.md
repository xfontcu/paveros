# PLAN MAESTRO — ALCANZAR 26/26 (100%) ARQUITECTURA COMPLETA

**Estado**: EN EJECUCIÓN
**Objetivo**: 26/26 PASS (100%) en auditoría 11 Prompts
**Timeline**: 8-10 horas
**Fecha inicio**: 2026-04-19
**Responsable**: OPUS (Architecture)

---

## DIAGNÓSTICO DE FALLAS (10 items)

| PROMPT | Elemento | Estado | Solución |
|--------|----------|--------|----------|
| P1 | audit_ledger schema incorrecto | ❌ En maintenance, no audit | MIGRATION 213: Fix schema |
| P3 | Trazabilidad triggers incompleta | ❌ 2/5 triggers | MIGRATION 214: Add 3 triggers |
| P4 | dies_versions NO EXISTE | ❌ Missing | MIGRATION 215: Create temporal table |
| P5 | clone_die_version NO EXISTE | ❌ Missing | MIGRATION 216: Create procedure |
| P5 | ACID transaction pattern | ❌ Missing | MIGRATION 216: Add try-catch |
| P7 | compliance_fields missing | ❌ suppliers sin compliance | MIGRATION 217: Add fields |
| P8 | maintenance_schedule schema issue | ❌ Check exists | MIGRATION 218: Fix alias |
| P10 | calibration_results NO EXISTE | ❌ Missing | MIGRATION 219: Create table |
| P10 | equipment_traceability missing | ❌ Missing columns | MIGRATION 219: Add columns |
| (internal) | RLS gaps 3 endpoints | ⚠️ Python code | FIX 4: Manual edits |

---

## MIGRATIONS MAESTRAS (213-220)

### MIGRATION 213: Audit Ledger Schema Consolidation
**Objetivo**: Centralizar audit_ledger en schema `audit` (PROMPT 1)
**Tablas afectadas**: maintenance.audit_ledger → audit.audit_ledger
**Acciones**:
- Create table audit.audit_ledger (si no existe)
- Copy data from maintenance.audit_ledger
- Update all FKs pointing to old location
- Drop maintenance.audit_ledger
**Tiempo estimado**: 15 min

### MIGRATION 214: Trazabilidad Triggers Complete
**Objetivo**: Implementar 3 triggers de trazabilidad faltantes (PROMPT 3)
**Triggers nuevos**:
- trg_audit_machine_changes (engineering.machines)
- trg_audit_supplier_changes (master.suppliers)
- trg_audit_quality_changes (quality.non_conformities)
**Tiempo estimado**: 20 min

### MIGRATION 215: Dies Master-Versions Temporal Table
**Objetivo**: Crear engineering.dies_versions como temporal table (PROMPT 4)
**Acciones**:
- ALTER engineering.dies to temporal table
- Create dies_versions (history table)
- Create sys.time_zone_info join
**Tiempo estimado**: 25 min

### MIGRATION 216: Clone Die Atomic Procedure
**Objetivo**: Crear engineering.sp_clone_die_version con ACID (PROMPT 5)
**Procedure features**:
- BEGIN TRANSACTION
- TRY-CATCH block
- Atomic copy all related data
- ROLLBACK on error
- Generate new version ID
**Tiempo estimado**: 30 min

### MIGRATION 217: Suppliers Compliance Fields
**Objetivo**: Agregar compliance tracking a suppliers (PROMPT 7)
**Nuevos campos**:
- compliance_status VARCHAR (ACTIVE, SUSPENDED, BANNED)
- compliance_country_group VARCHAR (EU, NON_EU)
- audit_rating INT (0-100)
- audit_date DATETIME2
**Tiempo estimado**: 15 min

### MIGRATION 218: Maintenance Schedule View Fix
**Objetivo**: Consolidar maintenance_schedule views (PROMPT 8)
**Acciones**:
- Verify maintenance_schedules table exists
- Create view v_maintenance_schedule_active
- Add computed fields (days_until_due, overdue_flag)
**Tiempo estimado**: 15 min

### MIGRATION 219: Calibration Results Table & Traceability
**Objetivo**: Crear maintenance.calibration_results con trazabilidad (PROMPT 10)
**Tabla estructura**:
- Columns: id, equipment_id, calibration_date, next_due, result_status, technician_id
- FKs: equipment_id → maintenance.machines, technician_id → box00_adn.staff
- Columns: serial_number, certificate_number, traceability_path
**Tiempo estimado**: 25 min

### MIGRATION 220: Final Audit & Validation
**Objetivo**: Verificar integridad post-migrations
**Acciones**:
- Run DBCC CHECKDB
- Validate all 11 Prompts (26 points)
- Check for orphaned FKs
- Log migration completion
**Tiempo estimado**: 10 min

---

## TIMELINE EJECUCIÓN

```
T+0:00   Plan maestro creado (está aquí)
T+0:30   Migrations 213-219 creadas como SQL scripts
T+1:00   Ejecutar migrations 213 (audit schema)
T+1:15   Ejecutar migration 214 (trazabilidad triggers)
T+1:35   Ejecutar migration 215 (dies temporal)
T+2:00   Ejecutar migration 216 (clone procedure)
T+2:30   Ejecutar migration 217 (suppliers compliance)
T+2:45   Ejecutar migration 218 (schedule view)
T+3:10   Ejecutar migration 219 (calibration)
T+3:35   Ejecutar migration 220 (validation)
T+4:00   OPUS re-audit: 26/26?
T+4:30   SONNET re-audit: 5/5?
T+5:30   HAIKU adversidades: 8/8?
T+7:00   Consenso equipo 3/3
T+7:15   FASE 2 ACTIVADA
```

---

## CRITERIOS ÉXITO

**PASO**: Alcanzar 26/26 PASS + 5/5 PASS + 8/8 PASS
**FAIL**: Cualquier blocker en migrations → rollback + fix

---

## RIESGOS

1. **DDL Protection Trigger** — Puede bloquear ALTER TABLE
   - Mitigation: DISABLE TRIGGER trg_protect_critical_tables ON DATABASE
   
2. **Data Loss Risk** — Copy audit_ledger data
   - Mitigation: Backup first, verify row count before/after

3. **FK Cycles** — Si hay ciclos en referencias
   - Mitigation: NOCHECK CONSTRAINT temporalmente

---

## ARQUITECTURA POST-MIGRATIONS

```
AUDIT SCHEMA:
  ├─ audit_ledger (centralizado)
  ├─ audit_trail
  └─ ddl_audit_log

ENGINEERING:
  ├─ dies (temporal table)
  ├─ dies_versions (history)
  └─ sp_clone_die_version (ACID procedure)

MAINTENANCE:
  ├─ maintenance_schedules
  ├─ calibration_results (NEW)
  └─ him_interventions (immutable)

MASTER:
  └─ suppliers (con compliance fields)

QUALITY:
  ├─ non_conformities
  └─ stock_batches (QUARANTINE trigger)
```

---

**SIGUIENTE**: Crear 7 SQL scripts (MIGRATION 213-219)
