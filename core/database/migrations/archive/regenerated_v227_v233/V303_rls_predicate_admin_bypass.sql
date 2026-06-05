-- V303 DEPRECADO — NO EJECUTAR
--
-- Esta migracion era una primera tentativa de anadir admin bypass al predicate
-- function de RLS. Antes de aplicarla, el sub-agente A (background) ya habia
-- resuelto el mismo problema con un patron mejor en su propia V304:
--
--   1. IS_ROLEMEMBER('db_owner') = 1
--   2. IS_ROLEMEMBER('rls_admin_bypass') = 1
--   3. @company_id IS NULL  (datos shared)
--   4. @company_id = SESSION_CONTEXT('user_company_id_guid')  (tenant filter)
--
-- Su version (V304) es superior porque:
--   - Usa role membership (granular) en lugar de solo NULL bypass
--   - Permite designar usuarios admin sin que sean sysadmin via rls_admin_bypass
--   - Distingue shared (company_id NULL en datos) de admin bypass (role)
--
-- Verificado via SSMS post-V304: master.machines devuelve 113 filas con sa.
-- Backend desbloqueado. Mi V303 obsoleto.

PRINT '=== V303 DEPRECADO ===';
PRINT 'V304 del sub-agente ya resolvio admin bypass con patron superior.';
PRINT 'Ver definicion actual de dbo.fn_rls_filter_by_company_guid.';
GO
