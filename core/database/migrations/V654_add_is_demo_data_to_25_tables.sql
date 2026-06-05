-- V654 — Añadir is_demo_data a 25 tablas con company_id post-V579 que faltan
-- Director "todo al 100%": cerrar INV-ADR005-COVERAGE definitivamente
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V654 START ========';
GO

DECLARE @t_name SYSNAME, @s_name SYSNAME, @sql NVARCHAR(MAX), @cnt INT = 0;
DECLARE table_cursor CURSOR FAST_FORWARD FOR
    SELECT s.name AS schema_name, t.name AS table_name
      FROM sys.tables t
      JOIN sys.schemas s ON s.schema_id = t.schema_id
      JOIN sys.columns ccompany ON ccompany.object_id = t.object_id AND ccompany.name = 'company_id'
     WHERE t.temporal_type <> 1
       AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
       AND t.name NOT LIKE 'zt_%'
       AND t.create_date >= CONVERT(datetime2, '2026-05-19', 121)
       AND NOT EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = 'is_demo_data')
     ORDER BY s.name, t.name;

OPEN table_cursor;
FETCH NEXT FROM table_cursor INTO @s_name, @t_name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'ALTER TABLE [' + @s_name + N'].[' + @t_name + N'] ADD is_demo_data BIT NOT NULL CONSTRAINT DF_'
             + REPLACE(@t_name, '_', '') + N'_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session())';
    BEGIN TRY
        EXEC sp_executesql @sql;
        PRINT '  [+is_demo_data] ' + @s_name + '.' + @t_name;
        SET @cnt = @cnt + 1;
    END TRY
    BEGIN CATCH
        PRINT '  [SKIP-ERROR] ' + @s_name + '.' + @t_name + ': ' + ERROR_MESSAGE();
    END CATCH
    FETCH NEXT FROM table_cursor INTO @s_name, @t_name;
END
CLOSE table_cursor;
DEALLOCATE table_cursor;
PRINT '  Total tablas con is_demo_data añadida: ' + CAST(@cnt AS VARCHAR(10));
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='654')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('654', 'V654_add_is_demo_data_to_25_tables.sql', '__V654_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V654 DONE ========';
GO
