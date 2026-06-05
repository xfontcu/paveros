-- =============================================================================
-- INV-053: Lead-time subcontratacion visible
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M4
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    view
--   Activa:       1 (activa)
--
-- Descripcion:
--   maintenance.v_subcontract_lead_time expone lead-time real (sent->actual_return) + cost variance + quality result + is_overdue de fases subcontratadas. Cierra GAP-M4 (Exp.29).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('maintenance.v_subcontract_lead_time','V') IS NULL THEN 1 ELSE (5 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.v_subcontract_lead_time') AND name IN ('lead_days_actual','lead_days_expected','is_overdue','cost_variance_eur','duration_minutes_equivalent'))) END
