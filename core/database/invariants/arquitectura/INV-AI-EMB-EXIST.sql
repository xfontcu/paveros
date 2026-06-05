-- =============================================================================
-- INV-AI-EMB-EXIST: Tabla ai.embeddings existe (vector DB placeholder)
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    critical
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    INFORMATION_SCHEMA.TABLES CHECK
--   Activa:       1 (activa)
--
-- Descripcion:
--   ai.embeddings debe existir como tabla de embeddings vectoriales. Es el receptor del pipeline embedding â†’ bÃºsqueda semÃ¡ntica. Si desaparece, el pipeline IA queda roto silenciosamente.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('ai.embeddings') IS NOT NULL THEN 0 ELSE 1 END AS violations
