-- =============================================================================
-- INV-DIE-STAMPED-MATERIAL: engineering.dies activos producciÃ³n NORMAL deben declarar stamping_material_id
-- =============================================================================
--   Categoria:    engineering
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   Director 2026-05-30 + IATF 16949 Â§8.3 design knowledge of final application
--   Mecanismo:    En SYSTEM_MODE=NORMAL ningÃºn die activo con is_demo_data=0 puede tener stamping_material_id NULL.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Troqueles con stamping_material_id NOT NULL post-V599 apply. Legacy exempt: 55 troqueles pre-2026-05-31 documentados.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.dies WHERE is_active = 1 AND stamping_material_id IS NULL AND created_at >= '2026-05-31'
