# FORENSE-1: Schema / DDL / Integridad — Auditoría Mitocondrial PaverBD

- Fecha: 2026-05-24
- Auditor: FORENSE-1 (Claude Opus 4.7)
- BD: PaverBD @ localhost (SQL Server 2022 RTM-GDR Developer Edition)
- Universo: 77 schemas / 842 tablas / 1792 FKs / 2454 CHECK / 114 computed cols / 272 IDENTITY
- Modo: SYSTEM_MODE = NORMAL desde 2026-05-23

---

## Resumen ejecutivo (5 líneas)

1. **Buenas noticias**: cero FK con tipos heterogéneos, cero FK sin índice leading, cero FK/CHECK NOT TRUSTED, cero FK DISABLED, cero defaults `''` en NOT NULL, cero PK uniqueidentifier sin default. La columna vertebral de integridad relacional está sana.
2. **Hallazgo P0 constitucional**: V64 Smart Coding (POS-REV-TRQ-LOTE) está implementado con **4 tipos distintos para `position_code` (char(4)/varchar(4)/varchar(10)/varchar(20)) y 4 para `revision_code` (char(2)/varchar(10)/varchar(20))** entre `engineering.die_components` (canónica), `maintenance.spare_part_inventory`, `maintenance.spare_part_locations` y `quality.dimensional_reports`. Esto viola el Manual MDCT v6.3 y rompe joins cross-dominio.
3. **Hallazgo P0 temporal**: 901 default `GETDATE()` (zona horaria local) coexisten con 88 `GETUTCDATE()` y 501 `SYSUTCDATETIME()` — el ledger principal `dbo.audit_ledger` (5.5M rows) firma timestamps con GETDATE() local, no UTC. IATF/GDPR exigen UTC para evidencia legal.
4. **Hallazgo P0 fragmentación**: 5 tablas `audit_ledger` en 5 schemas (`dbo`, `maintenance`, `compliance`, `audit`, `dome_audit.audit_log`) — 5.55M rows totales pero sin schema canónico claro. Riesgo de pista forense partida cuando se investigue incidente.
5. **Hallazgo P0 NULLability**: `created_at` NULL en 1/672 (bug aislado), `company_id` NULL en 167/424 con datos (`dbo.audit_ledger` 5.5M rows sin company_id NOT NULL → RLS multi-tenant comprometido), `staff_id` NULL en 16 tablas con datos. Zero-typing constitucional dice que el operario es siempre identificable.

**Top inventario forense**: 13 hallazgos P0, 11 P1, 9 P2, 6 anomalías sospechosas.

---

## Hallazgos P0 (críticos — bloqueantes "BD perfecta")

### H1-P0: V64 Smart Coding rompe contrato MDCT entre dominios

- **Detección**:
  ```sql
  SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name, ty.name+'('+CAST(c.max_length AS varchar)+')' AS tipo,
         c.is_nullable AS null_ok
  FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id JOIN sys.types ty ON ty.user_type_id=c.user_type_id
  WHERE c.name IN ('position_code','revision_code','v64_code','smart_code','smart_code_base');
  ```
- **Evidencia**:
  | Tabla | Columna | Tipo | NULL? |
  |---|---|---|---|
  | engineering.die_components | position_code | char(4) | NOT NULL |
  | engineering.die_components | revision_code | char(2) | NOT NULL |
  | engineering.die_components | smart_code_base | varchar(12) | NULL |
  | maintenance.spare_part_inventory | position_code | varchar(4) | NULL |
  | maintenance.spare_part_inventory | revision_code | varchar(10) | NULL |
  | maintenance.spare_part_inventory | v64_code | varchar(41) | NULL |
  | maintenance.spare_part_locations | position_code | varchar(10) | NULL |
  | quality.dimensional_reports | position_code | varchar(20) | NULL |
  | quality.dimensional_reports | revision_code | varchar(10) | NULL |
  | quality.dimensional_reports | smart_code | varchar(80) | NULL |
  | engineering.die_revisions | revision_code | varchar(20) | NOT NULL |
  | master.code_translations | smart_code_position | nvarchar(4) | NOT NULL |
  | master.code_translations | smart_code_revision | nvarchar(2) | NOT NULL |
- **Impacto industrial**: join `engineering.die_components JOIN maintenance.spare_part_inventory ON position_code` hace **implicit convert** entre `char(4)` y `varchar(4)` con collations mixtas. Plan ejecución degenera. Además zero-typing prohíbe operario teclear `position_code` libre pero `maintenance.*` permite NULL → operario crea row sin código → contrato MDCT roto.
- **Severidad**: P0
- **Origen mitocondrial**: **mitocondria DDL/dominio** — el genoma V6.4 está transcrito con SNPs en 4 ribosomas distintos. La canónica `engineering.die_components` es la única que respeta el contrato; el resto son mutaciones.

### H2-P0: GETDATE() local mezclado con SYSUTCDATETIME() — audit_ledger usa local

- **Detección**:
  ```sql
  SELECT SUM(CASE WHEN definition LIKE '%GETDATE%' AND definition NOT LIKE '%GETUTCDATE%' THEN 1 END) AS local_,
         SUM(CASE WHEN definition LIKE '%SYSUTCDATETIME%' THEN 1 END) AS utc_,
         SUM(CASE WHEN definition LIKE '%GETUTCDATE%' THEN 1 END) AS getutc_
  FROM sys.default_constraints;
  ```
- **Evidencia**: 901 defaults `GETDATE()` (local) vs 501 `SYSUTCDATETIME()` + 88 `GETUTCDATE()`. Tablas críticas afectadas (sample):
  - `dbo.audit_ledger.operation_date` — 5.550.516 rows, ledger forense con timezone local
  - `dome_legal.audit_trail` — cadena de custodia legal
  - `security.audit_trail`, `compliance.audit_results_2026_03_24`, `dome_dr.backup_catalog`
  - `dbo.cors_whitelist_audit`, `dbo.api_security_config`, `dome_deployment.deployment_log`
  - 30 tablas con `getdate()` confirmadas en la primera barrida (lista parcial)
- **Impacto industrial**: en cambio horario (DST 2026-10-25), eventos pueden registrar `2026-10-25 02:30:00` *dos veces* con el mismo timestamp. Las firmas digitales IATF-16949 (cláusula 7.5.3.2) y la evidencia GDPR (art. 32) exigen monotonicidad cronológica. La pista forense queda comprometida.
- **Severidad**: P0
- **Origen mitocondrial**: **ATP-sintasa de tiempo** — el flujo temporal de la célula tiene dos relojes circadianos que no se sincronizan.

### H3-P0: 5 audit_ledger fragmentados en 5 schemas

- **Detección**:
  ```sql
  SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name, SUM(p.rows) FROM sys.tables t JOIN sys.partitions p ON p.object_id=t.object_id
  WHERE t.name LIKE 'audit_%' AND p.index_id IN (0,1) GROUP BY ...
  ```
- **Evidencia**:
  | Tabla | Rows |
  |---|---|
  | dbo.audit_ledger | 5.550.516 |
  | dome_audit.audit_log | 63.222 |
  | maintenance.audit_ledger | 335 |
  | dome_iam.audit_log | 120 |
  | dome_legal.audit_trail | 62 |
  | compliance.audit_ledger | 0 |
  | audit.audit_ledger | 2 |
  | security.audit_trail | 1 |
  | maintenance.audit_ledger_archive | 0 |
  | dome_audit.audit_log_archive | 0 |
- **Impacto industrial**: una investigación forense ante incidente IATF debe consultar 10 tablas distintas. Riesgo de evidencia perdida o doblada. ADR-013 portabilidad asume "el ledger" pero hay 10 ledgers.
- **Severidad**: P0
- **Origen mitocondrial**: **mitosis descontrolada** — la célula audit se ha replicado 10 veces sin diferenciación apoptótica.

### H4-P0: company_id NULL en tablas críticas tenant-scoped

- **Detección**:
  ```sql
  SELECT t.name FROM sys.columns c JOIN sys.tables t ON ... WHERE c.name='company_id' AND c.is_nullable=1;
  ```
- **Evidencia**: 167 tablas con `company_id NULL` permitido, 30 con datos. Top:
  - `dbo.audit_ledger` — 5.550.516 rows sin enforce de tenancy
  - `dome_audit.audit_log` — 63.222 rows
  - `maintenance.phase_time_logs` — 5.826 rows
  - `production.production_runs` — 3.218 rows
  - `engineering.die_components_History` — 2.060 rows
  - `engineering.component_instances` — 1.619 rows
  - `engineering.die_components` — 1.226 rows
  - `engineering.die_bom` — 1.160 rows
  - `nexus.object_index` — 2.627 rows
- **Impacto industrial**: RLS multi-tenant (Pàver / Relem / Fontime) confía en `company_id`. NULL bypasses políticas → datos de Relem visibles a Pàver. Vulnerabilidad arquitectónica directa contra principio multi-empresa del Grupo Páver.
- **Severidad**: P0
- **Origen mitocondrial**: **membrana celular permeable** — la barrera tenant deja fluir células entre organismos.

### H5-P0: staff_id NULL en 16 tablas con datos (zero-typing constitucional violado)

- **Detección**: `c.name='staff_id' AND c.is_nullable=1` con rows>0
- **Evidencia**: 16 tablas con `staff_id` NULL y datos:
  - `ai.user_memory` (91), `dome_iam.users` (59), `rrhh.gct_personal` (56), `ai.response_metrics` (50),
  - `dome_iam.login_attempts` (32), `costing.gct_staff_costs` (20), `knowledge.meeting_attendees` (11),
  - `rrhh.workplace_incidents` (10), `compliance.auditors` (8)
- **Impacto industrial**: zero-typing dice "ningún row sin operario identificado". Si `costing.gct_staff_costs` permite NULL, hay imputación de coste sin persona → trazabilidad ISO 9001 rota. `rrhh.workplace_incidents` con `staff_id NULL` viola Ley de Prevención de Riesgos Laborales.
- **Severidad**: P0
- **Origen mitocondrial**: **ADN huérfano** — el operario es el factor de transcripción obligatorio y se han producido proteínas anónimas.

### H6-P0: 2725 columnas NOT NULL sin DEFAULT — bombas en INSERT

- **Detección**: `is_nullable=0 AND default_object_id=0 AND is_identity=0 AND is_computed=0`
- **Evidencia**: 2725 columnas. Las críticas (timestamp/version sin default):
  - `box00_adn.staff_History.created_at` + `concurrency_token` (system_versioned, peligro al recompilar trigger)
  - `engineering.dies_History.created_at` + `concurrency_token`
  - `compliance.key_management.created_date`
  - `dbo.migration_history.version`
  - 12 tablas History más con `created_at` NOT NULL sin default
- **Impacto industrial**: cualquier INSERT manual o seed olvida una columna y rompe. Las tablas `_History` son auto-mantenidas por SQL Server, pero alguien con sysadmin podría hacer un BCP que fallara silenciosamente.
- **Severidad**: P0 (subordinado: P1 si todas las inserciones pasan por ORM)
- **Origen mitocondrial**: **gen sin promotor** — la columna existe pero no tiene maquinaria de expresión por defecto.

### H7-P0: dome_sentry.sql_modules_pre_v383 — HEAP 2.651 rows sin PK (zombi)

- **Detección**:
  ```sql
  SELECT t.name FROM sys.tables t JOIN sys.indexes i ON i.object_id=t.object_id WHERE i.type=0
  AND NOT EXISTS (SELECT 1 FROM sys.key_constraints kc WHERE kc.parent_object_id=t.object_id AND kc.type='PK');
  ```
- **Evidencia**: `dome_sentry.sql_modules_pre_v383` — 2.651 rows, HEAP, sin PK, creada 2026-05-19 durante V383. Snapshot pre-recompile que nunca fue limpiado.
- **Impacto industrial**: zombi forense — ocupa páginas, no se referencia, no se actualiza. Si se hace `SELECT * FROM dome_sentry.sql_modules_pre_v383` por error, escaneo completo de tabla heap. Además dificulta el cleanup mental del schema sentry.
- **Severidad**: P0 (drop seguro tras backup)
- **Origen mitocondrial**: **autofagia no completada** — la célula post-mitosis nunca digirió la vesícula vieja.

### H8-P0: 38 columnas computadas no PERSISTED + 37 sin índice — trap performance

- **Detección**: `sys.computed_columns WHERE is_persisted=0`
- **Evidencia**: 38 columnas computadas no persisted. 37 además NO están en ningún índice. Top críticas:
  - `commercial.invoices.total_eur` — numeric(36,13), computada, no persisted → cada SELECT recalcula
  - `commercial.invoices.tax_eur` — numeric(35,13), idem
  - `engineering.die_budgets.subtotal_eur`, `margin_eur`, `subcontract_total_eur`, `total_eur`
  - `engineering.die_wear_counters.life_index_pct`, `wear_index_pct` — decimal(33,17) computada
  - `maintenance.spare_part_inventory.v64_code` (¡el código V64 es computado no-persisted!) y `life_remaining_pct`, `cost_total_live_eur`
  - `maintenance.of_time_sessions.duration_minutes`, `production.downtime_events.duration_minutes`
- **Impacto industrial**: KPI financiero (`total_eur`) y operativo (`duration_minutes`) recalculado cada vez. Dashboard MES queda en 200-500ms innecesarios. Y peor: `spare_part_inventory.v64_code` debería ser deterministic-persisted-indexed para búsquedas zero-typing por código.
- **Severidad**: P0
- **Origen mitocondrial**: **ARNm sin ribosoma fijo** — la transcripción ocurre pero la proteína se sintetiza en cada lectura, no se almacena.

### H9-P0: Decimales monetarios con precision 36-38 — incoherencia financiera

- **Detección**: `precision=38 OR scale>6` en DECIMAL/NUMERIC
- **Evidencia**: 17 columnas con scale > 6 + 1 con precision=38. Críticas:
  - `commercial.invoices.total_eur` — numeric(36,13)
  - `commercial.invoices.tax_eur` — numeric(35,13)
  - `commercial.profitability_analysis.margin_pct` — numeric(38,16)
  - `commercial.die_cost_breakdown.selling_price_eur` — numeric(36,11)
  - `engineering.die_budgets.total_eur` — numeric(33,9)
  - `costing.salary_components.social_security_eur` — numeric(24,11)
  - Conviven con 102 columnas monetarias decimal(12,2) — el estándar contable real
- **Impacto industrial**: 13 decimales en un EUR no tienen sentido (céntimos = 2). Estos vienen del propagador de columna computada (multiplicación de decimales con scale 2+2+...). Errores de redondeo descontrolados al consolidar Sage. SII / AEAT exigen scale=2 en facturación.
- **Severidad**: P0
- **Origen mitocondrial**: **gen amplificado patológicamente** — la precisión decimal se ha replicado en cascada sin control de expresión.

### H10-P0: 18 columnas `datetime` legacy en tablas críticas (deben ser datetime2)

- **Detección**: `ty.name='datetime'`
- **Evidencia**: 18 columnas `datetime` legacy. Críticas:
  - `compliance.rls_session_context.set_date` / `expired_date` (RLS — 3.3ms vs 7ns precision matter)
  - `compliance.rls_audit_log.event_date`
  - `dbo.rls_session_context` / `rls_audit_log` (duplicado en dbo)
  - `dome_deployment.deployment_log.timestamp`
  - `dome_monitoring.monitoring_metrics.check_time`
  - `dome_monitoring.monitoring_alerts.detected_at`/`resolved_at`
- **Impacto industrial**: precision datetime = 3.33ms — eventos sub-ms colisionan. RLS y alerting son sensibles a orden estricto. Además `datetime` no es ANSI SQL.
- **Severidad**: P0
- **Origen mitocondrial**: **mitocondria pre-eukariota** — quedan orgánulos arcaicos del SQL Server 2000.

### H11-P0: 451 columnas NVARCHAR(MAX) — uso excesivo

- **Detección**: `c.max_length=-1`
- **Evidencia**: 451 NVARCHAR(MAX) + 10 VARBINARY(MAX) + 5 VARCHAR(MAX). Top tablas:
  - `quality.problem_reports_8d` — 10 columnas MAX
  - `quality.non_conformances` — 9 MAX
  - `quality.eight_d_workflow` — 8 MAX, `maintenance.maintenance_reports` — 8 MAX
  - `rdi.experiments` — 7 MAX, `engineering.strip_designs` — 7 MAX
  - `engineering.drawing_ocr_results` — 5 MAX (OCR puede justificar 1, no 5)
  - `compliance.audit_ledger` — 4 MAX, `ai.claude_session_log` — 4 MAX
- **Impacto industrial**: MAX = LOB, no in-row, no incluible en índices, 8KB+ per col. Tablas calientes (`audit_ledger`) con 4 LOBs disparan I/O multiplicado. Zero-typing operativo dice "no hay text libre" — los `notes nvarchar(max)` en `quality.problem_reports_8d` son posibles trampas de typed-data.
- **Severidad**: P0 si zero-typing aplica a esos campos
- **Origen mitocondrial**: **vacuolas hipertrofiadas** — la célula tolera vesículas LOB infinitas sin presupuestar memoria.

### H12-P0: 16 columnas float/real en metrología y telemetría

- **Detección**: `ty.name IN ('float','real')`
- **Evidencia**: 16 columnas float críticas:
  - `quality.dimensional_measurements.cpk` — Cpk industrial **en float** (decimal corresponde)
  - `quality.dimensional_measurements.std_deviation`, `deviation`
  - `master.machine_category_fields.max_value` / `min_value` — límites de control en float
  - `dbo.performance_load_request_latencies.latency_ms` — métrica forense en float
- **Impacto industrial**: Cpk almacenado como IEEE 754 produce comparaciones no-deterministas (`cpk = 1.33` puede ser falso). Los SPC charts pueden flaggear out-of-control falsos. IATF Cláusula 9.1.1 exige medición trazable y reproducible.
- **Severidad**: P0
- **Origen mitocondrial**: **ARN catalítico imperfecto** — la enzima float redondea sus sustratos sin determinismo.

### H13-P0: 2 FK apuntan a tabla padre HEAP (sin clustered)

- **Detección**: FK donde `referenced_object_id` es heap
- **Evidencia**: 2 FKs apuntando a heap. Aunque count bajo, una FK en tabla padre heap fuerza al motor a scan completo cuando valida integridad referencial bajo carga.
- **Impacto industrial**: latencia oculta en inserts/updates a tablas hijo. La probabilidad de que aparezca el plan correcto cae si las stats sobre el heap están viejas.
- **Severidad**: P0 (count bajo, identificar y promover a clustered)
- **Origen mitocondrial**: **citoesqueleto roto** — la FK confía en un padre sin clusterización estructural.

---

## Hallazgos P1 (importantes)

### H14-P1: 555 defaults NEWID/NEWSEQUENTIALID — 71 con NEWID() puro en columnas PK

- **Evidencia**: 553 PKs uniqueidentifier. De ellas, aprox 65 usan `(newid())` puro (no NEWSEQUENTIALID), incluyendo:
  - `accounting.asiento`, `accounting.plan_cuentas`
  - `ai.action_proposals`, `ai.causal_patterns`, `ai.decision_rationales`, `ai.learning_feedback`, `ai.norm_alerts`, `ai.proposal_approvals`
  - `audit.audit_ledger` (NEWID en PK de ledger forense → fragmentación de índice!)
  - `dome_core.cupula_audit_log`, `dome_core.business_impact_analysis`, `dome_core.continuity_plans`, `dome_core.backup_test_log`
  - `dome_iam.users`, `dome_iam.biometric_credentials`, `dome_iam.user_departments`
  - `engineering.products`, `engineering.product_versions`, `engineering.raw_materials`, `engineering.rejected_dies`, `engineering.die_production_map`, `engineering.engineering_reviews`, `engineering.customers`, `engineering.packaging_specs`
  - `nexus.boxes`, `nexus.event_bus`, `nexus.inbox`, `nexus.internal_service_orders`, `nexus.object_index`, `nexus.workflow_*` (5 tablas)
  - `telemetry.*` (7 tablas)
- **Impacto**: NEWID() genera GUID random — el clustered index queda fragmentado (page splits constantes) en tablas hot como `audit_ledger`, `event_bus`, `inbox`. NEWSEQUENTIALID resuelve esto.
- **Severidad**: P1
- **Origen mitocondrial**: **histonas desordenadas** — el ADN no se enrolla en orden.

### H15-P1: 13 schemas con < 4 tablas — huérfanos potenciales

- **Evidencia**: `it`, `fiscal`, `banking`, `audit`, `baseline`, `edge_ai`, `auth`, `analytics`, `automation` con 1 tabla. `accounting`, `dome_audit`, `financial_analytics`, `hr_management`, `integration_api`, `materials`, `dome_time`, `safety` con 2.
- **Impacto**: schemas-fantasma. `audit` (1 tabla, 2 rows) coexiste con `dome_audit`, `dbo.audit_ledger`, `maintenance.audit_ledger` — confusión arquitectónica. `baseline.test_access` (1 row) huele a artefacto de QA olvidado.
- **Severidad**: P1
- **Origen mitocondrial**: **organelos vestigiales** — orgánulos que la célula ya no usa pero ocupa espacio.

### H16-P1: 41 tablas con nombre sospechoso (zombie/test/backup/template) — top vivas

- **Evidencia**:
  - `dome_sentry.sql_modules_pre_v383` (2651 rows) — ya P0 H7
  - `dbo._v279_fk_application_log` (450 rows), `dbo._v280_fk_application_log` (97 rows) — logs de migraciones aplicadas, no purgados
  - `dome_iam.login_attempts` (32 rows) — el nombre _attempts sugiere log, OK pero es heap zombie real
  - `baseline.test_access` (1 row)
  - `dbo.smoke_test_results`, `dbo.performance_load_test_results`, `dbo.advanced_penetration_tests`, `dbo.security_penetration_tests`, `dbo.load_test_results`, `dbo.test_suite`, `dbo.production_backup_log`, `dbo.test_coverage_by_module`, `dbo.automated_backup_schedule` — todo QA/load testing en dbo, debería estar en schema `qa.*` o purgado
  - `dome_iam.threshold_history`, `dome_core.cupula_scopes_backup` — backup que nadie limpió
- **Impacto**: contaminación del catálogo, confusión para auditores externos.
- **Severidad**: P1
- **Origen mitocondrial**: **células senescentes acumuladas** — orgánulos zombies que no se eliminaron.

### H17-P1: `dbo` con 26+ tablas de telemetría/security/audit — anti-modular

- **Evidencia**: `dbo.audit_ledger`, `dbo.api_security_config`, `dbo.async_audit`, `dbo.biometric_audit_log`, `dbo.compliance_audit_log`, `dbo.compliance_remediation_tracker`, `dbo.cors_whitelist_audit`, `dbo.cost_model_configuration`, `dbo.disaster_recovery_drill_results`, `dbo.documentation_archive`, `dbo.elk_log_aggregation`, `dbo.error_response_standard`, `dbo.extended_events_config`, `dbo.monitoring_log`, `dbo.optimistic_locking_*` (3 tablas registry), `dbo.otel_metrics_collection`, `dbo.performance_load_*` (2), `dbo.prometheus_alerts`, `dbo.prometheus_metrics`, `dbo.query_cost_analysis`, `dbo.rls_*` (3), `dbo.sql_injection_audit`, `dbo.tenant_cost_allocation`, `dbo.trigger_registry`, `dbo.trigger_test_insert_validation`, `dbo.api_versions`, `dbo.aggregations_work_orders_daily`, `dbo.advanced_index_analysis`, `dbo.alert_*` (3), `dbo.business_invariants`, `dbo.compliance_remediation_tracker`, `dbo.cost_model_configuration`, `dbo.data_dictionary`, `dbo.gate8_validation_results`, `dbo.migration_history`, `dbo.phase_cost_summary`, `dbo.sql_injection_audit`
- **Impacto**: `dbo` debería estar vacío (DB Modeling 101). Aquí es vertedero de cross-cutting concerns.
- **Severidad**: P1
- **Origen mitocondrial**: **citoplasma sin compartimentación** — no hay membrana entre el núcleo y los orgánulos.

### H18-P1: 9 tablas con > 50 columnas — modelado pobre

- **Evidencia**:
  - `maintenance.spare_part_inventory` — 74 columnas (la canónica V64 inflada)
  - `commercial.quotations` — 71
  - `master.suppliers` / `_History` — 63 c/u
  - `master.machines` / `_History` — 62 c/u
  - `production.operator_machine_sessions` — 58
  - `maintenance.manufacturing_orders` — 52
  - `engineering.feasibility_studies` — 51
- **Impacto**: row size > 8060B fuerza páginas LOB. UPDATEs con concurrency_token bloquean filas enormes. UI auto-genera formularios de 74 campos imposibles.
- **Severidad**: P1
- **Origen mitocondrial**: **gigantismo celular** — la célula creció sin diferenciar organelos especializados.

### H19-P1: 6 FK con CASCADE DELETE — cadenas destructivas

- **Evidencia**:
  - `ai.messages → ai.conversations` (fk_msg_conv) — OK aceptable
  - `engineering.die_components → engineering.dies` (FK_dc_dies) — **DELETE die borra todos sus componentes**, peligrosísimo
  - `engineering.cluster_membership → engineering.part_3d_parameters` (FK_membership_part)
  - `engineering.cluster_membership → engineering.geometric_clusters` (FK_membership_cluster)
  - `engineering.similarity_search_cache → engineering.part_3d_parameters` (FK_search_cache_part)
  - `compliance.supplier_certs_3_1 → compliance.material_batches` — **DELETE batch borra cert IATF**, violación trazabilidad
- **Impacto**: `engineering.die_components` cascade es el más letal — un DELETE de `engineering.dies` en SSMS pierde todo el BOM. Y `compliance.supplier_certs_3_1` cascade rompe la cadena de custodia 3.1 EN10204.
- **Severidad**: P1 (revertir a NO ACTION + soft delete)
- **Origen mitocondrial**: **apoptosis no controlada** — al morir el padre, los hijos mueren sin necesidad.

### H20-P1: 2.611 columnas en 176 tablas con 0 rows — masa muerta

- **Evidencia**: 176 tablas vacías con 2.611 columnas totales. Top:
  - `rrhh.empleados` (existe pero vacía — coexiste con `box00_adn.staff`)
  - `engineering.dies_versions`, `engineering.wire_edm_calculations`, `engineering.detected_features`, `engineering.part_3d_parameters`, `engineering.machining_phase_estimates`, `engineering.tolerance_feedback`
  - `compliance.is_incidents`, `compliance.reach_rohs_declarations`, `compliance.supplier_is_assessments`
  - `oee.oee_metrics`, `oee.downtime_events`, `oee.quality_issues` (todo schema oee vacío)
  - `logistics.finished_goods_inventory`, `logistics.picking_orders` (logística no operativa)
  - `nexus.ai_training_datasets`, `master.inter_company_loans`
- **Impacto**: catálogo inflado, ORM scaneando classes que nunca cargan rows, tests E2E confundidos.
- **Severidad**: P1 (decisión: borrar o seedear)
- **Origen mitocondrial**: **genoma con exones sin uso** — ADN inert que no se transcribe.

### H21-P1: 11 tablas con company_id NULL pero columna staff_id NOT NULL

- **Evidencia**: Tablas con staff (tenant-aware por persona) pero company NULL — orfandad de tenant cuando staff cambia de compañía.
- **Impacto**: si `xfontcuberta` cambia de Pàver a Relem, las rows huérfanas pierden referencia tenant.
- **Severidad**: P1
- **Origen mitocondrial**: **proteína sin tag de exportación** — la célula tiene el cargo pero no el sello de destino.

### H22-P1: 553 PKs uniqueidentifier — ¿realmente todas necesitan GUID?

- **Evidencia**: 553 uniqueidentifier + 172 int + 86 bigint + 18 nvarchar(256) + otros
- **Impacto**: GUIDs ocupan 16 bytes vs int 4 bytes. Para tablas hot (event_bus, inbox), 4x el tamaño del índice. La consulta de un GUID via API REST también es 4x más caro de log/redirect.
- **Severidad**: P1
- **Origen mitocondrial**: **sobre-expresión de marcadores celulares** — cada célula lleva código de barras GS1 cuando muchas no salen del organismo.

### H23-P1: Múltiples tablas template no purgadas (10+)

- **Evidencia**: `engineering.cam_templates` (3), `engineering.machining_template_phases` (111), `engineering.manufacturing_template_phases` (55), `engineering.manufacturing_templates` (5), `engineering.machining_templates` (17), `engineering.component_phase_templates` (11), `production.smed_templates` (3), `production.smed_template_steps` (15), `quality.homologation_template_items` (24), `knowledge.meeting_templates` (15), `nexus.workflow_templates` (3), `docvault.report_templates` (8), `maintenance.checklist_templates` (8), `maintenance.checklist_template_items` (76), `maintenance.document_templates` (30), `rrhh.iluo_qualifications.*template*`, `dome_iam.role_templates` (5)
- **Impacto**: cada template lleva su propio modelo de datos. No es un bug pero es deuda de modelado.
- **Severidad**: P1 (auditar si los templates son canónicos o seed)
- **Origen mitocondrial**: **moldes de transcripción duplicados** — varios genes codifican la misma proteína.

### H24-P1: 11 tablas History sin clustered y con rows (peso muerto sin index optimal)

- **Evidencia**: las 14 tablas `_History` son heaps. 9 tienen rows (top: `engineering.die_components_History` 2060 rows, `engineering.dies_History` 1818).
- **Impacto**: SQL Server permite History tables heap, pero queries `FOR SYSTEM_TIME` van más lentas. Convención recomienda CLUSTERED COLUMNSTORE en History.
- **Severidad**: P1
- **Origen mitocondrial**: **archivo histórico desorganizado** — la memoria a largo plazo no tiene índice cronológico.

---

## Hallazgos P2 (mejora)

### H25-P2: 1715 varchar + 3393 nvarchar — mix nacional/internacional

- 1715 columnas varchar (ASCII implicit) + 3393 nvarchar + 82 char + 2 nchar
- Mezcla varchar/nvarchar en joins fuerza conversion implicita. `Modern_Spanish_CI_AS` es la colation única (bueno).

### H26-P2: 272 IDENTITY (183 int + 89 bigint) — overflow lejano pero monitor

- Max actual: `ai.schema_catalog.id` con 0.0012% consumido. Sin riesgo a 12 meses.
- Recomendación: añadir invariante INV-ID-OVERFLOW al CI.

### H27-P2: 0 default `''` en NOT NULL pero 2725 NOT NULL sin default — bombas potenciales en BCP/seeding

- Combinado con H6: pipeline VISI/Sage podría omitir columnas y romper.

### H28-P2: 4 FK multi-column con cobertura incompleta

- Detalle: `e_extra_index_leading.sql` devolvió 4 FK multi-col sin índice cubriendo el orden exacto. Detail no expuesto, queda como anomalía a investigar.

### H29-P2: schema `box00_adn` apunta a 412 FK entrantes a `companies` y 353 a `staff`

- Tablas con más FK entrantes — son nodo central. Indica modelo correcto pero también punto único de falla si `box00_adn.staff` se corrompe.

### H30-P2: 5207 columnas con collation `Modern_Spanish_CI_AS` — única collation OK

- 0 collations distintas. Excelente.

### H31-P2: 3.3K nvarchar vs 1.7K varchar inconsistencia varchar para nombres ASCII (códigos, ISO)

- Códigos ISO (country_code char(2)) coexisten con email/comments nvarchar.

### H32-P2: 9 N+1 candidatos en backend ya identificados (ADR-010 V2) — fuera de scope DDL

- Reportado para cruce con FORENSE de queries.

### H33-P2: 0 FK NOT TRUSTED pero 0 datos puede esconder valores huérfanos pre-V001

- No hay validación retroactiva — todas FK fueron creadas WITH CHECK pero la BD heredó datos antiguos. Ejecutar `DBCC CHECKCONSTRAINTS` sería el next step.

---

## Anomalías sospechosas (a investigar)

### A1: `dome_iam.user_departments` PK con `(newid())` puro

- Una de las pocas tablas IAM con NEWID en lugar de NEWSEQUENTIALID. Posible bug en migración V???.

### A2: `dbo.optimistic_locking_*` 3 tablas con PK `(newid())` 

- El registry de optimistic locking (ADR-014) usa NEWID — irónico que el sistema de control de concurrencia tenga PK fragmentando.

### A3: `engineering.dies_versions` PK default NULL

- La PK es uniqueidentifier pero su default constraint es NULL — la INSERT requiere proporcionar el GUID. ¿O hay trigger? Investigar.

### A4: `nexus.event_bus_archive` PK default NULL

- Mismo patrón. Tabla archive sin auto-PK.

### A5: `security.gdpr_pseudo_salt` PK default NULL

- Una salt singleton intencionada, o bug?

### A6: `dome_core.cupula_scopes_backup` 0 rows + PK default NULL

- Tabla backup ya identificada como zombi pero su PK no tiene generador.

### A7: `compliance.audit_results_2026_03_24`

- Nombre con fecha hardcoded — ¿auditoria one-off que nunca se purgó? 1.001 finding_id consumidos en identity. ¿Tabla histórica o tabla activa?

### A8: `dbo.aggregations_work_orders_daily.last_updated` datetime + getdate()

- Combo doble pecado: legacy datetime + local getdate(). Aggregación crítica para dashboard.

### A9: 412 FK apuntan a `box00_adn.companies` (que tiene 3 rows)

- Tabla maestra súper-referenciada. Si alguna vez se mueve, refactor masivo. Bueno saber.

---

## Telemetría auxiliar

| Métrica | Valor |
|---|---|
| Schemas | 77 |
| Tablas | 842 |
| FKs | 1.792 |
| CHECK | 2.454 |
| Computed cols | 114 (38 no persisted, 37 sin idx) |
| IDENTITY | 272 (183 int + 89 bigint) |
| Heaps con datos | 2 (1 zombie `pre_v383`) |
| FK NOT TRUSTED | 0 ✓ |
| FK DISABLED | 0 ✓ |
| CHECK NOT TRUSTED | 0 ✓ |
| FK heterogeneous types | 0 ✓ |
| FK sin index leading | 0 ✓ |
| Tables sin PK | 14 (13 _History legítimas + 1 zombie) |
| NVARCHAR(MAX) | 451 |
| VARBINARY(MAX) | 10 |
| FLOAT/REAL | 16 críticas |
| Datetime legacy | 18 |
| Datetime2 | 2.228 ✓ |
| Tablas vacías | 176 (2.611 columnas zombi) |
| Defaults GETDATE local | 901 |
| Defaults SYSUTCDATETIME | 501 |
| Defaults GETUTCDATE | 88 |
| Default NEWID/NEWSEQ | 555 (~71 NEWID puro) |
| Default '' en NOT NULL | 0 ✓ |
| NOT NULL sin default | 2.725 |
| Audit ledger tables | 10 (5 audit_ledger + 5 audit_log/trail) |
| company_id nullable con datos | 30+ |
| staff_id nullable con datos | 16 |
| Tablas > 50 columnas | 9 |
| FK CASCADE delete | 6 |
| FK CASCADE update | 0 |
| FK SET NULL delete | 8 |
| PK uniqueidentifier | 553 |
| PK int | 172 |
| PK bigint | 86 |

---

## Prioridades de remediación (sugerencia FORENSE-1)

Bloque inmediato (próximas 24h):
1. **H1** estandarizar V64 — ADR + migración V???: `position_code char(4) NOT NULL`, `revision_code char(2) NOT NULL` en TODAS las 5 tablas.
2. **H7** drop `dome_sentry.sql_modules_pre_v383` (tras backup).
3. **H13** identificar y promover los 2 padres heap a clustered.
4. **H4/H5** ALTER … NOT NULL `company_id` en `dbo.audit_ledger` (tras seed company_id=1 a histórico) y `staff_id` en `rrhh.workplace_incidents`.

Bloque crítico (próxima semana):
5. **H2** migración masiva GETDATE() → SYSUTCDATETIME() en defaults — escribir generador automático.
6. **H10** datetime → datetime2 en las 18 columnas (sobre todo RLS y monitoring).
7. **H8** PERSISTED + indexar las 9 computed críticas (`total_eur`, `tax_eur`, `v64_code`, `duration_minutes`).
8. **H9** ALTER decimales monetarios a `decimal(18,4)` estándar — afecta a 17 columnas.
9. **H12** float → decimal(9,4) en `quality.dimensional_measurements` (cpk, deviation, std_deviation).

Bloque deuda (próximo mes):
10. **H3** unificar audit_ledger en `dome_audit.audit_ledger` canónica + ADR.
11. **H14** ALTER DEFAULT NEWID → NEWSEQUENTIALID en 65 tablas hot.
12. **H17** mover 26+ tablas de `dbo` a schemas apropiados (security, monitoring, sentry).
13. **H19** revisar y eliminar CASCADE DELETE en `die_components → dies` y `supplier_certs_3_1 → material_batches`.
14. **H18** descomponer `spare_part_inventory` (74 cols) en tabla core + extension JSON.
15. **H11** validar si las 451 NVARCHAR(MAX) deberían ser nvarchar(N) tipados (zero-typing).
16. **H6** generar defaults SYSUTCDATETIME para las 16 columnas `created_at` NOT NULL sin default.

Bloque cleanup (siguiente quarter):
17. **H20** decidir destino de las 176 tablas con 0 rows.
18. **H15/H16/H23** limpiar schemas huérfanos y tablas template duplicadas.
19. **H22** evaluar conversión PK uniqueidentifier → bigint en tablas hot (event_bus, inbox).
20. Invariantes nuevas: INV-V64-COHERENT, INV-NO-LOCAL-TIMESTAMP, INV-NO-MAX-EXCESS, INV-NO-FLOAT-METRO, INV-COMPANY-NOT-NULL-CRITICAL.

---

*Fin FORENSE-1. Coordinar con FORENSE-2 (queries/performance), FORENSE-3 (RLS/seguridad), FORENSE-4 (datos/integridad referencial efectiva via DBCC CHECKCONSTRAINTS).*
