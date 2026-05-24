# FORENSE-8: Auditoria Mitocondrial — MOTORES DE CALCULO

**Fecha:** 2026-05-24
**BD:** PaverBD (localhost, SQL Server 2022 RTM-GDR 16.0.1180.1, compat 160, Developer Edition)
**Auditor:** FORENSE-8 (Claude Opus 4.7 / Claude Code)
**Scope:** Inventario de motores de calculo que la BD ejecuta (vistas + procs + UDFs + computed cols + triggers) y mapa de los que faltan, estan duplicados o dispersos.

> Esta auditoria NO aplica fixes. Solo detecta, cataloga y propone. La construccion de los motores que faltan corresponde a un epico posterior (ADR-019 propuesto al final).

---

## INDICE DE SEVERIDAD — TOP HALLAZGOS

| ID | Severidad | Hallazgo | Afectados |
|----|-----------|----------|-----------|
| F8-OEE-01 | **P0** | TRES tablas de hechos OEE coexisten con motores distintos: `telemetry.oee_shifts` (12.744 rows) · `maintenance.machine_oee_snapshots` (4.296) · `oee.oee_metrics` (0, motor activo `oee.sp_calculate_oee` que nadie llama) · `maintenance.oee_snapshots` (1) — 4 fuentes de la verdad para la misma metrica | 4 tablas + 5 vistas + 3 procs |
| F8-CHR-01 | **P0** | SEIS vistas calculan precio hora (chr/hourly_rate) con formulas DIVERGENTES: `costing.v_gct_company_hourly_rate`, `costing.v_gct_department_hourly_rate`, `costing.v_gct_group_hourly_rate`, `rrhh.v_chr_real`, `rrhh.v_chr_dinamico`, `rrhh.v_chr_por_grupo`, `costing.v_hourly_rate_calculation` (7 totales). SS hardcoded 32% en una; otra usa `social_security_pct`; otra mete `coste_formacion`. Resultados distintos para el mismo staff | 7 vistas + tablas gct/salary |
| F8-CPK-01 | **P0** | Cpk se calcula en 5 sitios distintos: computed col `quality.spc_capability.cpk`, computed col `quality.dimensional_measurements.cpk`, computed col `quality.control_measurements.cpk`, `quality.sp_cpk_rolling_evaluation` (5.244 chars con la formula desplegada 4 veces dentro), `quality.v_spc_realtime.current_cpk`. Cmk (consigna IATF Director) tiene UNA tabla `quality.capability_studies` pero CERO motor | 5 puntos + 0 motor Cmk |
| F8-NULL-01 | **P0** | 0 procs de contabilidad. `accounting.asiento` y `accounting.plan_cuentas` existen pero sin proc de asiento automatico, sin proc de cierre mensual, sin proc IVA, sin proc Modelo 303. Toda la logica vive (o NO vive) en el backend. PGC2007 sin motor BD | accounting/fiscal/banking sin procs |
| F8-NULL-02 | **P0** | 0 procs de Sage export. Tablas `integration.sage_pending_exports` + `integration.sage_sync_log` poblan eventos, pero el N+1 documentado en memoria sigue resuelto solo en backend Python. Cero motor BD para reconciliacion | integration.sage_* |
| F8-LIVE-01 | **P0** | "Live cost ADR pendiente" del Director NO TIENE motor BD. Hay computed col `maintenance.spare_part_inventory.cost_total_live_eur` (NO persisted, V) que solo suma 5 buckets `cost_*_eur`. No incluye: amortizacion, horas mecanizado a tarifa actual, overhead, dolar/euro. Vista `costing.v_die_tco` cubre solo TCO de troquel, no de cada componente individual ni con tarifa GCT actual | 1 computed col + 1 vista |
| F8-MRP-01 | **P0** | NO existe motor MRP/CRP/APS. 0 procs. Tabla `production.demand_forecasts` existe pero ningun motor la consume. `integration.chronos_capacity` carga (computed col `load_pct`) pero sin schedule pivot. Bottleneck solo en `nexus.sp_detect_bottleneck_and_balance` (TOC light, solo umbral pendientes) | 1 proc TOC light + 0 MRP |
| F8-AQL-01 | **P0** | Tabla `quality.aql_inspections` existe. 0 motor AQL c=0 (ANSI Z1.4). No hay logica de tabla muestreo. Solo registro manual | 1 tabla, 0 motor |
| F8-VDA-01 | **P0** | Tablas `compliance.vda_audit_scores`, `compliance.vda_process_elements`, `quality.vda65_audit_items` existen. 0 procs scoring VDA. Solo agregadores genericos | 3 tablas, 0 motor scoring |
| F8-ROP-01 | **P0** | Tabla `master.minimum_stock_levels` + `engineering.die_components.min_stock_level` + `master.suppliers.lead_time_days` existen. NINGUN motor calcula ROP = avg_consumption * lead_time + safety_stock. EOQ = sqrt(2*D*S/H) no existe. ABC/XYZ analisis: 0 columnas, 0 motor. Solo vista `v_stock_coverage_days` calcula dias cobertura (cruda) | 4 piezas dato, 0 motor agregador |
| F8-MAINT-01 | P1 | `maintenance.v_mtbf_mttr` calcula MTBF/MTTR pero solo cuenta `work_orders` con `maintenance_type='corrective'`. No descuenta tiempo planificado (no es availability inherent). Si los WO se categorizan mal, MTBF se rompe silenciosamente | 1 vista |
| F8-SCALAR-01 | P1 | 18 scalar UDFs no inlineables (lecciones FORENSE-5). Solo 4 usados en hot paths reales: `master.fn_should_apply_quality_hold` (25 referencias), `dbo.fn_check_operator_iluo` (22 ref + 2 triggers gigantes en `operator_machine_sessions`), `dome_sec.fn_calculate_anomaly_score` (9 ref). El resto: PII masks (en RLS predicates). Costo performance estimado: cada update de OMS dispara ~2.7K char trigger con fn_check_operator_iluo NO inlineable | 4 fn + 47 usos |
| F8-TRIG-CALC-01 | P1 | 13 triggers que ESCRIBEN columnas calculadas (no audit): `trg_ptl_autocalc_cost_on_close`, `trg_die_wear_status_auto`, `TR_dies_recalc_next_maintenance`, `TR_rdi_budget_sync_cost`, `TR_iluo_qual_auto_badge` (CURSOR adentro), `TR_quot_xss_and_guards`, `TR_proposal_update_knowledge`, etc. Coexisten con computed cols del mismo dato => doble verdad. Si computed col da X y trigger asigna Y, gana el trigger sin que nadie lo sepa | 13 triggers calc |
| F8-NOPERSIST-01 | P1 | 38 computed cols NO PERSISTED (recalculo cada query). Entre ellas las criticas: `commercial.invoices.total_eur` (no persistido pero `subtotal_eur` si), `engineering.die_wear_counters.life_index_pct` y `wear_index_pct`, `engineering.die_budgets.*` (4 columnas total/margen/subcontract/subtotal), `maintenance.spare_part_inventory.cost_total_live_eur`, `quality.non_conformities.cost_total_eur` | 38 cols recalc |
| F8-FORMULA-DUP-01 | P1 | `total_eur = quantity * unit_price_eur` aparece como computed col en 6 tablas distintas con formulas casi identicas pero variaciones (CONVERT decimal(12,2), tax_rate inline, ISNULL distintos). El "motor multiplicacion factura" esta replicado | 6 tablas |
| F8-OEE-FORMULA-01 | P1 | Formula OEE divergente: `sp_calculate_oee` calcula availability como `(actual_min/planned_min)*100`, `sp_record_oee_shift` la calcula como `uptime / effective_time` (effective = planned - setup). Performance: en sp_calculate_oee es `actual_output/planned_output`, en sp_record_oee_shift es `total_strokes / target_strokes` con cap a 200% manual. Tres definiciones de OEE convivientes | 3 motores |
| F8-CASCADE-01 | P1 | `dbo.v_holding_oee_summary` (la vista "holding OEE" para Director) NO calcula OEE. Solo cuenta machines y suma `purchase_cost_eur`. La columna `target_oee_pct` ni siquiera viene de medicion real, viene de `master.machines` (target establecido). Director NO ve OEE real consolidado en el dashboard "holding" | 1 vista crucial |
| F8-CALENDAR-01 | P1 | `rrhh.v_chr_dinamico` mete fallback `ISNULL(cd.total_hours, 1750)` (1750 horas/año hardcoded). Si calendario laboral no se ha cargado para ese año, calcula CHR con 1750 sin avisar. Cataluña 2026 son 1.728h convenio metalgrafico. Bias silencioso ~1.27% en todos los staff | 1 vista |
| F8-BROKER-01 | P1 | `is_broker_enabled=0` en la BD pero existen 2 service_queues (`NexusEventQueue`, `NexusInitiatorQueue`) configuradas. Service Broker en estado zombie: workers no consumen, eventos se acumulan. El "motor reactivo" disenado en arquitectura `ai` esta apagado | DB-wide |
| F8-INDEXED-01 | P2 | 1 sola indexed view (`nexus.v_event_stats_materialized`). 99% vistas sin SCHEMABINDING. Imposible materializar dashboards. Sin Resultset Cache (SQL Server 2022 Edge feature) | DB-wide |
| F8-COMP-COL-OEE | P2 | `maintenance.machine_oee_snapshots.availability_pct` y `quality_pct` son computed col PERSISTED — pero `performance_pct` y `oee_pct` NO son computed (calculados por backend o NULL). Inconsistencia parcial | 1 tabla |
| F8-RPN-01 | P2 | RPN aparece en 2 tablas (`amfe_lines`, `fmea_items`) con la misma formula pero diferentes castings (`amfe_lines` no convierte, `fmea_items` convierte a `int`). Dos motores AMFE/FMEA paralelos | 2 tablas |
| F8-DSO-01 | P2 | `financial.v_accounts_receivable` calcula aging buckets en CASE WHEN inline (no es funcion reutilizable, no es UDF). Cada vista de aging necesita repetir el bucketing. DSO no se calcula en ningun lugar (Days Sales Outstanding) — 0 vistas con la formula `(AR/Sales)*365` | 1 vista + 0 DSO |
| F8-RRHH-01 | P2 | Coste laboral total / vacaciones devengadas vs disfrutadas / ILUO compliance: motores parciales. `v_iluo_compliance_by_machine` existe (compliance por maquina), pero `vacation_balance` no esta calculada en ninguna vista. `rrhh.calendar_days` (1.096 rows) + `rrhh.employee_absences` sin motor consolidador anual | 0 vistas vacaciones |
| F8-ANOM-01 | P2 | `dome_sec.fn_calculate_anomaly_score` NO inlineable + invocada 9 veces en sql_modules. Pesos hardcodeados (30/25/20/15). No es configurable. No hay AI feedback loop con `ai.learning_feedback`. Score estatico | 1 fn |
| F8-RECALC-LATE | P2 | `maintenance.sp_recalc_spare_costs` suma "cost entries posteriores a modified_at" — depende de relativo a `modified_at`. Si ese campo se reinicia o falla audit, el suma se duplica. Riesgo de double counting | 1 proc |
| F8-AI-WARMUP | P2 | Schema `ai` con 29 tablas existe (memoria FORENSE / sesiones). Workers de inferencia configurados (ai_warmup ADR-012). Pero los motores de calculo NO consultan `ai.predictive_models` ni `ai.predictions` antes de devolver. Es un motor IA isolated del flujo de calculo | DB-wide |
| F8-COMPLIANCE-01 | P3 | `compliance.v_compliance_dashboard` correcto (porcentaje conformes/total). Pero `dbo.v_compliance_100_report` y `dbo.v_fractal_compliance_report` no tienen SCHEMABINDING, no son indexed views, y el dashboard del Director se materializa cada hit | 3 vistas |
| F8-WHEREUSED-01 | P3 | BOM rollup multi-nivel NO existe. `engineering.v_die_bom_with_templates` es plano (un nivel). No hay CTE recursive sobre `die_bom` para explosion N niveles ni where-used impact analysis | 1 vista plana |

---

## 1. INVENTARIO DE CALCULOS EXISTENTES

### 1.1 Top 30 vistas con agregaciones complejas

Criterio: `SUM + COUNT + AVG + CASE WHEN + window function + STDEV` >= 5.

| Schema.View | SUM | COUNT | AVG | STDEV | CASE | OVER | Tamano |
|-------------|-----|-------|-----|-------|------|------|--------|
| master.v_expert_conformity | 1 | 27 | 0 | 0 | 18 | 0 | 7.072 |
| dbo.v_data_quality_report | 3 | 30 | 0 | 0 | 0 | 0 | 5.615 |
| dbo.v_db_health_dashboard | 2 | 30 | 0 | 0 | 2 | 0 | 3.292 |
| telemetry.v_oee_per_die | 21 | 2 | 2 | 0 | 7 | 0 | 2.247 |
| rrhh.v_ifc_completo | 0 | 0 | 0 | 0 | 28 | 0 | 5.746 |
| financial.v_controller_summary | 15 | 3 | 2 | 0 | 7 | 0 | 4.076 |
| rdi.v_rdi_kpis | 11 | 4 | 1 | 0 | 11 | 0 | 2.131 |
| quality.v_ppap_completeness | 11 | 1 | 0 | 0 | 11 | 0 | 1.573 |
| rrhh.v_gct_precio_hora | 15 | 0 | 0 | 0 | 6 | 0 | 4.269 |
| maintenance.v_spare_weighted_avg_cost | 6 | 1 | 2 | 0 | 10 | 1 | 2.044 |
| maintenance.v_spare_part_stock_status | 9 | 1 | 0 | 0 | 9 | 0 | 1.692 |
| nexus.v_queue_health | 9 | 0 | 0 | 0 | 9 | 0 | 1.614 |
| rrhh.v_operator_fatigue_realtime | 2 | 3 | 0 | 0 | 13 | 0 | 4.751 |
| costing.v_gct_department_hourly_rate | 9 | 2 | 0 | 0 | 6 | 0 | 5.629 |
| maintenance.v_die_total_investment | 8 | 2 | 0 | 0 | 7 | 0 | 1.770 |
| quality.v_cascade_progress | 6 | 3 | 0 | 0 | 7 | 0 | 1.358 |
| maintenance.v_component_life_statistics | 6 | 1 | 1 | 2 | 6 | 0 | 1.140 |
| maintenance.v_spare_parts_cost_by_wear_class | 8 | 3 | 2 | 0 | 2 | 0 | 1.333 |
| compliance.v_tisax_maturity_summary | 4 | 1 | 6 | 0 | 4 | 0 | 969 |
| costing.v_die_tco | 8 | 3 | 0 | 0 | 3 | 0 | 4.449 |
| quality.v_spc_western_electric_violations | 0 | 5 | 0 | 0 | 7 | 1 | 3.656 |
| costing.v_gct_group_hourly_rate | 11 | 1 | 0 | 0 | 0 | 0 | 1.128 |
| maintenance.v_spare_press_semaphore | 5 | 1 | 0 | 0 | 6 | 0 | 2.538 |
| quality.v_supplier_quality_performance | 6 | 2 | 0 | 0 | 4 | 0 | 1.081 |

**Observaciones clave:**
- `master.v_expert_conformity` 7.072 chars con 27 COUNT + 18 CASE WHEN: motor de conformidad del Concilio sin SCHEMABINDING.
- `telemetry.v_oee_per_die` es el motor OEE weighted por shift_duration_minutes (mas serio que `oee.v_oee_summary` que solo AVG simple).
- `costing.v_gct_department_hourly_rate` 5.629 chars con 5 CTEs: es el motor mas completo de precio hora pero sin equivalente persistido.

### 1.2 Procs de calculo (16 motores nombrados explicitamente)

| Categoria | Schema.Proc | Tamano | Funcion |
|-----------|-------------|--------|---------|
| OEE | `oee.sp_calculate_oee` | 2.420 | Calculo OEE simple por params (NO consume oee.oee_metrics, INSERT only) |
| OEE | `telemetry.sp_record_oee_shift` | 9.613 | Motor OEE turno (formula divergente del anterior) — incluye lookup press_configurations |
| OEE | `dbo.sp_export_oee_report` | 1.249 | Export (no calculo) |
| SPC | `quality.sp_cpk_rolling_evaluation` | 5.244 | Cpk rolling 7 dias por caracteristica, formula triplicada |
| COSTING | `maintenance.sp_recalc_spare_costs` | 2.220 | Suma cost_entries posteriores a modified_at, riesgo double-count |
| COSTING | `maintenance.sp_add_cost_entry` | 2.332 | INSERT en cost_entries (registro, no motor agregador) |
| CALC | `engineering.sp_calculate_die_budget` | 5.833 | Motor budget troquel |
| CALC | `engineering.sp_recalc_cluster_statistics` | 2.056 | Stats clusters geometry |
| INVENTORY | `maintenance.sp_approve_proposal` | 5.672 | Workflow aprobacion (no calc puro) |
| AGGREGATE | `dbo.sp_consolidate_holding_demand` | 1.992 | Consolida demanda 3 empresas |
| SCORING | `dbo.sp_generate_supplier_scorecard` | 1.021 | Score proveedor |
| REPORT | `maintenance.sp_archive_maintenance_reports` | 1.431 | Archive |
| REPORT | `dbo.sp_export_quality_report` | 1.033 | Export |
| REPORT | `maintenance.sp_generate_maintenance_report` | 2.336 | Gen reporte |
| REPORT | `maintenance.sp_maintenance_report` | 1.022 | Reporte |
| REPORT | `maintenance.sp_monthly_report` | 1.703 | Reporte mensual |

**Hallazgo:** 16 procs nombrados como motores. De estos, solo 7 calculan algo (resto reportes/workflow). Director esperaba >50 motores tipo PaverBD industrial.

### 1.3 Functions (UDFs / TVFs) — 54 total

| Categoria | Count | Top funciones |
|-----------|-------|---------------|
| CRYPTO/PII mask | 14 | fn_mask_email, fn_mask_ssn, etc. (8 NO inlineables) |
| RLS predicate | 13 | fn_*_rls_filter, todas inline |
| COSTING | 2 | `fn_cost_estimates_rls_filter` (inline) + `engineering.fn_generate_smart_code` (inline) |
| PREDICATE | 6 | `fn_check_operator_iluo` (NO inlineable, 22 usos, hot path), `fn_check_drawing_signed`, `fn_check_maintenance_for_die` (multi-stmt TVF), `fn_check_recambios_for_die` (multi-stmt TVF) |
| SCORING | 1 | `dome_sec.fn_calculate_anomaly_score` (NO inlineable, 9 usos) |
| SCHEMA helpers | 5 | mdct/smart code converters, level rank, resource_classifier, pii_can_decrypt |

**Funciones de negocio reales:** apenas 8-10. El resto es infraestructura (RLS, PII, helpers).

### 1.4 Computed Columns — 114 total

| Dominio | Persisted | NOT Persisted | Total |
|---------|-----------|---------------|-------|
| MFG (engineering/production) | 18 | 14 | 32 |
| COMMERCIAL | 8 | 6 | 14 |
| MAINTENANCE | 4 | 8 | 12 |
| QUALITY | 9 | 2 | 11 |
| FINANCIAL (costing/financial) | 5 | 1 | 6 |
| RRHH | 2 | 1 | 3 |
| OTRO (rdi/sustainability/etc.) | 11 | 6 | 17 |

**Anti-patrones encontrados:**
- Misma formula `total_eur = quantity * unit_price_eur` replicada en 6 tablas con sutiles variaciones.
- `commercial.invoices.total_eur` NOT persisted pero `commercial.invoices.subtotal_eur` SI persisted: misma tabla, criterio inconsistente.
- `engineering.die_budgets.*` los 4 grandes (total_eur, margin_eur, subtotal_eur, subcontract_total_eur) son **NOT persisted** y de formulas largas (10+ ISNULL) — coste de recalculo enorme.
- `procurement.supplier_ratings.overall_score` NOT persisted pero existe **indice sobre la columna**: el indice se mantiene recalculando en cada update (P1 ya recogido por FORENSE-5).
- `maintenance.spare_part_inventory.cost_total_live_eur` (live cost ADR pendiente) es NOT persisted: cada lectura re-suma 5 buckets. En 1.626 spare parts + telemetria, esto agrava la latencia.

### 1.5 Triggers que CALCULAN (no audit, no concurrency, no history)

| Trigger | Tabla | Tamano | Operacion |
|---------|-------|--------|-----------|
| `ai.TR_proposal_update_knowledge` | action_proposals | 2.794 | Update knowledge stats |
| `maintenance.trg_ptl_lessons_on_anomaly` | phase_time_logs | 2.464 | Genera lesson_learned cuando duration > 2x estimated |
| `commercial.TR_quot_xss_and_guards` | quotations | 2.070 | Guards + UPDATE flags |
| `commercial.TR_quot_xss_prevention` | quotations | 1.913 | (duplicado funcionalidad con anterior) |
| `engineering.TR_dies_recalc_next_maintenance` | dies | 1.651 | Calcula next_maintenance_due con MAX/MIN cuadratura |
| `engineering.trg_die_wear_status_auto` | die_wear_counters | 1.536 | Asigna status 5 niveles segun ratios |
| `rrhh.TR_iluo_qual_auto_badge` | iluo_qualifications | 1.387 | **CURSOR FAST_FORWARD** asigna badges PGO-MENTOR |
| `rdi.TR_rdi_trl_gate` | research_projects | 1.285 | Gate level TRL |
| `quality.TR_nc_status_machine` | non_conformances | 1.012 | State machine NC |
| `commercial.TR_inv_status_machine` | invoices | 790 | State machine invoice |
| `maintenance.trg_ptl_autocalc_cost_on_close` | phase_time_logs | 682 | Recalcula duration + labor_cost al cerrar |
| `knowledge.TR_entry_ratings_update_score` | entry_ratings | 731 | Update score |
| `rdi.TR_rdi_budget_sync_cost` | project_budget | 586 | Sync actual_cost_eur en research_projects |

**Riesgo critico:** `rrhh.TR_iluo_qual_auto_badge` usa CURSOR adentro del trigger (anti-patron grave). En insert masivo de iluo se serializa el procesamiento.

---

## 2. EVALUACION POR DOMINIO (A → O)

### A. COSTING — Industrial Costs

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Coste por operacion | PARCIAL | `trg_ptl_autocalc_cost_on_close` + `chr_snapshot_eur_hour` snapshot | Tarifa snapshot, no live. Si CHR cambia, costes pasados intactos (OK auditoria) pero no se permite recalc |
| Coste por OT (rollup) | NO | — | No hay vista/proc que rolle phase_time_logs.labor_cost_eur al WO |
| Coste por troquel (TCO) | PARCIAL | `costing.v_die_tco` | Cubre machining + spare + sharpen + subcontract + downtime — falta amortizacion del troquel + overhead departamento + cost-of-quality |
| Coste por componente (life cost) | NO MOTOR | computed col `cost_total_live_eur` NOT persisted | Solo suma 5 buckets, no incluye depreciacion, ni overhead, ni cost de fallos. ADR pendiente Director |
| GCT staff cost | SI | `costing.gct_staff_costs` + 3 vistas chr (`v_gct_*_hourly_rate`) | 3 niveles (company/department/group) calculados independientemente sin reconciliacion |
| Tarifa Pàver/Relem/Fontime | PARCIAL | `box00_adn.department_relations.chr_rate_override` + `box00_adn.staff.hourly_rate_eur` | Override manual, no es calculado |
| Overhead allocation | PARCIAL | `costing.v_gct_department_hourly_rate` proratea indirectos `/ num_departments` | Activity-based costing NO existe. Fixed-rate por count departamento (simplista) |
| Multi-divisa | NO | — | Todo en EUR. No hay tabla `fx_rates` ni columna `currency_code` |
| Variance estimado vs real | PARCIAL | `commercial.cost_estimates.variance_pct` + `costing.rate_factor_feedback.deviation_pct` | Existen tablas pero sin proc que las pueble continuamente |

**Severidad:** **P0** (live cost ADR pendiente desde meses, GCT fragmentado).

### B. OEE / Rendimiento Maquina

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Availability | DUP | computed col `machine_oee_snapshots.availability_pct` + sp_calculate_oee + sp_record_oee_shift | 3 formulas distintas |
| Performance | PARCIAL | sp_record_oee_shift (cap 200%) + sp_calculate_oee | Diferentes denominadores |
| Quality | DUP | computed col `machine_oee_snapshots.quality_pct` + sp_calculate_oee | Misma formula, fuente distinta |
| OEE pct | DUP | sp_calculate_oee (insert oee.oee_metrics) + sp_record_oee_shift (insert telemetry.oee_shifts) | DOS motores activos escribiendo en TABLAS DISTINTAS |
| 30d rolling | SI | `telemetry.v_oee_per_die.oee_last_30d` | OK |
| Holding consolidado | **AUSENTE** | `dbo.v_holding_oee_summary` NO calcula | Vista "holding OEE" no agrega OEE real — solo cuenta machines y target |
| Realtime | PARCIAL | `telemetry.v_oee_dashboard` con semaforo emergency/critical/warning/ok | Solo refresca cuando llega un nuevo `oee_shifts`, no streaming |
| Diferido | SI | `telemetry.daily_summaries` (7.236 rows) | OK |

**Severidad:** **P0** (4 fuentes de la verdad — Director recibe metricas inconsistentes).

### C. SPC / Metrologia / Cpk Cmk

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Cpk | DUP | `quality.spc_capability.cpk` (col), `quality.dimensional_measurements.cpk` (col), `quality.control_measurements.cpk` (col), `sp_cpk_rolling_evaluation` (formula desplegada 4 veces) | 5 sitios, riesgo formula divergente |
| Cmk | **AUSENTE** | tabla `quality.capability_studies.cmk` existe (1 col) | CERO motor lo puebla. Director (consigna IATF) lo pide y nadie lo calcula |
| Cp | PARCIAL | `sp_cpk_rolling_evaluation` lo calcula | Solo dentro del proc, no expuesto fuera |
| Sigma (process stddev) | SI | STDEV() inline en sp_cpk_rolling_evaluation | Recalcula cada ejecucion |
| Cartas X-R, X-S | NO | tablas `spc_charts` existen | No hay motor que pueble |
| Western Electric rules | SI | `quality.v_spc_western_electric_violations` con window functions | OK |
| Tolerance check | SI | computed col `engineering.tryout_measurements.in_tolerance` + `quality.spc_measurements.is_in_spec` | Duplicado en 2 tablas |
| Capability study persisted | NO MOTOR | tabla existe vacia | — |

**Severidad:** **P0** (Cpk en 5 sitios, Cmk sin motor).

### D. Calidad Reactiva / 8D / AQL

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| AQL c=0 (ANSI Z1.4) | NO | `quality.aql_inspections` existe | CERO motor de tabla muestreo |
| 8D progress score | PARCIAL | `quality.v_8d_dashboard.step_name` (current_step CASE) | Solo nombre de paso, no completion% |
| Reincidencia (CoPQ) | PARCIAL | `quality.v_quality_cost_summary`, `quality.v_cost_of_quality_summary` | Existen vistas pero sin clasificacion failure-recurrence |
| 8D days_open | SI | `v_8d_dashboard` DATEDIFF | OK |
| NC cost | SI | computed col `non_conformities.cost_total_eur` (no persisted) | Suma scrap+rework+sorting |

**Severidad:** **P0** (AQL sin motor; reincidencia sin clasificador).

### E. Mantenimiento MTBF/MTTR

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| MTBF | SI | `maintenance.v_mtbf_mttr` | Solo cuenta WO type='corrective'. Si miscat, falla |
| MTTR | SI | misma vista | OK |
| Availability inherent | NO | — | No calcula uptime/(uptime+downtime) por maquina |
| Predictive anomaly score | PARCIAL | tabla `production.predictive_signals_queue` + `ai.predictions` | No hay motor de scoring activo que cruce telemetry → predictive |

**Severidad:** P1 (MTBF basico OK, falta availability inherent y predictive).

### F. VDA elements / PPAP

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| VDA scoring | NO | tablas `vda_audit_scores`, `vda65_audit_items` existen | CERO proc/vista que pondere y resuma |
| PPAP completeness % | SI | `quality.v_ppap_completeness` complete_pct calc | OK |
| Document expiry tracking | PARCIAL | `compliance.data_retention_policies.next_review_date` computed col | No alert/dashboard expirados |

**Severidad:** P0 (VDA sin scoring).

### G. Recambios (Spare parts) — Nucleo Fase 1

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| ROP (Reorder Point) | NO | `engineering.die_components.min_stock_level` (estatico int) | Cero motor calcula avg_consumption × lead_time + safety |
| EOQ | NO | — | 0 formula sqrt(2DS/H) en BD |
| ABC analysis | NO | — | 0 columnas abc_class |
| XYZ variability | NO | — | 0 columnas xyz_class |
| Stock turnover | NO | — | 0 motor |
| Stock coverage days | SI | `maintenance.v_stock_coverage_days` | Calcula sobre 90d consumo |
| Cannibalism rate | PARCIAL | tabla `maintenance.component_cannibalism` + vista `v_cannibalism_active` | Vista detecta activos, no rate |
| Press semaforo | SI | `maintenance.v_spare_press_semaphore` RED/YELLOW/GREEN/GREY | OK |
| Spare obsolescence | PARCIAL | `v_spare_obsolescence_candidates` | Existe |
| Live cost spare | PARCIAL | computed col NOT persisted (5 buckets sum) | Falta amortizacion + overhead |

**Severidad:** **P0** (ROP, EOQ, ABC, XYZ son ausentes; Fase 1 Recambios "completa" no tiene motores planning).

### H. Comercial / Ventas / Pricing

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Cost-plus pricing | PARCIAL | computed col `commercial.die_cost_breakdown.selling_price_eur = unit_cost * (1 + margin_pct/100)` | OK punto, falta motor global |
| Quote → Order conversion | NO | tablas `quotations`, `client_orders` | No hay metric conversion% |
| Margin per product | SI | `commercial.v_profitability_by_product` | OK |
| Margin per customer | SI | `commercial.v_profitability_by_customer` | OK |
| DSO | **NO** | tablas `invoices`, `payments` | 0 vistas con (AR/Sales)*365. Aging buckets si en `v_accounts_receivable` |
| Outstanding receivables aging | SI | `financial.v_accounts_receivable` 5 buckets | OK |

**Severidad:** P1 (DSO falta).

### I. Financiero / Contable (PGC2007)

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Asientos automaticos | **NO** | `accounting.asiento` + `accounting.plan_cuentas` existen | 0 procs que generen asiento desde invoice/payment |
| Cierre mensual | **NO** | — | 0 proc cierre |
| IVA repercutido/soportado | **NO** | `commercial.invoices.tax_eur` (computed) existe | 0 vista resumen IVA periodo |
| Modelo 303/390 | PARCIAL | `fiscal.modelo_303` tabla existe | 0 proc que pueble |
| Conciliacion bancaria | NO | `banking.cuenta_bancaria` 1 tabla | 0 motor |
| EBITDA / margenes | PARCIAL | `financial.v_controller_summary`, `financial.v_die_profitability`, `financial.v_project_margin` | EBITDA NO calculado (revenue - opex sin amortizacion separada) |

**Severidad:** **P0** (PGC2007 sin motor — todo en Sage o en mente Director).

### J. Produccion Planning

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| MRP | NO | — | 0 motor |
| CRP | PARCIAL | `integration.chronos_capacity` computed col `load_pct` | Solo load, no constraint resolver |
| APS | NO | — | — |
| Bottleneck (TOC) | PARCIAL | `nexus.sp_detect_bottleneck_and_balance` | TOC light, solo umbral pending tasks |
| Throughput | NO | — | 0 metrica |

**Severidad:** **P0** (planning industrial sin motor).

### K. RRHH

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Horas trabajadas vs calendario | PARCIAL | `rrhh.v_chr_real` calcula horas_reales = total - ausencias | OK |
| Absentismo % | SI | computed inline en `v_chr_real` | OK |
| Vacaciones devengadas vs disfrutadas | **NO** | `employee_absences` tabla | 0 vista balance |
| ILUO compliance | SI | `rrhh.v_iluo_compliance_by_machine` | OK |
| Training expiry | PARCIAL | `compliance.is_training_plan` tabla | sin alert motor |
| Coste laboral total | DUP | `gct_staff_costs.total_cost_eur` + `v_chr_real` + `v_chr_dinamico` formulas diferentes (uno usa SS 32% hardcoded) | P0 confirmado |
| Fatigue realtime | SI | `rrhh.v_operator_fatigue_realtime` (13 CASE WHEN) | OK |
| PGO ranking | SI | `rrhh.v_pgo_ranking` + `v_pgo_companero` | OK |

**Severidad:** P1 (vacaciones falta, coste laboral con CHR divergente).

### L. Compliance / IATF

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Compliance dashboard score | SI | `compliance.v_compliance_dashboard` compliance_pct | OK |
| Audit findings recurrence | NO | tablas `vda_audit_scores` existen | sin recurrence motor |
| Document expiry | PARCIAL | computed col `next_review_date` (NOT persisted) | sin alert dashboard |
| TISAX maturity | SI | `compliance.v_tisax_maturity_summary` | OK |

**Severidad:** P2 (mayoritariamente OK).

### M. Design / VISI / Ingenieria

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| BOM rollup multi-nivel | **NO** | `engineering.v_die_bom_with_templates` solo 1 nivel | No CTE recursive |
| Where-used impact | NO | — | — |
| Cost rollup ingenieria | PARCIAL | `engineering.die_budgets.total_eur` (NOT persisted, 10+ buckets) + `sp_calculate_die_budget` | OK punto, no rolling-up sub-assemblies |
| Hash plano sha256 | SI | `engineering.product_versions.plano_sha256` (memoria) | OK |
| DNA match | SI | `commercial.dna_match_criteria` + `commercial.dna_match_results` | OK |
| Smart code V64 | SI | computed col `die_components.smart_code_base` + `fn_generate_smart_code` (inline) + `fn_mdct_to_smart`/`fn_smart_to_mdct` | OK |

**Severidad:** P1 (BOM rollup falta — critico para costing y planning).

### N. AI / Observabilidad

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Anomaly score (security) | SI | `dome_sec.fn_calculate_anomaly_score` NO inlineable | Pesos hardcoded, no AI loop |
| Pattern frequency | PARCIAL | `ai.causal_patterns` tabla | Motor IA externo, no en BD |
| Behavior delta | NO | `ai.user_memory` tabla | sin motor delta |
| Sentiment | NO | — | 0 columnas sentiment |
| AI activity dashboard | SI | `ai.v_ai_activity_dashboard`, `ai.v_ai_proposal_dashboard`, `ai.v_ai_learning_loop`, `ai.v_ai_learning_maturity` | 4 vistas dashboard OK |

**Severidad:** P2 (operacional para audit, pero sin retroalimentacion al motor de calculo principal).

### O. Sage / Export

| Sub-motor | Estado | Donde vive | Problemas |
|-----------|--------|------------|-----------|
| Conciliacion BD ↔ Sage | **NO** | `integration.sage_pending_exports`, `integration.sage_sync_log` | 0 procs reconciliacion |
| Export invoice batch | **NO** | tabla `sage_pending_exports` recibe rows | 0 proc batch |
| Receipt reconciliation | NO | — | — |

**Severidad:** **P0** (N+1 documentado solo en backend Python — la BD no participa).

---

## 3. OBSERVACIONES MITOCONDRIALES

### 3.1 Formulas en multiples lugares con resultados distintos

| Calculo | Lugares | Divergencia |
|---------|---------|-------------|
| **OEE** | sp_calculate_oee + sp_record_oee_shift + computed col machine_oee_snapshots + v_oee_per_die + v_holding_oee_summary | 5 — formulas distintas |
| **Cpk** | sp_cpk_rolling_evaluation (4 veces in-proc) + 3 computed cols + v_spc_realtime | 8 — formula triplicada por procedimiento |
| **CHR (precio hora)** | v_chr_real + v_chr_dinamico + v_chr_por_grupo + v_gct_company_hourly_rate + v_gct_department_hourly_rate + v_gct_group_hourly_rate + v_hourly_rate_calculation | 7 — SS hardcoded 32%, ISNULL distintos, fallback total_hours=1750 |
| **total_eur** invoice | computed col en 6 tablas (commercial.client_orders, commercial.internal_invoices, commercial.invoices, commercial.die_cost_breakdown, financial.invoice_lines, procurement.purchase_order_lines) | 6 — CONVERT distintos, tax inline o no |
| **margin_eur** | computed col en commercial.profitability_analysis + engineering.die_budgets + financial.project_profitability | 3 |
| **RPN** | computed col quality.amfe_lines + quality.fmea_items | 2 (cast int distinto) |
| **deviation** | computed col engineering.tolerance_feedback + engineering.tryout_measurements + quality.spc_measurements + quality.vision_measurement_points | 4 identicas (no divergente, pero replicada) |
| **duration_minutes** | computed col en 5 tablas (downtime_events, operator_machine_sessions, time_entries, three_button_sessions, of_time_sessions) | 5 — diferentes fuentes started_at/start_at, fallbacks isnull |

### 3.2 Calculos a mano en Excel (mente del Director)

Inferidos por ausencia de motor BD:
- **Plan financiero anual / forecast P&L**: 0 motor BD.
- **Coste por troquel con amortizacion + overhead departamento**: solo TCO parcial sin amortizacion.
- **Pricing nuevo cliente B2B**: 0 motor — quotation_lines tiene `inherited_adjustment_pct` que no se calcula automaticamente.
- **Tarifa Director 47.54€/h**: hardcoded en `box00_adn.staff.hourly_rate_eur` (memoria 2026-05-21). No fluye al motor CHR.
- **Vacaciones balance**: ausente.
- **Modelo 303 trimestral**: tabla `fiscal.modelo_303` vacia, sin motor.

### 3.3 Calculos calientes que son scalar UDF non-inlineable

| UDF | Inlineable | Usos en hot paths | Impacto |
|-----|-----------|-------------------|---------|
| `dbo.fn_check_operator_iluo` | NO | 22 ref + 2 triggers de ~2.700 chars sobre `operator_machine_sessions` | CRITICO — cada checkin operario va serial |
| `master.fn_should_apply_quality_hold` | NO | 25 ref en triggers y inserts | ALTO — bloquea bulk inserts |
| `dome_sec.fn_calculate_anomaly_score` | NO | 9 ref en logging | MEDIO |
| `dbo.fn_gdpr_pseudo_id` | NO | 2 ref | BAJO |
| 8 fn_mask_* | NO | masking en RLS predicate functions | MEDIO (cada query con PII) |

### 3.4 Calculadora central existe? NO

No hay un schema `calc` o `metrics` ni un esquema agregador central. Los motores estan dispersos en:
- `oee.*` (motor old, vacio)
- `telemetry.*` (motor actual real, 12.744 rows)
- `costing.*` (motor GCT)
- `rrhh.*` (motor CHR paralelo)
- `quality.*` (motor SPC/8D)
- `commercial.*` (motor profitability)
- `financial.*` (motor revenue/AR)
- `engineering.*` (motor budget/wear)
- `maintenance.*` (motor MTBF/spare cost)

**9 schemas con motores propios sin coordinacion.** Cada uno se evoluciono independientemente. El Concilio nunca exigio una capa semantica unica.

### 3.5 Otras observaciones

- **Service Broker apagado** (`is_broker_enabled=0`) pero 2 service_queues existen. Motor reactivo en estado zombie (FORENSE-6 ya lo noto en concurrencia, pero aqui afecta a motor IA event-driven).
- **Query Store activo** (READ_WRITE, 68 MB de 1.024 MB). Buena base para introspeccion pero infrautilizado para detectar formulas duplicadas.
- **0 indexed views utiles** (solo `nexus.v_event_stats_materialized`). Los 56 dashboards sin SCHEMABINDING re-calculan cada hit del Director.
- **Resultset Cache (SQL Server 2022 Edge feature)** no disponible en Developer Edition — pero el patron pre-agregacion se puede simular con indexed views.

---

## 4. ARQUITECTURA PROPUESTA — MOTOR DE CALCULO UNIFICADO

### 4.1 Diagrama de 6 capas

```
[L6 — IA local proposals]   ai.predictions, ai.suggestions, ai.norm_alerts
                                    ↑
[L5 — Motor reactivo]       Service Broker (ACTIVAR) → workers que materializan
                                    ↑
[L4 — Cache / Indexed views]  semantic.v_oee_realtime, semantic.v_chr_unified, etc.
                                    ↑
[L3 — Procs/UDF inline]     calc.fn_oee, calc.fn_cpk, calc.fn_chr, calc.fn_rop, ...
                                    ↑
[L2 — Vistas semanticas]    semantic.* (SCHEMABINDING obligatorio, indexable)
                                    ↑
[L1 — Tablas base]          telemetry.*, production.*, costing.*, etc. (existentes)
```

### 4.2 Que capa falta

| Capa | Existe? | Falta |
|------|---------|-------|
| L1 Tablas base | SI | OK |
| L2 Vistas semanticas | PARCIAL (314 vistas sin SCHEMABINDING) | Re-crear las criticas con SCHEMABINDING |
| L3 Procs/UDF inline | PARCIAL (16 procs calc, mayoria reportes) | Schema `calc.*` consolidador propuesto |
| L4 Cache indexed views | NO (1 sola indexed view) | Indexed views para OEE, CHR, dashboards |
| L5 Motor reactivo | NO (Broker apagado) | Re-activar + workers que invalidan cache |
| L6 IA local | PARCIAL (ai schema con 29 tablas) | Conectar al motor de calculo |

### 4.3 Que sobra (duplicacion eliminable)

- 5 motores OEE → consolidar a 1
- 7 motores CHR → consolidar a 1
- 5 motores Cpk → consolidar a 1
- Las 6 versiones de `total_eur` → consolidar a 1 funcion `calc.fn_line_total(qty, price, tax_rate)`
- Trigger `commercial.TR_quot_xss_and_guards` + `TR_quot_xss_prevention` (mismo objetivo, doble trabajo)
- `oee.sp_calculate_oee` y `oee.oee_metrics` (tabla vacia + proc nunca llamado) → DROP candidato

### 4.4 Patron canonico propuesto

```sql
-- Esquema `calc.*` propuesto (ADR-019 a redactar)
CREATE SCHEMA calc;

-- 1) Funcion inline TVF (rendimiento sargable):
CREATE FUNCTION calc.fn_oee_window(@machine_id UNIQUEIDENTIFIER, @from DATE, @to DATE)
RETURNS TABLE WITH SCHEMABINDING
AS RETURN (
  -- formula UNICA de OEE acordada con Concilio
  SELECT ...
);

-- 2) Vista con SCHEMABINDING + indexed:
CREATE VIEW calc.v_oee_realtime WITH SCHEMABINDING AS
SELECT machine_id, shift_date, oee_pct FROM ...;
CREATE UNIQUE CLUSTERED INDEX IX_calc_oee_realtime ON calc.v_oee_realtime(machine_id, shift_date);

-- 3) Proc consolidador (orquesta refresh):
CREATE PROC calc.sp_refresh_oee_daily AS ...
```

---

## 5. TOP 10 MOTORES URGENTES — PRIORIZACION DIRECTOR

| # | Motor | Severidad | Plazo sugerido | Justificacion |
|---|-------|-----------|----------------|---------------|
| 1 | **OEE unificado** (`calc.v_oee_realtime` indexed + sp_calc_oee_canonical) | P0 | Sprint 1 | 4 fuentes verdad → Director ve numeros distintos en dashboards |
| 2 | **CHR unificado** (`calc.v_chr_unified` con 1 formula acordada) | P0 | Sprint 1 | 7 vistas divergentes — coste hora staff afecta TODO el costing |
| 3 | **Live cost de componente / troquel** (cierre ADR pendiente) | P0 | Sprint 2 | Director espera live cost desde >3 meses |
| 4 | **Motor MRP/CRP/APS minimo viable** | P0 | Sprint 3 | Industria sin MRP no escala. ChronosCapacity ya da load_pct |
| 5 | **Motor ROP/EOQ/ABC/XYZ recambios** | P0 | Sprint 2 | Nucleo Fase 1 sin planning - GAP serio |
| 6 | **PGC2007 motor**: asiento automatico + cierre + IVA + Modelo 303 | P0 | Sprint 4 | Fiscalidad fuera de Sage, dentro PaverBD |
| 7 | **Sage reconciliacion** (proc en BD que reemplaza N+1 backend) | P0 | Sprint 3 | Memoria N+1 documentada — backend ineficiente |
| 8 | **Cmk metrologia** (consigna Director, IATF) | P0 | Sprint 2 | Tabla existe, motor cero |
| 9 | **VDA scoring** (vda_audit_scores activo) | P0 | Sprint 4 | Tabla con datos, sin score consolidado |
| 10 | **AQL c=0 ANSI Z1.4** (tabla muestreo) | P0 | Sprint 5 | aql_inspections registra pero no aplica tabla |

**Motores bonus P1 a tener en mente:**
- BOM rollup multi-nivel (where-used)
- DSO calculation
- Vacaciones devengadas vs disfrutadas
- MTBF availability inherent
- 8D progress score

---

## 6. ADR-019 PROPUESTO — MOTOR DE CALCULO UNIFICADO

**Titulo:** "Schema `calc.*` como capa semantica unica + Indexed Views Cache + Service Broker reactivo"

**Decision principal:**
1. Crear schema `calc.*` con SCHEMABINDING obligatorio en todas sus vistas
2. Funciones inline TVF (no scalar) para reutilizacion
3. Indexed views para top-20 dashboards
4. Service Broker reactivo (`ALTER DATABASE PaverBD SET ENABLE_BROKER`)
5. Procs en `calc.*` solo orquestan refresh (no contienen formulas — solo llaman a UDFs/views canonicas)
6. Deprecation gradual de motores duplicados con vista `calc.v_*` que envuelve y avisa
7. Registry `calc.engine_registry` con (motor_id, formula_acordada_concilio, owner, last_audit, invariant_id) — toda formula firmada por Concilio

**Invariantes nuevos asociados:**
- `INV-OEE-UNIQUE`: no existen >1 view/proc que escriban OEE
- `INV-CHR-UNIQUE`: no existen >1 view/proc que escriban precio hora
- `INV-CPK-UNIQUE`: misma para Cpk
- `INV-MOTOR-SCHEMABOUND`: toda vista en `calc.*` debe ser WITH SCHEMABINDING
- `INV-MOTOR-INLINEABLE`: toda funcion `calc.fn_*` debe ser inlineable (CHECK con `sys.sql_modules.is_inlineable=1`)
- `INV-MOTOR-FORMULA-AUDIT`: cada calc.* esta registrado en `calc.engine_registry` con firma Concilio

**Severidad sin epica:** P0 — la BD sigue produciendo numeros inconsistentes al Director.

---

## 7. RESUMEN EJECUTIVO

- **314 vistas, 242 procs, 114 computed cols, 54 funcs** — pero solo **16 procs nombrados como motores reales**, 9 schemas con motores independientes sin coordinacion.
- **4 dominios P0** sin motor BD: MRP/CRP/APS, PGC2007, Sage reconciliacion, AQL c=0.
- **5 dominios P0** con motor duplicado y formulas divergentes: OEE (5 sitios), CHR (7), Cpk (8 con replicas), live cost (parcial), VDA scoring (0).
- **38 computed cols NOT persisted** — recalculo en cada lectura de columnas criticas (`die_budgets`, `cost_total_live_eur`, `total_eur` invoices).
- **18 scalar UDFs no inlineables** — 4 en hot paths reales penalizan perf (operator_machine_sessions, quality_hold, anomaly_score).
- **0 indexed views funcionales** para dashboards Director (compliance, controller, OEE holding).
- **Service Broker apagado** con queues huerfanas — motor reactivo `ai/nexus` zombie.
- **1 sola fuente de verdad ausente**: ningun schema `calc.*` ni `semantic.*` centraliza formulas. Cada equipo crea su propia vista.

**Recomendacion Concilio:** abrir **ADR-019 motor de calculo unificado** como sucesor logico de ADR-008 BD Perfecta (la BD se autovalida, ahora la BD necesita autoconsolidarse). 10 motores priorizados en 5 sprints. Sin esto, el Director seguira viendo OEE 78%, 82% y 71% en tres dashboards distintos para la misma maquina, la misma semana.

---

**Fin FORENSE-8.**
