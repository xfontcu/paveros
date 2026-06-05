-- =============================================================================
-- INV-036: PII plain text contenida (max 2 honeypots Aegis)
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    critical
--   ERS seccion:  PCI-DSS 3.4
--   Biblia ref:   -
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Limite plain text PII: card_number y cvv solo permitidos en filas honeypot Aegis (max 2). Cualquier crecimiento indica violacion PCI-DSS o ingest mal configurado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM dome_sec.customer_credit_cards WHERE card_number IS NOT NULL AND customer_name NOT LIKE '%AEGIS%' AND customer_name NOT LIKE '%TRAP%'
