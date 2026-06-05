-- =============================================================================
-- INV-035: Sin sesiones OMS zombies (>24h sin heartbeat)
-- =============================================================================
--   Categoria:    operations
--   Severidad:    high
--   ERS seccion:  ERS-5.4
--   Biblia ref:   Biblia Operario Cesar - OMS lifecycle
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Una sesion operator_machine_sessions activa (is_active=1, sin operator_checkout_at) cuyo last_heartbeat_at lleva mas de 24h sin actualizarse indica operario que olvido fichar salida o PLC desconectado. Distorsiona OEE, costes y planificacion.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM production.operator_machine_sessions WHERE is_active=1 AND operator_checkout_at IS NULL AND last_heartbeat_at IS NOT NULL AND last_heartbeat_at < DATEADD(HOUR,-24,SYSUTCDATETIME())
