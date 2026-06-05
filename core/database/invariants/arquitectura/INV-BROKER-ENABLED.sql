-- =============================================================================
-- INV-BROKER-ENABLED: Service Broker activo en PaverBD
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-008.1
--   Biblia ref:   Forense FORENSE-3 + FORENSE-6 + FORENSE-7 (2026-05-24)
--   Mecanismo:    sp_check_all_invariants nightly + sys.databases.is_broker_enabled query
--   Activa:       1 (activa)
--
-- Descripcion:
--   El bus de eventos nexus.event_bus + 633 triggers cableados requieren ENABLE_BROKER=1. Sin broker, el pilar IA-Observabilidad es inerte y los triggers gritan al vacÃ­o.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN is_broker_enabled = 1 THEN 0 ELSE 1 END AS violations FROM sys.databases WHERE name = 'PaverBD'
