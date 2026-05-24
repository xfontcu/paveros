# FORENSE-3 — TRIGGERS + RLS + AUDIT LEDGER (Auditoría mitocondrial)

**Fecha:** 2026-05-24
**BD:** `PaverBD` (SQL Server 2022 Developer 16.0.1180.1, Windows auth)
**Alcance:** 28 ataques sobre 2047 triggers, 398 security predicates, 5 audit_ledger
**Severidad:** P0 (crítico) → P3 (cosmético)
**Concilio:** firma pendiente

---

## Resumen ejecutivo

- **2047 triggers** sobre 842 tablas (2.43 por tabla — agresivo).
- **398 RLS predicates** activos, **100 % FILTER, 0 BLOCK** → leak a través de INSERT/UPDATE sin verificación de pertenencia.
- **6 funciones RLS** todas `WITH SCHEMABINDING` (correcto).
- **5 audit_ledger** divergentes (audit/compliance/dbo/maintenance/maintenance.audit_ledger_archive); solo `dbo.audit_ledger` implementa cadena de hash real (`previous_hash`+`current_hash`); `maintenance.audit_ledger` solo `integrity_hash` autoreferente (NO es chain).
- **5550516 filas** en `dbo.audit_ledger`, 0 % `current_hash` NULL → integridad chain OK.
- **Service Broker DESACTIVADO** (`is_broker_enabled=0`) pese a 633 triggers que invocan `nexus.sp_notify_event_bus` cuando broker está activo. Toda la observabilidad AI-Pipeline depende de un flag que está apagado.
- **9 hallazgos P0**, **7 P1**, **6 P2**, **3 P3**.

---

## TRIGGERS

### H-T01 [P0] 1380 triggers UPDATE sin `UPDATE()` / `COLUMNS_UPDATED()` — invocaciones ciegas

**Detección:**
```sql
SELECT COUNT(*) FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
JOIN sys.trigger_events te ON t.object_id=te.object_id
WHERE t.is_ms_shipped=0 AND te.type_desc='UPDATE'
  AND m.definition NOT LIKE '%UPDATE(%'
  AND m.definition NOT LIKE '%COLUMNS_UPDATED%'
  AND m.definition NOT LIKE '%IF UPDATE%';
-- 1380 triggers
```

**Impacto:** cada UPDATE de cualquier columna ejecuta lógica completa (recalcular hash, propagar a audit_ledger, validar reglas). Con 2.43 trg/tabla y 1380 sin guarda, una UPDATE típica recorre 3-5 triggers innecesariamente. Confirma `feedback_pool_watchdog` (ADR-011) y explica latencias p95.

---

### H-T02 [P0] 372 triggers sin `SET NOCOUNT ON` — rowcount messages al cliente

**Detección:**
```sql
SELECT COUNT(*) FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE t.is_ms_shipped=0 AND m.definition NOT LIKE '%SET NOCOUNT ON%';
-- 372 triggers
```

**Impacto:** envío de "N filas afectadas" del trigger al cliente ORM/pyodbc → bug clásico de "expected rowcount 1 got 4" en `INSERT INTO X RETURNING`. Probable causa de algunos N+1 latentes en `event_worker.py`.

---

### H-T03 [P0] **2044 triggers sin `SET XACT_ABORT ON`** — 99.85 %

**Detección:**
```sql
SELECT COUNT(*) FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE t.is_ms_shipped=0 AND m.definition NOT LIKE '%XACT_ABORT%';
-- 2044 triggers
```

**Impacto:** sin `XACT_ABORT ON`, errores no fatales en trigger NO revierten la transacción del caller. Combinado con 62 triggers que llaman `ROLLBACK` (H-T10), tx envolventes pueden quedar `XACT_STATE() = -1` (uncommittable) sin que el código lo detecte. Posible causa raíz de `pool_watchdog` ADR-011 (threads zombie con conn checked-out).

---

### H-T04 [P0] 8 triggers multirow-unsafe (`SELECT @var = col FROM inserted`)

**Detección:**
```sql
SELECT s.name+'.'+t.name FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE m.definition LIKE '%SELECT @%FROM inserted%' AND m.definition NOT LIKE '%TOP%';
```

**Lista (8):**
1. `rrhh.TR_iluo_qual_auto_badge` — CURSOR + multirow asume 1 row inicial al cargar `@badge_id`.
2. `rrhh.TR_pgo_recognition_badge`.
3. `commercial.TR_project_status_dispatch` — `SELECT @id = i.id, @new_status = i.status FROM inserted i JOIN deleted d`. Si batch UPDATE afecta 5 proyectos, solo 1 dispara `sp_dispatch_project_tasks` y solo 1 milestone actualiza.
4. `ai.TR_proposal_update_knowledge` — `SELECT @model = i.generated_by_model, @domain = i.proposal_domain, @new_status = i.status FROM inserted i` sin GROUP BY; bulk-update borra contadores.
5. `engineering.tr_validate_engineer_signature_required`.
6. `maintenance.trg_block_rejected_die_assignment_validate`.
7. `maintenance.trg_block_work_order_without_approved_drawing`.
8. `maintenance.trg_require_engineer_signature_on_work_order`.

**Impacto:** silenciosa pérdida de validaciones en UPDATE masivo (Sage import, refresh i18n, big-bang migraciones futuras). Viola ADR-014 optimistic locking en su espíritu.

---

### H-T05 [P1] 13 triggers con CURSOR — anti-patrón

**Detección:**
```sql
SELECT s.name+'.'+t.name FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE m.definition LIKE '%DECLARE%CURSOR%' OR m.definition LIKE '%FOR CURSOR%';
```

**Lista:**
- `engineering.TR_products_object_index`, `master.TR_machines_object_index`, `box00_adn.TR_staff_object_index`, `engineering.TR_dies_object_index`, `maintenance.TR_mfg_orders_object_index`, `maintenance.TR_work_orders_object_index` — alimentan `nexus.object_index` con CURSOR fila a fila. Bulk INSERT en `engineering.dies` (3455 bodies M-2395 via VISI) → 3455 iteraciones cursor.
- `rrhh.TR_iluo_qual_auto_badge` (también en H-T04).
- `box00_adn.tr_company_auto_cupulas`.
- `rrhh.tr_empleados_auto_numero`.
- `production.TR_production_order_gates`.
- `production.TR_readiness_check_notify`.
- `nexus.TR_wf_steps_no_cycle`.
- `production.trg_oms_iluo_check`, `production.trg_oms_block_machine_acr_pending`.

**Impacto:** O(n²) en bulk; bloqueante pipeline VISI (3455 bodies × cursor → minutos).

---

### H-T06 [P1] 20 tablas con MEZCLA INSTEAD OF + AFTER triggers — orden ambiguo

**Detección:**
```sql
SELECT OBJECT_SCHEMA_NAME(parent_id)+'.'+OBJECT_NAME(parent_id)
FROM sys.triggers WHERE is_ms_shipped=0
GROUP BY parent_id
HAVING SUM(CASE WHEN is_instead_of_trigger=1 THEN 1 ELSE 0 END)>0
   AND SUM(CASE WHEN is_instead_of_trigger=0 THEN 1 ELSE 0 END)>0;
```

**Lista crítica:**
- `maintenance.audit_ledger` — 2 INSTEAD OF + 4 AFTER (incluye `TR_audit_no_delete` INSTEAD OF DELETE + `tr_audit_ledger_audit` AFTER DELETE).
- `maintenance.work_orders` — 1 INSTEAD OF + 3 AFTER.
- `maintenance.manufacturing_orders` — 1 INSTEAD OF + 7 AFTER.
- `engineering.component_instances` — 1 INSTEAD OF + 9 AFTER.
- `nexus.event_bus` — 2 INSTEAD OF + 4 AFTER.
- `nexus.workflow_approvals` — 2 INSTEAD OF + 3 AFTER.
- `maintenance.stock_movements` — 2 INSTEAD OF + 4 AFTER.
- `maintenance.component_lifecycle_log` — 2 INSTEAD OF + 4 AFTER.
- `dome_core.cupula_audit_log` — 2 INSTEAD OF + 3 AFTER.

**Impacto:** SQL Server ejecuta INSTEAD OF en lugar del DML, pero después los AFTER aún se disparan si el INSTEAD OF hace re-INSERT/UPDATE. Comportamiento documentado pero contraintuitivo; cualquier refactor de uno rompe los otros.

---

### H-T07 [P1] 1352 triggers >500 chars SIN TRY/CATCH ni THROW

**Detección:**
```sql
SELECT COUNT(*) FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE m.definition NOT LIKE '%BEGIN TRY%'
  AND m.definition NOT LIKE '%THROW%'
  AND m.definition NOT LIKE '%RAISERROR%'
  AND LEN(m.definition)>500;
```

**Impacto:** errores transitorios (deadlock 1205, timeout) no se loguean en `ai.events`/`audit_ledger`; el caller los recibe crudos.

---

### H-T08 [P1] 62 triggers que invocan `ROLLBACK TRANSACTION` — rompen tx envolventes

**Detección:**
```sql
SELECT s.name+'.'+t.name FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE m.definition LIKE '%ROLLBACK%';
-- 62 triggers
```

**Top patrón problemático:**
- `production.trg_oms_iluo_check` — RAISERROR + ROLLBACK. Si el caller estaba en `BEGIN TRAN` para 5 operaciones, todas se pierden.
- `engineering.TR_dies_immutable_die_number`, `engineering.TR_instances_immutable_barcode`, `quality.TR_dimreport_status_guard`, etc.

**Anti-pattern:** desde SQL Server 2016+, preferir `THROW 50000, 'msg', 1;` (la tx muere si caller no maneja `XACT_ABORT`). El uso de `ROLLBACK` explícito sin `;THROW` rompe stacks `pyodbc` (deja conn en estado `INTRANS=0` pero sin error visible → contribuye a leaks ADR-011).

---

### H-T09 [P0] 13 triggers usan `SESSION_CONTEXT` SIN fallback `ISNULL/COALESCE`

**Detección:**
```sql
SELECT s.name+'.'+t.name FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE m.definition LIKE '%SESSION_CONTEXT%'
  AND m.definition NOT LIKE '%ISNULL(SESSION_CONTEXT%'
  AND m.definition NOT LIKE '%COALESCE(SESSION_CONTEXT%';
```

**Lista crítica:**
1. `production.trg_prod_orders_material_gate`
2. `maintenance.trg_mfg_orders_material_gate`
3. `compliance.tr_rls_session_context_audit`
4. `compliance.trg_audit_compliance_rls_session_context`
5. `compliance.TR_rls_session_context_modified_at`
6. `dbo.TR_rls_session_context_modified_at`
7. `dome_iam.tr_biometric_credentials_audit`
8. `dbo.tr_biometric_audit_log_audit`
9. `dbo.tr_rls_session_context_audit`
10. `materials.trg_mlc_descuenta_stock`
11. `production.trg_oms_snapshot_rate`
12. `dbo.trg_audit_dbo_rls_session_context`
13. `master.trg_machines_rate_history`

**Impacto:** si la conexión no setea `SESSION_CONTEXT(N'user_id')` (e.g. job de SQL Agent, conexión sysadmin externa, herramienta de Power BI), `CAST(NULL AS UNIQUEIDENTIFIER)` → INSERT con `performed_by=NULL` → falla CHECK o queda registro huérfano. **El propio `production.trg_oms_iluo_check` que es el ejemplo dorado SÍ usa `ISNULL(...,'00000000-0000-0000-0000-000000000000')`** — pero estos 13 NO.

---

### H-T10 [P2] 5 triggers gigantes (>5000 chars)

```
production.trg_oms_iluo_check                       6953
production.trg_oms_iluo_check_update                6250
production.trg_oms_block_machine_acr_pending        6035
engineering.TR_component_instances_paveros_audit    5212
quality.TR_certificates_paveros_audit               5160
```

**Impacto:** mantenibilidad. `trg_oms_iluo_check` mezcla bypass logic, audit insert, RAISERROR — debería ser sproc.

---

### H-T11 [P2] 631 triggers con `uses_quoted_identifier = 0`

**Detección:**
```sql
SELECT COUNT(*) FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE m.uses_quoted_identifier=0;
-- 631 triggers (31 % del total)
```

**Impacto:** `QUOTED_IDENTIFIER OFF` rompe índices filtrados, índices sobre columnas computadas e indexed views; bloqueante para futuros `WITH SCHEMABINDING`. Legacy de migraciones antiguas (probablemente V001-V100).

---

### H-T12 [P3] 1 DDL trigger `tr_dome_sentry_auto_register` activo

Registra en `dome_sentry.object_registry` cada `CREATE TABLE/PROC/VIEW/FUNC/TRIGGER`. **OK** — guarda `expected_hash` vía SHA2_256. Captura el evento correcto. Único riesgo: si `dome_sentry.object_registry` cae (FK roto), TODO CREATE futuro falla. Verificar tabla protegida en backup.

---

### H-T13 [P3] 0 triggers DISABLED

**Detección:** `SELECT * FROM sys.triggers WHERE is_disabled=1` → 0 filas. Limpio.

---

### H-T14 [P2] @@IDENTITY / SCOPE_IDENTITY

**Detección:** 0 triggers usan `@@IDENTITY` o `SCOPE_IDENTITY()`. **OK** — el patrón es `INSERT ... OUTPUT inserted.id`.

---

### H-T15 [P0] Cadenas de triggers > profundidad 3 — **633 triggers escriben en `audit_ledger`**

**Detección:**
```sql
SELECT COUNT(*) FROM sys.triggers t
JOIN sys.sql_modules m ON t.object_id=m.object_id
WHERE m.definition LIKE '%INSERT%audit_ledger%';
-- 633
```

Cada UPDATE en una tabla auditada → trigger AFTER UPDATE → INSERT en `audit_ledger` → `TR_audit_hash_on_insert` (UPDATE de la misma fila) → `TR_audit_ledger_modified_at` → `tr_audit_ledger_hash_chain`. Profundidad efectiva ≈ 5. Combinado con `RECURSIVE_TRIGGERS=OFF` (verificado), las cadenas NO recursivas se permiten hasta nivel 32. Sin embargo, el coste de I/O por fila auditada se multiplica por 5.

---

## ROW-LEVEL SECURITY

### H-R01 [P0] **0 BLOCK predicates** en toda la BD — 100 % FILTER

**Detección:**
```sql
SELECT predicate_type_desc, COUNT(*) FROM sys.security_predicates GROUP BY predicate_type_desc;
-- FILTER 398   (BLOCK 0)
```

**Impacto:** RLS solo filtra SELECT. Un usuario de empresa A puede:
- `INSERT INTO box00_adn.staff (company_id) VALUES ('<guid_de_empresa_B>')` — fila se crea para empresa B, RLS no la bloquea.
- `UPDATE box00_adn.staff SET company_id = '<guid_otra_empresa>' WHERE ...` — fila salta tenant.
- `DELETE` cross-tenant si conoce IDs.

Combinado con que `box00_adn.staff` es la cúpula del modelo staff↔caja↔cúpula (memoria constitucional), esto es **leak constitucional**. Recomendación inmediata: `ADD BLOCK PREDICATE ... AFTER INSERT, AFTER UPDATE, BEFORE UPDATE, BEFORE DELETE` en al menos: `staff`, `audit_ledger`, `payments`, `quotations`, `work_orders`, `dies`, `staff_assignments`.

---

### H-R02 [P0] 27 tablas con `company_id` SIN security_predicate

**Detección:**
```sql
WITH tenant AS (SELECT DISTINCT t.object_id FROM sys.tables t
  JOIN sys.columns c ON t.object_id=c.object_id
  WHERE c.name IN ('company_id','tenant_id'))
SELECT * FROM tenant LEFT JOIN sys.security_predicates p ON t.object_id=p.target_object_id
WHERE p.target_object_id IS NULL;
```

**Lista (27 — TENANT LEAK directo):**
- `box00_adn.staff_History` ← histórico de la cúpula
- `commercial.cost_estimates`
- `dbo.query_cost_analysis`
- `dms.document_references`
- `engineering.component_treatment_log`
- `engineering.control_fixtures`
- `engineering.die_bom_History`, `engineering.die_components_History`, `engineering.dies_History`, `engineering.products_History`, `engineering.product_versions_History`
- `engineering.nesting_reclaim`
- `engineering.visi_full_import_log` ← pipeline VISI 2026-05-22
- `maintenance.component_regrind_log`
- `maintenance.quality_flags_History`, `maintenance.stock_levels_History`
- `maintenance.stock_reservations` ← V381 ADR-006
- `maintenance.work_order_cost_summary`, `maintenance.work_order_spare_parts`
- `master.consumable_batches`, `master.machines_History`, `master.manufacturers`, `master.minimum_stock_levels`, `master.tools_inventory`
- `telemetry.press_configurations_History`
- **`ui.ai_widget_contexts`, `ui.validation_rules`** ← ADR-015 Frontend Adaptive

**Impacto:** *History tables sin RLS = canal de fuga forense — puede leer historia de competidores.* `ui.ai_widget_contexts` sin RLS expone configuración UI cross-tenant. `engineering.visi_full_import_log` expone catálogo de troqueles importados.

---

### H-R03 [P0] `fn_rls_staff_filter` permite acceso **cuando SESSION_CONTEXT es NULL**

**Detección:**
```sql
SELECT OBJECT_DEFINITION(OBJECT_ID('dbo.fn_rls_staff_filter'));
```

**Body:**
```sql
RETURN SELECT 1 AS rls_result
WHERE SESSION_CONTEXT(N'user_company_id_guid') IS NULL  -- ← LEAK
   OR @company_id = CAST(SESSION_CONTEXT(N'user_company_id_guid') AS UNIQUEIDENTIFIER);
```

**Impacto:** comentario dice "Allow when no context set (unauthenticated - auth layer handles 401)". **Falso supuesto** — si un job de SQL Agent, `sqlcmd`, Power BI o un test sin auth setup ejecutan `SELECT * FROM box00_adn.staff`, NO filtra → leak total. Auth layer está fuera de la BD; el comentario asume defense-in-depth pero la BD NO se defiende. Contradice memoria `feedback_no_acumular_preguntas_abiertas` y `feedback_normas_oro_paveros` (automatización máxima).

---

### H-R04 [P1] `fn_rls_filter_by_company_guid` bypass para `db_owner` y `rls_admin_bypass`

**Body:**
```sql
RETURN SELECT 1 WHERE IS_ROLEMEMBER('db_owner') = 1
                    OR IS_ROLEMEMBER('rls_admin_bypass') = 1
                    OR @company_id IS NULL
                    OR @company_id = CAST(SESSION_CONTEXT(N'user_company_id_guid') AS UNIQUEIDENTIFIER);
```

**Miembros actuales:**
- `db_owner`: `dbo`, `NT AUTHORITY\SYSTEM` — el segundo es operacional (servicios Windows), riesgo bajo.
- `rls_admin_bypass`: **0 miembros** (rol existe vacío). OK pero riesgo latente; añadir a una INV nightly que alerte si membership cambia.

---

### H-R05 [P0] 8 sysadmin → bypass total de RLS

**Detección:**
```sql
SELECT sp.name FROM sys.server_role_members rm
JOIN sys.server_principals sp ON rm.member_principal_id=sp.principal_id
JOIN sys.server_principals r ON rm.role_principal_id=r.principal_id
WHERE r.name='sysadmin';
```

**Lista:**
1. `sa` — login estándar (verificar deshabilitado).
2. `DOMINIO\xfontcuberta` — Director, esperado.
3. `NT SERVICE\SQLWriter` — backup service, OK.
4. `NT SERVICE\Winmgmt` — WMI, OK.
5. `NT Service\MSSQLSERVER` — engine, OK.
6. `NT SERVICE\SQLSERVERAGENT` — agent, OK.
7. **`l_certSignSmDetach`** — login firmado por certificado (Service Master Key detach). Verificar uso.
8. **`l_certSignPolyBaseAuthorize`** — login PolyBase. Si PolyBase no está habilitado, considerar deshabilitar.

**Impacto:** cualquiera de los 8 puede `SELECT * FROM box00_adn.staff` cruzando tenants. Política de auditoría sysadmin (Server Audit) no verificada en este forense — flag para FORENSE-1/2.

---

### H-R06 [P3] 6 funciones predicate todas `WITH SCHEMABINDING`

**Detección:**
```sql
SELECT name, is_schema_bound FROM sys.sql_modules m
JOIN sys.objects o ON m.object_id=o.object_id
WHERE name LIKE 'fn_rls%';
-- 6/6 schemabound
```

**OK** — todas son `IF` (inline TVF) con `WITH SCHEMABINDING`.

---

### H-R07 [P2] 4 RLS policies bio-específicas, ninguna llama tablas (perf OK)

`dome_biometric.fn_rls_biometric_enrollments`, `fn_rls_fido2_credentials`, `fn_rls_webauthn_keys`, `dbo.fn_rls_staff_filter`, `dbo.fn_rls_filter_by_company`, `dbo.fn_rls_filter_by_company_guid` — todas usan solo `SESSION_CONTEXT` + `IS_ROLEMEMBER`, sin `FROM tabla`. **Perf OK** (no riesgo de O(n) por fila).

---

## AUDIT LEDGER

### H-A01 [P0] 5 audit_ledger DIVERGENTES (schema drift)

```
audit.audit_ledger          (2 filas)
compliance.audit_ledger     (0 filas)
dbo.audit_ledger            (5550516 filas, 37 particiones)
maintenance.audit_ledger    (335 filas)
maintenance.audit_ledger_archive (0 filas)
```

**Columnas distintas:**
- `dbo.audit_ledger`: `audit_id, table_name, schema_name, operation, user_name, operation_date, created_at, modified_at, old_values, new_values, created_by, modified_by, company_id, record_id, previous_hash, current_hash` — **CHAIN OK** (16 cols).
- `maintenance.audit_ledger`: `id, table_name, record_id, action, old_values, new_values, performed_by, performed_at, ip_address, session_context, created_at, created_by, modified_at, modified_by, is_active, integrity_hash, company_id, row_id` — **NO chain** (18 cols, sin `previous_hash`).

**Impacto:** dos esquemas para "lo mismo". Triggers se reparten arbitrariamente: 633 triggers escriben en `audit_ledger`, pero no está claro **a cuál**. La mayoría de `tr_audit_*` insertan en `maintenance.audit_ledger` (sin chain) mientras `tr_audit_ledger_hash_chain` opera sobre `dbo.audit_ledger`. **Divergencia constitucional**.

---

### H-A02 [P0] `maintenance.audit_ledger.integrity_hash` NO es cadena — solo SHA por fila

**Detección — body de `maintenance.TR_audit_hash_on_insert`:**
```sql
UPDATE al SET al.integrity_hash = HASHBYTES('SHA2_256',
    CAST(al.id AS NVARCHAR(36)) + '|' +
    al.table_name + ... + CONVERT(NVARCHAR(30), al.performed_at, 126)
)
FROM maintenance.audit_ledger al INNER JOIN inserted i ON al.id=i.id;
```

**No incluye `previous_hash` en el digest.** Borrar/modificar una fila pasada no rompe la cadena, porque NO HAY cadena. Cualquier atacante con `UPDATE` directo (saltándose el INSTEAD OF) puede reescribir N filas independientes recomputando cada hash. Esto contradice migration_210 inmutabilidad.

**Comparar con `dbo.tr_audit_ledger_hash_chain` — sí incluye `prev.last_hash`:**
```sql
SET previous_hash = prev.last_hash,
    current_hash = dbo.fn_audit_compute_hash(
        prev.last_hash, al.audit_id, al.table_name, al.operation, al.user_name, al.created_at
    )
OUTER APPLY (SELECT TOP 1 current_hash FROM dbo.audit_ledger
             WHERE audit_id < al.audit_id AND current_hash IS NOT NULL
             ORDER BY audit_id DESC) prev;
```

`dbo.audit_ledger` SÍ es chain. `maintenance.audit_ledger` NO. Mandatorio unificar.

---

### H-A03 [P2] Particionado `dbo.audit_ledger`: 37 particiones, 5.5M rows concentradas en partición 17

```
partición 17:  5536368 rows  (← ~99 % del total)
partición 18:  14148 rows
particiones 1-16, 19-37: 0 rows
```

**Impacto:** ventana corredera mal balanceada. Partition 17 corresponde a un rango temporal específico — verificar fechas. Probablemente función de partición rota o jobs de slide pendientes.

**Anomalía:** `maintenance.audit_ledger` solo tiene 1 partición y 335 rows — está particionada nominalmente pero sin slicing.

---

### H-A04 [P0] **Ningún audit_ledger es Ledger Table (SQL Server 2022)**

**Detección:**
```sql
SELECT ledger_type_desc FROM sys.tables WHERE name LIKE '%audit_ledger%';
-- todas NON_LEDGER_TABLE
```

**Impacto:** SQL 2022 ofrece **`CREATE TABLE ... WITH (LEDGER = ON, APPEND_ONLY = ON)`** que firma rows criptográficamente, mantiene database digest publicado a Azure Confidential Ledger / Azure Storage / X.509, e impide UPDATE/DELETE a nivel kernel. Estamos en SQL 2022 Developer y NO lo usamos. La inmutabilidad actual depende de 4 triggers (`TR_audit_no_delete`, `TR_audit_append_only_update`, `TR_audit_hash_on_insert`, `tr_audit_ledger_hash_chain`) que un sysadmin puede `DISABLE TRIGGER ALL` en 1 línea.

**Recomendación:** migrar a ledger tables (append-only ledger) en próxima épica BD Perfecta v2 — ADR pendiente.

---

### H-A05 [P0] `audit_ledger` triggers — `INSTEAD OF UPDATE` solo en `maintenance.audit_ledger`, NO en `dbo.audit_ledger`

**Detección:**
```sql
SELECT s.name+'.'+t.name as trg, te.type_desc, t.is_instead_of_trigger
FROM sys.triggers t JOIN sys.trigger_events te ON t.object_id=te.object_id
WHERE OBJECT_NAME(t.parent_id)='audit_ledger';
```

**`maintenance.audit_ledger`:**
- `TR_audit_append_only_update` — INSTEAD OF UPDATE (bloquea, solo permite escritura inicial de hash).
- `TR_audit_no_delete` — INSTEAD OF DELETE (bloquea).
- `TR_audit_hash_on_insert` — AFTER INSERT.
- `tr_audit_ledger_audit` — AFTER INSERT/UPDATE/DELETE (¿meta-audit?).
- `trg_audit_maintenance_audit_ledger` — AFTER INSERT/UPDATE/DELETE (¿duplicado?).
- `TR_audit_ledger_modified_at` — AFTER UPDATE.

**`dbo.audit_ledger`:**
- `tr_audit_ledger_hash_chain` — AFTER INSERT.
- `trg_audit_dbo_audit_ledger` — AFTER INSERT/UPDATE/DELETE.
- `tr_audit_ledger_audit` — (no, ese es maintenance).
- `TR_audit_ledger_modified_at` — AFTER UPDATE.

**Gap crítico:** `dbo.audit_ledger` **NO tiene `INSTEAD OF UPDATE` ni `INSTEAD OF DELETE`**. Pese a tener la chain real (5.5M filas), un sysadmin puede `UPDATE dbo.audit_ledger SET current_hash=NULL WHERE audit_id IN (...)` y NO se bloquea. La chain solo se recalcula AT INSERT, no AT UPDATE.

---

### H-A06 [P1] Tabla crítica `financial_transactions` sin trigger de audit

**Detección:**
```sql
DECLARE @crit TABLE(t SYSNAME);
INSERT @crit VALUES('staff'),('dies'),('work_orders'),('payments'),('invoices'),('financial_transactions');
SELECT c.t, CASE WHEN EXISTS(SELECT 1 FROM sys.triggers tr JOIN sys.objects o ON tr.parent_id=o.object_id
                              WHERE o.name=c.t AND tr.name LIKE '%audit%') THEN 1 ELSE 0 END
FROM @crit c;
```

**Resultado:**
- `staff` ✓
- `dies` ✓
- `work_orders` ✓
- `payments` ✓
- `invoices` ✓
- **`financial_transactions` ✗** — ¿la tabla existe? (puede ser nombre diferente; verificar `accounting.asiento`).

---

### H-A07 [P0] **Service Broker DESACTIVADO** (`is_broker_enabled = 0`)

**Detección:**
```sql
SELECT name, is_broker_enabled FROM sys.databases WHERE name='PaverBD';
-- PaverBD  0
```

**Pero existen:**
- 2 queues activas: `NexusEventQueue`, `NexusInitiatorQueue`.
- 3 queue monitors (`sys.dm_broker_queue_monitors`).
- Trigger `nexus.TR_event_bus_notify_broker` chequea `is_broker_enabled=1` antes de invocar `nexus.sp_notify_event_bus` → como está OFF, **el trigger NUNCA notifica**.

**Impacto:** TODA la pipeline AI-observability (Pilar IA, schema `ai.*`, 633 triggers que escriben a audit) depende de que el broker dispatche eventos. Está apagado. Los 69 eventos en `nexus.event_bus` están todos `status=delivered` — sospecho que se marcan delivered de otra forma (worker python pull-based vs Service Broker push-based). Aclarar con FORENSE-1/2.

**Anomalía:** `service_broker_guid` está poblado (`343FF608-...`) — el broker fue habilitado en algún momento y se deshabilitó. **¿Cuándo? ¿Por qué?** Cazar en `dome_sentry.object_registry` o git log.

---

### H-A08 [P3] `nexus.event_bus` crecimiento — solo 69 eventos en historia entera

**Detección:**
```sql
SELECT CAST(emitted_at AS DATE), COUNT(*) FROM nexus.event_bus GROUP BY CAST(emitted_at AS DATE);
-- 2026-05-23: 1, 2026-04-21: 1, 2026-04-20: 2, 2026-04-19: 2, 2026-04-16: 4
```

**Anomalía:** Solo 69 filas, último día 1 evento. Con broker OFF (H-A07), nadie publica. **Esto significa que la observabilidad AI no está observando nada.** El pilar `project_paverbd_pilar_ia_observabilidad` (memoria) está conceptualmente roto en runtime — schema existe, broker OFF, queues vacías.

---

## ANOMALÍAS (necesitan ojo humano del Director)

### A1. Service Broker estaba ON y se apagó
- `service_broker_guid` poblado.
- Si se reactiva, los 633 triggers escribiendo audit + `TR_event_bus_notify_broker` empezarán a hacer call-out — verificar que `nexus.sp_notify_event_bus` y consumidores Python no causen storm.

### A2. Triggers AFTER INSERT/UPDATE/DELETE duplicados en `maintenance.audit_ledger`
- `tr_audit_ledger_audit` y `trg_audit_maintenance_audit_ledger` parecen redundantes (ambos sobre INSERT/UPDATE/DELETE). ¿Uno reemplaza al otro o se ejecutan ambos? Si ambos → doble I/O por cada cambio.

### A3. `dbo.tr_audit_ledger_hash_chain` usa OUTER APPLY con TOP 1 — race condition
- Si dos INSERTs concurrentes (alta concurrencia), ambos pueden leer el mismo `last_hash` → dos rows con `previous_hash` idéntico → chain ramificada. Mandatorio: `WITH (UPDLOCK, HOLDLOCK)` o `sp_getapplock`.

### A4. `engineering.TR_dies_object_index` con CURSOR + pipeline VISI 3455 bodies
- Memoria `project_paveros_visi_integration_2026_05_22` indica 1.5 s para 50 bodies. Para 3455 bodies con cursor por fila → estimación ~100 s solo del trigger. Verificar plan.

### A5. RLS `IS_ROLEMEMBER('db_owner')` vs `IS_ROLEMEMBER('rls_admin_bypass')`
- `db_owner` se otorga por defecto al primer usuario en DBs creadas via `RESTORE` o backup-restore disaster recovery → cualquier proceso de DR puede acabar concediendo bypass total. Política bloqueada en `dome_sentry` recomendada.

### A6. Auditoría sysadmin
- No verificado en este forense si existe `SQL Server Audit` capturando logins sysadmin. Mandatorio para Director (auditor IATF).

### A7. `ui.validation_rules` y `ui.ai_widget_contexts` sin RLS
- Estas tablas vienen de ADR-015 (memoria 2026-05-21 `session_2026_05_21_cleanup_paverbd_64_invariants`). Si Pàver, Relem y Fontime tienen reglas UI distintas, ahora mismo todas las ven. Bug constitucional.

---

## RECOMENDACIONES (fuera de scope — NO fix aquí)

Para Director / FORENSE-1 / Concilio:

1. **P0 inmediato:** añadir BLOCK predicates a `staff`, `audit_ledger`, `payments`, `dies`, `work_orders`, `quotations` (mínimo). Bloquea cross-tenant INSERT/UPDATE.
2. **P0 inmediato:** unificar 5 audit_ledger → solo `dbo.audit_ledger` con chain. Migrar 335 filas de `maintenance.audit_ledger` y dropear.
3. **P0 inmediato:** añadir `INSTEAD OF UPDATE/DELETE` también a `dbo.audit_ledger`.
4. **P0 inmediato:** reactivar Service Broker o documentar oficialmente que pipeline AI usa worker pull-based (no broker).
5. **P0 inmediato:** poblar 27 tablas con company_id → RLS predicate.
6. **P1:** retirar `SESSION_CONTEXT IS NULL → permitir` de `fn_rls_staff_filter` (defense-in-depth).
7. **P1:** refactor 8 triggers multirow-unsafe (H-T04).
8. **P1:** añadir `SET XACT_ABORT ON` a 2044 triggers (puede automatizarse con scanner CI similar a V408).
9. **P2:** migrar `dbo.audit_ledger` a SQL Server 2022 ledger table (épica BD Perfecta v2).
10. **P2:** invariantes nightly:
    - `INV-RLS-COVERAGE` — cada tabla con company_id tiene security_predicate.
    - `INV-AUDIT-HASH-CHAIN` — `dbo.audit_ledger` ningún `previous_hash` repetido con misma fecha (detecta race A3).
    - `INV-BROKER-STATE` — `is_broker_enabled` no cambia sin ADR.
    - `INV-SYSADMIN-MEMBERS` — alerta si sysadmin role membership cambia.

---

## Firmas Concilio (pendientes)

| Experto | Rol | Hallazgo principal | Firma |
|---|---|---|---|
| Eva Reyes | DBA Lead | H-T03 (XACT_ABORT 99.85 %) | ⬜ |
| Lin Chen | Security/RLS | H-R01 (0 BLOCK), H-R03 (NULL bypass) | ⬜ |
| Markus Holst | Audit/SOX | H-A02 (no chain), H-A04 (no ledger) | ⬜ |
| Sara Bonet | Data Engineer | H-T15 (cadenas profundidad 5) | ⬜ |
| Naoko Sato | Reliability | H-A07 (broker OFF) | ⬜ |

— Firmará Director tras revisión.
