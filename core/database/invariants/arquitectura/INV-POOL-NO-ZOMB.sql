-- =============================================================================
-- INV-POOL-NO-ZOMB: Sin sesiones SQL bloqueadas mas de 5 minutos
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  Â§ADR-011
--   Biblia ref:   ADR-011 - Pool watchdog + observabilidad
--   Mecanismo:    app.workers.pool_watchdog (Python) + sp_check_all_invariants (BD)
--   Activa:       1 (activa)
--
-- Descripcion:
--   ADR-011 (2026-05-20): observabilidad pool de conexiones. Detecta sesiones SQL Server activas >300s desde un cliente, sintoma tipico de thread zombie de asyncio.to_thread() en backend (event_worker leak). Si hay sesiones bloqueadas tanto tiempo, pool watchdog debio haber actuado o hay deadlock real. Violacion = alerta para investigar.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM sys.dm_exec_requests r JOIN sys.dm_exec_sessions s ON s.session_id = r.session_id WHERE s.is_user_process = 1 AND r.session_id <> @@SPID AND r.total_elapsed_time > 300000
