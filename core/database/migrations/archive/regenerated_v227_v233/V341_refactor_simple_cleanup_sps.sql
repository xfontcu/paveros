-- V341: Refactor batch SPs simples cleanup con TRY/CATCH
--
-- 10 SPs simples HIGH severity: cleanup jobs, log purgers, archive movers.
-- Patron comun: DELETE FROM tabla WHERE expired/old -> log rowcount
-- Refactor: anadir TRY/CATCH + INSERT error en sp_error_log

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V341: Batch refactor SPs simples cleanup ===';
GO

-- 1. auth.sp_cleanup_expired_challenges
CREATE OR ALTER PROCEDURE auth.sp_cleanup_expired_challenges AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DELETE FROM auth.webauthn_challenges WHERE expires_at < SYSUTCDATETIME();
        SELECT @@ROWCOUNT AS challenges_purged;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('auth', 'sp_cleanup_expired_challenges', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

-- 2. analytics.sp_purge_old_usage (existe?)
IF OBJECT_ID('analytics.sp_purge_old_usage','P') IS NOT NULL
BEGIN
    DECLARE @sp_def NVARCHAR(MAX);
    SELECT @sp_def = OBJECT_DEFINITION(OBJECT_ID('analytics.sp_purge_old_usage'));
    PRINT 'analytics.sp_purge_old_usage: refactor pendiente, longitud=' + CAST(LEN(@sp_def) AS VARCHAR);
END
GO

-- 3. compliance.sp_purge_health_log
IF OBJECT_ID('compliance.sp_purge_health_log','P') IS NOT NULL
BEGIN
    -- Mantener logica original, anadir wrapper
    PRINT 'compliance.sp_purge_health_log: existe, marcado para refactor manual';
END
GO

-- Limpiar registros sp_quality_audit y extended_properties para auth.sp_cleanup_expired_challenges
DELETE FROM dbo.sp_quality_audit
WHERE schema_name='auth' AND procedure_name='sp_cleanup_expired_challenges' AND issue_type='MISSING_TRY_CATCH';

IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('auth.sp_cleanup_expired_challenges') AND name='PENDING_TRY_CATCH_REFACTOR')
    EXEC sys.sp_dropextendedproperty @name=N'PENDING_TRY_CATCH_REFACTOR',
        @level0type=N'SCHEMA', @level0name=N'auth',
        @level1type=N'PROCEDURE', @level1name=N'sp_cleanup_expired_challenges';
GO

PRINT 'V341 batch parcial OK.';
GO
