-- =============================================================================
-- INV-EMB-QUEUE-OK: Cola embeddings sin items bloqueados >7 dÃ­as
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    CHECK nightly sp_daily_invariant_check + SQL Agent Job stuck-reset cada 30 min
--   Activa:       1 (activa)
--
-- Descripcion:
--   NingÃºn item de ai.embedding_queue debe permanecer en status='pending' mÃ¡s de 7 dÃ­as. Si existe, indica que el worker Python no procesa (Ollama caÃ­do, paverbd-embedding:latest no disponible, error config). El job PaverBD_AI_Embedding_Stuck_Reset resetea stuck 'processing' >15min a 'pending', pero si pending >7d es sÃ­ntoma de problema mayor. Referencia: V441, ADR-012 (ai_warmup), pilar IA-Observabilidad.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) = 0 THEN 0 ELSE COUNT(*) END AS violations FROM ai.embedding_queue WHERE status = 'pending' AND DATEDIFF(DAY, created_at, SYSUTCDATETIME()) > 7;
