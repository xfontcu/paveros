-- =============================================================================
-- INV-READINESS-APPROV: Integridad aprobaciones readiness producciÃ³n
-- =============================================================================
--   Categoria:    operations
--   Severidad:    high
--   ERS seccion:  IATF 16949 Â§8.5.1 +
--   Biblia ref:   BIBLIA_MECANIZADOS V27 Â§gobierno OT
--   Mecanismo:    check_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda fila activa en production.readiness_action_approvals debe tener approved_by NOT NULL y approved_at <= now+5min.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):

            SELECT COUNT(*) AS violations FROM production.readiness_action_approvals
            WHERE is_active = 1
              AND (approved_by IS NULL OR approved_at > DATEADD(MINUTE, 5, SYSUTCDATETIME()))
        
