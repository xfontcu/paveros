-- =============================================================================
-- V489 — trg_protect_critical_tables (DDL trigger DATABASE-level)
-- =============================================================================
-- Director 2026-05-26: incidente V458 (Sonnet dropeó trigger/policy de chr/gct)
-- ocurrió porque no había protección DDL contra DROP/ALTER de tablas críticas.
-- V489 recrea la barrera: cualquier DROP_TABLE o ALTER_TABLE contra whitelist
-- crítica → ROLLBACK + log audit.
--
-- Whitelist tablas críticas P0:
--   • audit.audit_ledger, dbo.audit_ledger, maintenance.audit_ledger
--   • engineering.dies, engineering.die_components
--   • box00_adn.staff, box00_adn.companies
--   • dome_core.system_state, dome_core.cupula_scopes
--   • dome_iam.users, dome_iam.roles
--   • master.spare_part_categories (zero-typing V482)
--   • ai.embeddings, ai.predictive_models
--   • dbo.business_invariants, dbo.invariant_check_results
--   • dbo.migration_history
--
-- Allowlist login para emergencias: 'xfontcuberta@paver.es' (admin Director).
-- Allowlist puede DISABLE trigger explícitamente para mantenimiento.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V489 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- Drop si quedó residual
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name='trg_protect_critical_tables' AND parent_class=0)
    DROP TRIGGER trg_protect_critical_tables ON DATABASE;
GO

CREATE TRIGGER trg_protect_critical_tables
ON DATABASE
FOR DROP_TABLE, ALTER_TABLE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @event_data XML = EVENTDATA();
    DECLARE @schema    NVARCHAR(128) = @event_data.value('(/EVENT_INSTANCE/SchemaName)[1]','NVARCHAR(128)');
    DECLARE @object    NVARCHAR(128) = @event_data.value('(/EVENT_INSTANCE/ObjectName)[1]','NVARCHAR(128)');
    DECLARE @event_type NVARCHAR(50) = @event_data.value('(/EVENT_INSTANCE/EventType)[1]','NVARCHAR(50)');
    DECLARE @login     NVARCHAR(128) = SUSER_SNAME();

    -- Allowlist login Director
    IF @login = 'xfontcuberta@paver.es' OR @login LIKE '%\xfontcuberta%' OR @login = 'PAVER-TEC-6\xfontcuberta'
        RETURN;  -- permitido

    -- Whitelist tablas críticas
    DECLARE @qualified NVARCHAR(260) = LOWER(@schema + N'.' + @object);
    IF @qualified IN (
        N'audit.audit_ledger',          N'dbo.audit_ledger',           N'maintenance.audit_ledger',
        N'engineering.dies',            N'engineering.die_components',
        N'box00_adn.staff',             N'box00_adn.companies',
        N'dome_core.system_state',      N'dome_core.cupula_scopes',
        N'dome_iam.users',              N'dome_iam.roles',
        N'master.spare_part_categories',
        N'ai.embeddings',               N'ai.predictive_models',
        N'dbo.business_invariants',     N'dbo.invariant_check_results',
        N'dbo.migration_history'
    )
    BEGIN
        DECLARE @msg NVARCHAR(500) = N'DDL bloqueado: ' + @event_type + N' sobre ' + @qualified
                                     + N' por login ' + ISNULL(@login,N'?')
                                     + N'. Whitelist V489. Para mantenimiento: DISABLE TRIGGER trg_protect_critical_tables ON DATABASE;';
        RAISERROR(@msg, 16, 1);
        ROLLBACK;
        RETURN;
    END
END;
GO

-- Verificar
IF NOT EXISTS (SELECT 1 FROM sys.triggers WHERE name='trg_protect_critical_tables' AND parent_class=0 AND is_disabled=0)
    THROW 50489, 'V489 fail: trigger no quedó creado/habilitado', 1;

PRINT '  [V489] trg_protect_critical_tables creado y habilitado';

-- Migration history
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('489', 'V489_ddl_protect_critical_tables.sql', '616F47894AC6B27B1A6479AE24959C55346CD036BC6012AE7852BF7B3C1FFDD9', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V489 COMMIT ════';
GO
