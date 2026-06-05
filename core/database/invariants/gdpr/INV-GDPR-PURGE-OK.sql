-- =============================================================================
-- INV-GDPR-PURGE-OK: GDPR purges aplicadas auditadas
-- =============================================================================
--   Categoria:    gdpr
--   Severidad:    critical
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    sp_apply_gdpr_purge inserta en audit.audit_ledger dentro de la misma transacciÃ³n. ROLLBACK si falla â†’ proposal queda pending.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cada row en ai.gdpr_purge_proposals con approval_status='applied' debe tener exactamente una entrada correspondiente en audit.audit_ledger con entity_type='GDPR_PURGE' y entity_id=proposal.id. Sin trail de auditorÃ­a, la purga no es demostrable ante autoridad AEPD.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.gdpr_purge_proposals p WHERE p.approval_status = 'applied'   AND NOT EXISTS (      SELECT 1 FROM audit.audit_ledger al       WHERE al.entity_type = 'GDPR_PURGE'         AND al.entity_id   = p.id  )
