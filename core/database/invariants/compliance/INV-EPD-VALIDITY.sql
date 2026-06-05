-- =============================================================================
-- INV-EPD-VALIDITY: EPDs caducadas deben estar marcadas como inactivas
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   V630 Director 2026-05-31 Concilio TOP #10 ISO 14067:2018 Â§7.3.1
--   Mecanismo:    Invariante nightly + worker EPD refresh
--   Activa:       1 (activa)
--
-- Descripcion:
--   Una EPD cuya valid_until < GETDATE() no puede estar activa (is_active=1). Usar una EPD caducada para reportar PCF viola ISO 14067 Â§7.3.1 (la declaraciÃ³n debe basarse en datos vigentes). El worker PCF_refresh marca automÃ¡ticamente caducadas. Cualquier is_active=1 con valid_until pasada es violaciÃ³n MEDIUM.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM master.epd_library WHERE is_active = 1   AND valid_until IS NOT NULL   AND valid_until < CAST(SYSUTCDATETIME() AS DATE)
