-- =============================================================================
-- INV-PRESS-LINES-VISIBLE: press_lines visible login real (mÃ­nimo 5 reales)
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V581 + ADR-005 catÃ¡logo prensas reales
--   Mecanismo:    MÃ­nimo 5 press_lines reales visibles.
--   Activa:       1 (activa)
--
-- Descripcion:
--   engineering.press_lines son prensas fÃ­sicas del Grupo PÃ¡ver (BRUDERER, Arisa, Guillem, RICHTER, etc.). Deben tener is_demo_data=0 para que Director vea el dropdown en form Crear Troquel. V581 marcÃ³ 32 reales.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) < 5 THEN 5 - COUNT(*) ELSE 0 END AS violations FROM engineering.press_lines WHERE is_demo_data=0 AND is_active=1
