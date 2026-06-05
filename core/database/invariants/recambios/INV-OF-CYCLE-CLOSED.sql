-- =============================================================================
-- INV-OF-CYCLE-CLOSED: OFs internas completadas post-V446 con entrada en SPI
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    sp_complete_manufacturing V446 crea SPI + SPM con of_id
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda manufacturing_order status=completed creada post-V446 con of_components internal debe tener >=1 spare_part_movements entrada_fabricacion con of_id linkado. GRIETA-1 cerrada sp_complete_manufacturing.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.manufacturing_orders mo WHERE mo.status='completed' AND mo.created_at >= '2026-05-24' AND EXISTS (SELECT 1 FROM maintenance.of_components oc WHERE oc.of_id=mo.id AND oc.manufacturing_method='internal' AND oc.is_active=1) AND NOT EXISTS (SELECT 1 FROM maintenance.spare_part_movements spm WHERE spm.of_id=mo.id AND spm.movement_type='entrada_fabricacion')
