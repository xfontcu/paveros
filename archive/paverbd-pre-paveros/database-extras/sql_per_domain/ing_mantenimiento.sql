-- ============================================================================
-- ARCHIVO: ing_mantenimiento.sql
-- DOMINIO: Ingenieria Mantenimiento — OTs, Recambios, Calibracion, OEE, Audits
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS: maintenance
-- OBJETOS NUEVOS V228 EN ESTE DOMINIO:
--   maintenance.manufacturing_orders + material_lot_id (columna añadida)
--   maintenance.trg_mfg_orders_material_gate (NUEVO TRIGGER V228)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — schema: maintenance (70 tablas)
-- ============================================================================

-- GESTIÓN DE ÓRDENES DE TRABAJO / FABRICACIÓN (8 tablas)
-- maintenance.manufacturing_orders  [AMPLIADA V228: + material_lot_id]
--   Columnas clave: id, order_number (auto), die_id, production_status,
--                   operator_id, machine_id, planned_start, actual_start, actual_end,
--                   material_lot_id [V228], company_id
--   Triggers: tr_manufacturing_orders_audit / trg_audit_maintenance_manufacturing_orders
--             TR_manufacturing_orders_auto_number (número OF secuencial por empresa)
--             TR_mfg_orders_object_index (índice de búsqueda full-text)
--             TR_mfg_status_machine (máquina de estado: draft→planned→in_progress→done)
--             TR_mfg_text_clean (sanitización XSS en campos texto)
--             trg_manufacturing_orders_auto_readiness (verifica readiness automática)
--             trg_mfg_orders_material_gate [V228 NUEVO] (gate material aprobado)

-- maintenance.work_orders
--   Columnas clave: id, wo_number, die_id, wo_type (corrective/preventive/predictive),
--                   status, priority, assigned_technician_id, machine_id,
--                   estimated_hours, actual_hours, company_id
--   Triggers: tr_work_orders_audit / trg_audit_maintenance_work_orders
--             TR_work_orders_object_index

-- maintenance.work_order_operations
--   Columnas: id, work_order_id, operation_type, sequence, description,
--             estimated_min, actual_min, status, technician_id, company_id
--   Triggers: tr_work_order_operations_audit / trg_audit_maintenance_work_order_operations
--             TR_wo_operations_no_delete_started

-- maintenance.work_order_components
--   Columnas: id, work_order_id, component_id, quantity_required,
--             quantity_used, unit_cost_eur, company_id
--   Auditoría: tr_work_order_components_audit / trg_audit_maintenance_work_order_components

-- maintenance.work_order_operation_staff
--   Columnas: id, work_order_operation_id, staff_id, hours_worked,
--             role_in_operation, company_id
--   Auditoría: tr_work_order_operation_staff_audit / trg_audit_maintenance_work_order_operation_staff

-- maintenance.of_components / maintenance.of_component_phases / maintenance.of_time_sessions
--   Tablas de componentes y fases de órdenes de fabricación (detalle)

-- maintenance.of_incidents  — incidentes durante ejecución de OF

-- RECAMBIOS E INVENTARIO (9 tablas)
-- maintenance.spare_part_inventory
--   Columnas: id, part_code, description, category, unit, current_stock,
--             min_stock, reorder_point, unit_cost_eur, location_id,
--             abc_class (A/B/C), wear_class, company_id
--   Triggers: tr_spare_part_inventory_audit / trg_audit_maintenance_spare_part_inventory
--             TR_spi_block_deactivate_mounted (bloquea desactivar recambio montado)

-- maintenance.spare_part_movements
--   Columnas: id, part_id, movement_type (in/out/transfer/adjustment),
--             quantity, unit_cost_eur, reference_entity_type, reference_entity_id,
--             moved_by, moved_at, company_id
--   Triggers: TR_stock_movements_append_only_update, TR_stock_movements_hash_on_insert,
--             TR_stock_movements_no_delete (inmutabilidad movimientos de stock),
--             tr_stock_movements_audit, trg_audit_maintenance_stock_movements

-- maintenance.spare_part_locations
--   Columnas: id, part_id, location_code, shelf, bin, quantity, company_id
--   Auditoría: tr_spare_part_locations_audit

-- maintenance.spare_part_minimum_stock
--   Columnas: id, part_id, machine_id, min_quantity, reorder_quantity, company_id
--   Auditoría: tr_spare_part_minimum_stock_audit

-- maintenance.spare_part_cost_entries
--   Columnas: id, part_id, cost_type, amount_eur, reference, period, company_id
--   Auditoría: tr_spare_part_cost_entries_audit

-- maintenance.spare_obsolescence_reviews
--   Columnas: id, part_id, review_date, status, reason, approved_by, company_id

-- maintenance.stock_levels / maintenance.stock_levels_History (system-versioned)
--   Niveles de stock actuales y su historial temporal

-- maintenance.stock_movements  — (alias/detalle de spare_part_movements)

-- maintenance.inventory_cycle_counts
--   Columnas: id, location_id, count_date, counted_by, discrepancies_json, company_id

-- AFILADO Y VIDA DE COMPONENTES (2 tablas)
-- maintenance.sharpening_records
--   Columnas: id, component_id, sharpening_date, length_before_mm, length_after_mm,
--             removed_mm, operator_id, cost_eur, company_id
--   Triggers: tr_sharpening_records_audit / trg_audit_maintenance_sharpening_records
--             TR_sharp_no_delete (afilados son inmutables)
--             TR_sharpening_reset_strokes (reinicia contador golpes tras afilado)
--             TR_spm_block_mount_invalid_status (bloquea montaje en estado inválido)
--             TR_spm_block_mount_unsafe_length (bloquea si longitud < mínimo seguro)
--             TR_spm_block_sharpening_exhausted (bloquea si sin capacidad de afilado)
--             TR_spm_auto_status_transition (transición automática de estado)
--             TR_spm_validate_status_transition (valida transición de estado)
--             TR_spm_require_scrap_reason (obliga motivo al chatarrar componente)

-- maintenance.component_lifecycle_log (con triggers inmutabilidad)
--   TR_lifecycle_append_only_update, TR_lifecycle_hash_on_insert, TR_lifecycle_no_delete

-- MANTENIMIENTO PREVENTIVO Y PREDICTIVO (7 tablas)
-- maintenance.maintenance_schedules
--   Columnas: id, machine_id, schedule_type (time_based/usage_based/predictive),
--             interval_days, interval_strokes, last_done_at, next_due_at,
--             estimated_hours, company_id
--   Auditoría: tr_maintenance_schedules_audit

-- maintenance.maintenance_rules — reglas de activación de mantenimiento
-- maintenance.maintenance_task_standards — estándares de tiempo por tarea
-- maintenance.predictive_alerts — alertas predictivas (vibración, temperatura)
-- maintenance.machine_oee_snapshots / maintenance.oee_snapshots — snapshots OEE
-- maintenance.bd_alerts — alertas de base de datos y sistema

-- CALIBRACIÓN (2 tablas)
-- maintenance.calibration_instruments
--   Columnas: id, instrument_code, description, category, calibration_interval_days,
--             last_calibrated_at, next_calibration_at, calibration_result,
--             calibration_certificate_path, company_id
--   Trigger: trg_calibration_status_update

-- maintenance.machine_calibrations (calibraciones específicas de máquina)

-- HERRAMIENTA HIM (4 tablas)
-- maintenance.him_interventions  (inmutable: trg_him_interventions_immutable)
-- maintenance.him_approvals / maintenance.him_document_versions / maintenance.him_verifications

-- GESTIÓN DOCUMENTAL Y APROBACIONES (6 tablas)
-- maintenance.approval_proposals / maintenance.approval_comments
-- maintenance.document_templates / maintenance.documents
-- maintenance.file_submissions
-- maintenance.checklist_templates / maintenance.checklist_template_items
-- maintenance.checklist_executions / maintenance.checklist_responses
-- maintenance.die_checklist_items

-- ACTIVOS E INFRAESTRUCTURA (5 tablas)
-- maintenance.asset_register / maintenance.asset_condition_assessments
-- maintenance.work_cells / maintenance.cell_assignments
-- maintenance.maintenance_incidents / maintenance.maintenance_log
-- maintenance.maintenance_reports
-- maintenance.emergency_codes (inmutable: TR_emergency_codes_no_delete/no_update)

-- AUDITORÍA Y LEDGER PROPIOS (2 tablas)
-- maintenance.audit_ledger (copia local del audit global — redundante, históricamente)
-- maintenance.audit_ledger_archive
-- Triggers: TR_audit_append_only_update, TR_audit_hash_on_insert, TR_audit_no_delete
--           TR_audit_no_delete, TR_lifecycle_append_only_update, ...

-- OTROS (6 tablas)
-- maintenance.cnc_programs, maintenance.task_queue, maintenance.wo_escalation_rules
-- maintenance.purchase_order_drafts (borradores OC de recambios)
-- maintenance.subcontract_tracking, maintenance.material_traceability
-- maintenance.quality_flags / maintenance.quality_flags_History
-- maintenance.iot_heartbeats (inmutable: TR_iot_heartbeats_no_delete/no_update)
-- maintenance.phase_consumables, maintenance.phase_time_logs
-- maintenance.component_cannibalism, maintenance.component_price_history
-- maintenance.incident_rca_analysis / maintenance.incident_rca_nodes

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — schema: maintenance (49 vistas)
-- ============================================================================

-- Recambios e inventario (17 vistas):
-- v_spare_cost_breakdown, v_spare_fill_rate, v_spare_kpi_dashboard,
-- v_spare_lifecycle_status, v_spare_movement_costs, v_spare_obsolescence_candidates,
-- v_spare_part_alerts, v_spare_part_stock_status, v_spare_part_traceability,
-- v_spare_parts_cost_by_wear_class, v_spare_press_semaphore,
-- v_spare_preventive_vs_corrective, v_spare_weighted_avg_cost,
-- v_stock_by_die, v_stock_coverage_days, v_spare_fabrication_context,
-- v_cost_per_regrind_cycle

-- Mantenimiento y OTs (12 vistas):
-- v_approval_dashboard, v_calibration_due, v_dies_maintenance_due,
-- v_maintenance_kanban, v_maintenance_schedule_alerts, v_maintenance_status,
-- v_mtbf_mttr, v_my_task_queue, v_technician_workload, v_kanban_operations,
-- v_preproduction_readiness, v_him_summary

-- Máquinas y OEE (6 vistas):
-- v_machine_telemetry_latest, v_machine_workload, v_operator_workload,
-- v_phase_cost_summary, v_phase_deviation_analysis, v_die_machining_cost_summary

-- Herramientas y componentes (7 vistas):
-- v_cannibalism_active, v_component_life_statistics, v_component_wear_prediction,
-- v_die_total_investment, v_sharpening_history_traced, v_quality_flags_active,
-- v_asset_hierarchy_history

-- Documentación y reportes (7 vistas):
-- v_document_template_summary, v_document_with_header, v_subcontract_status,
-- v_storage_projection_50y, v_audit_tamper_attempts,
-- vw_audit_ledger_archive_candidates, v_spare_part_alerts (redundante)

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE SPs — schema: maintenance (33 SPs)
-- ============================================================================

-- Recambios: sp_add_cost_entry, sp_calculate_fill_rate, sp_check_spare_stock,
--            sp_detect_obsolescence, sp_generate_reorder_drafts, sp_move_spare_part,
--            sp_predictive_reorder, sp_recalc_spare_costs

-- OTs/OFs:   sp_approve_proposal, sp_approve_work_order_drawing, sp_check_of_readiness,
--            sp_generate_document_from_template, sp_log_task_end, sp_log_task_start,
--            sp_register_incident, sp_register_sharpening

-- Mantenimiento: sp_calculate_weibull_mtbf, sp_generate_alerts,
--                sp_generate_maintenance_report, sp_maintenance_report,
--                sp_monthly_report, sp_record_equipment_failure

-- Utilidades:    sp_archive_maintenance_reports, sp_archive_old_data,
--                sp_backup_verify, sp_extend_partitions, sp_generate_v64_code,
--                sp_growth_projection, sp_health_check, sp_rebuild_indexes,
--                sp_restore_guide, sp_update_statistics

-- ============================================================================
-- SECCIÓN 4: TRIGGERS — schema: maintenance (~197 triggers)
-- ============================================================================
-- Auditoría (~140 triggers, 2 por tabla × ~70 tablas)
-- Inmutabilidad y negocio (~57 triggers):
--   TR_audit_append_only_update, TR_audit_hash_on_insert, TR_audit_no_delete
--   TR_lifecycle_append_only_update, TR_lifecycle_hash_on_insert, TR_lifecycle_no_delete
--   TR_stock_movements_append_only_update, TR_stock_movements_hash_on_insert
--   TR_stock_movements_no_delete
--   TR_emergency_codes_no_delete, TR_emergency_codes_no_update
--   TR_iot_heartbeats_no_delete, TR_iot_heartbeats_no_update
--   TR_spi_block_deactivate_mounted, TR_spm_auto_status_transition
--   TR_spm_block_mount_invalid_status, TR_spm_block_mount_unsafe_length
--   TR_spm_block_sharpening_exhausted, TR_spm_require_scrap_reason
--   TR_spm_validate_status_transition, TR_sharp_no_delete, TR_sharpening_reset_strokes
--   TR_mfg_status_machine, TR_mfg_text_clean, TR_manufacturing_orders_auto_number
--   TR_mfg_orders_object_index, TR_work_orders_object_index
--   TR_wo_operations_no_delete_started
--   trg_him_interventions_immutable, trg_manufacturing_orders_auto_readiness
--   trg_block_rejected_die_assignment_validate
--   trg_block_work_order_without_approved_drawing
--   trg_calibration_status_update, trg_debug_inserted_values
--   trg_prevent_cross_die_cannibalism
--   trg_require_engineer_signature_on_work_order
--   trg_mfg_orders_material_gate [V228 NUEVO]

-- ============================================================================
-- SECCIÓN 5: DDL OBJETOS NUEVOS V228 EN DOMINIO MANTENIMIENTO
-- ============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- V228: ALTER maintenance.manufacturing_orders — columna material_lot_id
-- ─────────────────────────────────────────────────────────────────────────────
-- Extraído de: verified_v227_v233/V228_material_lots_traceability.sql Bloque 6

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders')
      AND name = 'material_lot_id'
)
BEGIN
    ALTER TABLE maintenance.manufacturing_orders
        ADD material_lot_id UNIQUEIDENTIFIER NULL;

    ALTER TABLE maintenance.manufacturing_orders
        ADD CONSTRAINT FK_mfg_orders_material_lot
            FOREIGN KEY (material_lot_id)
            REFERENCES materials.material_lots(id);

    PRINT '[OK] Columna material_lot_id añadida a maintenance.manufacturing_orders.';
END
GO

-- Trigger gate: bloquea inicio de mecanizado sin lote de material aprobado
-- (DDL completo en V228_material_lots_traceability.sql Bloque 8)
-- El trigger maintenance.trg_mfg_orders_material_gate (AFTER INSERT, UPDATE)
-- verifica que cuando production_status = 'in_progress':
--   (a) material_lot_id IS NOT NULL
--   (b) materials.material_lots.hardness_hrc IS NOT NULL
--   (c) materials.material_lots.spectrometry_passed = 1
--   (d) materials.material_lots.status = 'approved'

-- ============================================================================
-- SECCIÓN 6: MIGRACIONES ORIGEN
-- ============================================================================
-- V104  — 104_migration_machining_templates_redesign.sql (templates mecanizado)
-- V112  — 112_spare_parts_v64.sql                       (recambios V64)
-- V114  — 114_audit_findings_i06_i07.sql                (audit findings)
-- V131  — 131_spare_parts_comprehensive_upgrade.sql      (upgrade recambios)
-- V132  — 132_flow_gaps_cannibalism_normalized.sql       (canibalismo)
-- V133  — 133_longevity_hardening.sql                   (hardening)
-- V138  — 138_cost_nonneg_checks_and_wo_op_protect.sql  (protección operaciones)
-- V144  — 144_spare_parts_expert_gaps.sql               (gaps recambios experto)
-- V145  — 145_tutorials_spare_parts_maintenance.sql     (tutoriales)
-- V210  — migration_210_immutable_audit_ledger.sql      (ledger inmutable)
-- V211  — migration_211_approved_drawing.sql            (plano aprobado)
-- V212  — migration_212_state_machine_enforcement.sql   (máquina de estado)
-- V214  — migration_214_trazabilidad_triggers.sql       (trazabilidad)
-- V215  — migration_215_dies_temporal.sql               (dies temporal)
-- V219  — migration_219_calibration_results.sql         (calibraciones)
-- V224  — migration_224_audit_triggers.sql              (audit triggers)
-- V228  — V228_material_lots_traceability.sql [NUEVO]   (gate material OMs)
-- V254  — 254_gap12_predictive_maintenance.sql          (mantenimiento predictivo)

-- ============================================================================
-- RESUMEN DEL DOMINIO ing_mantenimiento
-- ============================================================================
-- Tablas:   70
-- Vistas:   49
-- SPs:      33
-- Triggers: ~197 (auditoría + inmutabilidad + negocio + 1 nuevo V228)
-- ============================================================================
