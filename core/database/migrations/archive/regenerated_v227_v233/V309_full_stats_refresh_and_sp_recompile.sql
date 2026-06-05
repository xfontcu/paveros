-- V309: Full stats refresh + recompile SPs frecuentes
--
-- Tras V307 (rebuild indices fragmentados) + V308 (drop legacy):
--   - Stats user tables: refresh ALL con FULLSCAN
--   - SPs hot (sp_document_column, sp_assert_*): mark for recompile

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V309: Stats refresh + SP recompile ===';
PRINT 'Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO

-- 1. UPDATE STATISTICS ALL user tables que no se actualizaron en V307
DECLARE @sch SYSNAME, @tbl SYSNAME, @sql NVARCHAR(MAX);
DECLARE @updated INT = 0, @errs INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name
    FROM sys.tables t JOIN sys.schemas s ON t.schema_id=s.schema_id
    WHERE t.is_ms_shipped=0
      AND t.name NOT IN ('audit_ledger','biometric_audit_log','dies','products','staff','companies',
                         'work_orders','manufacturing_orders','production_orders','invoices',
                         'non_conformances','empleados')  -- ya en V307
    ORDER BY s.name, t.name;

OPEN cur; FETCH NEXT FROM cur INTO @sch, @tbl;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @sql = N'UPDATE STATISTICS ' + QUOTENAME(@sch) + '.' + QUOTENAME(@tbl) + N' WITH SAMPLE 50 PERCENT';
    BEGIN TRY
        EXEC sp_executesql @sql;
        SET @updated = @updated + 1;
    END TRY
    BEGIN CATCH SET @errs = @errs + 1; END CATCH
    FETCH NEXT FROM cur INTO @sch, @tbl;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Tablas con stats refrescados: ' + CAST(@updated AS VARCHAR);
PRINT 'Errores: ' + CAST(@errs AS VARCHAR);
GO

-- 2. Marcar SPs hot para recompile en siguiente ejecucion
PRINT '--- SP recompile ---';
EXEC sp_recompile 'dbo.sp_document_column';
EXEC sp_recompile 'dbo.sp_assert_documentation_100';
EXEC sp_recompile 'dbo.sp_assert_integrity_full';
EXEC sp_recompile 'dbo.sp_pii_encrypt';
EXEC sp_recompile 'dbo.sp_pii_decrypt';
PRINT 'Marcado 5 SPs hot para recompile.';
GO

-- 3. Recompile vistas dashboard
EXEC sp_refreshview 'dbo.v_data_dictionary';
EXEC sp_refreshview 'dbo.v_db_health_dashboard';
EXEC sp_refreshview 'dbo.v_security_compliance_summary';
EXEC sp_refreshview 'dbo.v_pii_compliance_summary';
PRINT 'Vistas refrescadas.';
GO

PRINT 'Fin: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO
