# V545 SCHEMABINDING 59 vistas pendientes — deuda planificada

**Fecha**: 2026-05-28
**Origen**: Bug 7 Sonnet BD inventario (325 vistas sin SCHEMABINDING). V541 cerró 3 viables; 59 quedan pendientes refactor manual.

## Razón aplazamiento

Cada vista requiere refactor cualificado individual:

1. **SELECT * → columnas explícitas**: leer tabla base, listar todas las columnas, sustituir.
2. **Sintaxis multiline compleja**: detectar bien dónde insertar `WITH SCHEMABINDING`.
3. **Verificar cross-schema joins**: SCHEMABINDING requiere objetos del mismo esquema con `schema.table`.
4. **Funciones referenciadas**: si la vista llama funciones no-SCHEMABOUND, primero ALTER las funciones.
5. **Test post-refactor**: cada vista debe consultarse para confirmar que sigue funcionando.

Estimación: 5-10 minutos por vista × 59 vistas = **5-10 horas sesión dedicada**.

## 59 vistas afectadas

### engineering (32)
- cam_programs_pew (SELECT *)
- v_active_work_instructions
- v_budget_comparison
- v_cluster_stats
- v_component_lifecycle
- v_component_wear_status
- v_design_project_summary
- v_die_bom_with_templates (SELECT *)
- v_die_modifications_active (SELECT *)
- v_die_mtbf_analysis (SELECT *)
- v_die_products
- v_die_revision_history
- v_die_traceability_summary (SELECT *)
- v_drawing_status
- v_external_projects_status (SELECT *)
- v_feature_learning_summary (SELECT *)
- v_geometry_analysis_summary
- v_interchangeable_spares (SELECT *)
- v_machining_by_color
- v_machining_templates_summary
- v_material_certificate_status
- v_milestone_reminders
- v_nonlinear_wear_prediction
- v_product_detail (SELECT *)
- v_product_level_complete
- v_product_material_summary (SELECT *)
- v_similar_parts
- v_strip_design_search
- v_traceability_full
- v_visi_bodies_pending_position
- v_visi_color_summary
- v_visi_wire_edm_color
- vw_component_phase_averages

### quality (27)
- v_8d_dashboard
- v_amfe_risk_matrix
- v_automotive_readiness
- v_capa_status
- v_cascade_progress
- v_control_plan_summary_cascade
- v_cost_of_quality_summary
- v_die_quality_open
- v_dimensional_reports_summary
- v_document_traceability
- v_fmea_risk_summary
- v_full_traceability
- v_homologation_summary
- v_incoming_monthly_summary
- v_nc_reactive_dashboard
- v_ncr_dashboard
- v_ppap_completeness
- v_production_run_status
- v_quality_cost_summary
- v_quality_gates_dashboard
- v_scrap_by_die
- v_scrap_by_machine
- v_shift_report
- v_spc_control_chart
- v_spc_realtime
- v_spc_status
- v_spc_western_electric_violations
- v_supplier_quality_performance
- v_vision_summary

## Por qué NO es bloqueante operativo

Las vistas funcionan SIN SCHEMABINDING. El riesgo es:
- Una migración futura (ej. ALTER TABLE rename column) podría romper la vista silenciosamente
- SQL Server no detecta la rotura hasta primer SELECT

Mitigación intermedia: incluir las 59 vistas en smoke tests post-migración (SELECT TOP 1 FROM v_xxx debe pasar).

## Sesión V545 propuesta

1. Por dominio: empezar quality (27, más críticas para IATF) luego engineering (32).
2. Por vista: leer def actual, expandir SELECT *, añadir SCHEMABINDING, test SELECT, commit.
3. Resultado esperado: 59 vistas → 0 sin SCHEMABINDING en estas 2 schemas.

## Estado constitucional

Bug Sonnet BD-7 = **deuda planificada honestamente declarada**. No es ocultamiento PGO. Cuando comience operativa real Pàver, esta sesión cualifica como "limpieza estructural pre-producción".
