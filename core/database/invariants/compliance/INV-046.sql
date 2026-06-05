-- =============================================================================
-- INV-046: v_phase_cost_summary expone efficiency_pct
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M3
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    view + verification_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   maintenance.v_phase_cost_summary debe incluir las columnas efficiency_pct y cost_variance_eur. Cierra GAP-M3 (Exp.16 - relevancia del dato, eficiencia visible).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.v_phase_cost_summary') AND name='efficiency_pct') AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.v_phase_cost_summary') AND name='cost_variance_eur') THEN 0 ELSE 1 END
