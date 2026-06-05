-- =============================================================================
-- INV-048: phase_time_logs registra energia
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M6
--   Biblia ref:   Concilio 45 expertos / ISO 50001
--   Mecanismo:    columnas + verification_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   phase_time_logs debe tener energy_kwh_consumed + co2_kg_estimated para ISO 50001 / ISO 14001. Cierra GAP-M6 (Exp.17 - huella carbono, energia invisible).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT 2 - COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name IN ('energy_kwh_consumed','co2_kg_estimated')
