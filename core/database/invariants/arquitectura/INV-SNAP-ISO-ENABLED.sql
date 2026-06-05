-- =============================================================================
-- INV-SNAP-ISO-ENABLED: Snapshot Isolation habilitado
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    HIGH
--   ERS seccion:  ADR-011
--   Biblia ref:   Forense FORENSE-2 + FORENSE-6 (2026-05-24)
--   Mecanismo:    sp_check_all_invariants nightly + sys.databases.snapshot_isolation_state query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Permite SET TRANSACTION ISOLATION LEVEL SNAPSHOT para lecturas consistentes durante tx largas sin locks. Complementa RCSI para reports/dashboards.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN snapshot_isolation_state = 1 THEN 0 ELSE 1 END AS violations FROM sys.databases WHERE name = 'PaverBD'
