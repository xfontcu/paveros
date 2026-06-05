-- =============================================================================
-- INV-SUBC-CYCLE: Subcontract cycle coherence
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    critical
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    CHECK sp_supplier_quality_check + CHK_subcontract_orders_qc_result
--   Activa:       1 (activa)
--
-- Descripcion:
--   Si qc_result=pass â†’ status=verificado. Si qc_result=fail â†’ status=rechazado. Sin incoherencia QC/status.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM procurement.subcontract_orders WHERE is_active = 1 AND qc_result IS NOT NULL AND ((qc_result = 'pass' AND status <> 'verificado') OR (qc_result = 'fail' AND status <> 'rechazado'))
