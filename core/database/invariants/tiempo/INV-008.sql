-- =============================================================================
-- INV-008: Checkout con motivo obligatorio
-- =============================================================================
--   Categoria:    tiempo
--   Severidad:    high
--   ERS seccion:  §2.A
--   Biblia ref:   Biblia
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cierre de sesion requiere checkout_reason_id NOT NULL (referencia a checkout_reason_codes).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE operator_checkout_at IS NOT NULL
  AND checkout_reason_id IS NULL
  AND is_zombie = 0
