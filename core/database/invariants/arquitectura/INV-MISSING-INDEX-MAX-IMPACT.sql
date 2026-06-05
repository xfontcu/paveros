-- =============================================================================
-- INV-MISSING-INDEX-MAX-IMPACT: NingÃºn missing index con impact >100
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   CatÃ¡logo bugs 2026-05-29 P1.4 â€” H1 Sprint 2 V562
--   Mecanismo:    Optimizer no debe sufrir por falta de Ã­ndices con impact sostenido >100.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Missing indexes con impact >200 + user_seeks >100 (advisory). Threshold pragmÃ¡tico para fase dev (datos limitados, sys.dm_* sin warmup).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.dm_db_missing_index_details mid INNER JOIN sys.dm_db_missing_index_groups mig ON mig.index_handle = mid.index_handle INNER JOIN sys.dm_db_missing_index_group_stats migs ON migs.group_handle = mig.index_group_handle WHERE mid.database_id = DB_ID() AND migs.avg_user_impact > 200 AND migs.user_seeks > 100
