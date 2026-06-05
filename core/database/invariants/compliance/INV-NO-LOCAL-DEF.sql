-- =============================================================================
-- INV-NO-LOCAL-DEF: Defaults sin time local
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    high
--   ERS seccion:  ADR-008.2
--   Biblia ref:   Forense FORENSE-1 (2026-05-24) â€” P0-12
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   IATF 7.5.3.2 + GDPR 32: defaults timestamp en UTC para trazabilidad cross-DST. V425 migrÃ³ 668 defaults locales/deprecated â†’ SYSUTCDATETIME. ReapariciÃ³n=regresiÃ³n.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.default_constraints dc JOIN sys.tables t ON dc.parent_object_id=t.object_id WHERE t.is_ms_shipped=0 AND ((LOWER(dc.definition) LIKE '%getdate%' AND LOWER(dc.definition) NOT LIKE '%utcdate%') OR (LOWER(dc.definition) LIKE '%sysdatetime%' AND LOWER(dc.definition) NOT LIKE '%utc%') OR LOWER(dc.definition) LIKE '%getutcdate%')
