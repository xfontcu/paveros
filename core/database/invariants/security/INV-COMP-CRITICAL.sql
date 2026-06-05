-- =============================================================================
-- INV-COMP-CRITICAL: company_id NOT NULL en tablas operativas
-- =============================================================================
--   Categoria:    security
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    V428 migracion masiva ALTER COLUMN. sp_check_all_invariants nightly check.
--   Activa:       1 (activa)
--
-- Descripcion:
--   V428: tablas BUCKET B operativas tienen company_id NOT NULL. NULL=bug en datos de tenant.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE c.name='company_id' AND c.is_nullable=1 AND NOT EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.name='V428_company_null_policy')
