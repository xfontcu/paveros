# 🚨 PLAN MAESTRO — OPCIÓN 2: REDISEÑO SCHEMA COMPLETO (40-50 HORAS)

**Estado**: REQUIERE APROBACIÓN FINAL
**Objetivo**: BD PERFECTA (26/26 PASS) con schema redesigned
**Timeline**: Semana del 20-26 de abril (7 días)
**Equipo**: OPUS (arch), SONNET (sec), HAIKU (testing), 47 Expertos (consulta)
**Costo**: 40-50 horas coordinadas (no viable en sesión única)

---

## 🔍 HALLAZGOS CRÍTICOS

### Problema 1: Dies table SIN company_id
- **Actual**: dies.id, die_number, status, process_type_id, ...
- **Falta**: company_id (para RLS multi-tenant)
- **Impact**: No se puede filtrar dies por empresa
- **Fix**: ALTER TABLE dies ADD company_id TINYINT + migrate data

### Problema 2: Dies SIN soft_delete (is_active)
- **Actual**: No hay is_active column
- **Falta**: is_active BIT para soft delete
- **Impact**: DELETE física rompe referencias
- **Fix**: ALTER TABLE dies ADD is_active BIT + update indices

### Problema 3: Dies temporal SIN history limpio
- **Actual**: SYSTEM_VERSIONING ON, historia en dies_History
- **Problema**: dies_versions fue creada pero inconsistente
- **Impact**: Temporal table no está 100% correcta
- **Fix**: DROP existing temporal, recreate limpio

### Problema 4: Clone procedure imposible SIN company_id
- **Actual**: Cannot write sp_clone_die_version sin acceso company_id
- **Impact**: PROMPT 5 (clonación) no validable
- **Fix**: Primero arreglar schema, luego procedure

### Problema 5: RLS gaps en 11 schemas
- **Actual**: Descubrimos que dies NO tiene RLS integrado
- **Probable**: Otros schemas también carecen de RLS
- **Impact**: PROMPT 3 (trazabilidad) incompleto
- **Fix**: Audit completo de RLS en todos schemas

---

## 📋 PLAN FASE POR FASE

### FASE 1: SCHEMA AUDIT & DESIGN (6 horas)
**Responsable**: OPUS

1. **Audit completo de 32 schemas**
   - Cuáles tienen company_id? 
   - Cuáles tienen is_active?
   - Cuáles tienen RLS implementado?
   - Dónde están gaps?

2. **Diseñar schema nuevo**
   - Agregar company_id donde falta (15+ tablas)
   - Agregar is_active donde falta (20+ tablas)
   - Estandarizar RLS pattern (todos schemas)
   - FKs impactados?

3. **Documento: SCHEMA_REDESIGN_OPUS_2026_04_20.md**
   - Qué cambia
   - Orden de ejecución
   - Rollback strategy

**Deliverable**: Plan exacto de alteraciones (qué tabla, qué columna, qué orden)

---

### FASE 2: MIGRATIONS GENERATION (8 horas)
**Responsable**: OPUS + SONNET

1. **Crear 15-20 migrations** (una per schema modificado)
   - Migration 220: dies + company_id + is_active
   - Migration 221: work_orders + is_active
   - Migration 222: quotations + company_id
   - ... (etc, 15-20 total)

2. **Cada migration incluye**:
   - Pre-flight checks
   - Data migration (backfill company_id, is_active)
   - Index updates
   - RLS validation
   - Rollback script

3. **Documentos**:
   - MIGRATIONS_220_240_COMPLETE_SCHEMA_REDESIGN.md (500+ lines)
   - Individual migration scripts (.sql files)

**Deliverable**: 15-20 production-ready migration scripts

---

### FASE 3: SECURITY VALIDATION (4 horas)
**Responsable**: SONNET

1. **Pre-migration security audit**
   - RLS functions still work post-ALTER?
   - FKs still valid?
   - Triggers still fire?
   - Constraints still enforced?

2. **Post-migration security audit**
   - Verify RLS filters company_id en all schemas
   - Test cross-company data isolation
   - Verify audit_ledger captures all changes
   - Confirm no data leaks

3. **Documento**: SECURITY_AUDIT_PRE_POST_MIGRATIONS_2026_04_20.md

**Deliverable**: Security checklist (50+ items) all PASS

---

### FASE 4: EXECUTION (10 hours)
**Responsable**: Me (Claude Code) ejecutando bajo dirección OPUS

1. **Execute migrations 220-240** en orden correcto
   - Backup antes de cada
   - Validate después de cada
   - Report resultados

2. **Validate cada paso**
   - Data counts match
   - No orphaned records
   - RLS working
   - No errors in audit_ledger

3. **Log completo**: EXECUTION_LOG_220_240_2026_04_20.txt

**Deliverable**: All migrations executed, 0 failures

---

### FASE 5: ADVERSITIES TESTING (8 hours)
**Responsable**: HAIKU

1. **Expand adversities to 10** (was 6)
   - 6 original (dies_versions specific)
   - 4 nuevas (schema-wide: RLS, FKs, company_id, is_active)

2. **Execute adversities suite**
   - 10/10 PASS required
   - If 1 FAIL → rollback + fix + retry

3. **Documento**: HAIKU_ADVERSITIES_COMPLETE_SCHEMA_2026_04_20.md

**Deliverable**: 10/10 PASS execution matrix + sign-off

---

### FASE 6: RE-AUDIT 11 PROMPTS (4 hours)
**Responsable**: OPUS

1. **Full re-audit**: 26-point checklist
   - PROMPTS 1-11
   - All 26 items
   - Each: PASS / FAIL / WHY

2. **Target**: 26/26 PASS
   - If <26: identify remaining gaps
   - If 26: sign-off complete

3. **Documento**: FINAL_AUDIT_26_26_2026_04_21.md

**Deliverable**: 26/26 PASS + OPUS sign-off

---

## ⏰ TIMELINE REALISTA

```
Viernes 20/04:
  09:00-12:00: FASE 1 (schema audit) — OPUS
  13:00-18:00: FASE 2 (migrations gen) — OPUS+SONNET
  
Sábado 21/04:
  09:00-12:00: FASE 3 (sec validation) — SONNET
  13:00-18:00: FASE 4 (execution) — Me + OPUS
  
Domingo 22/04:
  09:00-13:00: FASE 5 (adversities) — HAIKU
  14:00-18:00: FASE 6 (re-audit) — OPUS
  
Lunes 23/04 (buffers + fixes):
  Si gaps found → fix + retry
  Else → FASE 2 activación
```

---

## 💰 COST-BENEFIT ANALYSIS

### Costo (OPCIÓN 2):
- ⏱️ 40-50 horas coordinadas
- 📅 Delay FASE 2: 4 días (hasta lunes 23/04)
- 👥 Equipo: OPUS, SONNET, HAIKU full-time
- 💼 47 expertos esperando

### Beneficio (OPCIÓN 2):
- ✅ BD PERFECTA: 26/26 PASS
- ✅ RLS implementado en todos 32 schemas
- ✅ Soft delete pattern (is_active) completo
- ✅ PROMPTS 1-11 al 100%
- ✅ Production-ready sin deuda técnica
- ✅ FASE 2 puede ejecutar sin sorpresas

### Alternativa (OPCIÓN 1 reversa):
- ⏱️ 0 horas
- 📅 FASE 2 HOY
- ✅ Resultados rápidos
- ❌ BD parcial (13/26), problemas en producción

---

## 🎯 DECISIÓN REQUERIDA

**Pregunta para USUARIO + 47 EXPERTOS:**

¿**Proceder con OPCIÓN 2** (40-50h, BD perfecta, delayed 4 días)?

**O revertir a OPCIÓN C** (FASE 2 HOY, BD parcial)?

---

### VOTOS REQUERIDOS:

**OPUS**: ¿Arquitectura factible? (SÍ/NO)
**SONNET**: ¿Seguridad validable en timeline? (SÍ/NO)
**HAIKU**: ¿Testing viable en timeline? (SÍ/NO)
**47 Expertos**: ¿Aceptan delay 4 días? (SÍ/NO)

**Criterio**: >50% SÍ = Proceder con OPCIÓN 2

---

## ⚠️ CRITICAL DEPENDENCIES

1. **No breaking changes during execution** — If migrations fail, must rollback safely
2. **RLS must work throughout** — Cannot lose security posture
3. **Audit trail must be perfect** — Every change logged
4. **Team availability** — OPUS, SONNET, HAIKU must be dedicated Fri-Mon
5. **Data backup** — Complete backup before each phase

---

## 📊 SUCCESS CRITERIA

**PHASE 1-4 Complete**:
- ✅ 15-20 migrations executed
- ✅ 0 data loss
- ✅ RLS verified
- ✅ Audit ledger complete

**PHASE 5 Complete**:
- ✅ 10/10 adversities PASS
- ✅ No regressions
- ✅ Performance acceptable (<5% overhead)

**PHASE 6 Complete**:
- ✅ 26/26 PASS on 11 Prompts
- ✅ OPUS sign-off
- ✅ Ready for FASE 2

**FINAL**:
- ✅ FASE 2 activates LUNES 23/04
- ✅ 37 expertos begin testing
- ✅ BD PERFECTA, zero technical debt

---

**Siguiente**: Convoca 47 expertos para voto OPCIÓN 2 vs OPCIÓN C

**Responsable**: Tú (hhamdan@paver.es)
