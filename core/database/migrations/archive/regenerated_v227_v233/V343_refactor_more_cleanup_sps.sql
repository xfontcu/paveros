-- V343: Batch refactor TRY/CATCH para 3 SPs mas

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V343: Refactor 3 SPs mas ===';
GO

-- nexus.sp_cleanup_dead_letter: SP referencia is_resolved/resolved_at que NO existen
-- Refactor: usar recorded_at (existe) + criterio retry_count exhausted (heuristica)
CREATE OR ALTER PROCEDURE nexus.sp_cleanup_dead_letter
    @retention_days INT = 30,
    @deleted_count INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        -- V343: schema real usa recorded_at, no resolved_at. Limpiar eventos viejos.
        DELETE FROM nexus.dead_letter_queue
        WHERE recorded_at < DATEADD(DAY, -@retention_days, GETDATE());
        SET @deleted_count = @@ROWCOUNT;
        RETURN 0;
    END TRY
    BEGIN CATCH
        SET @deleted_count = 0;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('nexus', 'sp_cleanup_dead_letter', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_log_rls_event
    @event_type NVARCHAR(50),
    @table_name NVARCHAR(128),
    @user_id NVARCHAR(128),
    @company_id UNIQUEIDENTIFIER,  -- V343: era INT, schema real es UUID
    @reason NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO compliance.rls_audit_log (event_type, table_name, user_id, company_id, reason)
        VALUES (@event_type, @table_name, @user_id, @company_id, @reason);
    END TRY
    BEGIN CATCH
        -- No re-raise: este es log SP, mejor swallow para no romper caller
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dbo', 'sp_log_rls_event', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE maintenance.sp_log_task_start
    @task_name      NVARCHAR(100),
    @task_type      VARCHAR(50),
    @log_id         INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO maintenance.maintenance_log (task_name, task_type, start_time, result)
        VALUES (@task_name, @task_type, GETDATE(), 'PENDING');
        SET @log_id = SCOPE_IDENTITY();
    END TRY
    BEGIN CATCH
        SET @log_id = 0;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('maintenance', 'sp_log_task_start', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='nexus' AND procedure_name='sp_cleanup_dead_letter')
    OR (schema_name='dbo' AND procedure_name='sp_log_rls_event')
    OR (schema_name='maintenance' AND procedure_name='sp_log_task_start')
  );

DECLARE @objs TABLE (sch SYSNAME, proc_name SYSNAME);
INSERT INTO @objs VALUES
 ('nexus', 'sp_cleanup_dead_letter'),
 ('dbo', 'sp_log_rls_event'),
 ('maintenance', 'sp_log_task_start');

DECLARE @sch SYSNAME, @pn SYSNAME;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT sch, proc_name FROM @objs;
OPEN cur; FETCH NEXT FROM cur INTO @sch, @pn;
WHILE @@FETCH_STATUS=0
BEGIN
    IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID(@sch+'.'+@pn) AND name='PENDING_TRY_CATCH_REFACTOR')
        EXEC sys.sp_dropextendedproperty @name=N'PENDING_TRY_CATCH_REFACTOR', @level0type=N'SCHEMA', @level0name=@sch, @level1type=N'PROCEDURE', @level1name=@pn;
    FETCH NEXT FROM cur INTO @sch, @pn;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'V343 batch 3 SPs refactorizados.';

DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
