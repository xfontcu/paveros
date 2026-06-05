-- =============================================================================
-- INV-SA-DISABLED: sa BUILTIN deshabilitado
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    high
--   ERS seccion:  ADR-009
--   Biblia ref:   Forense FORENSE-4 (2026-05-24)
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   sa con is_disabled=1 obligatorio. AutenticaciÃ³n Windows-only desde V417.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN is_disabled=1 THEN 0 ELSE 1 END AS violations FROM sys.server_principals WHERE name='sa'
