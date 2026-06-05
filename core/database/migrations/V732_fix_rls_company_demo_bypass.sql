-- ============================================================================
-- V732: FIX fn_rls_company_and_demo - agregar bypass db_owner/rls_admin_bypass
-- ============================================================================
-- Problema raiz:
--   fn_rls_company_and_demo NO tiene bypass IS_ROLEMEMBER('db_owner') que si
--   tiene su funcion hermana fn_rls_filter_by_company_guid. Cuando el Director
--   (usuario real, is_demo_data=0) hace UPDATE en box00_adn.staff con
--   SYSTEM_MODE=NORMAL, _apply_session_context setea see_demo_data='false'.
--   El trigger TR_staff_object_index llama nexus.sp_object_index_upsert que
--   hace MERGE en nexus.object_index. Las 127 filas staff en object_index
--   tienen is_demo_data=1. El BLOCK AFTER INSERT de fn_rls_company_and_demo
--   evalua: is_demo_data=1 AND see_demo_data='false' = 0 -> BLOCK.
--   Con SET XACT_ABORT ON en el trigger, error 3930 dooma la TRAN entera.
--
-- Fix: ALTER FUNCTION dbo.fn_rls_company_and_demo para anteponer el mismo
--   bypass de roles que fn_rls_filter_by_company_guid ya tiene.
--   Semantica para usuarios normales: SIN CAMBIO.
--   Semantica para db_owner/rls_admin_bypass: bypass total (consistente con
--   la otra funcion RLS del sistema).
--
-- Tablas con este predicate (todas se benefician):
--   nexus.object_index, nexus.boxes, rrhh.knowledge_transfer_requirements
--
-- IATF / ADR-005: El filtro demo sigue 100% activo para usuarios no-admin.
--   Solo roles privilegiados (db_owner, rls_admin_bypass) bypasean.
--
-- @apply BIT = 0  -> DRY-RUN: muestra estado actual y el SQL que se aplicaria
--              = 1  -> APPLY: ejecuta ALTER FUNCTION
--
-- Ejecutar como DOMINIO\xfontcuberta (db_owner). NO ejecutar como sa.
-- Duracion estimada: <1 segundo. Sin bloqueos de tabla.
-- MAX(version) base: 717. Siguiente libre: 732.
-- ============================================================================

SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @apply BIT = 0;

PRINT '============================================================';
PRINT 'V732 fix fn_rls_company_and_demo';
PRINT 'DRY-RUN = ' + CASE @apply WHEN 0 THEN 'SI (cambiar a 1 para aplicar)' ELSE 'NO - APLICANDO' END;
PRINT '============================================================';

-- PRE-CHECK 1: la funcion existe
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NULL
BEGIN
    RAISERROR('ERROR P0: dbo.fn_rls_company_and_demo no existe. Verificar BD antes de continuar.', 16, 1);
    RETURN;
END
PRINT 'PRE-CHECK 1 OK: dbo.fn_rls_company_and_demo existe.';

-- PRE-CHECK 2: cuantas tablas protege este predicate
DECLARE @tablas INT;
SELECT @tablas = COUNT(DISTINCT sp.target_object_id)
FROM sys.security_predicates sp
WHERE sp.object_id = OBJECT_ID('dbo.fn_rls_company_and_demo');
PRINT 'PRE-CHECK 2: tablas protegidas por este predicate = ' + CAST(@tablas AS VARCHAR(10));

-- PRE-CHECK 3: confirmar trigger culpable existe
IF OBJECT_ID('box00_adn.TR_staff_object_index') IS NULL
    PRINT 'PRE-CHECK 3 WARN: TR_staff_object_index no encontrado (revisar nombre).'
ELSE
    PRINT 'PRE-CHECK 3 OK: TR_staff_object_index existe.';

-- PRE-CHECK 4: cuantas filas demo en nexus.object_index tipo staff (causa del bloqueo)
DECLARE @demo_staff INT;
SELECT @demo_staff = COUNT(*) FROM nexus.object_index WHERE object_type = 'staff' AND is_demo_data = 1;
PRINT 'PRE-CHECK 4: nexus.object_index staff is_demo_data=1 = ' + CAST(@demo_staff AS VARCHAR(10)) + ' (deberia ser >0 para reproducir el bug)';

-- PRE-CHECK 5: verificar que fn_rls_filter_by_company_guid ya tiene bypass (referencia)
DECLARE @tiene_bypass INT = 0;
IF OBJECT_DEFINITION(OBJECT_ID('dbo.fn_rls_filter_by_company_guid')) LIKE '%IS_ROLEMEMBER%'
    SET @tiene_bypass = 1;
PRINT 'PRE-CHECK 5: fn_rls_filter_by_company_guid tiene bypass IS_ROLEMEMBER = ' + CAST(@tiene_bypass AS VARCHAR(1));

-- PRE-CHECK 6: MAX(version) en BD para confirmar V732 es el siguiente libre
DECLARE @max_v VARCHAR(20);
SELECT @max_v = MAX(version) FROM dbo.migration_history WHERE success = 1;
PRINT 'PRE-CHECK 6: MAX(version) aplicado en BD = ' + ISNULL(@max_v, 'NULL');

PRINT '';
PRINT '--- DEFINICION ACTUAL (antes del fix) ---';
SELECT OBJECT_DEFINITION(OBJECT_ID('dbo.fn_rls_company_and_demo')) AS def_actual;

IF @apply = 0
BEGIN
    PRINT '';
    PRINT '=== DRY-RUN: el siguiente SQL se ejecutaria con @apply=1 ===';
    PRINT '';
    PRINT 'ALTER FUNCTION dbo.fn_rls_company_and_demo';
    PRINT '  (@company_id UNIQUEIDENTIFIER, @is_demo_data BIT)';
    PRINT 'RETURNS TABLE WITH SCHEMABINDING AS RETURN';
    PRINT 'SELECT 1 AS allow WHERE';
    PRINT '    -- Bypass roles admin (misma logica que fn_rls_filter_by_company_guid)';
    PRINT '    (IS_ROLEMEMBER(''db_owner'') = 1 OR IS_ROLEMEMBER(''rls_admin_bypass'') = 1)';
    PRINT '    OR (';
    PRINT '        -- Company filter: company match o session no seteada';
    PRINT '        (@company_id = CONVERT(UNIQUEIDENTIFIER, SESSION_CONTEXT(N''user_company_id_guid''))';
    PRINT '         OR SESSION_CONTEXT(N''user_company_id_guid'') IS NULL)';
    PRINT '        AND';
    PRINT '        -- Demo filter: fila real, o usuario ve demo, o session no seteada';
    PRINT '        (@is_demo_data = 0';
    PRINT '         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''see_demo_data'')) = N''true''';
    PRINT '         OR SESSION_CONTEXT(N''see_demo_data'') IS NULL)';
    PRINT '    )';
    PRINT '';
    PRINT '=== Cambiar @apply = 0 a @apply = 1 y re-ejecutar para aplicar ===';
    PRINT '    Duracion estimada: <1 segundo. Sin bloqueos.';
    RETURN;
END

-- APPLY
PRINT '';
PRINT 'Aplicando ALTER FUNCTION...';

BEGIN TRY
    EXEC sp_executesql N'ALTER FUNCTION dbo.fn_rls_company_and_demo(@company_id UNIQUEIDENTIFIER, @is_demo_data BIT) RETURNS TABLE WITH SCHEMABINDING AS RETURN SELECT 1 AS allow WHERE (IS_ROLEMEMBER(''db_owner'') = 1 OR IS_ROLEMEMBER(''rls_admin_bypass'') = 1) OR ((@company_id = CONVERT(UNIQUEIDENTIFIER, SESSION_CONTEXT(N''user_company_id_guid'')) OR SESSION_CONTEXT(N''user_company_id_guid'') IS NULL) AND (@is_demo_data = 0 OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''see_demo_data'')) = N''true'' OR SESSION_CONTEXT(N''see_demo_data'') IS NULL))';
    PRINT 'OK: ALTER FUNCTION completado.';

    -- Registrar V732 en migration_history (idempotente: solo si no existe)
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '732' AND success = 1)
    BEGIN
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('732', 'V732_fix_rls_company_demo_bypass.sql', '__V732_RLS_COMPANY_DEMO_BYPASS__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
        PRINT 'OK: V732 registrada en migration_history.';
    END
END TRY
BEGIN CATCH
    PRINT 'ERROR en ALTER FUNCTION: ' + ERROR_MESSAGE();
    THROW;
END CATCH

-- POST-CHECKS
PRINT '';
PRINT '--- DEFINICION NUEVA (tras el fix) ---';
SELECT OBJECT_DEFINITION(OBJECT_ID('dbo.fn_rls_company_and_demo')) AS def_nueva;

-- Verificar que el bypass aparece en la nueva definicion
IF OBJECT_DEFINITION(OBJECT_ID('dbo.fn_rls_company_and_demo')) LIKE '%IS_ROLEMEMBER%'
    PRINT 'POST-CHECK OK: Nueva funcion contiene IS_ROLEMEMBER bypass.'
ELSE
    PRINT 'POST-CHECK WARN: No se detecto IS_ROLEMEMBER en la nueva definicion. Revisar.';

PRINT '';
PRINT '=== V732 aplicado. Verificar login Director desde frontend. ===';
PRINT 'Si el bug persiste, revisar cuentas de servicio NSSM:';
PRINT '  SELECT IS_ROLEMEMBER(''db_owner'') -- ejecutar como la cuenta de servicio FastAPI';
PRINT '  Si devuelve 0, agregar la cuenta a rls_admin_bypass.';
