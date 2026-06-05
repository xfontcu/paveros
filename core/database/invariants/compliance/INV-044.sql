-- =============================================================================
-- INV-044: interruption_type estructurado
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  GAP-H5
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    check + vq
--   Activa:       1 (activa)
--
-- Descripcion:
--   Si checkout_reason indica interrupcion no normal, interruption_type debe estar poblado. Cierra GAP-H5.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL   AND created_at > '2026-05-12T17:05:54.3782877'   AND checkout_reason IN ('machine_issue','maintenance_pause')   AND interruption_type IS NULL
