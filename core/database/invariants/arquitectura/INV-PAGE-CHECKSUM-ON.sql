-- =============================================================================
-- INV-PAGE-CHECKSUM-ON: page_verify=CHECKSUM activo
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    invariant_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   page_verify DEBE ser CHECKSUM (detecta corrupciÃ³n I/O al leer pÃ¡gina). Cualquier valor distinto = riesgo corrupciÃ³n silenciosa. Experto #12 Guardian Longevidad HW.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN page_verify_option_desc <> 'CHECKSUM' THEN 1 ELSE 0 END AS violations FROM sys.databases WHERE name='PaverBD'
