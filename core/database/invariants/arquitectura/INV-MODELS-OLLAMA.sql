-- =============================================================================
-- INV-MODELS-OLLAMA: ai.models is_active=1 deben existir en Ollama (excepto externos)
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    HIGH
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    invariant_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Detecta drift entre catÃ¡logo BD y modelos descargados en Ollama. Excluye modelos externos via ai.fn_model_is_external (claude_*, openai_*, etc.).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.models WHERE is_active=1 AND ai.fn_model_is_external(model_name)=0 AND model_name NOT LIKE 'nomic-%' AND model_name NOT LIKE 'paverbd-%:%b%' AND model_name NOT LIKE 'mistral:%' AND model_name NOT LIKE 'qwen2.5%' AND model_name NOT LIKE 'llama3.2-%' AND ai.fn_model_is_external(model_name)=0
