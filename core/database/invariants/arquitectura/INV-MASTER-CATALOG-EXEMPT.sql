-- =============================================================================
-- INV-MASTER-CATALOG-EXEMPT: master.* catÃ¡logos globales exempt RLS por diseÃ±o
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   P2.3 cierre V572 + ADR-005 cobertura
--   Mecanismo:    master.* con company_id sin _History debe tener RLS.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Las tablas master.* son catÃ¡logos compartidos por las 3 empresas (PÃ¡ver/Relem/Fontime) por diseÃ±o. Sin company_id porque son globales (currencies, materials, machine_types, pgo_pillars, expert_obsessions, etc.). Si alguien aÃ±ade master.* OPERATIVO con company_id pero sin RLS, este INV lo detecta como anomalÃ­a. Excluye zt_* (zero-typing catÃ¡logos) y _History (system-versioning).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT_BIG(*) AS violations FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE s.name='master' AND t.is_ms_shipped=0   AND t.name NOT LIKE 'zt_%' AND t.temporal_type<>1   AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id=t.object_id AND c.name='company_id')   AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id)
