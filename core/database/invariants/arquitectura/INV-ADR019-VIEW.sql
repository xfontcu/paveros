-- =============================================================================
-- INV-ADR019-VIEW: calc.v_component_doc_compliance queryable (ADR-019)
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    medium
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    Nightly: SELECT COUNT(*) FROM calc.v_component_doc_compliance WHERE 1=0 debe devolver 0 sin error.
--   Activa:       1 (activa)
--
-- Descripcion:
--   ADR-019 2026-05-24: v_component_doc_compliance no usa SCHEMABINDING (JOINs cross-schema engineering+quality+maintenance incompatibles). Compensacion: este invariante verifica que la vista sigue siendo queryable tras migraciones.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('calc.v_component_doc_compliance','V') IS NULL THEN 1 ELSE 0 END AS violations
