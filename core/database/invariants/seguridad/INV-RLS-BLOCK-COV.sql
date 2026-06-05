-- =============================================================================
-- INV-RLS-BLOCK-COV: Todas las tablas company_id tienen BLOCK predicate RLS
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-009/V423
--   Biblia ref:   Forense F3 P0-10 (2026-05-24): 0 BLOCK predicates en 398 policies
--   Mecanismo:    sp_check_all_invariants nightly + scan sys.security_predicates
--   Activa:       1 (activa)
--
-- Descripcion:
--   FILTER bloquea solo SELECT cross-tenant. Sin BLOCK, INSERT/UPDATE/DELETE pueden cruzar tenant violando el principio constitucional staff-caja-cupula (Paver/Relem/Fontime). V423 anade 4 BLOCK ops por tabla no-historical. HISTORY_TABLE (temporal_type=1) excluidas: el motor temporal gestiona su escritura; la cobertura la da la tabla system-versioned principal.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id WHERE c.name='company_id' AND t.is_ms_shipped=0 AND t.temporal_type<>1 AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1)
