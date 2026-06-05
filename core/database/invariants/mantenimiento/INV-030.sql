-- =============================================================================
-- INV-030: ACR bloqueante
-- =============================================================================
--   Categoria:    mantenimiento
--   Severidad:    high
--   ERS seccion:  §2.B
--   Biblia ref:   Biblia §7
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   Sesion cerrada con checkout_reason.requires_root_cause=1 y root_cause_analysis_id IS NULL bloquea reinicio de la maquina.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions s
JOIN production.checkout_reason_codes rc ON rc.id = s.checkout_reason_id
WHERE s.operator_checkout_at IS NOT NULL
  AND rc.requires_root_cause = 1
  AND s.root_cause_analysis_id IS NULL
  AND s.is_demo_data = 0
