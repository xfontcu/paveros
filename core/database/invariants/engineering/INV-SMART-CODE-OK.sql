-- =============================================================================
-- INV-SMART-CODE-OK: V481: 100% componentes con smart_code_canonical (MDCT 4.3.35)
-- =============================================================================
--   Categoria:    engineering
--   Severidad:    high
--   ERS seccion:  V481 MDCT 4.3.35
--   Biblia ref:   MDCT 4.3.35 Identificacion componentes
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   Constitucional Director 2026-05-25: cada pieza DEBE tener smart-code (Pos-DescCamel-Rev-Troq). Sin smart-code no es identificable. Auto-rellenado por TR_die_components_smart_code.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active = 1 AND (smart_code_canonical IS NULL OR LEN(smart_code_canonical) < 6)
