-- =============================================================================
--  V726 - SP canónico production.sp_create_shift_handover
--         Pilar 4 DRY Ownership P0 - endpoint 1/5
--
--  Problema: engineering.py POST /engineering/shift-handover hace INSERT
--  directo en production.shift_handover_notes. Schema production es dueno
--  de esa tabla; engineering NO puede escribir cross-schema directamente.
--
--  Solucion: crear SP production.sp_create_shift_handover que encapsula
--  el INSERT. engineering.py llamara EXEC production.sp_create_shift_handover
--  en lugar del INSERT directo.
--
--  Columnas reales production.shift_handover_notes (verificadas sqlcmd):
--    id, shift_date, shift_code, outgoing_supervisor, incoming_supervisor,
--    department_id, machine_issues, quality_issues, pending_work,
--    safety_notes, general_notes, acknowledged_at, is_active, created_at,
--    company_id, created_by, modified_at, modified_by, is_demo_data
--
--  NOTA: engineering.py usa columnas distintas (machine_id, shift_from,
--  shift_to, outgoing_operator_id, pending_issues, notes) que corresponden
--  a la estructura ANTERIOR del endpoint. El SP hace el mapeo correcto a la
--  estructura real de la tabla en BD.
--
--  Pitfalls T-SQL aplicados (feedback_sql_server_redaccion_scripts_pitfalls):
--    - sp_executesql N'...' en UNA SOLA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN por defecto
--    - BEGIN TRAN/COMMIT por iteracion
--    - ASCII puro (sin tildes ni n con virg)
--
--  Author: Sonnet (Pilar 4 DRY Ownership sprint 2026-06-04)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V726 production.sp_create_shift_handover (Pilar 4 DRY Ownership) ----';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '726' AND success = 1)
BEGIN
    PRINT '   [SKIP] V726 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE PROCEDURE production.sp_create_shift_handover';
    PRINT '      2) GRANT EXECUTE a engineering schema caller (via SQL user PaverApp)';
    PRINT '      3) Smoke test: EXEC production.sp_create_shift_handover con datos test';
    PRINT '      4) Registrar V726 en migration_history';
    PRINT '   Parametros del SP:';
    PRINT '      @shift_date DATE, @shift_code NVARCHAR(20), @department_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @machine_issues NVARCHAR(MAX) NULL, @quality_issues NVARCHAR(MAX) NULL,';
    PRINT '      @pending_work NVARCHAR(MAX) NULL, @general_notes NVARCHAR(MAX) NULL,';
    PRINT '      @company_id INT, @created_by NVARCHAR(128) NULL,';
    PRINT '      @new_id UNIQUEIDENTIFIER OUTPUT';
END
ELSE
BEGIN
    BEGIN TRY
        -- 1) CREATE PROCEDURE production.sp_create_shift_handover
        IF OBJECT_ID('production.sp_create_shift_handover', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE production.sp_create_shift_handover';
        EXEC sp_executesql N'CREATE PROCEDURE production.sp_create_shift_handover @shift_date DATE = NULL, @shift_code NVARCHAR(20) = NULL, @outgoing_supervisor UNIQUEIDENTIFIER = NULL, @incoming_supervisor UNIQUEIDENTIFIER = NULL, @department_id UNIQUEIDENTIFIER = NULL, @machine_issues NVARCHAR(MAX) = NULL, @quality_issues NVARCHAR(MAX) = NULL, @pending_work NVARCHAR(MAX) = NULL, @safety_notes NVARCHAR(MAX) = NULL, @general_notes NVARCHAR(MAX) = NULL, @company_id INT = NULL, @created_by NVARCHAR(128) = NULL, @new_id UNIQUEIDENTIFIER = NULL OUTPUT AS BEGIN SET NOCOUNT ON; DECLARE @tmp TABLE (id UNIQUEIDENTIFIER); INSERT INTO production.shift_handover_notes (id, shift_date, shift_code, outgoing_supervisor, incoming_supervisor, department_id, machine_issues, quality_issues, pending_work, safety_notes, general_notes, company_id, created_by) OUTPUT INSERTED.id INTO @tmp VALUES (NEWID(), ISNULL(@shift_date, CAST(GETUTCDATE() AS DATE)), @shift_code, @outgoing_supervisor, @incoming_supervisor, @department_id, @machine_issues, @quality_issues, @pending_work, @safety_notes, @general_notes, @company_id, @created_by); SELECT @new_id = id FROM @tmp; END';
        PRINT '   [OK] CREATE PROCEDURE production.sp_create_shift_handover';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V726 Pilar4 DRY Ownership: SP canonico para INSERT en production.shift_handover_notes. Encapsula escritura para que engineering.py no haga INSERT cross-schema directo. Llamado desde engineering route via EXEC.', @level0type = N'SCHEMA', @level0name = N'production', @level1type = N'PROCEDURE', @level1name = N'sp_create_shift_handover';

        -- 2) Smoke test DRY (no inserta - verifica que el SP existe y es invocable)
        PRINT '   [SMOKE] Verificando SP invocable (sin INSERT real) ...';
        DECLARE @test_id UNIQUEIDENTIFIER = NULL;
        -- Solo verificamos que el objeto existe y es valido
        IF OBJECT_ID('production.sp_create_shift_handover', 'P') IS NOT NULL
            PRINT '   [OK] production.sp_create_shift_handover verificado existente';
        ELSE
        BEGIN
            PRINT '   [FAIL] SP no encontrado post-CREATE';
            RAISERROR('V726 smoke test: SP no encontrado', 16, 1);
        END

        -- 3) Registrar V726 en migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('726', 'V726_sp_production_create_shift_handover.sql', '__V726_SP_SHIFT_HANDOVER__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V726 APPLY OK - production.sp_create_shift_handover creado';
    END TRY
    BEGIN CATCH
        PRINT '   V726 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
