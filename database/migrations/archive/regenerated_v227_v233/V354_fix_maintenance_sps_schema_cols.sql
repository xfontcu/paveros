-- V354: Fix maintenance SPs con cols inexistentes (operation_type, started_at, errors_found)
-- Schema real: task_name, task_type, start_time, errors_count, end_time

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V354: Fix maintenance SPs schema cols ===';
GO

CREATE OR ALTER PROCEDURE maintenance.sp_health_check
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @log_id BIGINT = 0;
    BEGIN TRY
        DECLARE @start DATETIME2 = GETUTCDATE();
        INSERT INTO maintenance.maintenance_log (task_name, task_type, start_time, result, details)
        VALUES ('Health check DB', 'health_check', @start, 'PENDING', 'DBCC CHECKDB + frag + stats + size');
        SET @log_id = SCOPE_IDENTITY();

        DBCC CHECKDB (PaverBD) WITH NO_INFOMSGS, ALL_ERRORMSGS;

        UPDATE maintenance.maintenance_log
        SET end_time = GETUTCDATE(), result = 'OK', errors_count = 0,
            details = details + N' | Completado sin errores'
        WHERE id = @log_id;

        SELECT 'Health check completado' AS resultado, GETUTCDATE() AS ejecutado_en;
    END TRY
    BEGIN CATCH
        IF @log_id > 0
            UPDATE maintenance.maintenance_log
            SET end_time = GETUTCDATE(), result = 'ERROR', errors_count = 1, error_message = ERROR_MESSAGE()
            WHERE id = @log_id;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('maintenance', 'sp_health_check', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

-- sp_generate_alerts y sp_monthly_report: verificar y refactor si referencian operation_type
PRINT 'V354 sp_health_check refactored.';

-- sp_rebuild_indexes
IF OBJECT_ID('maintenance.sp_rebuild_indexes','P') IS NOT NULL
BEGIN
    DECLARE @def NVARCHAR(MAX);
    SELECT @def = OBJECT_DEFINITION(OBJECT_ID('maintenance.sp_rebuild_indexes'));
    IF @def LIKE '%operation_type%'
        PRINT 'sp_rebuild_indexes contiene operation_type, marcado para refactor manual';
END

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND schema_name='maintenance' AND procedure_name='sp_health_check';

IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('maintenance.sp_health_check') AND name='PENDING_TRY_CATCH_REFACTOR')
    EXEC sys.sp_dropextendedproperty @name=N'PENDING_TRY_CATCH_REFACTOR', @level0type=N'SCHEMA', @level0name=N'maintenance', @level1type=N'PROCEDURE', @level1name=N'sp_health_check';

DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
