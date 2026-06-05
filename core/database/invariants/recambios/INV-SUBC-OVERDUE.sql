-- =============================================================================
-- INV-SUBC-OVERDUE: Subcontract overdue alert
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    high
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    calc inline is_overdue + nightly check invariante
--   Activa:       1 (activa)
--
-- Descripcion:
--   POs subcontratadas con mÃ¡s de 30 dÃ­as sin recepciÃ³n y status activo. Alerta operativa. Las 45 overdue actuales son seeds histÃ³ricos pre-SYSTEM_MODE=NORMAL. | V450c: incluir 'recibido' como estado vÃ¡lido (mercancÃ­a recibida, pendiente QC, no overdue per se)
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM procurement.subcontract_orders WHERE is_active = 1 AND status NOT IN ('verificado','rechazado','recibido') AND delivery_date_requested < DATEADD(day, -30, CAST(GETUTCDATE() AS date))
