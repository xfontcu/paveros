-- =============================================================================
-- INV-007: Anti-overlapping de sesiones
-- =============================================================================
--   Categoria:    tiempo
--   Severidad:    critical
--   ERS seccion:  4.2.1
--   Biblia ref:   -
--   Mecanismo:    Aplicación: validación en OMS checkin SP
--   Activa:       1 (activa)
--
-- Descripcion:
--   Un operario no puede tener mas de una sesion OMS abierta a la vez
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM (SELECT operator_id FROM production.operator_machine_sessions WHERE operator_checkout_at IS NULL AND is_active=1 GROUP BY operator_id HAVING COUNT(*)>1) x
