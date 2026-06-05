-- =============================================================================
-- INV-024: Heartbeat 30s preventivo
-- =============================================================================
--   Categoria:    tiempo
--   Severidad:    high
--   ERS seccion:  §2.A
--   Biblia ref:   Biblia
--   Mecanismo:    sp_validation
--   Activa:       1 (activa)
--
-- Descripcion:
--   Sesion sin heartbeat > heartbeat_timeout_seconds (default 30) se cierra automaticamente como zombie.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE ended_at IS NULL
  AND is_zombie = 0
  AND last_heartbeat_at IS NOT NULL
  AND DATEDIFF(SECOND, last_heartbeat_at, SYSUTCDATETIME()) > heartbeat_timeout_seconds
