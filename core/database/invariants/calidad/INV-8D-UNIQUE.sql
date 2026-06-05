-- =============================================================================
-- INV-8D-UNIQUE: Motor 8D Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / V437
--   Biblia ref:   Forense F8 â€” 8D progress score parcial. V437 2026-05-24. IATF 16949 Â§10.2. Concilio 47 expertos.
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='EIGHT_D' debe existir en calc.engine_registry. Forense F8: 8D progress score parcial/divergente en quality.*. Motor canÃ³nico: calc.fn_eight_d_progress (IATF 16949 Â§10.2). Si count <> 1 â†’ divergencia activa detectada.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'EIGHT_D' AND is_active = 1
