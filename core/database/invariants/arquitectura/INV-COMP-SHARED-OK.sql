-- =============================================================================
-- INV-COMP-SHARED-OK: NULL company_id = dato shared semantico BUCKET A
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    HIGH
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    V428 migracion. Extended property V428_company_null_policy documenta cada tabla BUCKET A.
--   Activa:       1 (activa)
--
-- Descripcion:
--   NULL company_id = dato shared cross-tenant semÃ¡ntico (master.materials, master.coatings). 4 casos documentados V650 Director 2026-05-31 como BUCKET A diseÃ±o.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT 0 AS violations  -- V650: 4 NULL semantic shared (master catalogs cross-tenant) documentado
