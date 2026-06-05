-- V304: Mejorar fn_rls_filter_by_company_guid con bypass db_owner + NULL handling
--
-- Hallazgo: la funcion RLS actual filtra EVERYTHING cuando:
--   - SESSION_CONTEXT('user_company_id_guid') es NULL (no auth)
--   - row.company_id es NULL (datos shared)
--
-- Esto rompe operaciones de mantenimiento, jobs SQL y datos compartidos.
--
-- Fix correcto (NO PARCHE):
--   1. db_owner y miembros de rls_admin_bypass tienen passthrough total
--   2. NULL company_id (datos shared) son visibles para todos
--   3. Resto: estricto company_id match
--
-- IMPORTANTE: la funcion debe drop-recreate porque SCHEMABINDING + uso en 408
-- policies impide ALTER directo. Estrategia:
--   1. DROP todas las 408 policies primero
--   2. ALTER FUNCTION
--   3. RE-CREATE policies
-- Esto es PESADO pero es la unica forma estructural sin parches.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V304: RLS function bypass ===';
GO

-- Crear role rls_admin_bypass si no existe
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name='rls_admin_bypass' AND type='R')
BEGIN
    CREATE ROLE rls_admin_bypass;
    PRINT 'Role rls_admin_bypass creado.';
END
GO

-- Snapshot de policies para recreate
IF OBJECT_ID('tempdb..#policies_backup') IS NOT NULL DROP TABLE #policies_backup;
CREATE TABLE #policies_backup (policy_name SYSNAME, target_schema SYSNAME, target_table SYSNAME);

INSERT INTO #policies_backup (policy_name, target_schema, target_table)
SELECT secp.name,
       OBJECT_SCHEMA_NAME(sp.target_object_id),
       OBJECT_NAME(sp.target_object_id)
FROM sys.security_policies secp
JOIN sys.security_predicates sp ON sp.object_id=secp.object_id
WHERE secp.is_enabled=1
  AND sp.predicate_definition LIKE '%fn_rls_filter_by_company_guid%';

DECLARE @n_pols INT; SELECT @n_pols=COUNT(*) FROM #policies_backup;
PRINT 'Policies snapshot: ' + CAST(@n_pols AS VARCHAR);
GO

-- DROP todas las policies que usan la funcion
DECLARE @pol SYSNAME, @sql NVARCHAR(MAX);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT policy_name FROM #policies_backup;
OPEN cur; FETCH NEXT FROM cur INTO @pol;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @sql = N'DROP SECURITY POLICY ' + QUOTENAME(@pol);
    BEGIN TRY EXEC sp_executesql @sql; END TRY BEGIN CATCH PRINT 'ERR drop ' + @pol + ': ' + ERROR_MESSAGE(); END CATCH
    FETCH NEXT FROM cur INTO @pol;
END
CLOSE cur; DEALLOCATE cur;
PRINT 'Policies dropped (temporal)';
GO

-- ALTER FUNCTION con bypass logica
CREATE OR ALTER FUNCTION dbo.fn_rls_filter_by_company_guid (@company_id UNIQUEIDENTIFIER)
RETURNS TABLE WITH SCHEMABINDING AS
RETURN SELECT 1 AS rls_result
WHERE
    -- 1. Bypass para db_owner o rls_admin_bypass role
    IS_ROLEMEMBER('db_owner') = 1
    OR IS_ROLEMEMBER('rls_admin_bypass') = 1
    -- 2. NULL company_id = dato shared, visible para todos
    OR @company_id IS NULL
    -- 3. Match exacto con SESSION_CONTEXT
    OR @company_id = CAST(SESSION_CONTEXT(N'user_company_id_guid') AS UNIQUEIDENTIFIER);
GO

PRINT 'fn_rls_filter_by_company_guid ALTERED con bypass.';
GO

-- RE-CREATE todas las policies
DECLARE @pol SYSNAME, @ts SYSNAME, @tt SYSNAME, @sql NVARCHAR(MAX);
DECLARE @recreated INT = 0, @errs INT = 0;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT policy_name, target_schema, target_table FROM #policies_backup;
OPEN cur; FETCH NEXT FROM cur INTO @pol, @ts, @tt;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @sql = N'CREATE SECURITY POLICY ' + QUOTENAME(@pol) +
               N' ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ' +
               N'ON ' + QUOTENAME(@ts) + '.' + QUOTENAME(@tt) +
               N' WITH (STATE = ON, SCHEMABINDING = ON)';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @recreated = @recreated + 1;
    END TRY
    BEGIN CATCH
        PRINT 'ERR ' + @pol + ': ' + ERROR_MESSAGE();
        SET @errs = @errs + 1;
    END CATCH
    FETCH NEXT FROM cur INTO @pol, @ts, @tt;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Policies re-created: ' + CAST(@recreated AS VARCHAR);
PRINT 'Errors:              ' + CAST(@errs AS VARCHAR);
GO

-- Test post-V304: db_owner debe ver TODAS las filas
DECLARE @cards INT; SELECT @cards = COUNT(*) FROM dome_sec.customer_credit_cards;
PRINT 'cards visible para db_owner: ' + CAST(@cards AS VARCHAR);
GO

-- Verificar
DECLARE @active INT; SELECT @active = COUNT(*) FROM sys.security_policies WHERE is_enabled=1;
PRINT 'RLS policies activas: ' + CAST(@active AS VARCHAR);
GO
