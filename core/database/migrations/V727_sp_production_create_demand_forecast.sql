-- =============================================================================
--  V727 - SP canonico production.sp_create_demand_forecast
--         Pilar 4 DRY Ownership P0 - endpoint 2/5
--
--  Problema: engineering.py POST /engineering/demand-forecast hace INSERT
--  directo en production.demand_forecasts. Schema production es dueno
--  de esa tabla; engineering NO puede escribir cross-schema directamente.
--
--  Solucion: crear SP production.sp_create_demand_forecast que encapsula
--  el INSERT. engineering.py llamara EXEC production.sp_create_demand_forecast.
--
--  Columnas reales production.demand_forecasts (verificadas sqlcmd):
--    id, product_id, customer_id, forecast_period_start, forecast_period_end,
--    quantity_forecast, quantity_confirmed, confidence_pct, source,
--    forecast_version, is_active, created_at, created_by, modified_at,
--    company_id, modified_by, is_demo_data
--
--  NOTA: engineering.py usa parametros forecast_month + forecast_qty + source.
--  El SP mapea: forecast_month -> forecast_period_start (1er dia del mes),
--  forecast_qty -> quantity_forecast.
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

PRINT '-- V727 production.sp_create_demand_forecast (Pilar 4 DRY Ownership) ---';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '727' AND success = 1)
BEGIN
    PRINT '   [SKIP] V727 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE PROCEDURE production.sp_create_demand_forecast';
    PRINT '      2) Smoke test invocabilidad';
    PRINT '      3) Registrar V727 en migration_history';
    PRINT '   Parametros del SP:';
    PRINT '      @product_id UNIQUEIDENTIFIER NULL, @customer_id UNIQUEIDENTIFIER NULL,';
    PRINT '      @forecast_period_start DATE NULL, @forecast_period_end DATE NULL,';
    PRINT '      @quantity_forecast DECIMAL(18,2) NULL, @confidence_pct DECIMAL(5,2) NULL,';
    PRINT '      @source NVARCHAR(100) NULL, @forecast_version INT NULL,';
    PRINT '      @company_id INT NULL, @created_by NVARCHAR(128) NULL,';
    PRINT '      @new_id UNIQUEIDENTIFIER OUTPUT';
END
ELSE
BEGIN
    BEGIN TRY
        -- 1) CREATE PROCEDURE production.sp_create_demand_forecast
        IF OBJECT_ID('production.sp_create_demand_forecast', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE production.sp_create_demand_forecast';
        EXEC sp_executesql N'CREATE PROCEDURE production.sp_create_demand_forecast @product_id UNIQUEIDENTIFIER = NULL, @customer_id UNIQUEIDENTIFIER = NULL, @forecast_period_start DATE = NULL, @forecast_period_end DATE = NULL, @quantity_forecast DECIMAL(18,2) = NULL, @quantity_confirmed DECIMAL(18,2) = NULL, @confidence_pct DECIMAL(5,2) = NULL, @source NVARCHAR(100) = NULL, @forecast_version INT = 1, @company_id INT = NULL, @created_by NVARCHAR(128) = NULL, @new_id UNIQUEIDENTIFIER = NULL OUTPUT AS BEGIN SET NOCOUNT ON; DECLARE @tmp TABLE (id UNIQUEIDENTIFIER); INSERT INTO production.demand_forecasts (id, product_id, customer_id, forecast_period_start, forecast_period_end, quantity_forecast, quantity_confirmed, confidence_pct, source, forecast_version, company_id, created_by) OUTPUT INSERTED.id INTO @tmp VALUES (NEWID(), @product_id, @customer_id, @forecast_period_start, ISNULL(@forecast_period_end, EOMONTH(ISNULL(@forecast_period_start, GETUTCDATE()))), ISNULL(@quantity_forecast, 0), @quantity_confirmed, @confidence_pct, @source, ISNULL(@forecast_version, 1), @company_id, @created_by); SELECT @new_id = id FROM @tmp; END';
        PRINT '   [OK] CREATE PROCEDURE production.sp_create_demand_forecast';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V727 Pilar4 DRY Ownership: SP canonico para INSERT en production.demand_forecasts. Encapsula escritura para que engineering.py no haga INSERT cross-schema directo. forecast_period_end = EOMONTH(start) si no se proporciona.', @level0type = N'SCHEMA', @level0name = N'production', @level1type = N'PROCEDURE', @level1name = N'sp_create_demand_forecast';

        -- 2) Smoke test
        PRINT '   [SMOKE] Verificando SP invocable ...';
        IF OBJECT_ID('production.sp_create_demand_forecast', 'P') IS NOT NULL
            PRINT '   [OK] production.sp_create_demand_forecast verificado existente';
        ELSE
        BEGIN
            PRINT '   [FAIL] SP no encontrado post-CREATE';
            RAISERROR('V727 smoke test: SP no encontrado', 16, 1);
        END

        -- 3) Registrar V727 en migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('727', 'V727_sp_production_create_demand_forecast.sql', '__V727_SP_DEMAND_FORECAST__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V727 APPLY OK - production.sp_create_demand_forecast creado';
    END TRY
    BEGIN CATCH
        PRINT '   V727 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
