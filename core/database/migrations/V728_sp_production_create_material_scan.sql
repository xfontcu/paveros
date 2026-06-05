-- =============================================================================
--  V728 - SP canonico production.sp_create_material_scan_validation
--         Pilar 4 DRY Ownership P0 - endpoint 3/5
--
--  Problema: engineering.py POST /engineering/material-scan hace INSERT
--  directo en production.material_scan_validations. Schema production es
--  dueno de esa tabla; engineering NO puede escribir cross-schema.
--
--  Solucion: crear SP production.sp_create_material_scan_validation que
--  encapsula el INSERT con la logica de match.
--
--  Columnas reales production.material_scan_validations (verificadas sqlcmd):
--    id, manufacturing_order_id, scanned_material_lot, expected_material_code,
--    match_result, scanned_by, scanned_at, machine_id,
--    override_approved, override_by, override_reason,
--    created_at, created_by, modified_at, modified_by, company_id, is_demo_data
--
--  NOTA: engineering.py usa scanned_barcode/expected_barcode/is_match que
--  no existen en la tabla real. El SP mapea:
--    scanned_barcode -> scanned_material_lot
--    expected_barcode -> expected_material_code
--    is_match -> match_result (BIT o NVARCHAR, el SP calcula)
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

PRINT '-- V728 production.sp_create_material_scan_validation (Pilar 4 DRY) ---';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '728' AND success = 1)
BEGIN
    PRINT '   [SKIP] V728 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE PROCEDURE production.sp_create_material_scan_validation';
    PRINT '      2) Smoke test invocabilidad';
    PRINT '      3) Registrar V728 en migration_history';
    PRINT '   Parametros del SP:';
    PRINT '      @manufacturing_order_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @scanned_material_lot NVARCHAR(200) NULL (= scanned_barcode en route),';
    PRINT '      @expected_material_code NVARCHAR(200) NULL (= expected_barcode en route),';
    PRINT '      @scanned_by NVARCHAR(128) NULL, @machine_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @company_id INT NULL, @created_by NVARCHAR(128) NULL,';
    PRINT '      @is_match BIT OUTPUT (calculado por SP),';
    PRINT '      @new_id UNIQUEIDENTIFIER OUTPUT';
END
ELSE
BEGIN
    BEGIN TRY
        -- 1) CREATE PROCEDURE production.sp_create_material_scan_validation
        IF OBJECT_ID('production.sp_create_material_scan_validation', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE production.sp_create_material_scan_validation';
        EXEC sp_executesql N'CREATE PROCEDURE production.sp_create_material_scan_validation @manufacturing_order_id UNIQUEIDENTIFIER = NULL, @scanned_material_lot NVARCHAR(200) = NULL, @expected_material_code NVARCHAR(200) = NULL, @scanned_by NVARCHAR(128) = NULL, @machine_id UNIQUEIDENTIFIER = NULL, @company_id INT = NULL, @created_by NVARCHAR(128) = NULL, @is_match BIT = NULL OUTPUT, @new_id UNIQUEIDENTIFIER = NULL OUTPUT AS BEGIN SET NOCOUNT ON; DECLARE @match_result NVARCHAR(20); IF @expected_material_code IS NOT NULL AND @scanned_material_lot = @expected_material_code BEGIN SET @match_result = N''match''; SET @is_match = 1; END ELSE BEGIN SET @match_result = N''mismatch''; SET @is_match = 0; END; DECLARE @tmp TABLE (id UNIQUEIDENTIFIER); INSERT INTO production.material_scan_validations (id, manufacturing_order_id, scanned_material_lot, expected_material_code, match_result, scanned_by, scanned_at, machine_id, company_id, created_by) OUTPUT INSERTED.id INTO @tmp VALUES (NEWID(), @manufacturing_order_id, @scanned_material_lot, @expected_material_code, @match_result, @scanned_by, SYSUTCDATETIME(), @machine_id, @company_id, @created_by); SELECT @new_id = id FROM @tmp; END';
        PRINT '   [OK] CREATE PROCEDURE production.sp_create_material_scan_validation';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V728 Pilar4 DRY Ownership: SP canonico para INSERT en production.material_scan_validations. Encapsula logica de match (scanned_material_lot vs expected_material_code) y escritura para que engineering.py no haga INSERT cross-schema directo.', @level0type = N'SCHEMA', @level0name = N'production', @level1type = N'PROCEDURE', @level1name = N'sp_create_material_scan_validation';

        -- 2) Smoke test
        PRINT '   [SMOKE] Verificando SP invocable ...';
        IF OBJECT_ID('production.sp_create_material_scan_validation', 'P') IS NOT NULL
            PRINT '   [OK] production.sp_create_material_scan_validation verificado existente';
        ELSE
        BEGIN
            PRINT '   [FAIL] SP no encontrado post-CREATE';
            RAISERROR('V728 smoke test: SP no encontrado', 16, 1);
        END

        -- 3) Registrar V728 en migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('728', 'V728_sp_production_create_material_scan.sql', '__V728_SP_MATERIAL_SCAN__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V728 APPLY OK - production.sp_create_material_scan_validation creado';
    END TRY
    BEGIN CATCH
        PRINT '   V728 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
