-- =============================================================================
-- INV-GDPR-OVERDUE: GDPR proposals sin revisar >90 dÃ­as
-- =============================================================================
--   Categoria:    gdpr
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    Scanner mensual + invariante nightly. Director recibe proposals via ai.gdpr_purge_proposals (approval_status=pending). La BD no actÃºa sola â€” HITL estricto.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ninguna proposal en ai.gdpr_purge_proposals debe permanecer en estado 'pending' mÃ¡s de 90 dÃ­as sin acciÃ³n del Director. Viola GDPR Art.17 (right to be forgotten) y Art.5 (data minimization). Si el scan mensual detecta candidatos y el Director no actÃºa en 90 dÃ­as, es un incumplimiento HIGH del marco LOPDGDD/RGPD.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.gdpr_purge_proposals WHERE approval_status = 'pending'   AND DATEDIFF(DAY, proposed_at, SYSUTCDATETIME()) > 90
