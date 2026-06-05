-- =============================================================================
-- INV-AI-WARMUP-8: 8 modelos IA warmup activos
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    CHECK nightly + startup backend ai_warmup worker
--   Activa:       1 (activa)
--
-- Descripcion:
--   La tabla ai.ai_warmup_models debe tener exactamente 8 filas con is_active=1 (ADR-012). Si faltan, el backend arranca con menos modelos precargados y latencia de primera inferencia aumenta.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT ABS(COUNT(*) - 8) AS violations FROM ai.ai_warmup_models WHERE is_active = 1
