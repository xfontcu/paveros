-- V347: Refactor 3 SPs HIGH mas

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V347: Refactor 3 SPs ===';
GO

CREATE OR ALTER PROCEDURE dome_iam.sp_purge_expired_profiles
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @deleted INT = 0;
    BEGIN TRY
        DELETE FROM dome_iam.behavioral_profiles
        WHERE retention_expires_at < SYSUTCDATETIME();
        SET @deleted = @@ROWCOUNT;

        IF @deleted > 0
        BEGIN
            INSERT INTO dome_legal.audit_trail (event_category, event_type, actor_name, action_detail)
            VALUES ('GDPR', 'PROFILE_PURGE', 'SYSTEM',
                    'Purgados ' + CAST(@deleted AS VARCHAR) + ' perfiles expirados (GDPR retention)');
        END

        PRINT 'GDPR purge: ' + CAST(@deleted AS VARCHAR) + ' perfiles eliminados';
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dome_iam', 'sp_purge_expired_profiles', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dome_core.sp_request_quorum
    @operation_type VARCHAR(50),
    @payload NVARCHAR(MAX) = NULL,
    @requested_by UNIQUEIDENTIFIER,
    @expiry_hours INT = 24,
    @request_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        SET @request_id = NEWID();
        INSERT INTO dome_core.quorum_requests (id, operation_type, operation_payload, requested_by, expires_at)
        VALUES (@request_id, @operation_type, @payload, @requested_by,
                DATEADD(HOUR, @expiry_hours, SYSDATETIME()));
        PRINT '  Quorum request created: ' + CAST(@request_id AS VARCHAR(36));
    END TRY
    BEGIN CATCH
        SET @request_id = NULL;
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('dome_core', 'sp_request_quorum', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_set_context
    @company_id UNIQUEIDENTIFIER,
    @user_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        EXEC sp_set_session_context N'company_id', @company_id;
        EXEC sp_set_session_context N'user_id', @user_id;
        EXEC sp_set_session_context N'user_company_id_guid', @company_id;  -- V347: agregado para compatibilidad RLS V304

        INSERT INTO audit.audit_ledger
            (entity_type, entity_id, action, changed_by, timestamp, details, company_id, is_active)
        VALUES ('SESSION_CONTEXT', @user_id, 'INITIALIZE', @user_id, GETUTCDATE(),
                'RLS context initialized for company: ' + CAST(@company_id AS VARCHAR(36)),
                @company_id, 1);
    END TRY
    BEGIN CATCH
        -- No re-raise: setear context es critico, fallar = logout forzado, mejor log y seguir
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, company_id)
        VALUES ('dbo', 'sp_set_context', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(), @company_id);
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit
WHERE issue_type='MISSING_TRY_CATCH'
  AND (
    (schema_name='dome_iam' AND procedure_name='sp_purge_expired_profiles')
    OR (schema_name='dome_core' AND procedure_name='sp_request_quorum')
    OR (schema_name='dbo' AND procedure_name='sp_set_context')
  );

DECLARE @objs TABLE (sch SYSNAME, pn SYSNAME);
INSERT INTO @objs VALUES
 ('dome_iam','sp_purge_expired_profiles'),
 ('dome_core','sp_request_quorum'),
 ('dbo','sp_set_context');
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

PRINT 'V347 batch 3 SPs OK.';
DECLARE @hi INT; SELECT @hi = COUNT(*) FROM dbo.sp_quality_audit WHERE severity='HIGH' AND issue_type='MISSING_TRY_CATCH';
PRINT 'SPs HIGH pending: ' + CAST(@hi AS VARCHAR);
GO
