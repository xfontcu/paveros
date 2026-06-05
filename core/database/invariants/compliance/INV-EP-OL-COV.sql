-- =============================================================================
-- INV-EP-OL-COV: Endpoint coverage optimistic locking
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    sp
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda tabla en optimistic_locking_required_tables (excluida whitelist) DEBE tener al menos 1 endpoint en optimistic_locking_endpoints_registry. Cierra circulo aplicacion-BD ADR-014.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM dbo.optimistic_locking_required_tables r WHERE NOT EXISTS (SELECT 1 FROM dbo.optimistic_locking_internal_only_tables w WHERE w.schema_name = r.schema_name AND w.table_name = r.table_name) AND NOT EXISTS (SELECT 1 FROM dbo.optimistic_locking_endpoints_registry e WHERE e.schema_name = r.schema_name AND e.table_name = r.table_name)
