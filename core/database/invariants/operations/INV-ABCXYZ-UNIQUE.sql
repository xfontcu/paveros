-- =============================================================================
-- INV-ABCXYZ-UNIQUE: Motor ABC/XYZ Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    operations
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / V434
--   Biblia ref:   Forense F8 â€” ROP/EOQ/ABC/XYZ AUSENTES. SesiÃ³n 2026-05-24 V434.
--   Mecanismo:    sp_check_all_invariants nightly + V434 bootstrap
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo motor_id='ABCXYZ' en calc.engine_registry. Forense F8: clasificaciÃ³n ABC/XYZ ausente en Fase 1. Motor sin parÃ¡metros clasifica todos los component_def_id activos.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'ABCXYZ' AND is_active = 1
