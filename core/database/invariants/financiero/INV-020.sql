-- =============================================================================
-- INV-020: Snapshot tarifa al check-in
-- =============================================================================
--   Categoria:    financiero
--   Severidad:    high
--   ERS seccion:  §5
--   Biblia ref:   Biblia
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   operator_machine_sessions.machine_rate_history_id se asigna en INSERT (no editable post-cierre).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM production.operator_machine_sessions WHERE ended_at IS NULL AND is_active = 1 AND machine_rate_history_id IS NULL
