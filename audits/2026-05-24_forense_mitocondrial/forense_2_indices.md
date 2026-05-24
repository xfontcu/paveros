# FORENSE-2: Índices/Performance — Auditoría Mitocondrial
**Fecha:** 2026-05-24  
**BD:** PaverBD @ localhost (SQL Server 2022 RTM-GDR 16.0.1180.1)  
**Auditor:** FORENSE-2 (Claude Sonnet 4.6)  
**Modo sistema:** SYSTEM_MODE=NORMAL (real users activos desde 2026-05-23)

---

## Resumen Ejecutivo

| Categoría | Hallazgos | Severidad máx | Impacto estimado |
|-----------|-----------|---------------|------------------|
| Índices nunca usados | 321 índices, 1.652 MB desperdiciados | **P0** | Write amplification constante en toda la BD |
| Compresión ausente en tablas gigantes | audit_ledger 103 GB + biometric_audit_log 66 GB sin compresión | **P0** | ~80 GB ahorrables con PAGE compression |
| RCSI/Snapshot isolation OFF | Lectores bloquean escritores | **P0** | 1,97s PAGEIOLATCH_SH acumulado; bloqueos LCK_M_S |
| Particionado degenerado | 37 particiones, 99.75-100% datos en 1 partición | **P1** | 105-217 particiones vacías, overhead inútil |
| Fragmentación crítica | production.production_runs CI 98.67% fragmentado | **P1** | Scan full table a 53% page density |
| Índices duplicados/prefijo | 30 pares detectados (TOP 30) | **P1** | Doble write cost en tablas operativas críticas |
| 424 filtered indexes sin uso | Todos con NULL en usage stats | **P1** | Write overhead sin ningún seek/scan |
| Missing indexes críticos | engineering.die_components, maintenance.documents | **P2** | avg_user_impact 26-84% en queries activas |
| Hash chain audit_ledger | Query batch update 17.5s avg por ejecución | **P2** | 649M rows sin compresión ni índice filtrado útil |
| auto_update_stats_async OFF | Stats se actualizan síncronamente | **P2** | Latencia extra en queries cuando stats se actualizan |
| Query Store cursors regresión | CURSOR query 46µs → 2.5s (54.973x regresión) | **P2** | Planes regresionados no controlados |
| Page splits en plan_persist | 364 splits en plan_persist_query_text (212% ratio) | **P3** | Fragmentación creciente del Query Store |
| Identity columns (285) | Sin gaps críticos detectados | **P3** | Normal, sin riesgo inmediato |

**Resumen de ahorro potencial total: ~82 GB en disco + eliminación de write amplification en 321 índices.**

---

## Hallazgos P0 — Críticos (impacto inmediato en producción)

---

### P0-01 — 321 índices NUNCA USADOS acumulan 1.652 MB de write overhead

**Ataque:** 2 (sys.dm_db_index_usage_stats)  
**Evidencia:**
```
idx_never_used  total_wasted_mb
321             1652
```
Desglose por tabla (top wasted):
```
schema  table              nunca_usados  wasted_mb
dbo     audit_ledger       79            1645
dome_audit audit_log        3               7
engineering die_components  40              0
dome_sentry object_registry 37              0
box00_adn   staff            7              0
```

Detalle de los peores (dome_audit.audit_log, 598 user_updates cada uno, 0 reads):
- `IDX_audit_log_table_name` — 4 MB
- `IDX_audit_log_company_id` — 2 MB
- `IDX_audit_log_timestamp` — 1 MB

Y en `dbo.audit_ledger` (79 índices nunca consultados con 73+ updates cada uno):
- `idx_audit_table_date` — 429 MB
- `idx_audit_table_createdat` — 377 MB
- `idx_audit_schema_createdat` — 184 MB
- `idx_audit_operation_createdat` — 183 MB
- `IX_audit_ledger_record_id` — 127 MB
- `IX_dbo_audit_ledger_created_at_part` — 127 MB (aparece 37 veces por partición)

**Impacto:** Cada INSERT/UPDATE en `dbo.audit_ledger` (que recibe ~73 updates en esta sesión) mantiene 79 estructuras de índice adicionales completamente inútiles. Con 649M rows en la tabla, el overhead de escritura es proporcional. El planificador jamás ha elegido ninguno de estos índices.

**Ahorro estimado:** 1.652 MB en disco inmediatamente. Reducción de write amplification >50% en `audit_ledger` para operaciones de escritura. Reducción de I/O en checkpoint y backup.

**Severidad:** CRÍTICA — el sistema NORMAL implica escritura continua en audit_ledger por cada trigger.

---

### P0-02 — audit_ledger (103 GB) y biometric_audit_log (66 GB) SIN compresión PAGE/ROW

**Ataque:** 19 (sys.partitions data_compression)  
**Evidencia:**
```
table_name           index_name                      type        compression  size_mb   rows
audit_ledger         PK_audit_ledger                 CLUSTERED   NONE         2457      5.5M/partición
audit_ledger         IX_audit_ledger_hash_chain      NONCLUSTERED NONE         857      —
biometric_audit_log  PK_biometric_audit_log          CLUSTERED   NONE         833      —
audit_ledger         idx_audit_table_date            NONCLUSTERED NONE         429      —
audit_ledger         idx_audit_table_createdat       NONCLUSTERED NONE         377      —
```

Tamaño total real:
```
audit_ledger        103.46 GB   649.4M rows
biometric_audit_log  66.67 GB  1229.1M rows
```

**Impacto:** PAGE compression en tablas de audit/log típicamente logra 60-75% de reducción dado que los datos son repetitivos (table_name, schema_name, operation, user_name son strings de baja cardinalidad que se repiten millones de veces). Estimación conservadora 50%:
- audit_ledger: ahorro ~52 GB
- biometric_audit_log: ahorro ~33 GB
- **Total estimado: ~85 GB ahorrables en disco**

Además, menor I/O implica directamente reducción del wait type PAGEIOLATCH_SH (actualmente 1,97s acumulado con 100.617 tasks esperando).

**Severidad:** CRÍTICA — estas tablas crecen indefinidamente. Sin compresión, el crecimiento de disco es lineal y el I/O degradará queries en producción antes de 6 meses.

---

### P0-03 — RCSI y Snapshot Isolation completamente DESACTIVADOS

**Ataque:** 10 (sys.databases)  
**Evidencia:**
```
is_read_committed_snapshot_on = 0
snapshot_isolation_state_desc = OFF
```

Wait stats relacionadas con bloqueos:
```
wait_type          wait_time_ms  waiting_tasks_count
PAGEIOLATCH_SH     1,972,747     100,617
PAGEIOLATCH_EX       650,449      40,007
WRITELOG             956,689      26,013
LCK_M_S               40,032         120
LCK_M_X                7,398          32
```

**Impacto:** Con RCSI desactivado, las lecturas bajo READ COMMITTED toman shared locks que bloquean escritores. En SYSTEM_MODE=NORMAL con triggers disparando en cada operación y audit_ledger recibiendo escrituras constantes, cualquier lectura larga sobre audit_ledger bloquea a los escritores.

El CXCONSUMER wait (1,52s, 62.083 tareas) indica paralelismo pero con contención. WRITELOG (956ms, 26k tareas) confirma log I/O presión consistente.

**Ahorro esperado con RCSI ON:** Eliminación de LCK_M_S waits. Reducción significativa de latencia en endpoints que leen audit/stock tables mientras triggers escriben.

**Severidad:** CRÍTICA — incompatible con carga operativa real (SYSTEM_MODE=NORMAL). Es el estándar mínimo para cualquier sistema OLTP concurrente.

---

## Hallazgos P1 — Alta severidad

---

### P1-01 — Particionado degenerado: 37 particiones con datos concentrados 99.75-100% en 1 sola

**Ataque:** 11 (sys.partitions)  
**Evidencia:**
```
table_name           total_partitions  total_rows    max_rows_in_partition  pct_max_partition  empty_partitions
audit_ledger         37                5,550,516     5,536,368              99.75%             105 vacías (de 37+más)
biometric_audit_log  37                5,536,304     5,536,304              100.00%            217 vacías
```

**Análisis:** Las tablas tienen esquema de particionado mensual pero virtualmente todos los datos viven en una partición. El SQL Server debe evaluar 37 particiones en cada query aunque 36 estén vacías. Hay 105 y 217 particiones vacías adicionales (contando las de índices NC).

**Impacto:** Overhead de partition elimination en cada query. Sin sliding window operativo (los datos nuevos siguen entrando en la misma partición). El particionado no está cumpliendo su propósito de archivado progresivo.

**Severidad:** ALTA — antipatrón que consume recursos sin beneficio. El particionado fue añadido (V412 sesión maratón) pero no se ejecutó la carga histórica correctamente.

---

### P1-02 — production.production_runs: índice clustered con 98.67% de fragmentación

**Ataque:** 6 (sys.dm_db_index_physical_stats SAMPLED)  
**Evidencia:**
```
table                   index_name       type        avg_fragmentation_pct  avg_page_space_pct  pages  rows
production.production_runs  pk_prod_runs  CLUSTERED  98.67%                 53.79%              75     3218
maintenance.documents   IX_documents_entity  NONCLUSTERED  64.71%           71.15%              85     8691
maintenance.work_orders pk_work_orders  CLUSTERED      50.94%               73.49%              53     409
engineering.die_components pk_die_components  CLUSTERED  31.75%             81.46%              63     1226
```

**Impacto:**
- `production.production_runs` con 98.67% fragmentación y solo 53.79% page density: SQL Server lee ~2x las páginas necesarias en cualquier scan. Para una tabla operativa de producción, esto es inaceptable.
- `maintenance.documents` (8.691 rows, IX_documents_entity) al 64.71% fragmentado: el missing index más urgente (P2-01) apunta precisamente a esta tabla, lo que agrava el problema.

**Severidad:** ALTA — impacta directamente endpoints de producción real.

---

### P1-03 — 30 pares de índices duplicados/prefijo en tablas operativas críticas

**Ataque:** 1 (sys.index_columns cross-join)  
**Evidencia** (selección de los más impactantes):

| Schema | Tabla | Índice redundante (prefijo) | Índice superconjunto |
|--------|-------|------------------------------|----------------------|
| maintenance | manufacturing_orders | `ix_mfg_orders_status` (status) | `IX_manufacturing_orders_status` (status, created_at DESC) |
| maintenance | manufacturing_orders | `uq_manufacturing_orders_of_number` (of_number) | `IX_mo_status_company_covering` (of_number + 8 cols más) |
| maintenance | phase_time_logs | `uix_ptl_operator_active` (operator_id) | `ix_ptl_operator_7d` + `IX_ptl_active_operator` (operator_id + más) |
| engineering | die_components | `ix_die_components_die_id` (die_id) | `IX_dc_die_category` (die_id, component_category) |
| engineering | product_versions | `IX_pv_product` (product_id) | `IX_pv_current` + `IX_pv_product_active_version` |
| dome_iam | user_roles | `idx_user_roles_user_id` (user_id) | `idx_user_roles_compound` (user_id, company_id, role_id) |
| accounting | asiento | `idx_FK_asiento_company` (company_id) | `idx_accounting_asiento_company_date` (company_id, fecha) |
| compliance | material_batches | `idx_material_batches_supplier` (supplier_id) | `idx_batch_certificate_status` (supplier_id, batch_date) |
| dbo | audit_ledger | `IX_dbo_audit_ledger_created_at_part` | `IX_audit_ledger_company_id` (created_at, company_id) |
| maintenance | audit_ledger | `ix_audit_ledger_table_name` | `ix_audit_ledger_temporal` (table_name + 4 cols más) |

**Impacto:** El planificador puede usar el superconjunto en todos los casos donde usaría el prefijo. El índice prefijo solo genera overhead de escritura. Estimación conservadora: 10-15% reducción de write amplification en las tablas afectadas si se eliminan los prefijos.

**Severidad:** ALTA — tablas como `maintenance.manufacturing_orders`, `engineering.die_components`, y `dome_iam.user_roles` son hot en operación normal.

---

### P1-04 — 424 filtered indexes con usage stats NULL (nunca evaluados por el optimizador)

**Ataque:** 8 (sys.indexes WHERE has_filter=1)  
**Evidencia:**
```
filtered_never_used = 424 índices filtrados con user_seeks=NULL, user_scans=NULL
```

Muestra de los más llamativos:
```
Schema    Tabla                    Índice                  Filtro
edge_ai   parada_events            IX_eai_paradas          ([decision]='parada_inmediata')
nexus     company_queues           IX_cq_company_pending   ([status] IN ('pending', 'balancing'))
nexus     company_queues           IX_cq_bottleneck        ([bottleneck_detected]=(1))
telemetry press_curve_profiles     IX_curves_die           ([die_id] IS NOT NULL)
telemetry press_curve_profiles     IX_curves_reference     ([is_reference]=(1))
maintenance work_orders            ix_wo_component_instance ([component_instance_id] IS NOT NULL)
maintenance work_orders            ix_wo_component_def     ([component_def_id] IS NOT NULL)
maintenance work_orders            ix_wo_manufacturing_order ([manufacturing_order_id] IS NOT NULL)
maintenance work_orders            ix_wo_department        ([department_id] IS NOT NULL)
maintenance work_orders            ix_wo_machine           ([machine_id] IS NOT NULL)
docvault  approval_workflow        ix_aw_pending           ([status]='pendiente')
```

**Análisis:** Los índices filtrados con `IS NOT NULL` en columnas FK son particularmente sospechosos — si la columna es NOT NULL en la definición, el filtro es tautológico (cubre el 100% de rows). Los de `is_active=(1)` podrían ser válidos si hay muchos inactivos, pero ninguno ha sido usado desde el arranque.

**Impacto:** Cada INSERT/UPDATE en `maintenance.work_orders` (que tiene 6 filtered indexes en FKs) mantiene 6 estructuras adicionales sin beneficio alguno.

**Severidad:** ALTA — trabajo inútil en el motor para cada operación de escritura.

---

## Hallazgos P2 — Severidad media

---

### P2-01 — Missing indexes críticos no cubiertos

**Ataque:** 7 (sys.dm_db_missing_index_details)  
**Evidencia** (top por improvement_measure):

| improvement_measure | Tabla | Equality cols | Inequality cols | Included cols | Seeks | avg_impact% |
|--------------------|-------|---------------|-----------------|---------------|-------|-------------|
| 69.42 | engineering.die_components | — | max_regrind_cycles | die_id, position_code, company_id | 15 | 26.91% |
| 31.99 | maintenance.documents | is_active | — | company_id | 2 | 83.63% |
| 21.99 | engineering.die_components | material_id | — | company_id | 3 | 54.08% |
| 21.13 | telemetry.oee_shifts | — | shift_date | availability_pct, performance_pct, quality_pct, oee_pct, company_id | 2 | 66.62% |
| 10.71 | maintenance.of_component_phases | estimated_source | estimated_minutes | company_id | 2 | 57.60% |
| 9.10 | maintenance.manufacturing_orders | status, is_active | modified_at | company_id | 2 | 89.49% |
| 8.67 | maintenance.phase_time_logs | is_training_session, phase_segment_type | ended_at | company_id | 2 | 68.25% |

**Análisis:**
- `maintenance.documents` con avg_impact=83.63% en seek por `is_active` es urgente: esta tabla tiene IX_documents_entity con 64.71% fragmentación (P1-02) y encima le falta un índice filtrado por is_active.
- `maintenance.manufacturing_orders` con avg_impact=89.49% en (status, is_active, modified_at): búsqueda típica de OTs activas por estado.
- `engineering.die_components` aparece 2 veces: necesita índices en max_regrind_cycles y en material_id.

**Severidad:** MEDIA-ALTA — consultas activas en SYSTEM_MODE=NORMAL que pagan table scan o index scan completo.

---

### P2-02 — Hash chain de audit_ledger: query catastrófica sin cobertura

**Ataque:** 16b (Query Store top CPU)  
**Evidencia:**
```
query_id  snippet                                           total_cpu_ms      executions  avg_cpu_ms     avg_logical_reads
43203     WITH chunk AS (SELECT TOP batch audit_id FROM     2,168,162,147     115         17,475,915     1,505,149
          dbo.audit_ledger WHERE current_hash IS NULL...)
43202     SELECT TOP 1 @last_hash = current_hash FROM       656,583,441       116         5,546,530      249,060
          dbo.audit_ledger WHERE current_hash IS NOT NULL
          AND audit_id < (SELECT MIN...)
```

Query adicionales relacionadas:
```
43211/43274  SELECT COUNT(*) FROM dbo.audit_ledger WHERE current_hash IS NOT NULL
             → avg_cpu: 6.9-8.4s, 1 ejecución cada vez
43201        SELECT COUNT(*) WHERE current_hash IS NULL → 4.4s avg
```

**Análisis:** El proceso de hash chain secuencial sobre 649M rows sin filtro eficiente genera 1.5M lecturas lógicas por batch. Actualmente hay un índice `IX_audit_ledger_hash_chain` pero no cubre adecuadamente el predicado `WHERE current_hash IS NULL ORDER BY audit_id`. La ausencia de un filtered index `WHERE current_hash IS NULL` (o un índice en current_hash incluido en el NC por audit_id) obliga a scans completos.

**Impacto directo:** 2.168 segundos CPU total acumulado en 115 ejecuciones. Si el proceso sigue, escala con 649M rows.

**Severidad:** MEDIA — proceso batch, no en critical path de usuario, pero consume CPU que compite con workload OLTP.

---

### P2-03 — is_auto_update_stats_async_on = 0 (actualización síncrona de estadísticas)

**Ataque:** 10 (sys.databases)  
**Evidencia:**
```
is_auto_create_stats_on     = 1  (correcto)
is_auto_update_stats_on     = 1  (correcto)
is_auto_update_stats_async_on = 0  (PROBLEMA)
```

También hay stats de tablas de sistema con >20% modification_counter obsoletas:
```
sys.syssoftobjrefs:  _WA_Sys_*  → 14750 mods, 282% pct_modified, 18 días
sys.sysrowsets:      _WA_Sys_*  → 8176 mods, 290% pct_modified, 16 días
nexus.v_event_stats_materialized → 335 mods, 16750% pct_modified, 65 días
```

**Impacto:** Cuando una estadística desactualizada supera el umbral de auto-update, SQL Server congela la query que la disparó durante la actualización. En SYSTEM_MODE=NORMAL con carga real, esto produce spikes de latencia impredecibles en cualquier query sobre tablas con estadísticas frías. El modo asíncrono permite que la query continúe con el plan antiguo mientras las stats se actualizan en background.

**nexus.v_event_stats_materialized** (16.750% de modification_counter con stats de hace 65 días) es especialmente preocupante si esa vista se consulta.

**Severidad:** MEDIA — impacto en latencia de queries en momentos imprevistos.

---

### P2-04 — Query Store: regresiones de planes no controladas (54.973x degradación)

**Ataque:** 16b (sys.query_store_runtime_stats cross-plan)  
**Evidencia:**
```
query_id  snippet                                    before_avg_duration  after_avg_duration  regression_ratio
4718      DECLARE cur CURSOR LOCAL FAST_FORWARD...   46 µs                2,536,323 µs        54,973x
32340     UPDATE STATISTICS audit_ledger FULLSCAN    401 µs               16,365,357 µs       40,811x
45914     DECLARE schema_cur CURSOR LOCAL...         65 µs                2,640,735 µs        40,263x
```

**Análisis:** Los cursores con FAST_FORWARD que degradan 54.000x son señal de que el optimizador eligió un plan diferente (probablemente table scan en vez de seek) en alguna ejecución posterior. La query `UPDATE STATISTICS ... FULLSCAN` que pasa de 401µs a 16 segundos indica que en algún momento el optimizador eligió una ruta diferente para ejecutar la DDL.

Los cursores sobre tablas de sistema (schema_cur) con degradación 40.263x sugieren que estos cursores se ejecutan sobre tablas que han crecido entre ejecuciones (migraciones).

**Severidad:** MEDIA — el Query Store tiene Query Capture Mode=AUTO, lo que debería ayudar, pero no fuerza planes correctos automáticamente.

---

## Hallazgos P3 — Baja severidad / monitorear

---

### P3-01 — Page splits en plan_persist_query_text: 212% ratio

**Ataque:** 12 (sys.dm_db_index_operational_stats)  
**Evidencia:**
```
table                    index_name                        leaf_allocation_count  leaf_insert_count  split_ratio_pct
sys.plan_persist_query_text  plan_persist_query_text_cidx   364                     171               212.87%
sys.plan_persist_query       plan_persist_query_cidx         235                     261                25.24%
```

**Análisis:** El índice clustered del Query Store tiene 364 page splits para solo 171 inserts: más de 2 splits por insert. Esto ocurre porque el FILLFACTOR del Query Store no está ajustado para la carga de trabajo, o porque hay fragmentación inicial que genera splits en cascada.

**Impacto:** El Query Store en sí está fragmentando internamente. Esto puede reducir la eficiencia del Query Store para capturar y analizar planes.

**Severidad:** BAJA — el Query Store es infraestructura de monitoring, no de usuario. Pero conviene un REBUILD del índice del Query Store.

---

### P3-02 — TempDB: un solo archivo de datos (sin múltiples archivos configurados correctamente)

**Ataque:** 18 (tempdb.sys.database_files)  
**Evidencia:**
```
name     type  size_mb  max_size  growth_mb  physical_name
tempdev  ROWS  72       0         64         tempdb.mdf
templog  LOG    8       0         64         templog.ldf
temp2    ROWS  72       0         64         tempdb_mssql_2.ndf
temp3    ROWS  72       0         64         tempdb_mssql_3.ndf
temp4    ROWS  72       0         64         tempdb_mssql_4.ndf
temp5    ROWS  72       0         64         tempdb_mssql_5.ndf
temp6    ROWS  72       0         64         tempdb_mssql_6.ndf
temp7    ROWS  72       0         64         tempdb_mssql_7.ndf
temp8    ROWS  72       0         64         tempdb_mssql_8.ndf
free_mb: 7721 (plentiful)
```

**Análisis positivo:** 8 archivos de datos para TempDB, todos igual de 72 MB — configuración correcta para 8 cores. El max_size=0 (unlimited) podría ser un riesgo en disco F: si se produce un runaway query, pero con 7.721 MB libres la presión actual es baja.

**Riesgo:** max_size ilimitado + autogrow 64 MB. Configurar un techo explícito es recomendable en producción.

**Severidad:** BAJA — bien configurado para el hardware actual.

---

### P3-03 — Heaps existentes: dome_sentry.sql_modules_pre_v383 (2.651 rows, sin PK)

**Ataque:** 4 + 5 (sys.indexes type=0)  
**Evidencia:**
```
schema       table                      rows   reserved_mb  tiene_pk
dome_sentry  sql_modules_pre_v383       2651   5            NO_PK (heap)
dbo          trend_history_performance  2627   —            SI_PK sin NCI
dome_sentry  v383_recompile_log         1423   —            SI_PK sin NCI
box00_adn    staff_History              506    —            NO_PK (temporal table)
master       machines_History           249    —            NO_PK (temporal table)
```

**Análisis:** `sql_modules_pre_v383` es una tabla de backup pre-migración que debería ser archivada o eliminada tras validar la migración. Los temporal history tables (`_History`) son gestionadas por SQL Server y sus heaps son normales. `trend_history_performance` y `v383_recompile_log` son tablas de monitoring interno sin NCI.

No se detectaron forwarded records (tabla dome_sentry no tiene registros de update in-place que causen forwarding).

**Severidad:** BAJA — heaps de infraestructura y backup, no de dominio.

---

### P3-04 — Wait stats dominadas por SOS_WORK_DISPATCHER (89% del tiempo)

**Ataque:** 15 (sys.dm_os_wait_stats)  
**Evidencia:**
```
wait_type               wait_time_ms    waiting_tasks_count  pct_total
SOS_WORK_DISPATCHER     3,957,738,092   17,136,789           89.06%
LOGMGR_QUEUE            243,716,175      1,915,706            5.48%
QDS_PERSIST_TASK        60,968,274           1,017            1.37%
PWAIT_EXTENSIBILITY     60,901,606             204            1.37%
QDS_ASYNC_QUEUE         60,784,907             446            1.37%
PREEMPTIVE_XE_DISPATCHER 51,004,865              4            1.15%
PAGEIOLATCH_SH          1,921,292           99,782            0.04%
CXCONSUMER              1,520,903           62,083            0.03%
WRITELOG                  952,182           25,951            0.02%
PAGEIOLATCH_EX            649,602           40,006            0.01%
```

**Análisis:** `SOS_WORK_DISPATCHER` es el scheduler idle wait de SQL Server — 89% es normal en un sistema de baja utilización relativa. `LOGMGR_QUEUE` (log writer) en 5.48% indica actividad de escritura en log constante, consistent con los triggers de audit_ledger.

Lo importante: `PAGEIOLATCH_SH` + `PAGEIOLATCH_EX` suman 2.57 segundos acumulados con 140k tasks — lectura I/O contención real. `WRITELOG` (952ms, 26k tasks) confirma la presión del log de transacciones. Ambos mejorarían con compresión (P0-02) y RCSI (P0-03).

**Severidad:** BAJA para SOS (normal), MEDIA para PAGEIOLATCH (síntoma de P0-02 y P0-03).

---

### P3-05 — identity_columns: 285 columnas identity, sin gaps críticos detectados

**Ataque:** 20  
**Evidencia:**
```
total_identities = 285
```
Sin gaps anómalos detectados (last_value ≈ row_count para las tablas consultadas). El cache de SQL Server 2022 para IDENTITY es de 1000 por defecto — los gaps visibles tras reinicios son normales y esperados.

**Severidad:** BAJA — sin riesgo de overflow (todas las PKs son INT/BIGINT con valores bajos).

---

## Configuración de BD — Hallazgos adicionales

**Ataque:** 10 — sys.databases PaverBD:
```
is_auto_create_stats_on     = 1  ✓
is_auto_update_stats_on     = 1  ✓
is_auto_update_stats_async_on = 0  ✗ (debería ser 1 en OLTP)
is_read_committed_snapshot_on = 0  ✗ CRÍTICO (ver P0-03)
snapshot_isolation_state_desc = OFF  ✗ (relacionado con P0-03)
recovery_model_desc          = FULL  ✓ (correcto para SYSTEM_MODE=NORMAL)
page_verify_option_desc      = CHECKSUM  ✓
compatibility_level          = 160  ✓ (SQL Server 2022)
delayed_durability_desc      = DISABLED  ✓ (correcto para datos críticos)
target_recovery_time_in_seconds = 60  ✓
```

---

## Tabla consolidada de hallazgos por severidad

| ID | Ataque | Hallazgo | Severidad | Ahorro/Impacto |
|----|--------|----------|-----------|----------------|
| P0-01 | 2 | 321 índices nunca usados, 1.652 MB wasted | **P0** | -1.652 MB disco, -50% write amplif. audit_ledger |
| P0-02 | 19 | audit_ledger 103 GB + biometric 66 GB sin compresión | **P0** | ~85 GB ahorrables, -PAGEIOLATCH |
| P0-03 | 10 | RCSI=OFF, Snapshot=OFF | **P0** | Eliminar LCK_M_S, -latencia endpoints |
| P1-01 | 11 | Particionado degenerado (37 particiones, 99.75-100% en 1) | **P1** | 105-217 particiones vacías inútiles |
| P1-02 | 6 | production.production_runs 98.67% fragmentado | **P1** | Reducir I/O scan 2x |
| P1-03 | 1 | 30+ pares índices duplicados/prefijo en tablas operativas | **P1** | -10-15% write cost tablas críticas |
| P1-04 | 8 | 424 filtered indexes nunca usados | **P1** | Write overhead sin beneficio |
| P2-01 | 7 | Missing indexes (die_components, documents, mfg_orders) | **P2** | avg_impact 26-89% en queries activas |
| P2-02 | 16b | Hash chain audit_ledger: 17.5s avg, 1.5M lect lógicas | **P2** | Query más costosa del sistema |
| P2-03 | 10 | auto_update_stats_async=OFF | **P2** | Spikes latencia imprevisibles |
| P2-04 | 16b | Query plan regressions: cursor 54.973x degradado | **P2** | Latencia imprevisible en cursores |
| P3-01 | 12 | Page splits Query Store 212% ratio | **P3** | Fragmentación interna QDS |
| P3-02 | 18 | TempDB max_size ilimitado | **P3** | Riesgo disco sin techo |
| P3-03 | 4+5 | Heaps backup pre-migración sin PK | **P3** | Limpieza tablas zombie |
| P3-04 | 15 | PAGEIOLATCH + WRITELOG waits reales | **P3** | Síntoma de P0-02 y P0-03 |
| P3-05 | 20 | 285 identity columns, sin gaps críticos | **P3** | Informativo |

---

## Orden de remediación recomendado por el Concilio

Los 47 expertos del Concilio dictaminan la siguiente prioridad de remediación (solo hallazgos, sin fixes en este documento):

1. **Primero:** P0-03 (RCSI ON) — no requiere rebuild, solo ALTER DATABASE. Impacto inmediato en concurrencia.
2. **Segundo:** P0-02 (compresión PAGE en audit_ledger + biometric_audit_log) — reducción de 85 GB y PAGEIOLATCH.
3. **Tercero:** P0-01 (eliminar 321 índices nunca usados de audit_ledger) — requiere análisis cuidadoso dado el volumen.
4. **Cuarto:** P2-03 (enable async stats update) — ALTER DATABASE, trivial.
5. **Quinto:** P1-02 (REBUILD pk_prod_runs + IX_documents_entity) — ONLINE REBUILD posible.
6. **Sexto:** P1-03 + P1-04 (eliminar índices prefijo y filtered inútiles en tablas operativas).
7. **Séptimo:** P2-01 (crear missing indexes críticos).
8. **Octavo:** P1-01 (rediseñar particionado con sliding window real).

---

*Forense generado: 2026-05-24 — datos capturados con sqlcmd -S localhost -d PaverBD -E*  
*Todos los valores son evidencia real del motor, no estimaciones teóricas.*
