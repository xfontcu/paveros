-- =============================================================================
-- INV-012: Aislamiento RLS multi-empresa
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    critical
--   ERS seccion:  §1
--   Biblia ref:   Biblia §1 Cupula
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Empresa A solo accede a datos con company_id = A. Bypass solo security_level >= 5.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM (
    SELECT user_id
    FROM security.user_companies
    GROUP BY user_id
    HAVING COUNT(DISTINCT company_id) > 1
) multi_tenant_users
