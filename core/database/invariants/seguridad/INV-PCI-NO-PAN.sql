-- =============================================================================
-- INV-PCI-NO-PAN: No plain PAN
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   V290 trigger
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   commercial.customer_credit_cards.card_number debe estar NULL.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM dome_sec.customer_credit_cards
WHERE card_number IS NOT NULL
  AND (card_number_legacy_deprecated IS NULL OR card_number_legacy_deprecated = 0)
