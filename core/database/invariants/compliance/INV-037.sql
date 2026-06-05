-- =============================================================================
-- INV-037: Coste calculado en BD (no en aplicacion)
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    critical
--   ERS seccion:  GAP-C2
--   Biblia ref:   Concilio 45 expertos - Tribunal II
--   Mecanismo:    trigger + verification_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   maintenance.phase_time_logs: si ended_at IS NOT NULL, duration_minutes y labor_cost_eur deben estar calculados. El trigger maintenance.trg_ptl_autocalc_cost_on_close garantiza el calculo aunque el path de aplicacion no lo haga. Cierra GAP-C2 del Concilio 45 expertos (Exp.10 - lifecycle del coste en BD).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL AND (duration_minutes IS NULL OR labor_cost_eur IS NULL)
