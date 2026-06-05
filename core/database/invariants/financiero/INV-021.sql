-- =============================================================================
-- INV-021: Quantity sin negativos
-- =============================================================================
--   Categoria:    financiero
--   Severidad:    high
--   ERS seccion:  §4
--   Biblia ref:   Biblia
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   parts_produced_count >= 0, parts_scrap_count >= 0, quantity_remaining >= 0 siempre.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE parts_produced_count < 0
   OR parts_scrap_count < 0
