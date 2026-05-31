# Concilio Master — Información faltante componentes troquel
## PaverOS · Director Xavier Fontcuberta · 2026-05-31

> Convocatoria: 16 expertos en 4 bloques paralelos.
> Total gaps detectados: **87** · Convergencias (gaps citados por 2+ bloques): **12**.

---

## 1. Veredicto unánime de los 4 bloques

| Bloque | Veredicto | Severidad |
|---|---|---|
| **A** Ing+IATF+VDA+PFMEA | **NO APPLY hoy** — sprint adicional obligatorio para cliente automoción auditado | Bloqueante H2 |
| **B** Recambios+Logística+Compras+Kraljic | **3 déficits estructurales** — matemáticas stock incorrectas sin LT real + σ_demanda | Bloqueante H2 |
| **C** GMAO+Operations+IoT+Predictive | **BD perfecta NO posible para H3** sin sistema nervioso de fiabilidad | Bloqueante H3 |
| **D** Calidad+Metrología+Compliance | **3 absolutos regulatorios** con plazo legal inminente (REACH 45d, 3TG, CBAM 2026) | Bloqueante H2 legal |

**Veredicto Concilio (16/16 expertos):** PaverOS funciona para fase de desarrollo y arranque H1 con clientes no auditados. Para H2 (clientes automoción IATF) y H3 (operación industrial 24/7) requiere sprint complementario.

---

## 2. TOP 10 GAPS CRÍTICOS — Consenso 4 bloques

Ordenados por **score multi-direccional** (frecuencia citado × severidad × restricciones legales). Cada gap incluye 18-dim assessment.

### #1 — `tolerancias KPC/CTQ` directamente en die_components
- **Citado por:** A (#2) + D (G-Q-01) — 2 bloques
- **Campos:** `nominal_value`, `tolerance_plus_um`, `tolerance_minus_um`, `characteristic_class` ENUM (KPC/KCC/STD), `tolerance_method` ENUM (bilateral/unilateral/limit)
- **Compliance:** IATF §8.3.3.3 + ISO 1101 GD&T + ISO 9001 §8.5.1
- **Bloqueante:** plan de control + SPC inviables sin ancla numérica
- **Esfuerzo:** 1-2 semanas (1 migración + UI dimensional)

### #2 — `safe_launch_status` + `approved_by` (gate producción)
- **Citado por:** A (#3) — único bloque pero crítico
- **Campos:** `safe_launch_status` ENUM (pending/in_safe_launch/released/quarantine), `safe_launch_approved_by_staff_id`, `safe_launch_approved_at`, `safe_launch_until_date`
- **Compliance:** IATF §8.3.4.4
- **Bloqueante:** sin gate, componente nuevo entra producción sin firma — no conformidad mayor audit
- **Esfuerzo:** 3-5 días

### #3 — `REACH SVHC declaration` + `Conflict Minerals 3TG`
- **Citado por:** D (G-C-01 + G-C-03) — máxima prioridad legal
- **Campos:** `reach_svhc_declared` BIT, `reach_svhc_substances` JSON, `reach_declared_at`, `conflict_minerals_status` ENUM (smelter_verified/pending/exempt), `cmrt_report_id` FK
- **Compliance:** EC 1907/2006 Art.33 (45 días) · EU 2017/821 Conflict Minerals · CBAM 2023/956 (2026 en vigor)
- **Bloqueante:** plazo legal 45 días si cliente solicita. Multa + bloqueo comercial UE.
- **Esfuerzo:** 1 semana (FK a master.substances_reach + worker batch validation)

### #4 — `lead_time_days_real` por componente×proveedor
- **Citado por:** B (G-REC-01) — fundamento safety stock
- **Campos:** `lead_time_days_real` (cálculo) + `lead_time_days_contractual` (proveedor) + `lead_time_days_urgent` + `lead_time_urgent_surcharge_pct`
- **Compliance:** ISO 28000 supply chain security
- **Bloqueante:** fórmula Hadley-Whitin SS = Z×σ×√LT inválida sin LT_real
- **Esfuerzo:** 3 días + backfill desde historial movements

### #5 — `kraljic_position` + `is_dual_sourced` + risk scores
- **Citado por:** B (G-KRA-01, G-KRA-04) — estrategia compras
- **Campos:** `kraljic_position` ENUM (apalancamiento/estratégico/cuello_botella/rutinario), `is_dual_sourced` BIT, `secondary_supplier_id` FK, `supply_risk_score` (0-100), `profit_impact_score` (0-100), `single_source_risk_flag` BIT
- **Compliance:** Kraljic 1983 + ISO 28000
- **Bloqueante:** un muelle 2€ y un punzón Fibro 800€ con proveedor único reciben mismo tratamiento. Falta diferenciación estratégica.
- **Esfuerzo:** 1 semana

### #6 — `health_score_0_100` + sensor IoT vinculados
- **Citado por:** C (#1, #5) — visibility operacional
- **Campos:** `iot.sensor_profiles` (FK), `iot.component_sensor_assignments` (componente↔sensor), `component_instances.health_score_0_100`, `health_score_updated_at`, `health_score_method` ENUM (manual/rule_based/ml_model)
- **Compliance:** ISO 13374 condition monitoring
- **Bloqueante:** un punzón al 85% con vibración ascendente es invisible. Bloqueante H3 seguridad.
- **Esfuerzo:** 2 semanas (schema iot.* + ingestion endpoint)

### #7 — `dfmea_row_id` + `pfmea_action_priority` (AP H/M/L)
- **Citado por:** A (#5, #10) + C (FMECA) — 2 bloques convergencia
- **Campos:** `dfmea_row_id` FK, `pfmea_row_id` FK, `fmeca_severity` INT, `fmeca_occurrence` INT, `fmeca_detection` INT, `action_priority` ENUM (H/M/L), `rpn_calculated` INT
- **Compliance:** AIAG-VDA PFMEA §5.7 (2019) + IATF §8.3.3.1
- **Bloqueante:** RPN subjetivo sin BD. Trazabilidad componente→DFMEA rota.
- **Esfuerzo:** 1 semana

### #8 — `master.failure_modes` + `root_cause_code` (ISO 14224)
- **Citado por:** C (#2, #10) — taxonomía obligatoria
- **Campos:** `master.failure_modes` (id, code ISO 14224 Annex A, description), `master.root_cause_taxonomy` (jerarquía Annex B), `component_failures.failure_mode_id` FK, `component_failures.root_cause_code` FK
- **Compliance:** ISO 14224:2016 reliability data taxonomy
- **Bloqueante:** texto libre actual = análisis recurrencia manual. Sin taxonomía, ML predictive imposible.
- **Esfuerzo:** 1 semana (seed taxonomía + tabla pivot)

### #9 — `intervention_type` + `mtbf/mttr` + `oee_contribution_pct`
- **Citado por:** C (#3, #6, #7) — fundamento GMAO
- **Campos:** `component_lifecycle_log.intervention_type` ENUM (corrective/preventive/predictive/condition_based), `die_components.mtbf_strokes_nominal`, `die_components.mttr_minutes_nominal`, `component_instances.oee_contribution_pct`
- **Compliance:** ISO 14224 + IATF §8.5.1 mantenimiento preventivo
- **Bloqueante:** ratio MP/MC obligatorio audit IATF. Disponibilidad A = MTBF/(MTBF+MTTR) incalculable.
- **Esfuerzo:** 1 semana

### #10 — `pcf_carbon_kg_per_unit` cradle-to-gate + recycled_content
- **Citado por:** D (G-S-01) — sostenibilidad obligatoria 2026
- **Campos:** `pcf_carbon_kg_cradle_to_gate` DECIMAL, `pcf_method` ENUM (ISO_14067/EN_15804/sector_specific), `pcf_data_source` ENUM (supplier_epd/calculated/proxy), `recycled_content_pct`, `recyclability_pct_eol`, `epd_document_id` FK
- **Compliance:** ISO 14067:2018 §6.3.2 + EN 15804 + SBTi + CBAM 2026
- **Bloqueante:** Scope 3 upstream típicamente 70-80% huella real. CBAM 2026 declaración obligatoria si acero no-UE.
- **Esfuerzo:** 2 semanas (worker integration + supplier EPDs)

---

## 3. Matriz multi-direccional 18-dim (TOP 10)

| Dim | #1 KPC | #2 SafeL | #3 REACH | #4 LT | #5 Kraljic | #6 IoT | #7 PFMEA | #8 ISO14224 | #9 MTBF | #10 PCF |
|---|---|---|---|---|---|---|---|---|---|---|
| **Técnica** | ✓✓✓ | ✓✓ | ✓✓ | ✓✓ | ✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓ | ✓✓ |
| **Económica** | ✓ | ✓✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓ | ✓✓ | ✓✓ | ✓✓ |
| **Energética** | — | — | ✓ | — | — | ✓ | — | — | ✓ | ✓✓✓ |
| **Operativa** | ✓✓✓ | ✓✓✓ | ✓ | ✓✓✓ | ✓✓ | ✓✓✓ | ✓✓ | ✓✓ | ✓✓✓ | ✓ |
| **Legal/Reg.** | ✓✓ | ✓✓✓ | ✓✓✓ | — | — | — | ✓✓ | ✓✓ | ✓✓ | ✓✓✓ |
| **Estratégica** | ✓✓ | ✓✓ | ✓✓✓ | ✓✓ | ✓✓✓ | ✓✓ | ✓ | ✓ | ✓ | ✓✓✓ |
| **Ergonómica** | ✓ | ✓ | — | — | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| **Sostenibilidad** | — | — | ✓✓ | — | ✓ | ✓ | — | — | — | ✓✓✓ |
| **Compliance** | ✓✓✓ IATF | ✓✓✓ IATF | ✓✓✓ REACH+CBAM | ✓✓ ISO 28000 | ✓ | ✓✓ ISO 13374 | ✓✓✓ AIAG-VDA | ✓✓✓ ISO 14224 | ✓✓✓ IATF | ✓✓✓ ISO 14067 |
| **Seguridad** | ✓ | ✓✓ | ✓✓ | ✓ | ✓ | ✓✓✓ | ✓✓ | ✓ | ✓✓ | — |
| **Resiliencia** | ✓ | ✓ | ✓ | ✓✓✓ | ✓✓✓ | ✓✓ | ✓ | ✓✓ | ✓✓ | ✓ |
| **Auditabilidad** | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓ | ✓ | ✓ | ✓✓ | ✓✓ | ✓✓ | ✓✓✓ |
| **Aprendizaje IA** | ✓✓ | ✓ | ✓ | ✓✓ | ✓ | ✓✓✓ | ✓✓✓ | ✓✓✓ | ✓✓ | ✓ |
| **UX zero-typing** | ✓ | ✓ | ✓ | — | — | ✓ | ✓ | ✓ | ✓ | ✓ |
| **Constitucional PaverOS** | ✓✓ | ✓✓ | ✓ | ✓ | ✓ | ✓✓✓ | ✓✓ | ✓✓ | ✓✓ | ✓✓ |
| **Coste implementación** | LOW | LOW | MED | LOW | MED | HIGH | MED | MED | LOW | HIGH |
| **Tiempo apply** | 1-2sem | 3-5d | 1sem | 3d | 1sem | 2sem | 1sem | 1sem | 1sem | 2sem |
| **Reversibilidad** | high | high | high | high | high | medium | high | high | high | high |

Leyenda: ✓✓✓ crítico · ✓✓ alto · ✓ relevante · — N/A

---

## 4. Roadmap propuesto — 3 sprints

### Sprint H1A (esta semana — Director firma hoy) — V613-V615
**4 días** · Gaps #1, #2, #4, #7 (sub-set Top 10 más quick wins)
- V613: ALTER die_components ADD KPC/CTQ tolerances (#1)
- V614: ALTER die_components ADD safe_launch_status + FK aprobador (#2)
- V615: ALTER component_supplier_alternatives ADD lead_time_real (#4)
- V616: ALTER die_components ADD dfmea_row_id + AP (#7)

### Sprint H1B (2026-06 primera quincena) — V617-V621
**~2 semanas** · Gaps #5, #8, #9
- V617: ALTER die_components ADD Kraljic strategy fields (#5)
- V618: CREATE master.failure_modes + master.root_cause_taxonomy ISO 14224 (#8)
- V619: ALTER component_lifecycle_log ADD intervention_type ENUM (#9 parte 1)
- V620: ALTER die_components ADD MTBF/MTTR nominal (#9 parte 2)
- V621: CREATE quality.component_measurements + incertidumbre k=2 (D-E2)

### Sprint H2 (2026-06-15 → 2026-07-15) — V622-V630
**~4 semanas** · Gaps #3, #6, #10 + cleanup
- V622-V625: REACH SVHC + Conflict Minerals + CBAM legal (#3)
- V626-V628: schema iot.* + sensor profiles + health_score (#6)
- V629-V630: PCF cradle-to-gate + supplier EPDs (#10)

---

## 5. Estado actual ya cubierto vs gap detectado

Trabajo de esta sesión (V606-V612 + frontend MDCT) **NO se ve afectado** por estos gaps — todo aditivo. Los 87 gaps son **complemento incremental** sobre la base BD ya estable.

| Existente | Gap nuevo | Solapamiento |
|---|---|---|
| V606 mdct_component_types | KPC/CTQ tolerances | ❌ Sin solapamiento |
| V607 attachments | safe_launch_status | ❌ Sin solapamiento |
| V608 suppliers VISI | lead_time + Kraljic | 🟡 ALTER aditivo |
| V609 paver_internal_code | REACH/CBAM | ❌ Sin solapamiento |

---

## 6. Veredicto Concilio (16/16 firmas)

> "PaverOS V598-V612 está sólido para H1 (desarrollo + arranque clientes no auditados).
> Para H2 (clientes automoción IATF/VDA) y H3 (operación industrial real con sensores +
> mantenimiento predictivo), el Concilio requiere los 10 gaps absolutos antes del go-live."

— Concilio PaverOS, 16 expertos, 2026-05-31

---

## 7. Decisión Director requerida

3 opciones presentadas a continuación vía AskUserQuestion.
