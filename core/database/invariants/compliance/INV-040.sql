-- =============================================================================
-- INV-040: Work instruction version vigente en phase_time_logs
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  GAP-C5
--   Biblia ref:   Concilio 45 expertos - Tribunal II
--   Mecanismo:    fk + trigger (V359)
--   Activa:       1 (activa)
--
-- Descripcion:
--   maintenance.phase_time_logs.work_instruction_version_id sera obligatorio para sesiones no-training cerradas. Cierra GAP-C5 del Concilio 45 expertos (Exp.8 IATF 16949 + Exp.43 VDA 6.3 P6.1). V356 anade columna y FK; V357 anade soporte backend; V358 frontend; V359 activa enforcement.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.phase_time_logs ptl JOIN maintenance.of_component_phases ocp ON ocp.id = ptl.of_component_phase_id WHERE ptl.ended_at IS NOT NULL   AND ptl.created_at > '2026-05-12T17:05:54.3782877'   AND ocp.instruction_id IS NOT NULL   AND ptl.work_instruction_version_id IS NULL   AND ISNULL(ptl.is_training_session,0) = 0
