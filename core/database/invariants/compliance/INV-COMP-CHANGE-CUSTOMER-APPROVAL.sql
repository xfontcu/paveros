-- =============================================================================
-- INV-COMP-CHANGE-CUSTOMER-APPROVAL: ECN implementado requiere aprobaciÃ³n cliente previa (IATF Â§8.3.6)
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    CRITICAL
--   ERS seccion:  BD
--   Biblia ref:   V634 Director 2026-05-31 Â· Sprint H3 Concilio Â· IATF 16949:2016 Â§8.3.6
--   Mecanismo:    Invariante nightly + CHECK en backend al intentar transicionar a ecn_implemented.
--   Activa:       1 (activa)
--
-- Descripcion:
--   NingÃºn change_order con requires_customer_approval = 1 puede tener ecr_ecn_status = 'ecn_implemented' sin customer_approved = 1. IATF 16949:2016 Â§8.3.6: la organizaciÃ³n debe obtener aprobaciÃ³n documentada del cliente antes de implementar cambios de diseÃ±o cuando sea requerida. Aplica a cambios en troqueles o componentes que afecten a caracterÃ­sticas del producto entregado al cliente.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM engineering.change_orders WHERE is_active = 1   AND requires_customer_approval = 1   AND ecr_ecn_status = 'ecn_implemented'   AND (customer_approved IS NULL OR customer_approved = 0)
