-- =============================================================================
-- INV-042: Estimated_source en of_component_phases
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  GAP-H3
--   Biblia ref:   Concilio 45 expertos
--   Mecanismo:    check + vq
--   Activa:       1 (activa)
--
-- Descripcion:
--   of_component_phases.estimated_minutes IS NOT NULL debe tener estimated_source NOT NULL para separar VISI_CAM de manual. Cierra GAP-H3.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.of_component_phases WHERE estimated_minutes IS NOT NULL AND estimated_source IS NULL
