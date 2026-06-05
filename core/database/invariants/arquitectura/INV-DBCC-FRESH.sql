-- =============================================================================
-- INV-DBCC-FRESH: DBCC CHECKDB ejecutado <7 dÃ­as
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    invariant_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ãšltimo DBCC CHECKDB exitoso debe ser <7 dÃ­as para garantizar integridad fÃ­sica. Experto #12 Guardian Longevidad HW. Job PaverBD_Integrity_Check + sp_run_dbcc_checkdb_logged.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN DATEDIFF(DAY, MAX(run_started_at), SYSUTCDATETIME()) >= 7 OR MAX(run_started_at) IS NULL THEN 1 ELSE 0 END AS violations FROM audit.dbcc_checkdb_log WHERE result_status='success'
