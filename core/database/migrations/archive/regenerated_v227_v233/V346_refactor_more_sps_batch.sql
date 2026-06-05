-- V346: Refactor 2 SPs mas TRY/CATCH

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V346: Refactor 2 SPs ===';
GO

CREATE OR ALTER PROCEDURE maintenance.sp_approve_work_order_drawing
    @work_order_id UNIQUEIDENTIFIER,
    @approved_by UNIQUEIDENTIFIER,
    @drawing_date DATETIME2 = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        IF @drawing_date IS NULL SET @drawing_date = GETUTCDATE();

        UPDATE maintenance.work_orders
        SET approved_drawing = 1,
            approved_drawing_date = @drawing_date,
            approved_by = @approved_by
        WHERE id = @work_order_id;

        IF @@ROWCOUNT = 0
            THROW 51010, 'Work order not found', 1;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json)
        VALUES ('maintenance', 'sp_approve_work_order_drawing', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(),
                CONCAT(N'{"work_order_id":"', CAST(@work_order_id AS NVARCHAR(36)), N'"}'));
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE maintenance.sp_update_statistics
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @log_id BIGINT = 0;
    BEGIN TRY
        DECLARE @start DATETIME2 = GETUTCDATE();
        -- V346: schema real usa task_name/task_type/start_time
        INSERT INTO maintenance.maintenance_log (task_name, task_type, start_time, result, details)
        VALUES ('Update statistics', 'statistics', @start, 'PENDING', 'Full database sp_updatestats');
        SET @log_id = SCOPE_IDENTITY();

        EXEC sp_updatestats;

        UPDATE maintenance.maintenance_log
        SET end_time = GETUTCDATE(),
            result = 'OK',
            details = details + N' | Completado sin errores'
        WHERE id = @log_id;

        SELECT 'Estadisticas actualizadas' AS resultado, GETUTCDATE() AS ejecutado_en;
    END TRY
    BEGIN CATCH
        IF @log_id > 0
            UPDATE maintenance.maintenance_log
            SET end_time = GETUTCDATE(), result = 'ERROR', error_message = ERROR_MESSAGE()
            WHERE id = @log_id;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('maintenance', 'sp_update_statistics', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='maintenance' AND procedure_name='sp_approve_work_order_drawing')
    OR (schema_name='maintenance' AND procedure_name='sp_update_statistics')
  );

DECLARE @objs TABLE (sch SYSNAME, pn SYSNAME);
INSERT INTO @objs VALUES
 ('maintenance','sp_approve_work_order_drawing'),
 ('maintenance','sp_update_statistics');
DECLARE @sch SYSNAME, @pn SYSNAME;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, pn FROM @objs;
OPEN cur; FETCH NEXT FROM cur INTO @sch, @pn;
WHILE @@FETCH_STATUS=0
BEGIN
    IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID(@sch+'.'+@pn) AND name='PENDING_TRY_CATCH_REFACTOR')
        EXEC sys.sp_dropextendedproperty @name=N'PENDING_TRY_CATCH_REFACTOR', @level0type=N'SCHEMA', @level0name=@sch, @level1type=N'PROCEDURE', @level1name=@pn;
    FETCH NEXT FROM cur INTO @sch, @pn;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V346 batch 2 SPs OK.';
DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
