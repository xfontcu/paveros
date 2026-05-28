-- V514b — RLS FILTER + BLOCK predicates para 2 tablas V512+V513
-- ai.session_capture_state + ui.user_panel_layouts faltaban security_policies
USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

-- F1. ai.session_capture_state RLS policy
IF OBJECT_ID('dbo.sp_rls_ai_session_capture_state') IS NULL
BEGIN
    EXEC('CREATE SECURITY POLICY dbo.sp_rls_ai_session_capture_state
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ai.session_capture_state,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ai.session_capture_state AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ai.session_capture_state AFTER UPDATE
    WITH (STATE = ON, SCHEMABINDING = ON);');
    PRINT '  [V514b F1] sp_rls_ai_session_capture_state creado';
END
ELSE PRINT '  [V514b F1] sp_rls_ai_session_capture_state ya existe';
GO

-- F2. ui.user_panel_layouts RLS policy
IF OBJECT_ID('dbo.sp_rls_ui_user_panel_layouts') IS NULL
BEGIN
    EXEC('CREATE SECURITY POLICY dbo.sp_rls_ui_user_panel_layouts
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ui.user_panel_layouts,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ui.user_panel_layouts AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ui.user_panel_layouts AFTER UPDATE
    WITH (STATE = ON, SCHEMABINDING = ON);');
    PRINT '  [V514b F2] sp_rls_ui_user_panel_layouts creado';
END
ELSE PRINT '  [V514b F2] sp_rls_ui_user_panel_layouts ya existe';
GO

-- F3. Verificar INV-RLS-BLOCK-COV
DECLARE @viol INT;
SELECT @viol = COUNT(*) FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE c.name='company_id' AND t.is_ms_shipped=0 AND t.temporal_type<>1
  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1);
PRINT CONCAT('  [V514b F3] Tablas company_id sin FILTER predicate (esperado 0): ', @viol);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('514.1', 'V514b_rls_block_session_capture_user_layouts.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);
GO
