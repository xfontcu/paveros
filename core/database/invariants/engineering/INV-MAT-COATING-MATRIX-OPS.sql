-- =============================================================================
-- INV-MAT-COATING-MATRIX-OPS: engineering.material_coating_compatibility con datos mÃ­nimos
-- =============================================================================
--   Categoria:    engineering
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   V600 + Director 2026-05-30
--   Mecanismo:    MÃ­nimo 20 combinaciones activas.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Director 2026-05-30: tabla recomendaciones material-coating debe tener cobertura mÃ­nima (>20 combinaciones) para que ComponentNew + IA local puedan sugerir al usuario.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) < 20 THEN 20 - COUNT(*) ELSE 0 END AS violations FROM engineering.material_coating_compatibility WHERE is_active = 1
