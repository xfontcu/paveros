-- =============================================================================
-- INV-OEE-UNIQUE: Motor OEE Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    operations
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019
--   Biblia ref:   Forense F8-OEE-01 P0 (2026-05-24) â€” Director veÃ­a OEE distintos en 3 dashboards misma mÃ¡quina
--   Mecanismo:    sp_check_all_invariants nightly + V420 bootstrap
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='OEE' debe existir en calc.engine_registry. Forense F8-OEE-01 P0: 4 fuentes de verdad OEE con fÃ³rmulas divergentes. El motor canÃ³nico es calc.fn_oee_engine (IATF AÃ—PÃ—Q, fuente telemetry.oee_shifts).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'OEE' AND is_active = 1
