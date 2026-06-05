-- =============================================================================
-- INV-006: Tipificacion segundo a segundo
-- =============================================================================
--   Categoria:    tiempo
--   Severidad:    high
--   ERS seccion:  §2.A
--   Biblia ref:   Biblia §2.A
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda sesion cerrada DEBE tener primary_time_category. Categorias: production/setup/maintenance/five_s/pause/training.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE ended_at IS NOT NULL
  AND is_zombie = 0
  AND primary_time_category IS NULL
