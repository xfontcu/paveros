-- =============================================================================
-- INV-CPK-UNIQUE: Motor Cpk único y activo en calc.*
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / F8-P0-08
--   Biblia ref:   Forense F8 P0-08 · V432 2026-05-24 · IATF 9.1.1 · Concilio 47 expertos
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='CPK' debe existir en calc.engine_registry. Forense F8 P0-08: Cpk estaba en 5 sitios con fórmulas divergentes (sp_cpk_rolling_evaluation, v_spc_realtime, v_spc_status, sp_compile_ppap, capability_studies.cpk). El motor canónico es calc.fn_cpk_engine (IATF 9.1.1, fuente quality.capability_studies). Si count <> 1 → divergencia de fórmulas activas detectada.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'CPK' AND is_active = 1
