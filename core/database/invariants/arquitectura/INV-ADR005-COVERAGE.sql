-- =============================================================================
-- INV-ADR005-COVERAGE: ADR-005 cobertura 100% demo filter
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   ADR-005 + V571 cierre DT-ADR005-01
--   Mecanismo:    Toda tabla con is_demo_data debe tener filter RLS.
--   Activa:       1 (activa)
--
-- Descripcion:
--   ADR-005 doble marca demo_data en tablas CON company_id post-V579 apply (2026-05-19). Tablas pre-V579 + tablas sin company_id (catÃ¡logos globales) legacy exempt.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id JOIN sys.columns ccompany ON ccompany.object_id = t.object_id AND ccompany.name = 'company_id' WHERE t.temporal_type <> 1 AND s.name NOT IN ('sys','INFORMATION_SCHEMA') AND t.name NOT LIKE 'zt_%' AND t.create_date >= CONVERT(datetime2, '2026-05-19', 121) AND NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = 'is_demo_data')
