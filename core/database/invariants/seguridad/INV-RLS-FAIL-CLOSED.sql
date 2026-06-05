-- =============================================================================
-- INV-RLS-FAIL-CLOSED: fn_rls_staff_filter no contiene fail-open SESSION_CONTEXT IS NULL
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-009 / ADR-010
--   Biblia ref:   Forense FORENSE-3 (2026-05-24) H-R03 â€” P0-11
--   Mecanismo:    sp_check_all_invariants nightly + scan definition fn_rls
--   Activa:       1 (activa)
--
-- Descripcion:
--   Vector tenant leak: cualquier conexiÃ³n sin auth aplicada (sqlcmd/PowerBI/job sin context) veÃ­a TODO. V418 elimina ese OR. sysadmin bypassa RLS automÃ¡ticamente.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.sql_modules WHERE object_id = OBJECT_ID('dbo.fn_rls_staff_filter') AND definition LIKE '%SESSION_CONTEXT(N''user_company_id_guid'') IS NULL%'
