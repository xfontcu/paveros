-- =============================================================================
-- INV-RCSI-ENABLED: Read Committed Snapshot Isolation activo
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-011
--   Biblia ref:   Forense FORENSE-2 + FORENSE-6 (2026-05-24) â€” wait LCK_M_S 40s, LCK_M_X 7s, 152 tasks
--   Mecanismo:    sp_check_all_invariants nightly + sys.databases.is_read_committed_snapshot_on query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Con 2047 triggers + SYSTEM_MODE=NORMAL, lectores y escritores se bloquean mutuamente sin RCSI. RCSI ON elimina locks lector-escritor usando versionado de filas.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN is_read_committed_snapshot_on = 1 THEN 0 ELSE 1 END AS violations FROM sys.databases WHERE name = 'PaverBD'
