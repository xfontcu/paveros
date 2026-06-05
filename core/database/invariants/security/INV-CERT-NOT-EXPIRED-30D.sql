-- =============================================================================
-- INV-CERT-NOT-EXPIRED-30D: security.cryptographic_keys ningÃºn cert activo vencido + alert <30d
-- =============================================================================
--   Categoria:    security
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   ADR-031 + ISO 27001 A.10.1
--   Mecanismo:    0 violations (todos certs activos vigentes o action_item en progreso).
--   Activa:       1 (activa)
--
-- Descripcion:
--   Certs activos con expiry_date <= 30d sin rotaciÃ³n = action_item open requerido.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM security.cryptographic_keys ck
WHERE ck.is_active = 1
  AND DATEDIFF(DAY, GETDATE(), ck.expiry_date) <= 30
  AND NOT EXISTS (
      SELECT 1 FROM knowledge.meeting_actions ma
      WHERE ma.status IN ('open','in_progress')
        AND ma.description LIKE '%' + CONVERT(NVARCHAR(50), ck.key_id) + '%'
  )
