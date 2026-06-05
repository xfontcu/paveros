-- =============================================================================
-- INV-MTBF-UNIQUE: Motor MTBF_MTTR unico y activo en calc.*
-- =============================================================================
--   Categoria:    operations
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019
--   Biblia ref:   Forense F8 2026-05-24 â€” maintenance.v_mtbf_mttr usaba corrective=0 filas; engineering.v_die_mtbf_analysis usaba hits no minutos
--   Mecanismo:    sp_check_all_invariants nightly + V433 bootstrap
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='MTBF_MTTR' debe existir en calc.engine_registry. Forense F8: MTBF/MTTR parcial en spare_parts views sin motor unificado â€” 2 vistas con formulas divergentes (hits vs minutos). Motor canonico es calc.fn_mtbf_mttr_engine (IATF, fuente maintenance.work_orders).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'MTBF_MTTR' AND is_active = 1
