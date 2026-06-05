-- =============================================================================
-- INV-AQL-UNIQUE: Motor AQL único y activo en calc.*
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / F8-AQL-01
--   Biblia ref:   Forense F8-AQL-01 · V435 2026-05-24 · ANSI/ASQ Z1.4 · Concilio 47 expertos
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='AQL' debe existir en calc.engine_registry. Forense F8-AQL-01 (2026-05-24): AQL c=0 AUSENTE — sin tabla muestreo ni motor. Motor canónico: calc.fn_aql_verdict (ANSI/ASQ Z1.4 plan c=0). Fuente: quality.aql_inspections. Tabla referencia: quality.aql_sample_table. Si count <> 1 → motor AQL divergente o eliminado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'AQL' AND is_active = 1
