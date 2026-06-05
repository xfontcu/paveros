-- =============================================================================
-- INV-BOM-UNIQUE: Motor BOM Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / V438
--   Biblia ref:   V438 2026-05-24 Â· Concilio 47 expertos Â· Fase 1 PaverOS Recambios
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='BOM_ROLLUP' en calc.engine_registry. Garantiza un Ãºnico motor canÃ³nico de rollup BOM para troqueles. Fuente: engineering.die_bom + die_components. V438 2026-05-24.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id='BOM_ROLLUP' AND is_active=1
