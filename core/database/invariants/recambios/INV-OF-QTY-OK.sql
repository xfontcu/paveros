-- =============================================================================
-- INV-OF-QTY-OK: Cantidades OK+NOK no superan producidas en OFs
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    CHECK CK_mfg_parts_ok_lte_produced + CK_mfg_parts_nok_lte_produced V446
--   Activa:       1 (activa)
--
-- Descripcion:
--   parts_ok <= parts_produced Y parts_nok <= parts_produced. CHECK V446 previene futuras violaciones.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM maintenance.manufacturing_orders WHERE (parts_ok IS NOT NULL AND parts_produced IS NOT NULL AND parts_ok > parts_produced) OR (parts_nok IS NOT NULL AND parts_produced IS NOT NULL AND parts_nok > parts_produced)
