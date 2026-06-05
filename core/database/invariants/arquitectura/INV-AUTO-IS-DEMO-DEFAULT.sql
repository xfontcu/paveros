-- =============================================================================
-- INV-AUTO-IS-DEMO-DEFAULT: Tablas con is_demo_data deben usar DEFAULT con UDF session
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   V579 cierre raÃ­z patron is_demo_data crear/visible
--   Mecanismo:    is_demo_data DEFAULT debe ser fn_resolve_is_demo_from_session.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda tabla con columna is_demo_data debe tener su DEFAULT constraint apuntando a dbo.fn_resolve_is_demo_from_session() para auto-resolver segÃºn SESSION_CONTEXT del usuario. Garantiza que login real Director (see_demo_data=false) crea filas reales sin necesidad de modificar cada endpoint individualmente. Excluye _History, zt_*, sys.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT_BIG(*) AS violations FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id JOIN sys.columns c ON c.object_id = t.object_id AND c.name = 'is_demo_data' LEFT JOIN sys.default_constraints dc ON dc.parent_object_id = t.object_id    AND dc.parent_column_id = c.column_id WHERE t.temporal_type <> 1   AND s.name NOT IN ('sys','INFORMATION_SCHEMA')   AND t.name NOT LIKE 'zt_%'   AND (dc.definition IS NULL     OR dc.definition NOT LIKE '%fn_resolve_is_demo_from_session%')
