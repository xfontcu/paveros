-- =============================================================================
-- INV-041: Segmentos temporales tipificados
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  GAP-H1
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    check + vq
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda fila de phase_time_logs cerrada (ended_at NOT NULL) debe tener phase_segment_type NOT NULL. Cierra GAP-H1.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL AND phase_segment_type IS NULL AND ISNULL(is_training_session,0)=0
