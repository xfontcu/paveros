-- =============================================================================
-- INV-AI-MODELS-8: 8 modelos Ollama activos en ai.models
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    MERGE V419 + CHECK nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   ai.models debe tener al menos 8 filas is_active=1 con model_family='ollama' (V419 sync). Refleja los modelos reales instalados en F:/PaverOS/ai/ollama/. Si baja de 8, el warmup worker no puede precarga todos los modelos.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) >= 8 THEN 0 ELSE (8 - COUNT(*)) END AS violations FROM ai.models WHERE is_active = 1 AND model_family = 'ollama'
