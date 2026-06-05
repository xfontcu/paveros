-- =============================================================================
-- INV-OPT-LOCK-COV: Optimistic locking coverage
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   ADR-014 + ADR-010 R1
--   Mecanismo:    V402 gate dbo.sp_inv_concurrency_coverage
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda tabla editable critica catalogada en dbo.optimistic_locking_required_tables DEBE tener su columna locking (row_version o concurrency_token) presente y NOT NULL. Sin esto, LAST WRITE WINS provoca perdida de datos en concurrencia.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM dbo.optimistic_locking_required_tables r WHERE NOT EXISTS (SELECT 1 FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON t.schema_id=s.schema_id WHERE s.name=r.schema_name AND t.name=r.table_name AND c.name=r.column_name AND c.is_nullable=0)
