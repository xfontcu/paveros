-- ============================================================================
-- V554d — fn_rls_company_and_demo + ALTER predicate existing policies
-- ============================================================================
-- V554b/V554c fallaron: SQL Server permite SOLO 1 FILTER predicate por tabla
-- por operación en una policy. La combinación se hace en UNA función.
--
-- Fix:
--   1. CREATE fn_rls_company_and_demo(@company_id, @is_demo_data) — INLINE
--      SCHEMABINDING. AND lógica: cumple company_id Y (no es demo o ve_demo).
--   2. ALTER SECURITY POLICY existing: ALTER FILTER PREDICATE con nueva función.
--
-- Lección learned (memoria nueva): SQL Server SECURITY POLICY admite N
-- predicates pero solo 1 FILTER por (target_table, operation). Combinar lógica
-- en función única.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

-- ============================================================
-- FASE 1 — fn_rls_company_and_demo SCHEMABOUND INLINE
-- ============================================================
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NULL
BEGIN
    EXEC('
    CREATE FUNCTION dbo.fn_rls_company_and_demo(@company_id UNIQUEIDENTIFIER, @is_demo_data BIT)
    RETURNS TABLE
    WITH SCHEMABINDING
    AS
    RETURN
        SELECT 1 AS allow
        WHERE
            -- Company filter (igual que fn_rls_filter_by_company_guid)
            (@company_id = CONVERT(UNIQUEIDENTIFIER, SESSION_CONTEXT(N''user_company_id_guid''))
             OR SESSION_CONTEXT(N''user_company_id_guid'') IS NULL)
        AND
            -- Demo filter (nuevo)
            (@is_demo_data = 0
             OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''see_demo_data'')) = N''true''
             OR SESSION_CONTEXT(N''see_demo_data'') IS NULL)
    ');
    PRINT '   + dbo.fn_rls_company_and_demo creada';
END
ELSE PRINT '   = dbo.fn_rls_company_and_demo ya existe';
GO

-- ============================================================
-- FASE 2 — ALTER existing policies: cambiar FILTER PREDICATE
-- ============================================================
DECLARE @target_schema SYSNAME, @target_table SYSNAME;
DECLARE @policy_schema SYSNAME, @policy_name SYSNAME;
DECLARE @sql NVARCHAR(MAX);
DECLARE @added INT = 0, @failed INT = 0;
DECLARE @errors TABLE (target NVARCHAR(256), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT
        OBJECT_SCHEMA_NAME(sp.object_id) AS policy_schema,
        sp.name AS policy_name,
        s.name AS target_schema,
        t.name AS target_table
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    JOIN sys.columns c ON c.object_id = t.object_id AND c.name = 'is_demo_data'
    JOIN sys.columns c2 ON c2.object_id = t.object_id AND c2.name = 'company_id'
    JOIN sys.security_predicates spr ON spr.target_object_id = t.object_id AND spr.predicate_type = 0 -- FILTER only
    JOIN sys.security_policies sp ON sp.object_id = spr.object_id
    WHERE t.temporal_type <> 1
      AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
      AND sp.name LIKE 'sp_rls_%'  -- policies existentes V423+
      AND spr.predicate_definition LIKE '%fn_rls_filter_by_company_guid%';  -- usan función vieja

OPEN c;
FETCH NEXT FROM c INTO @policy_schema, @policy_name, @target_schema, @target_table;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRAN tx_alter;

        SET @sql = N'ALTER SECURITY POLICY ' + QUOTENAME(@policy_schema) + N'.' + QUOTENAME(@policy_name) + N'
                    ALTER FILTER PREDICATE dbo.fn_rls_company_and_demo([company_id], [is_demo_data])
                    ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table);
        EXEC sp_executesql @sql;

        COMMIT TRAN tx_alter;
        SET @added = @added + 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO @errors (target, reason)
        VALUES (@target_schema + '.' + @target_table, ERROR_MESSAGE());
        SET @failed = @failed + 1;
    END CATCH;

    FETCH NEXT FROM c INTO @policy_schema, @policy_name, @target_schema, @target_table;
END
CLOSE c;
DEALLOCATE c;

PRINT '═══════════════════════════════════════════';
PRINT '✅ V554d — ALTER FILTER PREDICATE company+demo';
PRINT '   Added:  ' + CAST(@added AS varchar);
PRINT '   Failed: ' + CAST(@failed AS varchar);
PRINT '═══════════════════════════════════════════';

SELECT TOP 10 target + ': ' + LEFT(reason, 200) AS error_audit FROM @errors;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='554.3')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('554.3', 'V554d_combined_predicate_function.sql', '__V554d_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
