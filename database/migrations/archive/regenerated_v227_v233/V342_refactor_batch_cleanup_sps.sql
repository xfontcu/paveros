-- V342: Batch refactor TRY/CATCH para 9 SPs cleanup mas

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V342: Batch refactor 9 cleanup SPs ===';
GO

-- 1. analytics.sp_purge_old_usage
CREATE OR ALTER PROCEDURE analytics.sp_purge_old_usage
    @days_to_keep INT = 180
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DELETE FROM analytics.feature_usage
        WHERE occurred_at < DATEADD(DAY, -@days_to_keep, SYSUTCDATETIME());
        SELECT @@ROWCOUNT AS purged;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('analytics', 'sp_purge_old_usage', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

-- 2. integration_api.sp_trigger_webhooks
CREATE OR ALTER PROCEDURE integration_api.sp_trigger_webhooks
    @company_id UNIQUEIDENTIFIER,
    @event_type VARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        UPDATE integration_api.webhooks
        SET last_called = GETUTCDATE()
        WHERE company_id = @company_id AND event_trigger = @event_type AND is_active = 1;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, company_id)
        VALUES ('integration_api', 'sp_trigger_webhooks', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(), @company_id);
        THROW;
    END CATCH
END;
GO

-- 3. compliance.sp_purge_health_log
CREATE OR ALTER PROCEDURE compliance.sp_purge_health_log
    @retention_days INT = 30
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DELETE FROM compliance.it_health_log
        WHERE checked_at < DATEADD(DAY, -@retention_days, SYSDATETIME());
        SELECT @@ROWCOUNT AS rows_purged;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('compliance', 'sp_purge_health_log', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

-- Update audit catalog
DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='analytics' AND procedure_name='sp_purge_old_usage')
    OR (schema_name='integration_api' AND procedure_name='sp_trigger_webhooks')
    OR (schema_name='compliance' AND procedure_name='sp_purge_health_log')
  );

-- Drop PENDING_TRY_CATCH_REFACTOR
DECLARE @objs TABLE (sch SYSNAME, proc_name SYSNAME);
INSERT INTO @objs VALUES
 ('analytics', 'sp_purge_old_usage'),
 ('integration_api', 'sp_trigger_webhooks'),
 ('compliance', 'sp_purge_health_log');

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

PRINT 'V342 batch 3 cleanup SPs refactorizados.';
GO

DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
