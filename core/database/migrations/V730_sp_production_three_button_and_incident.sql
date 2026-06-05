-- =============================================================================
--  V730 - SPs canonicos production.sp_create_three_button_session +
--         production.sp_create_incident_quick_report
--         Pilar 4 DRY Ownership P0 - endpoint 5/5
--
--  Problema: lifecycle.py POST /lifecycle/three-buttons/start hace INSERT
--  directo en production.three_button_sessions y
--  POST /lifecycle/three-buttons/incident hace INSERT en
--  production.incident_quick_report.
--  Schema production es dueno de ambas tablas.
--
--  Solucion: crear 2 SPs en schema production que encapsulan los INSERTs.
--  lifecycle.py los llamara via EXEC en lugar de INSERT directo.
--
--  Columnas reales production.three_button_sessions (verificadas sqlcmd):
--    id, operator_id, machine_id, die_id, manufacturing_order_id,
--    phase_id, department_id, started_at, ended_at, duration_min,
--    incident_count, stop_time_min, parts_at_start, parts_at_end,
--    parts_produced, status, session_type, created_at, company_id,
--    created_by, modified_at, modified_by, is_demo_data
--
--  Columnas reales production.incident_quick_report (verificadas sqlcmd):
--    id, report_code, report_seq, machine_id, die_id,
--    manufacturing_order_id, operator_id, shift_id, incident_category,
--    severity, description, machine_stopped, stop_start_at, stop_end_at,
--    stop_duration_min, status, resolved_by, resolution, resolved_at,
--    escalated, escalated_to, created_at, company_id, created_by,
--    modified_at, modified_by, is_demo_data
--
--  Pitfalls T-SQL aplicados (feedback_sql_server_redaccion_scripts_pitfalls):
--    - sp_executesql N'...' en UNA SOLA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN por defecto
--    - ASCII puro
--
--  Author: Sonnet (Pilar 4 DRY Ownership sprint 2026-06-04)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V730 production three-button SPs (Pilar 4 DRY Ownership) ------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '730' AND success = 1)
BEGIN
    PRINT '   [SKIP] V730 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE PROCEDURE production.sp_create_three_button_session';
    PRINT '      2) CREATE PROCEDURE production.sp_create_incident_quick_report';
    PRINT '      3) Smoke test ambos SPs';
    PRINT '      4) Registrar V730 en migration_history';
    PRINT '   SP 1 - production.sp_create_three_button_session:';
    PRINT '      @company_id INT, @operator_id UNIQUEIDENTIFIER,';
    PRINT '      @machine_id UNIQUEIDENTIFIER NULL, @die_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @manufacturing_order_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @session_type NVARCHAR(50) NULL, @created_by NVARCHAR(128) NULL,';
    PRINT '      @new_id UNIQUEIDENTIFIER OUTPUT';
    PRINT '   SP 2 - production.sp_create_incident_quick_report:';
    PRINT '      @company_id INT, @operator_id UNIQUEIDENTIFIER,';
    PRINT '      @incident_category NVARCHAR(100) NULL, @severity NVARCHAR(20) NULL,';
    PRINT '      @description NVARCHAR(MAX) NULL, @machine_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @die_id UNIQUEIDENTIFIER NULL, @manufacturing_order_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @machine_stopped BIT NULL, @created_by NVARCHAR(128) NULL,';
    PRINT '      @new_id UNIQUEIDENTIFIER OUTPUT';
END
ELSE
BEGIN
    BEGIN TRY
        -- 1) CREATE PROCEDURE production.sp_create_three_button_session
        IF OBJECT_ID('production.sp_create_three_button_session', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE production.sp_create_three_button_session';
        EXEC sp_executesql N'CREATE PROCEDURE production.sp_create_three_button_session @company_id INT = NULL, @operator_id UNIQUEIDENTIFIER = NULL, @machine_id UNIQUEIDENTIFIER = NULL, @die_id UNIQUEIDENTIFIER = NULL, @manufacturing_order_id UNIQUEIDENTIFIER = NULL, @session_type NVARCHAR(50) = NULL, @created_by NVARCHAR(128) = NULL, @new_id UNIQUEIDENTIFIER = NULL OUTPUT AS BEGIN SET NOCOUNT ON; DECLARE @tmp TABLE (id UNIQUEIDENTIFIER); INSERT INTO production.three_button_sessions (id, company_id, operator_id, machine_id, die_id, manufacturing_order_id, session_type, status, created_by) OUTPUT INSERTED.id INTO @tmp VALUES (NEWID(), @company_id, @operator_id, @machine_id, @die_id, @manufacturing_order_id, ISNULL(@session_type, N''produccion''), N''active'', @created_by); SELECT @new_id = id FROM @tmp; END';
        PRINT '   [OK] CREATE PROCEDURE production.sp_create_three_button_session';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V730 Pilar4 DRY Ownership: SP canonico para INSERT en production.three_button_sessions. Encapsula escritura para que lifecycle.py no haga INSERT cross-schema directo.', @level0type = N'SCHEMA', @level0name = N'production', @level1type = N'PROCEDURE', @level1name = N'sp_create_three_button_session';

        -- 2) CREATE PROCEDURE production.sp_create_incident_quick_report
        IF OBJECT_ID('production.sp_create_incident_quick_report', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE production.sp_create_incident_quick_report';
        EXEC sp_executesql N'CREATE PROCEDURE production.sp_create_incident_quick_report @company_id INT = NULL, @operator_id UNIQUEIDENTIFIER = NULL, @incident_category NVARCHAR(100) = NULL, @severity NVARCHAR(20) = NULL, @description NVARCHAR(MAX) = NULL, @machine_id UNIQUEIDENTIFIER = NULL, @die_id UNIQUEIDENTIFIER = NULL, @manufacturing_order_id UNIQUEIDENTIFIER = NULL, @machine_stopped BIT = 0, @created_by NVARCHAR(128) = NULL, @new_id UNIQUEIDENTIFIER = NULL OUTPUT AS BEGIN SET NOCOUNT ON; DECLARE @tmp TABLE (id UNIQUEIDENTIFIER); INSERT INTO production.incident_quick_report (id, company_id, operator_id, incident_category, severity, description, machine_id, die_id, manufacturing_order_id, machine_stopped, status, created_by) OUTPUT INSERTED.id INTO @tmp VALUES (NEWID(), @company_id, @operator_id, @incident_category, ISNULL(@severity, N''medium''), @description, @machine_id, @die_id, @manufacturing_order_id, ISNULL(@machine_stopped, 0), N''open'', @created_by); SELECT @new_id = id FROM @tmp; END';
        PRINT '   [OK] CREATE PROCEDURE production.sp_create_incident_quick_report';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V730 Pilar4 DRY Ownership: SP canonico para INSERT en production.incident_quick_report. Encapsula escritura para que lifecycle.py no haga INSERT cross-schema directo.', @level0type = N'SCHEMA', @level0name = N'production', @level1type = N'PROCEDURE', @level1name = N'sp_create_incident_quick_report';

        -- 3) Smoke test
        PRINT '   [SMOKE] Verificando SPs invocables ...';
        IF OBJECT_ID('production.sp_create_three_button_session', 'P') IS NOT NULL
            PRINT '   [OK] production.sp_create_three_button_session verificado';
        ELSE
        BEGIN
            PRINT '   [FAIL] sp_create_three_button_session no encontrado post-CREATE';
            RAISERROR('V730 smoke test: sp_create_three_button_session no encontrado', 16, 1);
        END

        IF OBJECT_ID('production.sp_create_incident_quick_report', 'P') IS NOT NULL
            PRINT '   [OK] production.sp_create_incident_quick_report verificado';
        ELSE
        BEGIN
            PRINT '   [FAIL] sp_create_incident_quick_report no encontrado post-CREATE';
            RAISERROR('V730 smoke test: sp_create_incident_quick_report no encontrado', 16, 1);
        END

        -- 4) Registrar V730 en migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('730', 'V730_sp_production_three_button_and_incident.sql', '__V730_SP_THREE_BUTTON__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V730 APPLY OK - production.sp_create_three_button_session + production.sp_create_incident_quick_report creados';
    END TRY
    BEGIN CATCH
        PRINT '   V730 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
