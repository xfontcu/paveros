-- =============================================================================
-- INV-022: IoT filtrado nivel 1
-- =============================================================================
--   Categoria:    iot
--   Severidad:    high
--   ERS seccion:  §5
--   Biblia ref:   Biblia §1 Cupula
--   Mecanismo:    sp_validation
--   Activa:       1 (activa)
--
-- Descripcion:
--   Eventos IoT pasan por sp_filter_iot_event antes de subir nivel. Decision ? {accepted, rejected, quarantined}.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('telemetry.sp_filter_iot_event','P') IS NOT NULL AND OBJECT_ID('telemetry.iot_filtered_events','U') IS NOT NULL THEN 0 ELSE 1 END
