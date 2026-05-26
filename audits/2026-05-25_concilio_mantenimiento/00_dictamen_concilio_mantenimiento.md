# Dictamen del Concilio de Expertos — Módulo MANTENIMIENTO INDUSTRIAL

**Fecha:** 2026-05-25
**Sistema:** PaverOS / PaverBD (SQL Server 2022)
**Schema auditado:** `maintenance.*` + cross-schema (telemetry, ai, quality, compliance, production, safety, calc)
**Concilio:** 9 expertos (Preventivo, Correctivo, Predictivo, Calibraciones, GMAO, Seguridad, IATF, Liderazgo, IA-Observabilidad)
**Tipo:** Análisis / auditoría — **NO** se ejecuta ninguna migración.

---

## RESUMEN EJECUTIVO

PaverBD presenta un módulo de mantenimiento **maduro estructuralmente** (73 tablas, 60+ triggers, 40 vistas, motor MTBF/MTTR registrado en `calc.engine_registry`) pero con **brechas críticas operativas** que impiden certificarlo como GMAO clase mundial:

- **Seguridad operativa (LOTO/Permits):** prácticamente **inexistente**. Solo `safety.epi_catalog` + `safety.epi_deliveries`. **Sin tablas LOTO, sin permisos de trabajo (caliente, espacios confinados), sin gestión de aislamiento de energía**. Riesgo IATF 16949 §6.1.2.3 + OHSAS 18001 / ISO 45001.
- **Predictivo:** infraestructura registrada (5 modelos en `ai.predictive_models`, 60 lecturas vibración, 282 alertas) pero **0 modelos con `model_path` poblado** → modelos virtuales, no desplegados.
- **MTBF/MTTR:** motor `calc.fn_mtbf_mttr_engine` calcula sobre work_orders, pero la vista `maintenance.v_mtbf_mttr` está **vacía** (depende de tablas con datos hetero) y **no se persisten snapshots**. Sin histórico no hay tendencias.
- **RCA (Root Cause Analysis):** 2 tablas (`incident_rca_analysis`, `incident_rca_nodes`) pero **0 filas**. De 97 incidentes registrados, **ninguno tiene RCA formal abierto**, pese a tener `root_cause_category` en `of_incidents` (4-M: man, machine, material, method).
- **Calibraciones:** infraestructura presente pero **1 sola entrada** en `calibration_instruments`. **Sin trazabilidad metrológica ISO 17025** ni cadena de patrones. La vista `v_calibration_due` está vacía → sin alertas operativas.
- **PM Compliance:** 232 OT preventivas completadas (99.5% on-time, excelente), pero solo **3 schedules activos** y **0 reglas en `maintenance_rules` poblada operativamente** (1 fila únicamente).
- **Invariantes:** solo **5 sobre 136 totales (3.7%)** cubren mantenimiento. **Cobertura insuficiente** para BD perfecta.

**Veredicto:** módulo en **fase B (estructura)** pero no en fase C (operación productiva). Para alcanzar clase mundial: ~8 sprints + activación de IA local.

---

## FASE 1 — INVENTARIO FORENSE

### 1.1 Tablas operativas (73 tablas, conteo destacado)

| Tabla | Filas | Propósito |
|---|---|---|
| `documents` | 8691 | Documentación técnica adjunta a OT/equipos |
| `of_component_phases` | 7768 | Fases técnicas de fabricación interna |
| `machine_oee_snapshots` | 4296 | OEE histórico equipos |
| `phase_time_logs` | 5182 | Logs tiempo por fase (operario) |
| `manufacturing_orders` | 1090 | OT de fabricación recambios |
| `of_components` | 1192 | Componentes en OT |
| `cnc_programs` | 396 | Programas CNC vinculados a OT |
| `work_orders` | 409 | **OT de mantenimiento** |
| `work_order_operations` | 2871 | Operaciones por OT |
| `audit_ledger` | 335 | Audit ledger append-only |
| `him_interventions` | 301 | Historial Intervenciones Maquinaria |
| `predictive_alerts` | 282 | Alertas predictivas |
| `checklist_executions` | 186 | Checklists ejecutados |
| `sharpening_records` | 245 | Registros afilado punzones |
| `material_traceability` | 501 | Trazabilidad materiales |
| `asset_register` | 112 | Activos físicos (102 máquinas, 10 IT) |
| `iot_heartbeats` | 1 | **CRÍTICO bajo** — sin telemetría real |
| `maintenance_log` | 4 | **CRÍTICO bajo** — sin operación real |
| `maintenance_schedules` | 4 | Solo 3 activos (vibración 90d / CMM 365d / guías golpes) |
| `maintenance_rules` | 1 | **CRÍTICO** — solo una regla "Afilado 250K stroke" |
| `calibration_instruments` | 1 | **CRÍTICO** — sin trazabilidad metrológica |
| `machine_calibrations` | 2 | Casi vacío |
| `maintenance_incidents` | 0 | Tabla vacía |
| `incident_rca_analysis` | 0 | Sin RCA formal abierto |
| `incident_rca_nodes` | 0 | Sin árboles 5-Why / fishbone |
| `asset_condition_assessments` | 0 | Sin evaluaciones condición |
| `spare_obsolescence_reviews` | 0 | Sin revisiones obsolescencia |
| `work_order_cost_summary` | 0 | Sin agregado costes OT |

### 1.2 Objetos derivados

- **31 procedimientos almacenados** (sp_register_incident, sp_advance_phase, sp_check_of_readiness, sp_predictive_reorder, etc.)
- **40 vistas** (v_calibration_due, v_dies_maintenance_due, v_mtbf_mttr, v_maintenance_kanban, v_spare_press_semaphore, etc.)
- **~250 triggers** (auditoría duplicada `tr_*_audit` + `trg_audit_maintenance_*` + lógica negocio `TR_spm_*`, `TR_audit_*`)

### 1.3 Cobertura RLS

- **40 / 73 tablas** (55%) con RLS activo. Falta RLS en: `asset_register`, `bd_alerts`, `cell_assignments`, `checklist_template_items`, `cnc_programs` (depende), `component_cannibalism`, `component_lifecycle_log`, `die_checklist_items`, `document_templates`, `emergency_codes`, `him_approvals`, `him_document_versions`, `him_verifications`, `inventory_cycle_counts`, `iot_heartbeats`, `machine_calibrations`, `machine_maintenance_log`, `maintenance_incidents`, `maintenance_log`, `maintenance_reports`, `maintenance_task_standards`, `material_traceability`, `phase_consumables`, `quality_flags_History`, `sharpening_records`, `spare_part_cost_entries`, `spare_part_locations`, `spare_part_minimum_stock`, `stock_levels_History`, `of_time_sessions`, `stock_movements`.

### 1.4 Integraciones cross-schema

- **FK salientes (maintenance → otros):** 31 referencias hacia `box00_adn`, `dome_iam`, `engineering`, `master`, `materials`, `procurement`, `production`, `quality`, `docvault`. **Bien conectado.**
- **FK entrantes (otros → maintenance):** 30 referencias desde `commercial`, `costing`, `dome_core`, `engineering`, `isa95`, `knowledge`, `logistics`, `nexus`, `procurement`, `production`, `quality`. **`maintenance.manufacturing_orders` y `maintenance.work_orders` son hub central.**

### 1.5 Estado real de operación

- **OT activas/históricas:** 409 totales (232 afilado completado, 94 reparación, 60 mecanizado, 6 producción, 16 cancelled, 1 pending preventiva)
- **PM on-time compliance:** 231 / 232 (99.5%) — métrica excelente pero base reducida
- **Incidencias OF:** 97 totales (93 closed, 4 investigating). Distribución: 26 machine_stop, 26 material_issue, 17 quality_defect, 15 tool_break, 13 electrical
- **Alertas predictivas:** 282 (94 critical, 94 high, 94 medium) — datos seed, no operativos
- **Vibración:** 60 lecturas (datos seed marzo 2026), 1 sola máquina monitorizada
- **IoT heartbeats:** 1 fila → telemetría real **no operativa todavía**
- **Sharpening records:** 245 registros con trazabilidad strokes — **muy buena calidad metadato**
- **MTBF/MTTR calculado live:** 3 máquinas (Ai 98.8%, 80%, 98.5%) — datos parciales

### 1.6 Estándares registrados

`compliance.standards` tiene 5 inscritos: ISO 50001 (energía), IATF 16949, TISAX Lvl 4, VDA 6.3, ISO 27001. **Falta ISO 55000 (gestión activos)**, **ISO 17025 (metrología)**, **ISO 45001 (SST)**.

---

## FASE 2 — DICTÁMENES DE LOS 9 EXPERTOS

### Experto 1 — MANTENIMIENTO PREVENTIVO

**Qué existe bien:**
- Modelo `maintenance_schedules` permite frecuencia por **días / golpes / calendario** (`frequency_type`). Buen diseño.
- `maintenance_rules` permite triggers por `stroke_count` + `interval_days`. Bien para política "afilado cada 250K".
- Vista `v_dies_maintenance_due` integra strokes + reglas + última OT — excelente.
- 232 OT preventivas completadas con 99.5% on-time = disciplina demostrada históricamente.
- Trigger `TR_sharpening_reset_strokes` mantiene contador strokes coherente con OT.

**Qué falta (gaps):**
1. **`maintenance_rules` solo tiene 1 regla activa** — no hay PM plan formal por familia de equipo (prensas, troqueles, EDM, rectificadoras). Sin biblioteca PM no hay clase mundial.
2. **`maintenance_schedules` 3 entradas** — sin cobertura del parque 102 máquinas.
3. **No existe modelo RCM (Reliability-Centered Maintenance)** — tabla `failure_modes`, `consequence_matrix`, `maintenance_strategy_decision` faltantes.
4. **PM compliance KPI no persistido** — la métrica 99.5% es ad-hoc; no hay tabla `pm_compliance_history`.
5. **Sin tabla `pm_kit` (paquetes recambios + herramientas + checklist + horas-hombre por intervención).**

**3 gaps prioritarios:**
1. Biblioteca PM por tipo de equipo (ausente)
2. RCM decision tree (ausente)
3. Snapshot diario `pm_compliance_history` (ausente)

**Recomendación:** crear `maintenance.pm_strategy` (tipo equipo → plan → frecuencia/condición → tareas estándar) + `maintenance.pm_kit` (kit listo) + invariante `INV-PM-COVER` (toda máquina criticality≥medium debe tener schedule activo).

---

### Experto 2 — MANTENIMIENTO CORRECTIVO

**Qué existe bien:**
- `work_orders` con `maintenance_type` distingue preventivo / correctivo / afilado / mecanizado.
- `of_incidents` registra `root_cause_category` (man/machine/material/method) + `corrective_action` + `preventive_action` + `downtime_minutes` + `cost_impact`. Estructura 4M IATF correcta.
- `him_interventions` (Historial Intervenciones Maquinaria) — 301 registros, trazabilidad por componente.
- 93/97 incidentes están closed (96% cierre).
- `wo_escalation_rules` (6 reglas) para escalado automático.

**Qué falta:**
1. **`maintenance_incidents` tabla vacía paralela a `of_incidents`** — duplicación schema posible, gap arquitectónico.
2. **MTTR by incident_type no persistido** — solo on-demand vía calc engine.
3. **Sin SLA por prioridad/severidad** (tiempo respuesta máximo) — `wo_escalation_rules` tiene reglas pero sin tabla `priority_sla`.
4. **No hay `failure_code_catalog`** estándar (ISO 14224) — `incident_type` es texto libre.
5. **Sin Pareto automático** de fallos (vista calc.fn_pareto_failures faltante).

**3 gaps prioritarios:**
1. Catálogo códigos ISO 14224 (ausente)
2. SLA matrix por prioridad (ausente)
3. Pareto failures auto (calc faltante)

**Recomendación:** crear `maintenance.failure_codes` (ISO 14224 hierarchical: equipment_class → component → failure_mode → failure_cause) y referenciar desde `of_incidents.failure_code_id`. Add invariante `INV-CM-FAILCODE`.

---

### Experto 3 — MANTENIMIENTO PREDICTIVO

**Qué existe bien:**
- `iot_heartbeats` con campos vibration_mm_s, temperature_c, coolant_pressure_bar, spindle_power_kw, humidity_pct, `is_anomaly`, `anomaly_type`.
- `telemetry.vibration_readings` con RMS, peak, frequency, axis X/Y/Z, alarm_level NORMAL/WARNING.
- `predictive_alerts` 282 alertas con `alert_type` (overdue_maintenance / approaching_stroke_limit / failure_imminent).
- `ai.predictive_models` registra 5 modelos: die_wear_predictor_v2, oee_anomaly_detector, component_failure_classifier, maintenance_time_estimator, quality_defect_predictor.
- Vista `v_component_wear_prediction` (existe).

**Qué falta:**
1. **`ai.predictive_models.model_path` 0/5 poblados** — modelos registrados pero no desplegados. **Falsa percepción de cobertura.**
2. **`iot_heartbeats` 1 sola fila** — datos seed; sin streaming real desde PLCs/edge IoT.
3. **Sin tabla `vibration_threshold_iso10816`** — niveles A/B/C/D por velocidad rotación y tipo máquina.
4. **Sin `anomaly_label_feedback`** — operario no puede confirmar/rechazar anomalía → no hay reentrenamiento supervisado.
5. **Sin `forecast_remaining_useful_life`** — solo `asset_register.remaining_useful_life_pct` pero **manual**, no predictivo.
6. **Sin partición temporal** en `vibration_readings` ni `iot_heartbeats` — explotará con volumen real (estimado: 1M lecturas/máquina/día con 1Hz).

**3 gaps prioritarios:**
1. Despliegue real modelos (model_path NULL en 100%)
2. Streaming IoT real (1 sola lectura)
3. Particionado `vibration_readings` y `iot_heartbeats` (sin partición)

**Recomendación:** `maintenance.vibration_iso10816_thresholds` (clase/zona/máquina_type) + `ai.anomaly_feedback_loop` (operario clasifica TRUE_POSITIVE / FALSE_POSITIVE / NEEDS_REVIEW). Activar partición temporal mensual en `telemetry.vibration_readings` (ya hay particionado en audit_ledger / biometric — replicar patrón).

---

### Experto 4 — CALIBRACIONES (METROLOGÍA)

**Qué existe bien:**
- `calibration_instruments` con `accuracy_class`, `measurement_range`, `resolution`, `next_calibration_due`, `calibration_status`.
- `machine_calibrations` con `certificate_number`, `calibration_body`, `uncertainty_declared`, `document_path`, `expiry_date`.
- Vista `v_calibration_due` existe.
- Trigger `trg_calibration_status_update` actualiza status automáticamente.

**Qué falta (CRÍTICO):**
1. **Solo 1 instrumento registrado** — el laboratorio metrológico de la planta tiene **decenas** (calibres, micrómetros, CMM, durómetros, rugosímetros, lupas, comparadores) y **ninguno está en BD**. Sin trazabilidad metrológica IATF 16949 §7.1.5.
2. **`calibration_instruments.serial_number` no indexed** — búsqueda por nº serie será lenta cuando se pueblen ~100 instrumentos.
3. **Sin cadena de patrones** — `calibration_standards` (patrones primarios/trabajo) ausente. ISO 17025 §6.5.
4. **Sin `r_and_r_studies`** (Repeatability & Reproducibility / MSA) más allá de `quality.msa_studies` — falta enlace `instrument_id` ↔ msa_studies.
5. **Sin `calibration_certificate_pdf`** referenciado en docvault con expiración.
6. **`calibration_body` texto libre** — no FK a master.suppliers calibration-accredited.

**3 gaps prioritarios:**
1. Poblar instrumentos planta reales (1 vs N esperados)
2. Patrones / chain of metrological traceability (ausente)
3. FK calibration_body → suppliers acreditados (ausente)

**Recomendación:** crear `maintenance.calibration_standards` (patrones) + `maintenance.calibration_chain` (instrumento→patrón_referencia→patrón_nacional) + enriquecer `calibration_instruments.calibration_body_id` FK + `INV-CAL-CHAIN` (todo instrumento crítico debe tener cadena hasta patrón nacional).

---

### Experto 5 — GMAO (ciclo OT, asignación, costes, KPIs)

**Qué existe bien:**
- Ciclo OT completo: `work_orders` → `work_order_operations` (2871) → `work_order_operation_staff` → `work_order_components` (817 enlaces) → `work_order_spare_parts`.
- Campos coste robustos: `estimated_cost_eur`, `actual_cost_eur`, `chr_snapshot_eur_hour`, `machine_rate_snapshot`, `total_labor_hours`, `total_parts_cost`, `total_cost`.
- `optimistic locking` con `row_version` (timestamp) presente — soporta ADR-014.
- Concurrency token + IATF signatures (`approved_drawing` + `approved_by` + `approved_drawing_date`).
- Trigger `trg_require_engineer_signature_on_work_order` + `trg_block_work_order_without_approved_drawing` (HITL real).
- Motor `calc.fn_mtbf_mttr_engine` funcional (3 máquinas con datos vivos).
- Vista `v_maintenance_kanban` + `v_technician_workload` + `v_operator_workload`.

**Qué falta:**
1. **`work_order_cost_summary` vacía** (0 filas) pese a 409 OT — agregación coste no persiste.
2. **`v_technician_workload` vacía** — workload no operativa.
3. **No hay `pm_compliance_history` snapshot diario** (KPI clase mundial).
4. **No hay `wrench_time` tracking** (tiempo efectivo / tiempo total — KPI CMRP).
5. **No hay `backlog_management`** (OT pendientes >30/60/90 días).
6. **Estados OT inconsistentes:** mezcla EN/ES: `'completed'` vs `'Pending'` — case inconsistency en `work_orders.status`.

**3 gaps prioritarios:**
1. Agregado coste OT (vacío)
2. Snapshot diario KPIs MTBF/MTTR/availability/wrench-time/PM-compliance
3. Normalización estados OT (case + idioma + catálogo maestro)

**Recomendación:** crear `maintenance.kpi_daily_snapshot` (machine_id, date, mtbf_h, mttr_h, availability, pm_compliance_pct, backlog_count, wrench_time_pct) + Job Agent diario. Add `INV-WO-STATUS-CASE` (status debe ser lowercase + en catálogo `maintenance.wo_status_codes`).

---

### Experto 6 — SEGURIDAD (LOTO, permisos especiales, EPI)

**Qué existe bien:**
- `safety.epi_catalog` + `safety.epi_deliveries` — catálogo EPI + entregas a operarios.
- `emergency_codes` (1 fila, no-update no-delete) — bien protegida.
- Trigger `TR_emergency_codes_no_delete` + `TR_emergency_codes_no_update`.

**Qué falta (CRÍTICO):**
1. **NO existe tabla LOTO** (Lockout/Tagout). Sin `loto_procedures`, `loto_locks`, `loto_isolation_points`, `loto_verifications`. **Incumple OHSAS / ISO 45001 / OSHA 1910.147.**
2. **NO existe `permit_to_work`** (caliente, espacios confinados, alturas, eléctrico, izado). Bloqueante.
3. **NO existe `risk_assessment_per_task`** ni `jsa_job_safety_analysis`.
4. **No hay `safety_incident_log`** (accidente, casi-accidente, condición insegura).
5. **No hay vinculación obligatoria OT correctiva → JSA** (toda intervención debería traer JSA antes de iniciar).
6. **`emergency_codes` 1 fila** — sin protocolos paro emergencia, evacuación, derrame, etc.

**3 gaps prioritarios:**
1. LOTO completo (ausente)
2. Permit-to-work (ausente)
3. safety_incident_log + JSA (ausente)

**Recomendación:** crear schema `safety_operations` con tablas `loto_procedure`, `loto_isolation_point`, `loto_execution`, `permit_to_work`, `jsa_template`, `jsa_execution`, `safety_incident`. Trigger BD: no se puede iniciar work_order con `maintenance_type='reparacion'` Y `requires_loto=1` sin LOTO ejecutado verificado. **INV-SAFETY-LOTO**.

---

### Experto 7 — IATF 16949 (documentación, registros, evidencia)

**Qué existe bien:**
- `documents` (8691 filas) ya integradas a `documents_with_entity_type`.
- `document_templates` (30 plantillas).
- `audit_ledger` con `integrity_hash` + `TR_audit_hash_on_insert` + `TR_audit_append_only_update` + `TR_audit_no_delete` → **append-only chain de custodia**.
- `him_interventions.him_number + him_version` versionado.
- IATF signatures sobre work_orders (`approved_by` + trigger guard).
- `compliance.standards` con IATF 16949 registrado.
- `compliance.audit_findings` + `audits` esquema activo.

**Qué falta:**
1. **No hay `iatf_clause_coverage`** — mapeo cláusula IATF → tabla/proc/invariante BD evidenciando compliance.
2. **`compliance.data_retention_policies`** no enlaza obligatoriamente con `maintenance.*` — sin retención específica para registros mantenimiento (10 años IATF mínimo).
3. **Sin `nonconformity_link_to_maintenance`** — un NC de auditoría debería poder enlazar a OT correctiva.
4. **Sin `auditor_observation_per_workorder`** — registro de findings durante auditoría sobre OT específica.
5. **`compliance.standards` no incluye ISO 55000** (gestión activos) ni **ISO 17025** (metrología).

**3 gaps prioritarios:**
1. Mapeo cláusula↔evidencia BD (iatf_clause_coverage faltante)
2. Retención específica registros mantenimiento (10y mínimo)
3. Falta ISO 55000 + ISO 17025 + ISO 45001 en standards

**Recomendación:** `compliance.standard_clause_evidence` (standard_id, clause_code, evidence_object_id, evidence_object_type, last_verified_at). Poblar cláusulas IATF §7.1.3, §7.1.5, §6.1.2.3 → tablas/procs/views específicos. Add `INV-IATF-EVIDENCE`.

---

### Experto 8 — LIDERAZGO MANTENIMIENTO (Director dashboards, alertas, escalado)

**Qué existe bien:**
- `bd_alerts` (2 filas, 1 activa) con severity + alert_type — patrón correcto.
- Vista `v_approval_dashboard`, `v_maintenance_kanban`, `v_spare_press_semaphore`, `v_machine_workload`, `v_calibration_due`.
- `wo_escalation_rules` (6 reglas) para escalado por inactividad/criticidad.
- `approval_proposals` (11) + `approval_comments` para flujo HITL IA → Director.
- Memoria Director: integración con `ui.ai_widget_contexts` (sesión 2026-05-21) + Sidebar Ingeniería custodia Páver.

**Qué falta:**
1. **No hay `director_dashboard_kpi_snapshot`** — KPIs ejecutivos diarios materializados (cost trends, availability fleet-wide, top-5 worst performers).
2. **`bd_alerts` solo backup_overdue** — no hay alertas predictivas elevadas (vibración crítica → Director), MTBF deteriorando, calibración crítica vencida.
3. **Sin `escalation_chain` configurable** — fallback Director cuando alerta no respondida no documentado.
4. **No hay `risk_register`** (riesgo, propietario, mitigación, due date).
5. **`maintenance_reports` 1 fila** — reporting periódico mensual no operativo.

**3 gaps prioritarios:**
1. KPI snapshot ejecutivo (vacío)
2. Alertas críticas no llegan a Director (solo backup)
3. Risk register ausente

**Recomendación:** `maintenance.director_kpi_snapshot` materializado diario + `maintenance.risk_register` + ampliar `bd_alerts` con auto-feed desde `predictive_alerts.severity='critical'`. INV-LEAD-ALERT.

---

### Experto 9 — IA-OBSERVABILIDAD (anomaly detection, ML, recomendaciones)

**Qué existe bien:**
- 5 modelos en `ai.predictive_models` (die_wear, oee_anomaly, failure_classifier, time_estimator, quality_defect).
- 557 predicciones en `ai.predictions`, 165 audit_anomalies.
- `ai.anomaly_rules` reglas heurísticas, `ai.norm_alerts`.
- Trigger `trg_ptl_lessons_on_anomaly` aprende cuando anomalía detectada.
- `ai.embeddings` + `ai.embedding_queue` (bootstrap RAG).
- `ai.explainability_log` para XAI.
- `ai.few_shot_examples` y `causal_patterns`.

**Qué falta:**
1. **`model_path` NULL en 100% modelos** — no hay despliegue real, son catálogo virtual.
2. **Sin `model_drift_metrics`** — no detectamos cuando un modelo degrada (precision/recall caen).
3. **Sin `ai.recommendation_to_director`** flujo HITL — `ai.action_proposals` existe pero no específico a mantenimiento.
4. **Sin `iot_event_filter_pipeline`** documentado — INV-022 menciona `sp_filter_iot_event` pero no hay tabla de quarantine inspeccionable.
5. **Sin `ai_maintenance_explainability`** que vincule predictive_alert → features que la dispararon → recomendación operario.

**3 gaps prioritarios:**
1. Modelos sin path (catálogo virtual)
2. Sin drift detection
3. Sin pipeline IoT→quarantine inspeccionable

**Recomendación:** `ai.model_drift_log` (model_id, metric, baseline, current, drift_pct, alert) + `ai.maintenance_explanation` (prediction_id, feature_name, contribution_pct, top_3_features). INV-AI-DRIFT-MAINT.

---

## FASE 3 — SÍNTESIS CONCILIO + PLAN MEJORA

### Top 10 GAPS consolidados (ordenados por criticidad)

| # | Gap | Severidad | Experto raíz | Impacto |
|---|---|---|---|---|
| 1 | **LOTO / Permits / JSA inexistentes** | CRÍTICO | Seguridad (6) | Bloqueante ISO 45001, riesgo accidente grave |
| 2 | **Calibraciones: 1 instrumento poblado vs N reales en planta** | CRÍTICO | Calibraciones (4) | Bloqueante IATF §7.1.5, trazabilidad metrológica nula |
| 3 | **Modelos IA predictivos `model_path` NULL en 100%** | CRÍTICO | Predictivo (3) + IA (9) | Falsa cobertura, sin valor real |
| 4 | **Sin failure_codes ISO 14224** | ALTO | Correctivo (2) | Sin Pareto fallos, sin benchmarking |
| 5 | **Sin biblioteca PM por familia equipo + RCM** | ALTO | Preventivo (1) | Plan PM incompleto frente a 102 máquinas |
| 6 | **KPI snapshots no persistidos (MTBF/MTTR/PM-compliance/availability daily)** | ALTO | GMAO (5) + Liderazgo (8) | Sin tendencias, sin dashboards históricos |
| 7 | **RCA formal: 0 análisis abiertos pese a 97 incidentes** | ALTO | Correctivo (2) | Reincidencias no atacadas raíz |
| 8 | **IoT streaming real: 1 heartbeat, sin partición temporal** | ALTO | Predictivo (3) | No escalable, no operativo |
| 9 | **Cobertura invariantes mantenimiento: 5/136 (3.7%)** | ALTO | Concilio | BD no se autoprotege en este dominio |
| 10 | **iatf_clause_coverage + ISO 55000 / 17025 / 45001 ausentes** | MEDIO | IATF (7) | Sin evidencia trazable para auditorías |

### Plan de mejora en 3 capas

**CAPA 1 — 24h (rápido / sin riesgo)**

- A1. Añadir 3 invariantes BD detectivas (NO modificar datos): `INV-PM-COVER` (cada máquina criticality≥medium debe tener schedule), `INV-CAL-INSTR-MIN` (>10 instrumentos esperados), `INV-AI-MODEL-PATH` (modelo activo sin path = critical).
- A2. View `maintenance.v_concilio_gaps_dashboard` materializando los 10 gaps top con SQL contadores reales.
- A3. Poblar `compliance.standards` con ISO 55000, ISO 17025, ISO 45001 (3 inserts simples).
- A4. Documentar el GAP-map en ADR-XXX (sin migración).

**CAPA 2 — 1 sprint (1-2 semanas)**

- B1. Schema `safety_operations` con LOTO + Permit-to-Work + JSA (V446-V450).
- B2. `maintenance.failure_codes` ISO 14224 + FK desde `of_incidents.failure_code_id` (V451).
- B3. `maintenance.kpi_daily_snapshot` materializado + Job Agent diario (V452).
- B4. `maintenance.calibration_standards` + `calibration_chain` + poblar 30+ instrumentos reales (V453).
- B5. `ai.model_drift_log` + `ai.maintenance_explanation` + setear `model_path` real para los 5 modelos (V454).
- B6. Normalización estados OT (`wo_status_codes` catálogo maestro + lowercase) (V455).

**CAPA 3 — 1 trimestre**

- C1. RCM decision tree completo (`maintenance.rcm_decision`, `failure_consequence_matrix`, `maintenance_strategy`) + poblar 102 máquinas.
- C2. Streaming IoT real: edge ingestion → `telemetry.vibration_readings` particionada mensual + dashboard ISO 10816 thresholds.
- C3. `compliance.standard_clause_evidence` con mapeo IATF §7.1.3 / §7.1.5 / §6.1.2.3 + ISO 55000.
- C4. `maintenance.risk_register` + flujo escalado configurable.
- C5. Despliegue real modelos predictivos (ONNX/Ollama integration) + feedback loop operario.

### Motores `calc.*` que faltan (propuestos)

| Motor | Descripción | Caller |
|---|---|---|
| `calc.fn_pm_compliance` | Compliance plan preventivo: planned vs executed on-time por máquina/periodo | Director KPI |
| `calc.fn_calibration_due` | Instrumentos a calibrar próximos N días con criticality | Metrología |
| `calc.fn_failure_pareto` | Top-N fallos por máquina (ISO 14224 codes) | Correctivo |
| `calc.fn_wrench_time` | Tiempo efectivo / tiempo total por técnico | GMAO |
| `calc.fn_rul_estimator` | Remaining Useful Life componente (sustituir manual asset_register) | Predictivo |
| `calc.fn_availability_inherent` | Ai = MTBF/(MTBF+MTTR) — existe vía mtbf_mttr_engine; vista standalone | Director |
| `calc.fn_overdue_workorders` | Backlog OT pendientes > N días por prioridad | Liderazgo |
| `calc.fn_mtbf_trend` | Tendencia MTBF rolling 30/90/180 días | Liderazgo + IA |

### Invariantes nuevas propuestas (BD se autovalida)

- **INV-PM-COVER**: toda máquina con criticality IN ('high','critical') debe tener `maintenance_schedules` activo.
- **INV-CAL-CHAIN**: todo instrumento crítico en `calibration_instruments` debe tener `calibration_standards` (cadena trazabilidad).
- **INV-AI-MODEL-PATH**: modelos `ai.predictive_models.is_active=1` deben tener `model_path` NOT NULL.
- **INV-RCA-OPEN**: incidentes severity='high'+ closed sin entry en `incident_rca_analysis` = violación.
- **INV-SAFETY-LOTO**: OT correctiva `requires_loto=1` sin `loto_execution.verified=1` previo = violación crítica.
- **INV-FAIL-CODE**: incidentes resueltos sin `failure_code_id` = violación.
- **INV-KPI-SNAPSHOT**: ausencia de snapshot diario `kpi_daily_snapshot` en últimas 25h = critical alert.
- **INV-WO-STATUS-CASE**: status work_order debe estar en lowercase y en catálogo `wo_status_codes`.
- **INV-IATF-EVIDENCE**: toda cláusula IATF mapeada debe tener evidencia verificada < 1 año.
- **INV-AI-DRIFT-MAINT**: modelo en producción >30d sin entry en `model_drift_log` = warning.

### Integraciones cross-schema pendientes

- `safety_operations.loto_execution` ↔ `maintenance.work_orders` (guard correctivas).
- `quality.msa_studies` ↔ `maintenance.calibration_instruments` (R&R por instrumento).
- `ai.maintenance_explanation` ↔ `maintenance.predictive_alerts` (XAI cada alerta).
- `compliance.standard_clause_evidence` ↔ `maintenance.*` (evidencia cláusulas).
- `nexus.cost_imputations` ↔ `maintenance.kpi_daily_snapshot` (coste mantenimiento mensual ejecutivo).
- `production.downtime_events` ↔ `maintenance.failure_codes` (FK para alimentar Pareto).

---

## FASE 4 — COMPARACIÓN ESTÁNDAR INDUSTRIAL

### CMRP Body of Knowledge (Society for Maintenance & Reliability Professionals)

5 pilares CMRP:
1. **Business & Management** — PARCIAL. Hay `chr_snapshot_eur_hour`, `total_cost`, pero falta `risk_register` + `maintenance_budget_tracking`.
2. **Manufacturing Process Reliability** — PARCIAL. OEE existe (telemetry.oee_shifts + machine_oee_snapshots) pero MTBF trends no persisten.
3. **Equipment Reliability** — DÉBIL. RCM ausente, failure modes ausentes, RUL manual no predictivo.
4. **Organization & Leadership** — PARCIAL. HITL OK, Director-centric OK, pero escalado debil.
5. **Work Management** — FUERTE. Ciclo OT excelente, costing, signatures, RLS.

**Veredicto CMRP: 55-60%. Falta principalmente pilar 3 (Reliability) y profundidad de pilar 2.**

### IATF 16949 §7.1.3 — Mantenimiento de infraestructura

Requisitos clave:
- §7.1.3.1 *Plant, facility and equipment planning* — PARCIAL (asset_register existe pero condition_assessments vacío).
- §7.1.4 *Environment for operation of processes* — DÉBIL (sin gestión condiciones ambientales para procesos críticos).
- §7.1.5 *Monitoring and measuring resources* (metrología) — **GAP CRÍTICO** (1 instrumento poblado).
- §7.1.5.1.1 *Calibration / verification records* — INSUFICIENTE.
- §7.1.5.2 *Measurement traceability* — **AUSENTE** (sin cadena patrones).
- §7.1.5.3 *Laboratory requirements* — sin `lab_accreditations` enlazado.
- §6.1.2.3 *Contingency plans* — ausente (sin tabla emergency runbook por máquina crítica).

**Veredicto IATF: 40%. Bloqueante para auditoría externa.**

### ISO 55000 (Asset Management)

- *Asset register* — OK (112 activos).
- *Asset criticality* — OK (campo presente).
- *Lifecycle costing* — PARCIAL (cost por OT pero no LCC histórico activo).
- *Strategic Asset Management Plan (SAMP)* — AUSENTE.
- *Risk-based decisions* — AUSENTE.
- *Performance monitoring* — PARCIAL (KPIs no persistidos).

**Veredicto ISO 55000: 30%. Necesita capa estratégica completa.**

### ISO 45001 / OHSAS — SST

- LOTO — **AUSENTE**.
- Permit-to-work — **AUSENTE**.
- JSA — **AUSENTE**.
- Incident log accidentes — **AUSENTE** (sólo of_incidents productivos).
- EPI — OK básico.

**Veredicto ISO 45001: 15%. NO se puede pasar auditoría.**

### Brechas resumidas vs cada estándar

| Estándar | Cumplimiento estimado | Top bloqueantes |
|---|---|---|
| CMRP | 55-60% | RCM + failure modes + RUL predictivo |
| IATF 16949 §7.1.3-5 | 40% | Cadena metrológica + contingency plans |
| ISO 55000 | 30% | SAMP + LCC + risk-based decisions |
| ISO 45001 | 15% | LOTO + Permits + JSA + safety incidents |
| ISO 17025 | 10% | Catálogo instrumentos + patrones + acreditación |

---

## CIERRE — Próxima acción recomendada

**Tres opciones a presentar al Director (SÍ/NO):**

1. ¿Iniciamos CAPA 1 (24h, sin riesgo: solo invariantes detectivas + view dashboard + 3 standards insert)?
2. ¿Priorizar **safety_operations LOTO** (CAPA 2, gap #1 crítico bloqueante ISO 45001) o **calibraciones reales** (gap #2 crítico bloqueante IATF §7.1.5) como primer sprint?
3. ¿Encargamos a Sonnet la migración V446 (`failure_codes` ISO 14224) en paralelo a la decisión Director?

**Path informe:** `F:/PaverOS/audits/2026-05-25_concilio_mantenimiento/00_dictamen_concilio_mantenimiento.md`

— Firma del Concilio (9 expertos, sesión 2026-05-25)
