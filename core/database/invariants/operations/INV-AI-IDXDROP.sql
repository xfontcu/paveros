-- =============================================================================
-- INV-AI-IDXDROP: Tabla ai.index_drop_proposals existe (worker O-01)
-- =============================================================================
--   Categoria:    operations
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    INFORMATION_SCHEMA.TABLES CHECK + SQL Agent job daily
--   Activa:       1 (activa)
--
-- Descripcion:
--   ai.index_drop_proposals debe existir. Es la cola HITL donde el worker O-01 deposita candidatos de Ã­ndices a eliminar para aprobaciÃ³n del Director. Sin ella el job falla silencioso.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('ai.index_drop_proposals') IS NOT NULL THEN 0 ELSE 1 END AS violations
