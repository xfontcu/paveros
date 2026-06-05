-- =============================================================================
-- INV-EXPERTS-LEARNED: Todos los expertos han aprendido â‰¥1 rationale
-- =============================================================================
--   Categoria:    operations
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   ADR-008 BD Perfecta; bootstrap teacher-student V470
--   Mecanismo:    V470_bootstrap INSERT rationales; nightly CI scanner; alert si COUNT > 0
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cada dominio de ai.model_knowledge_state debe tener total_rationales_learned > 0. Un experto con 0 rationales es inservible para proponer acciones (forense P0-IA-02).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM ai.model_knowledge_state WHERE total_rationales_learned = 0
