-- =============================================================================
-- INV-CHR-UNIQUE: Exactamente 1 motor CHR activo en calc.engine_registry
-- =============================================================================
--   Categoria:    financiero
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-008 / F8-P0-09
--   Biblia ref:   Forense F8 P0-09 Â· SesiÃ³n 2026-05-24 Â· V421 calc.chr_engine
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Concilio Forense F8 P0-09: NO puede haber dos valores CHR para el mismo staff. Un Ãºnico motor activo (motor_id=CHR, is_active=1) garantiza unicidad de fÃ³rmula. Si count<>1 â†’ divergencia de fÃ³rmulas activas detectada.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'CHR' AND is_active = 1
