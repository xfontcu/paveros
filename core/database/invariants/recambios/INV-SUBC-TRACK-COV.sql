-- =============================================================================
-- INV-SUBC-TRACK-COV: Subcontract tracking coverage
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    TRIGGER TR_subcontract_orders_lifecycle + backfill V447
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda procurement.subcontract_orders activa debe tener al menos 1 entrada en subcontract_order_tracking. Gap 134/135 erradicado por V447 backfill + trigger auto.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM procurement.subcontract_orders so WHERE so.is_active = 1 AND NOT EXISTS (SELECT 1 FROM procurement.subcontract_order_tracking t WHERE t.order_id = so.id)
