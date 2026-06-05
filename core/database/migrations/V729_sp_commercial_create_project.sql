-- =============================================================================
--  V729 - SP canonico commercial.sp_create_project
--         Pilar 4 DRY Ownership P0 - endpoint 4/5
--
--  Problema: lifecycle.py POST /lifecycle/projects hace INSERT directo en
--  commercial.projects. Schema commercial es dueno de esa tabla; lifecycle
--  es un orquestador pero NO puede hacer INSERT cross-schema directamente.
--
--  Solucion: crear SP commercial.sp_create_project que encapsula el INSERT.
--  lifecycle.py llamara EXEC commercial.sp_create_project.
--
--  Columnas reales commercial.projects (verificadas sqlcmd):
--    id, project_code, project_seq, project_name, customer_id,
--    customer_contact_id, quotation_id, order_id, product_id, die_id,
--    project_type, status, priority, annual_volume_estimated,
--    annual_volume_confirmed, sop_date, eop_date, project_manager_id,
--    sales_rep_id, total_investment_eur, expected_revenue_eur,
--    expected_margin_pct, risk_level, notes, created_at, created_by,
--    modified_at, modified_by, is_active, company_id, deleted_at,
--    deleted_by, is_demo_data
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

PRINT '-- V729 commercial.sp_create_project (Pilar 4 DRY Ownership) -----------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '729' AND success = 1)
BEGIN
    PRINT '   [SKIP] V729 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE PROCEDURE commercial.sp_create_project';
    PRINT '      2) Smoke test invocabilidad';
    PRINT '      3) Registrar V729 en migration_history';
    PRINT '   Parametros del SP:';
    PRINT '      @company_id INT, @project_name NVARCHAR(400),';
    PRINT '      @customer_id UNIQUEIDENTIFIER NULL, @project_type NVARCHAR(50) NULL,';
    PRINT '      @priority NVARCHAR(20) NULL, @annual_volume_estimated DECIMAL(18,0) NULL,';
    PRINT '      @sop_date DATE NULL, @sales_rep_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @notes NVARCHAR(MAX) NULL, @created_by NVARCHAR(128) NULL,';
    PRINT '      @new_id UNIQUEIDENTIFIER OUTPUT';
END
ELSE
BEGIN
    BEGIN TRY
        -- 1) CREATE PROCEDURE commercial.sp_create_project
        IF OBJECT_ID('commercial.sp_create_project', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE commercial.sp_create_project';
        EXEC sp_executesql N'CREATE PROCEDURE commercial.sp_create_project @company_id INT = NULL, @project_name NVARCHAR(400) = NULL, @customer_id UNIQUEIDENTIFIER = NULL, @customer_contact_id UNIQUEIDENTIFIER = NULL, @project_type NVARCHAR(50) = NULL, @priority NVARCHAR(20) = N''medium'', @annual_volume_estimated DECIMAL(18,0) = NULL, @sop_date DATE = NULL, @sales_rep_id UNIQUEIDENTIFIER = NULL, @notes NVARCHAR(MAX) = NULL, @created_by NVARCHAR(128) = NULL, @new_id UNIQUEIDENTIFIER = NULL OUTPUT AS BEGIN SET NOCOUNT ON; DECLARE @tmp TABLE (id UNIQUEIDENTIFIER); INSERT INTO commercial.projects (id, company_id, project_name, customer_id, customer_contact_id, project_type, priority, annual_volume_estimated, sop_date, sales_rep_id, notes, created_by) OUTPUT INSERTED.id INTO @tmp VALUES (NEWID(), @company_id, @project_name, @customer_id, @customer_contact_id, @project_type, ISNULL(@priority, N''medium''), @annual_volume_estimated, @sop_date, @sales_rep_id, @notes, @created_by); SELECT @new_id = id FROM @tmp; END';
        PRINT '   [OK] CREATE PROCEDURE commercial.sp_create_project';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V729 Pilar4 DRY Ownership: SP canonico para INSERT en commercial.projects. Encapsula escritura para que lifecycle.py no haga INSERT cross-schema directo. commercial es dueno de commercial.projects.', @level0type = N'SCHEMA', @level0name = N'commercial', @level1type = N'PROCEDURE', @level1name = N'sp_create_project';

        -- 2) Smoke test
        PRINT '   [SMOKE] Verificando SP invocable ...';
        IF OBJECT_ID('commercial.sp_create_project', 'P') IS NOT NULL
            PRINT '   [OK] commercial.sp_create_project verificado existente';
        ELSE
        BEGIN
            PRINT '   [FAIL] SP no encontrado post-CREATE';
            RAISERROR('V729 smoke test: SP no encontrado', 16, 1);
        END

        -- 3) Registrar V729 en migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('729', 'V729_sp_commercial_create_project.sql', '__V729_SP_COMMERCIAL_PROJECT__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V729 APPLY OK - commercial.sp_create_project creado';
    END TRY
    BEGIN CATCH
        PRINT '   V729 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
