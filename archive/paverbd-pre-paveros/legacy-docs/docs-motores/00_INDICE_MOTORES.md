# MOTORES DE CÁLCULO — PaverBD
## Índice Molecular Completo

**Versión:** 2026-03-25
**Total motores:** 39
**BD:** PaverBD (PAVER-TEC-6) — 435 tablas, 124 vistas, 32 SPs, 71 triggers

---

## TRIBUNAL 1: COSTES Y RENTABILIDAD (MC-01 a MC-08)

| Motor | Nombre | Vista/SP principal | Archivo doc |
|-------|--------|-------------------|-------------|
| MC-01 | GCT Precio Hora Grupo | `costing.v_gct_group_hourly_rate` | [MC-01_GCT_precio_hora_grupo.md](MC-01_GCT_precio_hora_grupo.md) |
| MC-02 | GCT Precio Hora Empresa | `costing.v_gct_company_hourly_rate` | [MC-02_GCT_precio_hora_empresa.md](MC-02_GCT_precio_hora_empresa.md) |
| MC-03 | GCT Precio Hora Departamento | `costing.v_gct_department_hourly_rate` | [MC-03_GCT_precio_hora_depto.md](MC-03_GCT_precio_hora_depto.md) |
| MC-04 | Cálculo Tarifa Horaria | `costing.v_hourly_rate_calculation` | [MC-04_tarifa_horaria.md](MC-04_tarifa_horaria.md) |
| MC-05 | Estimación Tiempo Mecanizado | `costing.v_machining_time_estimate` | [MC-05_tiempo_mecanizado.md](MC-05_tiempo_mecanizado.md) |
| MC-06 | Coste Total Troquel | `costing.v_die_total_cost` | [MC-06_coste_total_troquel.md](MC-06_coste_total_troquel.md) |
| MC-07 | Coste por Golpe de Prensa | `telemetry.v_cost_per_stroke` | [MC-07_coste_por_golpe.md](MC-07_coste_por_golpe.md) |
| MC-08 | Rentabilidad Proyecto | `costing.v_project_profitability` | [MC-08_rentabilidad_proyecto.md](MC-08_rentabilidad_proyecto.md) |

## TRIBUNAL 2: OEE Y PRODUCCIÓN (MC-09 a MC-15)

| Motor | Nombre | Vista/SP principal | Archivo doc |
|-------|--------|-------------------|-------------|
| MC-09 | OEE por Turno | `telemetry.sp_record_oee_shift` | [MC-09_oee_turno.md](MC-09_oee_turno.md) |
| MC-10 | OEE Dashboard Agregado | `telemetry.v_oee_dashboard` | [MC-10_oee_dashboard.md](MC-10_oee_dashboard.md) |
| MC-11 | Resumen Diario Producción | `telemetry.sp_generate_daily_summary` | [MC-11_resumen_diario.md](MC-11_resumen_diario.md) |
| MC-12 | Dashboard Producción | `production.v_production_dashboard` | [MC-12_dashboard_produccion.md](MC-12_dashboard_produccion.md) |
| MC-13 | Pre-Production Gate GO/NO-GO | `maintenance.v_preproduction_readiness` | [MC-13_preproduction_gate.md](MC-13_preproduction_gate.md) |
| MC-14 | Desviación Fase vs MTM | `maintenance.v_phase_deviation_analysis` | [MC-14_desviacion_fase_mtm.md](MC-14_desviacion_fase_mtm.md) |
| MC-15 | Coste por Fase | `maintenance.v_phase_cost_summary` | [MC-15_coste_fase.md](MC-15_coste_fase.md) |

## TRIBUNAL 3: TROQUELES Y MANTENIMIENTO (MC-16 a MC-21)

| Motor | Nombre | Vista/SP principal | Archivo doc |
|-------|--------|-------------------|-------------|
| MC-16 | MTBF Científico Troquel | `engineering.v_die_mtbf_analysis` | [MC-16_mtbf_troquel.md](MC-16_mtbf_troquel.md) |
| MC-17 | Ciclo Vida Componente | `engineering.v_component_lifecycle` | [MC-17_ciclo_vida_componente.md](MC-17_ciclo_vida_componente.md) |
| MC-18 | Inversión Total Troquel | `maintenance.v_die_total_investment` | [MC-18_inversion_troquel.md](MC-18_inversion_troquel.md) |
| MC-19 | Coste Mecanizado Troquel | `maintenance.v_die_machining_cost_summary` | [MC-19_coste_mecanizado.md](MC-19_coste_mecanizado.md) |
| MC-20 | Trazabilidad Completa | `engineering.v_die_traceability_summary` | [MC-20_trazabilidad.md](MC-20_trazabilidad.md) |
| MC-21 | Media Tiempos Fase | `engineering.vw_component_phase_averages` | [MC-21_media_tiempos_fase.md](MC-21_media_tiempos_fase.md) |

## TRIBUNAL 4: RRHH Y FACTOR HUMANO (MC-22 a MC-27)

| Motor | Nombre | Vista/SP principal | Archivo doc |
|-------|--------|-------------------|-------------|
| MC-22 | Fatiga Operario Tiempo Real | `rrhh.v_operator_fatigue_realtime` | [MC-22_fatiga_operario.md](MC-22_fatiga_operario.md) |
| MC-23 | IFC Completo | `rrhh.v_ifc_completo` | [MC-23_ifc_completo.md](MC-23_ifc_completo.md) |
| MC-24 | CET por Empleado | `rrhh.v_cet_por_empleado` | [MC-24_cet_empleado.md](MC-24_cet_empleado.md) |
| MC-25 | CHR Real | `rrhh.v_chr_real` | [MC-25_chr_real.md](MC-25_chr_real.md) |
| MC-26 | PGO Ranking Compañero | `rrhh.v_pgo_ranking` + `rrhh.v_pgo_companero` | [MC-26_pgo_ranking.md](MC-26_pgo_ranking.md) |
| MC-27 | ILUO Resumen Fase | `rrhh.v_staff_iluo_phase_summary` | [MC-27_iluo_resumen.md](MC-27_iluo_resumen.md) |

## TRIBUNAL 5: CALIDAD Y NORMATIVA (MC-28 a MC-33)

| Motor | Nombre | Vista/SP principal | Archivo doc |
|-------|--------|-------------------|-------------|
| MC-28 | SPC Status (Cpk/Ppk) | `quality.v_spc_status` | [MC-28_spc_status.md](MC-28_spc_status.md) |
| MC-29 | FMEA/AMFE Risk Matrix | `quality.v_fmea_risk_summary` + `quality.v_amfe_risk_matrix` | [MC-29_fmea_risk.md](MC-29_fmea_risk.md) |
| MC-30 | Readiness Automotriz | `quality.v_automotive_readiness` | [MC-30_automotive_readiness.md](MC-30_automotive_readiness.md) |
| MC-31 | Quality Flags Activos | `maintenance.v_quality_flags_active` | [MC-31_quality_flags.md](MC-31_quality_flags.md) |
| MC-32 | Supplier Scorecard | `supply.v_supplier_scorecard` | [MC-32_supplier_scorecard.md](MC-32_supplier_scorecard.md) |
| MC-33 | Supply Risk Dashboard | `supply.v_risk_dashboard` | [MC-33_supply_risk.md](MC-33_supply_risk.md) |

## TRIBUNAL 6: SOSTENIBILIDAD Y FINANZAS (MC-34 a MC-39)

| Motor | Nombre | Vista/SP principal | Archivo doc |
|-------|--------|-------------------|-------------|
| MC-34 | Huella Carbono Mensual | `sustainability.v_monthly_carbon_summary` | [MC-34_carbono_mensual.md](MC-34_carbono_mensual.md) |
| MC-35 | Huella Carbono por Turno | `sustainability.v_shift_carbon_footprint` | [MC-35_carbono_turno.md](MC-35_carbono_turno.md) |
| MC-36 | ESG Scorecard | `sustainability.v_esg_scorecard` | [MC-36_esg_scorecard.md](MC-36_esg_scorecard.md) |
| MC-37 | Margen Proyecto Financiero | `financial.v_project_margin` | [MC-37_margen_proyecto.md](MC-37_margen_proyecto.md) |
| MC-38 | Controller Summary | `financial.v_controller_summary` | [MC-38_controller_summary.md](MC-38_controller_summary.md) |
| MC-39 | Rentabilidad Troquel Financiera | `financial.v_die_profitability` | [MC-39_rentabilidad_troquel_fin.md](MC-39_rentabilidad_troquel_fin.md) |

## TRIBUNAL 7: MOTORES DOME_CORE INCORPORADOS V27 (MC-40 a MC-43)

Auditoría 2026-05-12 detectó 4 motores activos en `dome_core.calculation_engines` sin ficha MC. Esta sección los integra al canon documental.

| Motor | Nombre | Engine code | Vista/SP principal | Archivo doc |
|-------|--------|-------------|-------------------|-------------|
| MC-40 | Auto-Learning Rate Factors | `AUTOLEARN_RATES` | `costing.sp_autolearn_rate_factors` | [MC-40_autolearn_rates.md](MC-40_autolearn_rates.md) |
| MC-41 | Conciliación Presupuesto vs Real | `BUDGET_RECONCILIATION` | `costing.v_budget_reconciliation` | [MC-41_budget_reconciliation.md](MC-41_budget_reconciliation.md) |
| MC-42 | Modelo Desgaste No Lineal | `NONLINEAR_WEAR` | `engineering.v_nonlinear_wear_prediction` | [MC-42_nonlinear_wear.md](MC-42_nonlinear_wear.md) |
| MC-43 | Reaprovisionamiento Predictivo | `PREDICTIVE_REORDER` | `maintenance.sp_predictive_reorder` | [MC-43_predictive_reorder.md](MC-43_predictive_reorder.md) |

**Total motores documentados V27: 43 (39 originales + 4 incorporados).**

---

## CONVENCIONES DE DOCUMENTACIÓN

Cada archivo de motor contiene:

1. **IDENTIDAD** — Nombre, vista/SP, schema, propósito
2. **TABLAS FUENTE** — Cada tabla con schema.tabla y columnas exactas usadas
3. **FÓRMULA MOLECULAR** — La fórmula SQL desglosada paso a paso
4. **CAMPOS CALCULADOS** — Nombre del campo resultante, tipo, unidad, rango esperado
5. **JOINS Y RELACIONES** — Cómo se conectan las tablas (FK explícitas o lógicas)
6. **TRIGGERS ASOCIADOS** — Qué triggers alimentan o consumen este motor
7. **DEPENDENCIAS** — Qué otros motores necesita (MC-XX → MC-YY)
8. **EJEMPLO NUMÉRICO** — Un cálculo con valores reales de la BD
9. **ÍNDICES CRÍTICOS** — Qué índices aceleran este motor
10. **EXPERTO RESPONSABLE** — Qué experto de los 45 valida este motor
