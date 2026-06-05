-- =============================================================================
-- INV-PPAP-UNIQUE: Motor PPAP completeness Ãºnico y activo en calc.*
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-019 / PPAP4ed
--   Biblia ref:   AIAG PPAP 4a ediciÃ³n Â· IATF 16949 Â§8.4.3 Â· Concilio 47 expertos Â· V436 2026-05-24
--   Mecanismo:    sp_check_all_invariants nightly + calc.engine_registry scan
--   Activa:       1 (activa)
--
-- Descripcion:
--   Exactamente 1 motor activo motor_id='PPAP_COMPL' debe existir en calc.engine_registry. Forense F8: PPAP completeness (%) era inexistente como motor â€” solo sp_compile_ppap que referencia cpk IS NOT NULL (no mide completeness de los 18 elementos AIAG). 18 elementos AIAG PPAP 4a ediciÃ³n: E01-E18. N/A se excluye del denominador (elemento no aplicable). Motor Ãºnico calc.fn_ppap_completeness es la fuente de verdad. Si count <> 1 â†’ divergencia de lÃ³gicas de completeness activas.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = 'PPAP_COMPL' AND is_active = 1
