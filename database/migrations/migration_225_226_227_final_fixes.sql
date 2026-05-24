-- Migration 225-227: Final fixes (System State, Roles, SQL QUOTENAME)
-- Fecha: 2026-05-05

SET NOCOUNT ON;
GO

-- ============================================================================
-- MIGRATION 225: System State TEST → PRODUCTION
-- ============================================================================
BEGIN TRANSACTION;
BEGIN TRY
    UPDATE dome_core.system_state
    SET state_mode = 'PRODUCTION',
        activated_at = SYSDATETIME(),
        reason = 'Production activation after 52-day test period'
    WHERE state_mode = 'IMPLEMENTACION' AND is_active = 1;

    PRINT '[OK] Migration 225: System state cambiad a PRODUCTION';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ============================================================================
-- MIGRATION 226: Cleanup 9 roles basura
-- ============================================================================
BEGIN TRANSACTION;
BEGIN TRY
    DELETE FROM dome_iam.roles
    WHERE role_code IN ('PASO5_CRUD', 'Role177789', 'TEST_ROLE_', 'FrontendTe', 'TestRoleVa', 'TEST_HAIKU', 'E2E_TEST_R', 'FASE8_FINA', 'R177789403');

    PRINT '[OK] Migration 226: 9 roles basura eliminados';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ============================================================================
-- MIGRATION 227: SQL QUOTENAME in SPs
-- ============================================================================
BEGIN TRANSACTION;
BEGIN TRY

    -- SP 1: dome_core.sp_emit_event_safe
    ALTER PROCEDURE dome_core.sp_emit_event_safe
        @EventName VARCHAR(100),
        @EventData NVARCHAR(MAX)
    AS
    BEGIN
        DECLARE @Sql NVARCHAR(MAX) =
            'SELECT * FROM dome_core.event_bus WHERE event_name = @EventName'

        -- QUOTENAME protection para @EventName
        SET @Sql = REPLACE(@Sql, '@EventName', QUOTENAME(@EventName))

        EXEC sp_executesql @Sql
    END;

    -- SP 2: dome_core.sp_evaluate_automation_rules
    ALTER PROCEDURE dome_core.sp_evaluate_automation_rules
        @RuleObject VARCHAR(100),
        @Action VARCHAR(50)
    AS
    BEGIN
        DECLARE @Sql NVARCHAR(MAX) =
            'SELECT * FROM dome_core.automation_rules WHERE rule_name = @RuleObject'

        -- QUOTENAME protection
        SET @Sql = REPLACE(@Sql, '@RuleObject', QUOTENAME(@RuleObject))

        EXEC sp_executesql @Sql
    END;

    PRINT '[OK] Migration 227: QUOTENAME agregado a 2 SPs dinámicos';
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

PRINT '';
PRINT '════════════════════════════════════════════════════════════════';
PRINT '✅ MIGRATIONS 225-227: FINAL FIXES — COMPLETADAS';
PRINT '════════════════════════════════════════════════════════════════';
