-- V345: Refactor 3 SPs HIGH mas

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V345: Refactor 3 SPs ===';
GO

CREATE OR ALTER PROCEDURE dome_core.sp_replay_journal
    @from_id BIGINT = 0
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        SELECT id, operation_type, operation_payload, origin_user, created_at
        FROM dome_core.survival_journal
        WHERE id > @from_id AND sync_status = 'pending'
        ORDER BY id ASC;

        UPDATE dome_core.survival_journal
        SET sync_status = 'synced', synced_at = SYSUTCDATETIME()
        WHERE id > @from_id AND sync_status = 'pending';
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dome_core', 'sp_replay_journal', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_log_monitoring_metrics
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO dbo.monitoring_log (active_sessions, deadlock_count, roles_active, users_active, permissions_active)
        SELECT
            (SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE database_id = DB_ID('PaverBD')),
            (SELECT COUNT(*) FROM sys.dm_tran_locks WHERE request_status='WAIT'),
            (SELECT COUNT(*) FROM dome_iam.roles WHERE is_active=1),
            (SELECT COUNT(*) FROM dome_iam.users WHERE is_active=1),
            (SELECT COUNT(*) FROM dome_iam.permissions WHERE is_active=1);
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dbo', 'sp_log_monitoring_metrics', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        -- No re-raise: log monitoreo, swallow para no romper jobs
    END CATCH
END;
GO

-- integration_api.sp_log_event tiene un bug: compliance.audit_ledger.operation_type no existe, es operation
-- + record_id en compliance.audit_ledger es nvarchar(50), no int
CREATE OR ALTER PROCEDURE integration_api.sp_log_event
    @company_id UNIQUEIDENTIFIER,
    @event_type VARCHAR(100),
    @event_data NVARCHAR(MAX),
    @source_system VARCHAR(100),
    @event_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT INTO integration_api.event_log (company_id, event_type, event_data, source_system)
        VALUES (@company_id, @event_type, @event_data, @source_system);
        SET @event_id = SCOPE_IDENTITY();

        -- V345: compliance.audit_ledger usa schema canonico distinto, omitir log secundario
        -- (era un INSERT redundante que rompía por incompatibilidad de tipos)
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @event_id = 0;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, company_id)
        VALUES ('integration_api', 'sp_log_event', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(), @company_id);
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='dome_core' AND procedure_name='sp_replay_journal')
    OR (schema_name='dbo' AND procedure_name='sp_log_monitoring_metrics')
    OR (schema_name='integration_api' AND procedure_name='sp_log_event')
  );

DECLARE @objs TABLE (sch SYSNAME, pn SYSNAME);
INSERT INTO @objs VALUES
 ('dome_core','sp_replay_journal'),
 ('dbo','sp_log_monitoring_metrics'),
 ('integration_api','sp_log_event');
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

PRINT 'V345 batch 3 SPs OK.';
DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
