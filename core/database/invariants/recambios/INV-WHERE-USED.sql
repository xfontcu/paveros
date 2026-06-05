-- =============================================================================
-- INV-WHERE-USED: Motor Where-Used Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    HIGH
--   ERS seccion:  ADR-019 / V438
--   Biblia ref:   V438 2026-05-24 Â· Concilio 47 expertos Â· Impact Analysis recambios
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='WHERE_USED' en calc.engine_registry. Garantiza impact analysis canÃ³nico: dado un recambio, quÃ© troqueles lo usan. V438 2026-05-24.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id='WHERE_USED' AND is_active=1
