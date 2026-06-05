-- =============================================================================
-- INV-CONCILIO-PENDING: Reviews concilio sin completar >7 dÃ­as = anomalÃ­a
-- =============================================================================
--   Categoria:    operations
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    CHECK nightly sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ninguna review en ai.concilio_review_requests debe permanecer en status='reviewing' o 'queued' mÃ¡s de 7 dÃ­as. Si existe, indica que el worker Python del Concilio (concilio_worker.py) estÃ¡ caÃ­do, que Ollama no responde al modelo paverbd-experts:7b, o que hay un error de configuraciÃ³n. AcciÃ³n: reiniciar worker + verificar ai.models activos. Referencia: V452, ADR-012 AI warmup, feedback_normas_oro_paveros (HITL).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.concilio_review_requests WHERE status IN ('reviewing', 'queued') AND DATEDIFF(DAY, requested_at, SYSUTCDATETIME()) > 7;
