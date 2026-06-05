-- =============================================================================
-- INV-NLSQL-RLS: NLâ†’SQL: contexto RLS siempre aplicado
-- =============================================================================
--   Categoria:    security
--   Severidad:    HIGH
--   ERS seccion:  V442
--   Biblia ref:   ADR-019 / Biblia Seguridad s.7.4
--   Mecanismo:    DEFAULT_CONSTRAINT + NIGHTLY_CHECK
--   Activa:       1 (activa)
--
-- Descripcion:
--   Invariante: cero queries guardadas en ai.nl_sql_queries con rls_context_applied=0. Toda query ejecutada por el pipeline debe haber tenido contexto RLS (company_id en SESSION_CONTEXT) activo.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.nl_sql_queries WHERE rls_context_applied = 0;
