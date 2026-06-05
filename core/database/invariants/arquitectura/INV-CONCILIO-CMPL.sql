-- =============================================================================
-- INV-CONCILIO-CMPL: Reviews concilio approved tienen 9/9 opiniones
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    critical
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    CHECK nightly sp_check_all_invariants + sp_concilio_record_opinion (inline check)
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda review en ai.concilio_review_requests con status='approved' debe tener exactamente 9 opiniones en ai.concilio_expert_opinions con verdict != 'pending'. Si hay reviews approved con opiniones pending, indica bug en sp_concilio_record_opinion o manipulaciÃ³n directa de tablas. Referencia: V452, F7 O-05 Concilio simulado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.concilio_review_requests r WHERE r.status = 'approved' AND (SELECT COUNT(*) FROM ai.concilio_expert_opinions eo      WHERE eo.review_request_id = r.id AND eo.verdict != 'pending') < 9;
