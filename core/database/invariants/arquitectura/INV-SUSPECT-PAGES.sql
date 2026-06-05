-- =============================================================================
-- INV-SUSPECT-PAGES: msdb.suspect_pages = 0
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    invariant_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   msdb.dbo.suspect_pages NO debe contener entradas para PaverBD. Cualquier entrada indica error I/O detectado por SQL Server. Experto #12 Guardian HW.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM msdb.dbo.suspect_pages WHERE database_id=DB_ID('PaverBD') AND event_type IN (1,2,3)
