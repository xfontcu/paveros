-- =============================================================================
-- INV-VDA-UNIQUE: Motor VDA 6.5 Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / VDA6.5
--   Biblia ref:   VDA 6.5 Produktaudit Â§8.2-Â§8.3 Â· IATF 16949 Â· Concilio 47 expertos Â· V436 2026-05-24
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo motor_id='VDA' debe existir en calc.engine_registry. Forense F8: VDA scoring estaba solo como campo manual (quality_score en vda65_product_audits) sin motor canÃ³nico. Los 2 registros seed tienen quality_score inconsistente con los vda65_audit_items (items=3/seed, score=manual). Motor Ãºnico calc.fn_vda_score es la fuente de verdad: VDA 6.5 Â§8.2-Â§8.3. Si count <> 1 â†’ divergencia de lÃ³gicas de scoring activas.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'VDA' AND is_active = 1
