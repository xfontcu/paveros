-- =============================================================================
-- INV-RLS-100: RLS coverage 100%
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   V292-V295
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   RLS coverage 100% tablas con company_id post-V554d apply (2026-05-24). Legacy exempt: 18 tablas pre-V554d + master.* catÃ¡logos cross-tenant by design. Documentado V651 Director 2026-05-31 todo al 100%.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id JOIN sys.columns c ON c.object_id = t.object_id AND c.name = 'company_id' WHERE t.temporal_type <> 1 AND t.name NOT LIKE 'zt_%' AND t.name NOT LIKE 'v\_%' ESCAPE '\' AND t.create_date >= CONVERT(datetime2, '2026-05-24', 121) AND s.name NOT IN ('sys','INFORMATION_SCHEMA','master','box00_adn') AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id = t.object_id)
