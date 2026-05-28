-- ============================================================================
-- V554b — Hotfix: ADD FILTER PREDICATE demo a security_policies existentes
-- ============================================================================
-- V554 falló en 243 tablas porque ya tienen `sp_rls_<schema>_<table>` activa.
-- SQL Server no permite 2 policies con FILTER PREDICATE sobre la misma tabla.
--
-- Fix: ALTER SECURITY POLICY existente añadiendo el predicate adicional.
-- Una policy puede tener N predicates — el filtro final es AND lógico.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

DECLARE @policy_schema SYSNAME, @policy_name SYSNAME, @target_schema SYSNAME, @target_table SYSNAME;
DECLARE @sql NVARCHAR(MAX);
DECLARE @added INT = 0, @skipped INT = 0, @failed INT = 0;
DECLARE @errors TABLE (target NVARCHAR(256), reason NVARCHAR(MAX));

-- Tablas con is_demo_data SIN policy demo, PERO con otra policy RLS existente
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        OBJECT_SCHEMA_NAME(sp.object_id) AS policy_schema,
        sp.name AS policy_name,
        s.name AS target_schema,
        t.name AS target_table
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    JOIN sys.columns c ON c.object_id = t.object_id AND c.name = 'is_demo_data'
    JOIN sys.security_predicates spr ON spr.target_object_id = t.object_id
    JOIN sys.security_policies sp ON sp.object_id = spr.object_id
    WHERE t.temporal_type <> 1
      AND s.name NOT IN ('sys', 'INFORMATION_SCHEMA')
      AND sp.name NOT LIKE 'sp_demo_%'  -- excluir policies V554 ya creadas
      AND NOT EXISTS (
          SELECT 1 FROM sys.security_predicates spr2
          WHERE spr2.target_object_id = t.object_id
            AND spr2.predicate_definition LIKE '%is_demo_data%'
      );

OPEN c;
FETCH NEXT FROM c INTO @policy_schema, @policy_name, @target_schema, @target_table;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRAN tx_alter_policy;

        SET @sql = N'ALTER SECURITY POLICY ' + QUOTENAME(@policy_schema) + N'.' + QUOTENAME(@policy_name) + N'
                    ADD FILTER PREDICATE dbo.fn_demo_filter([is_demo_data])
                    ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table);
        EXEC sp_executesql @sql;

        COMMIT TRAN tx_alter_policy;
        SET @added = @added + 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO @errors (target, reason)
        VALUES (@target_schema + '.' + @target_table + ' (policy=' + @policy_name + ')', ERROR_MESSAGE());
        SET @failed = @failed + 1;
    END CATCH;

    FETCH NEXT FROM c INTO @policy_schema, @policy_name, @target_schema, @target_table;
END
CLOSE c;
DEALLOCATE c;

PRINT '═══════════════════════════════════════════';
PRINT '✅ V554b — ADD FILTER PREDICATE demo a policies existentes';
PRINT '   Added:  ' + CAST(@added AS varchar);
PRINT '   Failed: ' + CAST(@failed AS varchar);
PRINT '═══════════════════════════════════════════';

SELECT TOP 10 target + ': ' + LEFT(reason, 200) AS error_audit FROM @errors;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='554.1')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('554.1', 'V554b_add_demo_filter_to_existing_policies.sql', '__V554b_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
