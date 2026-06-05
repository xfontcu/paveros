-- =============================================================================
-- INV-049: data_quality_flag inline en PTL y OMS
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M7
--   Biblia ref:   Concilio 45 expertos / ISO/IEC 30186
--   Mecanismo:    columnas + verification_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   phase_time_logs y operator_machine_sessions deben tener data_quality_flag (TINYINT 0-3) y adoption_period_marker (BIT) inline para filtrado rapido de datos IA. Cierra GAP-M7 (Exp.41 - ISO/IEC 30186 gobernanza IA).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT 4 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.phase_time_logs') AND name IN ('data_quality_flag','adoption_period_marker')) - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('production.operator_machine_sessions') AND name IN ('data_quality_flag','adoption_period_marker'))
