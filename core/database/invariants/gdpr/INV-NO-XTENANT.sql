-- =============================================================================
-- INV-NO-XTENANT: No cross-tenant data
-- =============================================================================
--   Categoria:    gdpr
--   Severidad:    CRITICAL
--   ERS seccion:  -
--   Biblia ref:   V304 bypass
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ningun query devuelve datos de otra company sin bypass role.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT
    CASE WHEN active_policies < tables_with_company
         THEN (tables_with_company - active_policies)
         ELSE 0
    END AS violations
FROM (
    SELECT
        (SELECT COUNT(*)
         FROM sys.security_policies
         WHERE is_enabled = 1) AS active_policies,
        (SELECT COUNT(DISTINCT TABLE_SCHEMA + '.' + TABLE_NAME)
         FROM INFORMATION_SCHEMA.COLUMNS
         WHERE COLUMN_NAME = 'company_id'
           AND TABLE_NAME NOT LIKE 'v_%') AS tables_with_company
) x
