-- =============================================================================
-- INV-PCI-NO-CVV: No CVV stored
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   V290+V291
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   CVV nunca puede almacenarse, ni encriptado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM INFORMATION_SCHEMA.COLUMNS
WHERE COLUMN_NAME LIKE '%cvv%'
   OR COLUMN_NAME LIKE '%cv2%'
   OR COLUMN_NAME LIKE '%cvc%'
