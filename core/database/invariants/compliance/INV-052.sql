-- =============================================================================
-- INV-052: SPC vista sobre duration_minutes
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M2
--   Biblia ref:   Concilio 45 expertos / Shewhart / IATF 16949
--   Mecanismo:    view
--   Activa:       1 (activa)
--
-- Descripcion:
--   maintenance.v_spc_phase_durations debe existir con columnas xbarra, sigma, ucl, lcl, process_state. Permite control estadistico de tiempos de fase (no solo medidas de pieza). Cierra GAP-M2 (Exp.24).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('maintenance.v_spc_phase_durations','V') IS NULL THEN 1 ELSE (6 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.v_spc_phase_durations') AND name IN ('xbarra','sigma','ucl','lcl','process_state','cv_pct'))) END
