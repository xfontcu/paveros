-- =============================================================================
-- INV-NO-BROKEN-REFS: Sin SPs/Views con referencias rotas no justificadas
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   CatÃ¡logo bugs 2026-05-29 P0.1 â€” ADR-005 Hito 1 sprint 1
--   Mecanismo:    SP/View/Function declarado debe tener todas sus referencias resolubles (excepto cross-DB).
--   Activa:       1 (activa)
--
-- Descripcion:
--   Detecta SPs, Views, Functions con referencias rotas segÃºn sys.sql_expression_dependencies. EXCLUYE 2 patrones de falso positivo: (1) cross-DB references (referenced_database_name IS NOT NULL) â€” siempre NULL por diseÃ±o SQL Server; (2) referencias cuyo nombre coincide con un alias documentado en CTE/subquery del propio objeto. Cualquier ref rota fuera de estos 2 patrones es bug real (objeto referencia tabla/SP que no existe).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.sql_expression_dependencies d JOIN sys.objects o ON o.object_id=d.referencing_id WHERE d.referenced_id IS NULL   AND OBJECT_DEFINITION(o.object_id) IS NOT NULL   AND o.type IN ('V','P','FN','IF','TF')   AND d.referenced_database_name IS NULL   AND d.referenced_entity_name IS NOT NULL   AND d.referenced_entity_name NOT IN ('oms','cr')
