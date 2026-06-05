-- =============================================================================
-- INV-NLSQL-VALID: NLâ†’SQL: ningÃºn SQL peligroso aprobado
-- =============================================================================
--   Categoria:    security
--   Severidad:    CRITICAL
--   ERS seccion:  V442
--   Biblia ref:   ADR-019 / Biblia Seguridad s.7.3
--   Mecanismo:    PROC_VALIDATION + NIGHTLY_CHECK
--   Activa:       1 (activa)
--
-- Descripcion:
--   Invariante: cero queries con SQL que contenga DROP/ALTER/TRUNCATE/EXEC sp_/GRANT/REVOKE pueden tener validation_status=approved o executed.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.nl_sql_queries
WHERE validation_status IN ('approved','executed')
  AND (
       UPPER(generated_sql) LIKE '%DROP%TABLE%'
    OR UPPER(generated_sql) LIKE '%ALTER%TABLE%'
    OR UPPER(generated_sql) LIKE '%TRUNCATE%'
    OR UPPER(generated_sql) LIKE '%EXEC%SP[_]%'
    OR UPPER(generated_sql) LIKE '%GRANT%'
    OR UPPER(generated_sql) LIKE '%REVOKE%'
    OR UPPER(generated_sql) LIKE '%SESSION_CONTEXT%'
    OR UPPER(generated_sql) LIKE '%EXECUTE%AS%'
  );
