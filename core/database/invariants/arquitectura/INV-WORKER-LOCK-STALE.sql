-- =============================================================================
-- INV-WORKER-LOCK-STALE: Worker leadership lock no liberado tras expiracion
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  ADR-040 Â§4
--   Biblia ref:   Concilio 2026-06-01 DBA+Arquitecto Enjambre
--   Mecanismo:    nightly_check
--   Activa:       0 (inactiva)
--
-- Descripcion:
--   Si un proceso muere sin llamar sp_ReleaseWorkerLock, la fila queda is_active=1 pero expires_at en el pasado. Tolerancia 5 min (heartbeat_at + 5m < GETUTCDATE()). Violation indica workers zombie â€” puede bloquear eleccion de nuevo lider.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM dome_core.worker_leadership_lock WHERE is_active = 1 AND expires_at < GETUTCDATE() AND DATEDIFF(MINUTE, heartbeat_at, GETUTCDATE()) > 5
