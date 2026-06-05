-- =============================================================================
-- INV-043: parts_produced_count en phase_time_logs
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  GAP-H4
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    check + vq
--   Activa:       1 (activa)
--
-- Descripcion:
--   phase_time_logs cerrados (ended_at NOT NULL, no-training) deberian tener parts_produced_count NOT NULL para validar coherencia con PLC. Cierra GAP-H4.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE ended_at IS NOT NULL   AND created_at > '2026-05-12T17:05:54.3782877'   AND ISNULL(is_training_session,0) = 0   AND phase_segment_type = 'production'   AND parts_produced_count IS NULL
