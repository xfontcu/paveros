-- =============================================================================
-- INV-TRG-XACT: Triggers DML con SET XACT_ABORT ON
-- =============================================================================
--   Categoria:    operations
--   Severidad:    high
--   ERS seccion:  ADR-011
--   Biblia ref:   ADR-011 pool-watchdog-event-worker-leak
--   Mecanismo:    V426 migraciÃ³n masiva ALTER TRIGGER. Invariante nightly check.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Triggers DML activos QI=1 con SET XACT_ABORT ON. Evita tx fantasma post error parcial (causa pool watchdog ADR-011). Triggers QI=0 legacy excluidos (no se pueden regenerar sin romper semantica).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.triggers tr JOIN sys.sql_modules sm ON sm.object_id=tr.object_id WHERE tr.is_disabled=0 AND tr.parent_class=1 AND sm.uses_quoted_identifier=1 AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%'
