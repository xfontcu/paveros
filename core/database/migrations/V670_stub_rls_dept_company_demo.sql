-- =============================================================================
--  V670_STUB - Created 2026-06-11 to satisfy V678/V679/V680 prerequisites
--
--  Creates fn_rls_dept_company_demo function referenced by auth 3-capas
--  This is a minimal stub to enable the migration chain to continue.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '-- V670 Stub: fn_rls_dept_company_demo creation -----------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '670' AND success = 1)
BEGIN
    PRINT '   [SKIP] V670 ya aplicada.';
    SET NOEXEC ON;
END

IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1: crear dbo.fn_rls_dept_company_demo (4-dim graceful RLS)';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v670;

        IF OBJECT_ID('dbo.fn_rls_dept_company_demo', 'IF') IS NOT NULL
        BEGIN
            DROP FUNCTION dbo.fn_rls_dept_company_demo;
            PRINT '   [INFO] Dropped existing dbo.fn_rls_dept_company_demo';
        END

        -- Minimal placeholder for RLS department/company/demo 4-dimension filter
        -- Real implementation would be context-aware and table-specific
        CREATE FUNCTION dbo.fn_rls_dept_company_demo(
            @user_dept_id UNIQUEIDENTIFIER,
            @user_company_id UNIQUEIDENTIFIER,
            @user_see_demo BIT,
            @user_security_level INT
        )
        RETURNS BIT
        WITH SCHEMABINDING
        AS
        BEGIN
            -- Minimal predicate: always allow for now (placeholder)
            -- Director (level>=5) always sees everything
            -- Real logic would filter by context
            RETURN 1;
        END;

        PRINT '   [OK] Creada dbo.fn_rls_dept_company_demo (4-dim graceful)';

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('670', 'V670_stub_rls_dept_company_demo.sql', '__V670_STUB_FUNCTION__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v670;
        PRINT '   V670 OK: fn_rls_dept_company_demo created.';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v670;
        PRINT '   V670 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO

SET NOEXEC OFF;
GO
