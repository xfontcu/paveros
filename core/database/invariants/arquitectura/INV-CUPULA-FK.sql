-- =============================================================================
-- INV-CUPULA-FK: Cajas Nexus con cupula valida
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  V396
--   Biblia ref:   ADR-009 - Cupula Cuantica gobernanza fractal
--   Mecanismo:    dome_core.tr_box_cupula_fk + sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   V396 (2026-05-21): cada nexus.boxes con cupula_scope_id no NULL debe apuntar a una cupula existente en dome_core.cupula_scopes (FK logica enforced). Detecta cajas huerfanas tras inserciones/migraciones. Coherente con ADR-009 cupula como scope de gobernanza fractal.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM nexus.boxes b LEFT JOIN dome_core.cupula_scopes cs ON cs.id = b.cupula_scope_id WHERE b.is_active = 1 AND b.cupula_scope_id IS NOT NULL AND cs.id IS NULL
