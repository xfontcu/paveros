-- =============================================================================
-- INV-DIE-SPARE-NEED: Motor Die-Spare-Needs Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    mantenimiento
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / V438
--   Biblia ref:   V438 2026-05-24 Â· Concilio 47 expertos Â· Fase 1 PaverOS Â· MDCT wear_class A/B
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo con motor_id='DIE_SPARE_NEEDS' en calc.engine_registry. NUCLEO Fase 1 PaverOS: motor canÃ³nico de necesidades de recambios por troquel. Regla: wear_class A/B = recambio. stock_status OK/LOW/ZERO/UNKNOWN. Si count<>1 â†’ motor recambios inoperativo. V438 2026-05-24.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id='DIE_SPARE_NEEDS' AND is_active=1
