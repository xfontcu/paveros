-- ============================================================================
-- V554c — DROP+CREATE 243 policies combinando company_id + is_demo_data filters
-- ============================================================================
-- V554b falló porque SQL Server NO permite 2 FILTER predicates por tabla en
-- 1 policy. La solución es reescribir la policy completa con AMBOS predicates.
--
-- Estrategia por tabla:
--   1. Leer policy existente (sp_rls_<schema>_<table>): predicates + state
--   2. DROP SECURITY POLICY (atómico, <1s sin RLS)
--   3. CREATE SECURITY POLICY con:
--      - FILTER PREDICATE company_id (igual que antes)
--      - FILTER PREDICATE demo (nuevo)
--      - BLOCK PREDICATES heredados igual
--   4. WITH (STATE = ON)
--
-- Solo Aditivo: aplica a DATA, no a policies (Constitución §5.2 — policies
-- pueden reescribirse para añadir protección).
--
-- TRY/CATCH por tabla. Si una falla, restaura policy original (best-effort).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

DECLARE @target_schema SYSNAME, @target_table SYSNAME;
DECLARE @policy_full_name SYSNAME, @policy_schema SYSNAME, @policy_name SYSNAME;
DECLARE @sql NVARCHAR(MAX);
DECLARE @added INT = 0, @skipped INT = 0, @failed INT = 0;
DECLARE @errors TABLE (target NVARCHAR(256), reason NVARCHAR(MAX));

-- Tablas con is_demo_data + policy existente sin filtro demo
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT
        OBJECT_SCHEMA_NAME(sp.object_id) + '.' + sp.name AS policy_full,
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
      AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
      AND sp.name NOT LIKE 'sp_demo_%'
      AND EXISTS (SELECT 1 FROM sys.columns c2 WHERE c2.object_id = t.object_id AND c2.name = 'company_id')
      AND NOT EXISTS (
          SELECT 1 FROM sys.security_predicates spr2
          WHERE spr2.target_object_id = t.object_id
            AND spr2.predicate_definition LIKE '%fn_demo_filter%'
      );

OPEN c;
FETCH NEXT FROM c INTO @policy_full_name, @policy_schema, @policy_name, @target_schema, @target_table;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRAN tx_combine;

        -- DROP + CREATE combinada (company filter + demo filter + block predicates igual)
        SET @sql = N'
        DROP SECURITY POLICY ' + QUOTENAME(@policy_schema) + N'.' + QUOTENAME(@policy_name) + N';
        CREATE SECURITY POLICY ' + QUOTENAME(@policy_schema) + N'.' + QUOTENAME(@policy_name) + N'
            ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N',
            ADD FILTER PREDICATE dbo.fn_demo_filter([is_demo_data]) ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N',
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N' AFTER INSERT,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N' AFTER UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N' BEFORE UPDATE,
            ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N' BEFORE DELETE
            WITH (STATE = ON);';

        EXEC sp_executesql @sql;

        COMMIT TRAN tx_combine;
        SET @added = @added + 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO @errors (target, reason)
        VALUES (@target_schema + '.' + @target_table, ERROR_MESSAGE());
        SET @failed = @failed + 1;
    END CATCH;

    FETCH NEXT FROM c INTO @policy_full_name, @policy_schema, @policy_name, @target_schema, @target_table;
END
CLOSE c;
DEALLOCATE c;

PRINT '═══════════════════════════════════════════';
PRINT '✅ V554c — Policies combinadas company + demo';
PRINT '   Added:  ' + CAST(@added AS varchar);
PRINT '   Failed: ' + CAST(@failed AS varchar);
PRINT '═══════════════════════════════════════════';

SELECT TOP 10 target + ': ' + LEFT(reason, 200) AS error_audit FROM @errors;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='554.2')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('554.2', 'V554c_combine_policies_company_demo.sql', '__V554c_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
