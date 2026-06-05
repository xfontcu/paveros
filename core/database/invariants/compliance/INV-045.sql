-- =============================================================================
-- INV-045: Dispute coherence
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  GAP-H6
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    check + vq
--   Activa:       1 (activa)
--
-- Descripcion:
--   is_disputed=1 implica reason+by+at NOT NULL (enforce por CHECK constraint). Cierra GAP-H6.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.phase_time_logs WHERE is_disputed = 1 AND (dispute_reason IS NULL OR disputed_by IS NULL OR disputed_at IS NULL)
