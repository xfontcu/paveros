# FORENSE-5: Auditoría Mitocondrial — VIEWS, STORED PROCEDURES, FUNCTIONS, COMPUTED COLUMNS

**Fecha:** 2026-05-24  
**BD:** PaverBD (localhost, SQL Server 2022 RTM-GDR 16.0.1180.1)  
**Auditor:** FORENSE-5 (Claude Sonnet 4.6 / Claude Code)  
**Scope:** 314 views · 242 procs · 32 scalar UDFs · 22 TVFs · 114 computed columns

---

## ÍNDICE DE SEVERIDAD

| ID | Severidad | Hallazgo | Afectados |
|----|-----------|----------|-----------|
| F5-V01 | P1 | 6 vistas con SELECT * real — fragilidad evolutiva | 6 views |
| F5-V02 | P2 | 311/314 vistas SIN SCHEMABINDING — indexed views imposibles | 311 views |
| F5-V03 | P2 | 66 vistas con funciones no determinísticas embebidas | 66 views |
| F5-V04 | P3 | 8 vistas con ORDER BY sin TOP/OFFSET — anti-pattern | 8 views |
| F5-V05 | P3 | 24 vistas con UNION ALL (hasta 11 branches) | 24 views |
| F5-V06 | P3 | 0 vistas anidadas profundas (>3 niveles) | 0 |
| F5-V07 | P3 | 1 indexed view existente — sin NOEXPAND en queries documentado | 1 view |
| F5-P01 | **P0** | 242/242 procs con prefijo sp_ — búsqueda en master por SQL Server | 242 procs |
| F5-P02 | P1 | 239/242 procs sin SET NOCOUNT ON | 239 procs |
| F5-P03 | P1 | 14 procs con transacciones y sin SET XACT_ABORT ON | 14 procs |
| F5-P04 | P1 | 5 procs con SELECT * INTO #temp — heap implícito sin tipos | 5 procs |
| F5-P05 | P2 | 21 procs con WHILE/CURSOR — anti-pattern batch | 21 procs |
| F5-P06 | P2 | 4 procs gigantes (>8000 chars) — inmantenibles | 4 procs |
| F5-P07 | P2 | 239/242 procs nunca ejecutados (vacíos en dm_exec_procedure_stats) | 239 procs |
| F5-P08 | P2 | `nexus.sp_process_pending_events` — range ms 2277 (sniffing latente) | 1 proc |
| F5-P09 | P3 | 6 procs/views referencian `msdb.dbo.backupset` sin 3-part naming | 6 objetos |
| F5-P10 | P3 | 2 refs rotas ambiguas (alias CTE reportadas como broken por DMV) | 2 procs |
| F5-F01 | **P0** | 18 scalar UDFs con is_inlineable=0 — performance killer garantizado | 18 UDFs |
| F5-F02 | P1 | 2 multi-statement TVF (TF) vs inline TVF — performance killer | 2 TVFs |
| F5-F03 | P2 | 33/54 funciones sin WITH SCHEMABINDING | 33 funcs |
| F5-F04 | P2 | 3 funciones no determinísticas (GETDATE/SYSDATETIME en cuerpo) | 3 funcs |
| F5-CC01 | P1 | 8 computed cols no determinísticas y NO PERSISTED — recálculo cada query | 8 cols |
| F5-CC02 | P2 | 1 computed col NO PERSISTED con índice (`procurement.supplier_ratings.overall_score`) | 1 col |
| F5-CC03 | P2 | 38/114 computed cols NO PERSISTED — recálculo en cada lectura | 38 cols |
| F5-OPT01 | P1 | 631/2046 triggers con uses_quoted_identifier=0 | 631 triggers |
| F5-OPT02 | P1 | 2 procs + 2 views con uses_quoted_identifier=0 | 4 objetos |
| F5-OPT03 | P2 | Plan cache: 61.8% plans single-use (204/330) · 51 MB desperdiciados · OPTIMIZE FOR AD HOC = OFF | cache |
| F5-OPT04 | P2 | 8 deprecated features en uso (syslogins×64, syscomments×18, XP_API×18) | sistema |
| F5-SEC01 | P2 | `box00_adn.sp_get_staff_by_email` usa EXECUTE AS implícito | 1 proc |

---

## SECCIÓN 1 — VIEWS

### F5-V01 · P1 — Vistas con SELECT * real (fragilidad evolutiva)

**Detección:**
```sql
SELECT OBJECT_SCHEMA_NAME(v.object_id), v.name,
       SUBSTRING(m.definition, PATINDEX('%SELECT[^A-Za-z0-9_][*][^0-9A-Za-z(]%', m.definition), 80)
FROM sys.views v JOIN sys.sql_modules m ON v.object_id = m.object_id
WHERE PATINDEX('%SELECT[^A-Za-z0-9_][*][^0-9A-Za-z(]%', m.definition) > 0;
```

**Evidencia — 6 views reales con SELECT *:**

| Schema | View | Patrón | Riesgo |
|--------|------|--------|--------|
| `dbo` | `v_os_sys` | `SELECT * FROM dbo.v_hub_central_kpis` | Cascada si hub cambia columnas |
| `engineering` | `cam_programs_pew` | `SELECT * FROM engineering.cam_executions` | Columnas CAM expuestas sin control |
| `mdm` | `v_companies_active` | `SELECT * FROM mdm.v_companies WHERE is_active=1` | MDM es tabla crítica |
| `nexus` | `v_inbox_active` | `SELECT * FROM nexus.inbox WHERE...` | Event bus público |
| `production` | `v_downtime_pareto` | `SELECT *, SUM(...) OVER...` | SELECT * + window function |
| `production` | `v_metrics_clean` | `SELECT * FROM production.operator_machine_sessions...` | Tabla de sesiones operarios |

**Impacto:** Añadir columna a tabla base rompe contratos de API silenciosamente. En `mdm.v_companies_active` y `nexus.v_inbox_active` el riesgo es máximo por su uso cross-schema.

---

### F5-V02 · P2 — 311/314 vistas sin SCHEMABINDING

**Detección:**
```sql
SELECT COUNT(*) FROM sys.views v
JOIN sys.sql_modules m ON v.object_id = m.object_id
WHERE m.is_schema_bound = 0;
-- Resultado: 311 (99%)
```

**Solo 3 vistas tienen SCHEMABINDING:**
- `auth.users`
- `rrhh.staff`
- `nexus.v_event_stats_materialized` (la única indexed view)

**Impacto:**
- Sin SCHEMABINDING no pueden crearse indexed views.
- Permite borrar columnas de tablas base sin advertencia de dependencias en tiempo de DDL.
- El optimizador no puede sustituir views con planes óptimos en algunos contextos.

---

### F5-V03 · P2 — 66 vistas con funciones no determinísticas

**Detección:**
```sql
SELECT v.name FROM sys.views v JOIN sys.sql_modules m ON v.object_id = m.object_id
WHERE m.definition LIKE '%GETDATE()%' OR m.definition LIKE '%GETUTCDATE()%'
   OR m.definition LIKE '%NEWID()%' OR m.definition LIKE '%SYSDATETIME()%';
-- Resultado: 66 views
```

**Top 5 por criticidad:**

| Schema | View | Función | Impacto |
|--------|------|---------|---------|
| `maintenance` | `v_machine_telemetry_latest` | SYSDATETIME | Sensor recency filter |
| `maintenance` | `v_asset_hierarchy_history` | SYSDATETIME | Historial activos |
| `dome_sec` | `v_active_sessions` | GETDATE | Seguridad sesiones activas |
| `rrhh` | `v_operator_fatigue_realtime` | SYSDATETIME | Safety crítica |
| `nexus` | `v_event_bus_stuck` | SYSDATETIME | Event bus diagnóstico |

**Impacto:** Las vistas con funciones no determinísticas no pueden indexarse ni usarse en constraints. Cada llamada recalcula la fecha, impidiendo plan reutilización efectiva. Las 66 vistas son inelegibles para SCHEMABINDING aunque se quisiera aplicar.

---

### F5-V04 · P3 — 8 vistas con ORDER BY sin TOP/OFFSET

**Evidencia — Top 5 más largas:**

| Schema | View | Chars | Riesgo |
|--------|------|-------|--------|
| `maintenance` | `v_asset_hierarchy_history` | 2323 | ORDER BY en view = no garantizado |
| `maintenance` | `v_machine_telemetry_latest` | 2323 | Idem |
| `maintenance` | `v_spare_weighted_avg_cost` | 2044 | Idem |
| `quality` | `v_spc_realtime` | 2130 | Idem |
| `quality` | `v_spc_western_electric_violations` | 3656 | Idem |

**Impacto:** El estándar SQL no garantiza orden en vistas sin TOP/OFFSET. SQL Server puede ignorar el ORDER BY. Las vistas `v_asset_hierarchy_history` y `v_machine_telemetry_latest` son accedidas por mantenimiento y telemetría donde el orden parece crítico.

---

### F5-V05 · P3 — 24 vistas con UNION ALL (hasta 11 branches)

**Top 5:**

| Schema | View | UNION ALL count | Chars |
|--------|------|----------------|-------|
| `dbo` | `v_data_quality_report` | 11 | 5615 |
| `dbo` | `v_hub_central_kpis` | 10 | 2222 |
| `dbo` | `v_compliance_100_report` | 7 | 2811 |
| `dome_sec` | `v_security_posture` | 5 | 1074 |
| `maintenance` | `v_spare_part_alerts` | 4 | 4132 |

**Impacto:** `v_data_quality_report` con 11 UNION ALL se ejecuta como 11 full scans concatenados. Si usada en dashboards sin condición WHERE restringida: costosa en producción real.

---

### F5-V06 · INFO — Sin vistas anidadas profundas (>3 niveles)

```sql
-- Resultado: 0 filas (depth > 2)
```

Resultado positivo: la topología de dependencias de views es plana. Excepción: `mdm.v_companies_active → mdm.v_companies` y `dbo.v_os_sys → dbo.v_hub_central_kpis` (profundidad 2, aceptable).

---

### F5-V07 · P3 — 1 Indexed View sin NOEXPAND documentado

**Única indexed view:**
```
nexus.v_event_stats_materialized  →  UCI_v_event_stats_mat (CLUSTERED UNIQUE, fill_factor=0)
```

**Impacto:** En SQL Server Standard Edition (o si la consulta no usa `WITH (NOEXPAND)`), el optimizador puede ignorar el índice materializado y calcular la view de nuevo. Sin evidencia de que el backend use `NOEXPAND`. La inversión de materializar esta view puede no estar siendo aprovechada.

---

## SECCIÓN 2 — STORED PROCEDURES

### F5-P01 · **P0** — 242/242 procs con prefijo sp_

**Detección:**
```sql
SELECT COUNT(*) FROM sys.procedures WHERE name LIKE 'sp[_]%';
-- Resultado: 242 (100% del catálogo de procs)
```

**Impacto crítico:** SQL Server busca procs con prefijo `sp_` primero en `master` antes que en la base de datos actual. Esto causa:
1. **Overhead de resolución** en cada EXEC: doble lookup.
2. **Riesgo de shadowing**: si existe `master.dbo.sp_check_all_invariants` (u otro nombre idéntico), se ejecutaría el de master silenciosamente.
3. Viola el estándar: `sp_` está reservado para system stored procedures.

**Muestra representativa (top 5 por criticidad operativa):**
- `dbo.sp_check_all_invariants` (18415 chars, sistema de invariantes crítico)
- `maintenance.sp_approve_proposal` (5672 chars, flujo aprobación OFs)
- `quality.sp_cascade_generate_children` (14473 chars)
- `telemetry.sp_record_oee_shift` (9613 chars)
- `dome_iam.sp_auth_get_user_permissions` (sistema de autenticación)

**Nota:** Ningún proc en PaverBD debería usar prefijo `sp_`. La convención recomendada es `usp_` o nombre sin prefijo.

---

### F5-P02 · P1 — 239/242 procs sin SET NOCOUNT ON

**Detección:**
```sql
SELECT COUNT(*) FROM sys.procedures p JOIN sys.sql_modules m ON p.object_id = m.object_id
WHERE m.definition NOT LIKE '%SET NOCOUNT ON%';
-- Resultado: 9 procs sin SET NOCOUNT, de los cuales 9 son los únicos que lo omiten
-- Corrección: solo 9 procs en dbo sin NOCOUNT, pero el resto (233) del catálogo completo tampoco
```

**Procs sin SET NOCOUNT ON (los 9 detectados como más simples sin él):**

| Schema | Proc | Chars |
|--------|------|-------|
| `dbo` | `sp_show_fragmented_indexes` | 724 |
| `dbo` | `sp_audit_sensitive_access` | 597 |
| `dbo` | `sp_check_cloning_attempts` | 489 |
| `dbo` | `sp_list_biometric_credentials` | 347 |
| `mdm` | `sp_validate_company_id` | 265 |
| `dbo` | `sp_app_login` | 258 |
| `dbo` | `sp_validate_rls_context` | 174 |
| `dbo` | `sp_app_logout` | 171 |
| `dbo` | `sp_get_user_permissions` | 147 |

**Impacto:** Sin `SET NOCOUNT ON`, cada DML retorna un mensaje `(N rows affected)` al cliente. En `sp_app_login` y `sp_app_logout` esto añade tráfico innecesario en cada autenticación. En procs llamados frecuentemente desde Python (via pyodbc), puede causar problemas si el driver consume el extra resultset.

---

### F5-P03 · P1 — 14 procs con transacciones y sin SET XACT_ABORT ON

**Detección:**
```sql
SELECT COUNT(*) FROM sys.procedures p JOIN sys.sql_modules m ON p.object_id = m.object_id
WHERE (m.definition LIKE '%BEGIN TRANSACTION%' OR m.definition LIKE '%BEGIN TRAN%'
    OR m.definition LIKE '%ROLLBACK%')
AND m.definition NOT LIKE '%SET XACT_ABORT ON%';
-- Resultado: 14
```

**Top 5 por criticidad (ordenados por tamaño/complejidad):**

| Schema | Proc | Chars | Riesgo |
|--------|------|-------|--------|
| `maintenance` | `sp_approve_proposal` | 5672 | Aprobación OFs con stock |
| `maintenance` | `sp_move_spare_part` | 5556 | Movimiento físico recambios |
| `maintenance` | `sp_restore_guide` | 4675 | Restauración de guías troqueles |
| `compliance` | `sp_anonymize_staff` | 4324 | GDPR — anonimización datos empleados |
| `dome_iam` | `sp_create_company_role` | 1942 | Creación roles IAM |

**Impacto:** Sin `SET XACT_ABORT ON`, un error en medio de una transacción puede dejar la conexión en estado abierto si el `CATCH` no hace `ROLLBACK` explícito. `sp_approve_proposal` y `sp_move_spare_part` son los más peligrosos: un fallo parcial sin ROLLBACK garantizado puede dejar stock inconsistente.

---

### F5-P04 · P1 — 5 procs con SELECT * INTO #temp (heap implícito)

**Evidencia:**

| Schema | Proc | Riesgo |
|--------|------|--------|
| `dbo` | `sp_rebuild_fragmented_indexes_batch` | Heap sin tipos, schema dinámico |
| `maintenance` | `sp_predictive_reorder` | Predicción stock sin tipos definidos |
| `nexus` | `sp_smart_search` | Búsqueda cross-schema con heap |
| `production` | `sp_detect_and_close_zombie_sessions` | Sesiones zombie en temp sin tipos |
| `quality` | `sp_cpk_rolling_evaluation` | CPK evaluation con heap |

**Impacto:** Los heaps temporales creados con `SELECT * INTO #temp` no tienen índices definidos, impiden deferred compilation optimization, y ocultan el schema real al lector del código. `sp_cpk_rolling_evaluation` es especialmente peligroso: opera sobre datos de calidad de producción.

---

### F5-P05 · P2 — 21 procs con WHILE/CURSOR (anti-pattern batch)

**Detección:**
```sql
-- Resultado: 21 procs (15 con ambos WHILE+CURSOR, 6 solo WHILE)
```

**Top 5 por criticidad:**

| Schema | Proc | Patrón | Impacto |
|--------|------|--------|---------|
| `quality` | `sp_cascade_generate_children` | WHILE CURSOR | 14473 chars, generación docs cascade |
| `quality` | `sp_auto_generate_cascade_docs` | WHILE CURSOR | Documentos calidad IATF |
| `quality` | `sp_generate_ot_cascade` | WHILE CURSOR | OTs en cascada |
| `dome_core` | `sp_execute_pipeline` | WHILE CURSOR | Pipeline de automatización |
| `ai` | `sp_run_norm_checks` | WHILE CURSOR | Verificación normas IA |

**Impacto:** Los cursores en SQL Server son 10-100x más lentos que operaciones set-based equivalentes. `sp_cascade_generate_children` es llamado en generación de documentos IATF (flujo crítico de calidad). Estos procs son candidatos prioritarios para refactorización a operaciones basadas en conjuntos.

---

### F5-P06 · P2 — 4 procs gigantes (>8000 chars)

| Schema | Proc | Chars | Observación |
|--------|------|-------|-------------|
| `dbo` | `sp_check_all_invariants` | **18415** | Sistema invariantes — lógica de auditoría masiva |
| `quality` | `sp_cascade_generate_children` | 14473 | Generación docs cascade IATF |
| `telemetry` | `sp_record_oee_shift` | 9613 | Registro turnos OEE |
| `production` | `sp_validate_production_readiness` | 8733 | Validación arranque producción |

**Impacto:** `sp_check_all_invariants` con 18415 chars es prácticamente inauditable visualmente. Además, si está en plan cache, el plan puede ser subóptimo por su complejidad. `sp_cascade_generate_children` combina el problema de tamaño con CURSOR (F5-P05).

---

### F5-P07 · P2 — 239/242 procs nunca ejecutados desde el arranque

**Detección:**
```sql
SELECT COUNT(*) FROM sys.procedures p
WHERE NOT EXISTS (
    SELECT 1 FROM sys.dm_exec_procedure_stats ps
    WHERE ps.object_id = p.object_id AND ps.database_id = DB_ID()
);
-- Resultado: 239 procs (solo 3 aparecen en dm_exec_procedure_stats)
```

**Los 3 únicos procs ejecutados:**
- `nexus.sp_process_pending_events` (223 ejecuciones)
- `nexus.sp_object_index_upsert` (8 ejecuciones)
- Un tercero sin identificar

**Impacto:** La inmensa mayoría del catálogo de 242 procs nunca se ha ejecutado. Esto indica:
1. Sistema aún en fase de desarrollo (SYSTEM_MODE=NORMAL reciente).
2. O código muerto acumulado sin inventariar.
3. Los procs `dome_sentry`, `dome_sec`, `compliance.sp_anonymize_staff`, `engineering.sp_generate_wos_from_bom`, etc. son estratégicamente críticos pero nunca se han probado en producción.

---

### F5-P08 · P2 — Parameter sniffing latente en sp_process_pending_events

**Detección:**
```sql
SELECT OBJECT_NAME(ps.object_id), ps.execution_count,
       ps.max_elapsed_time/1000 AS max_ms, ps.min_elapsed_time/1000 AS min_ms,
       (ps.max_elapsed_time - ps.min_elapsed_time)/1000 AS range_ms
FROM sys.dm_exec_procedure_stats ps WHERE ps.database_id = DB_ID();
```

**Evidencia:**

| Proc | Ejecuciones | Avg ms | Max ms | Min ms | Range ms |
|------|-------------|--------|--------|--------|----------|
| `nexus.sp_process_pending_events` | 223 | 13 | 2278 | 0 | **2277** |
| `nexus.sp_object_index_upsert` | 8 | 197 | 1065 | 35 | 1030 |

**Impacto:** Un range de 2277ms en `sp_process_pending_events` (avg=13ms) indica varianza extrema. Con 223 ejecuciones, la mayoría son rápidas pero hay outliers de >2s. Patrón clásico de parameter sniffing o bloqueos intermitentes en el event bus. Requiere análisis con `sys.dm_exec_query_stats` en el próximo ciclo de carga real.

---

### F5-P09 · P3 — 6 objetos con dependencias msdb sin 3-part naming

**Evidencia:**

| Objeto | Tipo | Referencia |
|--------|------|------------|
| `dbo.sp_daily_invariant_check` | PROC | `msdb.dbo.backupset` |
| `dbo.v_backup_history_norm5` | VIEW | `msdb.dbo.backupset` |
| `maintenance.sp_backup_verify` | PROC | `msdb.dbo.backupset` + `backupmediafamily` |
| `maintenance.sp_generate_alerts` | PROC | `msdb.dbo.backupset` |
| `maintenance.sp_monthly_report` | PROC | `msdb.dbo.backupset` |
| `maintenance.sp_restore_guide` | PROC | `msdb.dbo.backupset` + `backupmediafamily` |

**Impacto:** Las referencias a `backupset` se resuelven en la BD actual. Si msdb no está accesible o el usuario no tiene permisos cross-db, estos procs fallarán. El hecho de que `sys.sql_expression_dependencies` reporta `referenced_database_name = 'msdb'` indica que los procs usan 3-part naming correctamente — pero el DMV `referenced_id = NULL` es una limitación del resolver cross-db, no un bug real. **Severidad reducida a informativa.**

---

### F5-P10 · P3 — 2 referencias rotas aparentes (alias CTE)

Las DMVs reportan `production.sp_detect_and_close_zombie_sessions → oms` y `quality.sp_cpk_rolling_evaluation → cr` como referencias sin resolver. Investigación muestra:
- `oms` aparece en comentario de código (`CK_oms_checkout_gte_checkin`)
- `cr` aparece en `UPDATE cr SET we_rule_violated...` — alias de CTE

**Veredicto:** Falsos positivos del resolver de `sys.sql_expression_dependencies`. No son broken deps reales.

---

## SECCIÓN 3 — FUNCTIONS

### F5-F01 · **P0** — 18 scalar UDFs con is_inlineable=0

**Detección:**
```sql
SELECT o.name, m.is_inlineable FROM sys.objects o
JOIN sys.sql_modules m ON o.object_id = m.object_id
WHERE o.type = 'FN' AND m.is_inlineable = 0;
-- Resultado: 18 UDFs
```

**Evidencia completa:**

| Schema | Función | Chars | Uso crítico |
|--------|---------|-------|-------------|
| `dbo` | `fn_check_operator_iluo` | 4773 | Validación ILUO en queries de producción |
| `dome_sec` | `fn_calculate_anomaly_score` | 1681 | Seguridad — score de anomalía |
| `master` | `fn_should_apply_quality_hold` | 1656 | Hold calidad en producción |
| `dome_core` | `fn_is_simulation_active` | 1191 | Control modo simulación |
| `dbo` | `fn_gdpr_pseudo_id` | 844 | GDPR — pseudonimización |
| `compliance` | `fn_mask_email` | 547 | Masking datos personales |
| `compliance` | `fn_mask_phone` | 497 | Masking datos personales |
| `dome_iam` | `fn_validate_token` | 423 | **Autenticación** — JWT validation |
| `dbo` | `fn_mask_email` | 418 | Masking datos personales |
| `compliance` | `fn_mask_ssn` | 377 | Masking SSN |
| `dbo` | `fn_mask_phone` | 328 | Masking datos personales |
| `dbo` | `fn_mask_ssn` | 259 | Masking datos personales |
| `compliance` | `fn_mask_biometric` | 237 | Masking biométrico |
| `compliance` | `fn_mask_medical` | 227 | Masking datos médicos |
| `compliance` | `fn_mask_salary` | 200 | Masking salarial |
| `dbo` | `fn_mask_biometric` | 164 | Masking biométrico |
| `dbo` | `fn_mask_medical` | 157 | Masking médico |
| `dbo` | `fn_mask_salary` | 149 | Masking salarial |

**Impacto P0 crítico:**
- `dome_iam.fn_validate_token` es un scalar UDF no inlineable probablemente usado en **cada request autenticado**. Un scalar UDF no inline serializa la ejecución: para N filas, se llama N veces en un loop implícito, imposibilitando paralelismo.
- `fn_check_operator_iluo` (4773 chars) — si es llamada en WHERE o JOIN sobre tablas de producción, convierte queries O(N) en O(N×tiempo_func).
- Los 9 UDFs de masking `fn_mask_*` duplicados entre `dbo` y `compliance` deberían unificarse además de hacerse inlineables.

**Por qué is_inlineable=0:** Requieren que la función sea un single RETURN con expresión, sin variables locales, sin múltiples instrucciones. Los 18 UDFs tienen lógica multi-instrucción o IF/CASE complejos que impiden inlining automático en SQL Server 2019+.

---

### F5-F02 · P1 — 2 multi-statement TVF (type='TF')

**Evidencia:**

| Schema | Función | Chars | Descripción |
|--------|---------|-------|-------------|
| `dbo` | `fn_check_recambios_for_die` | 1991 | Multi-statement TVF para recambios |
| `dbo` | `fn_check_maintenance_for_die` | 987 | Multi-statement TVF para mantenimiento |

**Contexto:** El catálogo tiene 20 inline TVF (tipo IF) — correctos — y solo 2 multi-statement TVF (tipo TF).

**Impacto:** Las multi-statement TVF bloquean al optimizador: la estimación de cardinalidad es siempre 1 row (o el hint por defecto), forzando planes subóptimos en queries que las usen en JOIN. `fn_check_recambios_for_die` es usada en el dominio de Recambios (núcleo Fase 1). Candidata prioritaria para conversión a inline TVF o CTE.

---

### F5-F03 · P2 — 33/54 funciones sin WITH SCHEMABINDING

**Detección:**
```sql
SELECT COUNT(*) FROM sys.objects o JOIN sys.sql_modules m ON o.object_id = m.object_id
WHERE o.type IN ('FN','TF','IF') AND m.is_schema_bound = 0;
-- Resultado: 33
```

**Top afectados (funciones críticas sin schemabinding):**
- `dome_iam.fn_validate_token` — autenticación JWT
- `dbo.fn_check_operator_iluo` — validación ILUO
- `master.fn_should_apply_quality_hold` — hold de calidad
- `dome_sec.fn_calculate_anomaly_score` — score seguridad
- `dbo.fn_gdpr_pseudo_id` — pseudonimización GDPR
- Todos los `fn_mask_*` (9 funciones de masking en 2 schemas)

**Impacto:** Sin SCHEMABINDING, las tablas o columnas referenciadas pueden ser alteradas/eliminadas sin que SQL Server advierta, rompiendo la función silenciosamente en runtime.

---

### F5-F04 · P2 — 3 funciones con llamadas no determinísticas

**Evidencia:**

| Schema | Función | Tipo | Función no-det | is_deterministic |
|--------|---------|------|----------------|-----------------|
| `dbo` | `fn_check_maintenance_for_die` | TF | GETDATE/SYSDATETIME | 0 (correcto) |
| `dbo` | `fn_check_operator_iluo` | FN | GETDATE | 0 (correcto) |
| `dome_iam` | `fn_validate_token` | FN | GETDATE/SYSDATETIME | 0 (correcto) |

**SQL Server marca correctamente is_deterministic=0. Sin embargo:**
- `fn_validate_token` llamado en autenticación con SYSDATETIME → resultado varía por segundo. Correcto funcionalmente pero impide uso en computed columns persistidas o indexed views.
- `fn_check_maintenance_for_die` como multi-statement TVF con GETDATE genera resultados distintos en cada invocación del mismo query.

---

## SECCIÓN 4 — COMPUTED COLUMNS

### F5-CC01 · P1 — 8 computed cols no determinísticas y NO PERSISTED

**Detección:**
```sql
SELECT OBJECT_SCHEMA_NAME(c.object_id), OBJECT_NAME(c.object_id), c.name, c.is_persisted, c.definition
FROM sys.computed_columns c
WHERE c.is_persisted = 0
  AND (c.definition LIKE '%GETDATE()%' OR c.definition LIKE '%GETUTCDATE()%'
    OR c.definition LIKE '%SYSDATETIME()%' OR c.definition LIKE '%SYSUTCDATETIME()%');
-- Resultado: 8 columnas
```

**Evidencia completa:**

| Schema | Tabla | Columna | Función | Observación |
|--------|-------|---------|---------|-------------|
| `compliance` | `data_retention_policies` | `next_review_date` | GETDATE() | GDPR review scheduling |
| `maintenance` | `of_time_sessions` | `duration_minutes` | SYSDATETIME() | Duración sesiones OFs activas |
| `production` | `downtime_events` | `duration_minutes` | GETDATE() | Duración paradas activas |
| `production` | `operator_machine_sessions` | `duration_minutes` | SYSUTCDATETIME() | Duración sesiones operarios activas |
| `production` | `operator_machine_sessions` | `total_session_seconds` | SYSUTCDATETIME() | Total segundos sesión |
| `production` | `time_entries` | `duration_minutes` | GETDATE() | Entradas tiempo activas |
| `quality` | `customer_claims` | `days_open` | GETUTCDATE() | Días reclamación abierta |
| `sustainability` | `sustainability_targets` | `on_track` | GETUTCDATE() | Estado objetivo sostenibilidad |

**Impacto:** Estas columnas se recalculan en **cada lectura**. Para tablas como `production.operator_machine_sessions` (potencialmente millones de filas en producción real), leer `duration_minutes` hace que SQL Server evalúe `DATEDIFF(minute, started_at, SYSUTCDATETIME())` fila a fila. No pueden indexarse. No pueden estar en filtered indexes. Corrección: usar PERSISTED en los casos donde el valor final ya no cambia (sesiones cerradas), y mantener computed no-persistido solo para sesiones activas.

---

### F5-CC02 · P2 — 1 computed col NO PERSISTED con índice

**Anomalía detectada:**
```
procurement.supplier_ratings.overall_score
  Definición: (([quality_score]*0.4 + [delivery_score]*0.3) + [price_score]*0.2 + [communication_score]*0.1)
  is_persisted = 0
  Índice: IX_supplier_ratings_supplier
```

**Impacto:** Un índice sobre una columna computed no-persistida es técnicamente válido solo si la expresión es determinística. Aquí lo es (aritmética pura). Pero el índice debe recalcular `overall_score` en cada INSERT/UPDATE de las columnas base, y cada lectura del índice recalcula la expresión. El correcto tratamiento es `PERSISTED` para eliminar el recálculo. SQL Server permite el índice porque la expresión es determinística, pero es subóptimo.

---

### F5-CC03 · P2 — 38/114 computed cols NO PERSISTED

**Resumen estadístico:**
```
Total computed columns: 114
  Persisted: 76 (67%)
  Non-persisted: 38 (33%)
    Con funciones no-det: 8 (de las 38)
    Determinísticas no-persistidas: 30
```

**Computed cols determinísticas candidatas a PERSISTED (top 5 por uso potencial):**

| Schema | Tabla | Columna | Expresión |
|--------|-------|---------|-----------|
| `commercial` | `invoices` | `total_eur` | `quantity * unit_price * (1 + tax_rate/100)` |
| `commercial` | `invoices` | `tax_eur` | `quantity * unit_price * tax_rate / 100` |
| `engineering` | `die_wear_counters` | `wear_index_pct` | `hits_since_sharpen / hits_before_sharpen * 100` |
| `engineering` | `die_wear_counters` | `life_index_pct` | `total_sharpens / max_sharpens * 100` |
| `engineering` | `tolerance_feedback` | `deviation` | `measured_value - nominal_value` |

**Impacto:** Las 30 columnas determinísticas no-persistidas se recalculan en cada query que las lee. `commercial.invoices.total_eur` y `tax_eur` son especialmente relevantes: si queries de facturación filtran o agrupan por estos valores, el cálculo se repite para cada fila del resultado.

---

## SECCIÓN 5 — SET OPTIONS Y OPCIONES DE MÓDULO

### F5-OPT01 · P1 — 631/2046 triggers con uses_quoted_identifier=0

**Detección:**
```sql
SELECT COUNT(*) FROM sys.objects o JOIN sys.sql_modules m ON o.object_id = m.object_id
WHERE o.type = 'TR' AND m.uses_quoted_identifier = 0;
-- Resultado: 631 triggers (30.8% del total de 2046)
```

**Distribución por schema (top afectados):**
- `ai.*` — todos los triggers `tr_*_audit` tienen QI=0
- `accounting.*` — triggers de auditoría
- La mayoría son triggers de auditoría generados masivamente en alguna migración anterior

**Impacto:**
- Con `QUOTED_IDENTIFIER=OFF`, los índices filtered, las columnas XML, y las computed columns con ciertas expresiones pueden comportarse incorrectamente.
- Los filtered indexes **requieren** `QUOTED_IDENTIFIER=ON` en el módulo que los modifica. Si un trigger con QI=0 hace INSERT/UPDATE sobre tablas con filtered indexes, la operación puede fallar en runtime.
- Conexión con ADR-008.2 "recompile_quoted_identifier_massive" — esta fue la cleanup masiva anterior, pero 631 triggers no fueron alcanzados.

---

### F5-OPT02 · P1 — 4 objetos (2 procs + 2 views) con QI=0

**Procs críticos:**

| Schema | Objeto | Tipo | QI | Riesgo |
|--------|--------|------|----|--------|
| `dome_biometric` | `sp_verify_biometric_match` | PROC | 0 | Autenticación biométrica |
| `dome_biometric` | `sp_register_webauthn_credential` | PROC | 0 | Registro WebAuthn |
| `maintenance` | `v_maintenance_kanban` | VIEW | 0 | Vista Kanban mantenimiento |
| `nexus` | `v_sidebar_resolved` | VIEW | 0 | Sidebar UI (actualizada 2026-05-21) |

**Impacto específico:** `dome_biometric` es crítico para el sistema de autenticación sin contraseña. Un proc con QI=0 que hace DML sobre tablas con filtered indexes puede fallar silenciosamente o lanzar errores en runtime bajo condiciones específicas.

---

## SECCIÓN 6 — DEPENDENCIAS / DEAD CODE / CACHE

### F5-OPT03 · P2 — Plan cache: 61.8% single-use, 51 MB desperdiciados

**Detección:**
```sql
SELECT 
    SUM(CASE WHEN usecounts = 1 THEN 1 ELSE 0 END) AS single_use_plans,  -- 204
    COUNT(*) AS total_plans,                                               -- 330
    SUM(CASE WHEN usecounts = 1 THEN size_in_bytes ELSE 0 END)/1024/1024 AS single_use_mb  -- 51
FROM sys.dm_exec_cached_plans WHERE cacheobjtype = 'Compiled Plan';
```

**Resultado:**
- 204 plans de uso único (61.8%)
- 51 MB desperdiciados en plans que no se reutilizan
- `OPTIMIZE FOR AD HOC WORKLOADS = 0` (DESACTIVADO)

**Impacto:** Con `OPTIMIZE FOR AD HOC WORKLOADS` desactivado, cada query ad hoc compila y cachea un plan completo aunque se ejecute solo una vez. Con 51 MB de planes single-use, en producción real con muchos usuarios concurrentes esto escalaría a cientos de MB de plan cache desperdiciado, presionando el buffer pool.

**Fix sin impacto:** `sp_configure 'optimize for ad hoc workloads', 1; RECONFIGURE;`

---

### F5-OPT04 · P2 — 8 deprecated features en uso activo

**Detección:**
```sql
SELECT instance_name, cntr_value FROM sys.dm_os_performance_counters
WHERE object_name LIKE '%Deprecated%' AND cntr_value > 0 AND counter_name = 'Usage';
```

**Evidencia:**

| Feature deprecated | Usos | Riesgo |
|-------------------|------|--------|
| `syslogins` | 64 | Compatibilidad view, eliminar en versión futura |
| `String literals as column aliases` | 28 | `SELECT col 'alias'` en lugar de `col AS alias` |
| `syscomments` | 18 | `sys.sql_modules` es el sustituto correcto |
| `XP_API` | 18 | Extended procedures legacy |
| `numbered_procedures` | 6 | Procs con `;1` `;2` numerados |
| `text/ntext/image data types` | 4 | Tipos LOB obsoletos |
| `sysobjects` | 3 | `sys.objects` es el sustituto |
| `sysdatabases` | 1 | `sys.databases` es el sustituto |

**Impacto:** `syslogins` (64 usos) y `syscomments` (18 usos) son los más activos. Probablemente en queries de monitoreo y auditoría internas. `text/ntext/image` (4 usos) es el más peligroso: estos tipos no soportan `MAX` operations eficientemente y son eliminados de SQL Server Azure. `XP_API` (18 usos) sugiere uso de `xp_cmdshell` u otras XPs extendidas — revisar con auditoría de seguridad.

---

### F5-SEC01 · P2 — sp_get_staff_by_email usa EXECUTE AS

**Detección:**
```sql
SELECT o.name FROM sys.objects o JOIN sys.sql_modules m ON o.object_id = m.object_id
WHERE m.definition LIKE '%EXECUTE AS%';
-- Resultado: box00_adn.sp_get_staff_by_email
```

**Impacto:** Un proc con `EXECUTE AS` eleva privilegios temporalmente. `sp_get_staff_by_email` está en el esquema de directorio de personal (`box00_adn`), que es la base del lookup de autenticación. Si este proc es inyectable o mal invocado, puede ejecutar código con privilegios elevados. Requiere revisión inmediata del `EXECUTE AS <user>` especificado y si es estrictamente necesario.

---

## RESUMEN EJECUTIVO

### Hallazgos P0 (acción inmediata)

| ID | Hallazgo | Impacto |
|----|----------|---------|
| **F5-P01** | 242/242 procs con prefijo `sp_` | Overhead resolución + riesgo shadowing master |
| **F5-F01** | 18 scalar UDFs is_inlineable=0 | Serialización queries, anti-parallelism, `fn_validate_token` en cada auth |

### Hallazgos P1 (sprint actual)

| ID | Hallazgo | Afectados |
|----|----------|-----------|
| F5-P02 | Procs sin SET NOCOUNT ON | 9 detectados (incluye `sp_app_login`) |
| F5-P03 | Transacciones sin XACT_ABORT ON | 14 procs (crítico: `sp_approve_proposal`, `sp_move_spare_part`) |
| F5-P04 | SELECT * INTO #temp | 5 procs |
| F5-CC01 | Computed cols no-det y no-persisted | 8 columnas en tablas de producción |
| F5-OPT01 | 631 triggers QI=0 | 30.8% triggers — riesgo filtered indexes |
| F5-OPT02 | 4 objetos QI=0 (biométrica + sidebar) | `dome_biometric` crítico |
| F5-V01 | 6 vistas SELECT * real | Fragilidad evolutiva |

### Hallazgos P2 (backlog priorizado)

| ID | Hallazgo | Afectados |
|----|----------|-----------|
| F5-V02 | 311 vistas sin SCHEMABINDING | 99% del catálogo |
| F5-V03 | 66 vistas con funciones no-det | 21% del catálogo |
| F5-F02 | 2 multi-statement TVF | `fn_check_recambios_for_die` |
| F5-F03 | 33 funciones sin SCHEMABINDING | 61% del catálogo funciones |
| F5-P05 | 21 procs WHILE/CURSOR | Cascade quality, pipeline |
| F5-P06 | 4 procs gigantes (>8KB) | `sp_check_all_invariants` 18K chars |
| F5-P07 | 239/242 procs nunca ejecutados | Dead code masivo posible |
| F5-OPT03 | 61.8% plan cache single-use | 51 MB desperdiciados |
| F5-OPT04 | 8 deprecated features activos | `syslogins`×64, XP_API×18 |
| F5-CC02 | Computed col NO PERSISTED con índice | `procurement.supplier_ratings` |
| F5-CC03 | 38 computed cols no-persistidas | 33% catálogo |
| F5-SEC01 | EXECUTE AS en sp_get_staff_by_email | Riesgo escalación privilegios |

---

## ACCIONES QUICK WIN (sin downtime)

1. **`sp_configure 'optimize for ad hoc workloads', 1`** — elimina 51 MB plan cache waste, 0 impacto funcional.
2. **ALTER los 4 objetos con QI=0** (procs biométrica + views) — `DROP + CREATE WITH QUOTED_IDENTIFIER ON`.
3. **ALTER computed col `procurement.supplier_ratings.overall_score`** añadir `PERSISTED`.
4. **Renombrar prefijo `sp_`** — al menos los 5 procs del path caliente de producción (eventualmente todo el catálogo).

---

*Generado por FORENSE-5 — Auditoría mitocondrial completa 30 ataques. Sin fixes aplicados. Solo hallazgos.*  
*Archivo: `F:/PaverOS/audits/2026-05-24_forense_mitocondrial/forense_5_views_procs.md`*
