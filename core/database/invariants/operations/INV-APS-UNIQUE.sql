-- =============================================================================
-- INV-APS-UNIQUE: Motor APS Bottleneck Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    operations
--   Severidad:    HIGH
--   ERS seccion:  ADR-019 / V439
--   Biblia ref:   V439 2026-05-24 Â· Concilio 47 expertos Â· APS TOC bottleneck PaverOS
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='APS_BOTTLENECK' en calc.engine_registry. Garantiza identificaciÃ³n TOC canÃ³nica del bottleneck productivo. is_bottleneck=1 para ranking=1 (mayor total_run_hours). Forense: press_mechanical = bottleneck (6354h, 93.7% carga). V439 2026-05-24.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id='APS_BOTTLENECK' AND is_active=1
