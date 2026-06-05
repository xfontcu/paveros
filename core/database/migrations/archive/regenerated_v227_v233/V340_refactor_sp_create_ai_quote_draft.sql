-- V340: Refactor commercial.sp_create_ai_quote_draft con TRY/CATCH

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V340: Refactor sp_create_ai_quote_draft ===';
GO

CREATE OR ALTER PROCEDURE commercial.sp_create_ai_quote_draft
    @source_drawing_ocr_id UNIQUEIDENTIFIER = NULL,
    @customer_request_ref  NVARCHAR(100)    = NULL,
    @ai_model              NVARCHAR(100),
    @ai_confidence_pct     DECIMAL(5,2)     = NULL,
    @proposed_quote_json   NVARCHAR(MAX),
    @estimated_cost_eur    DECIMAL(18,2)    = NULL,
    @estimated_margin_pct  DECIMAL(5,2)     = NULL,
    @company_id            UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DECLARE @id UNIQUEIDENTIFIER = NEWID();
        INSERT INTO commercial.ai_quote_drafts
            (id, source_drawing_ocr_id, customer_request_ref, ai_model, ai_confidence_pct,
             proposed_quote_json, estimated_cost_eur, estimated_margin_pct, company_id)
        VALUES
            (@id, @source_drawing_ocr_id, @customer_request_ref, @ai_model, @ai_confidence_pct,
             @proposed_quote_json, @estimated_cost_eur, @estimated_margin_pct, @company_id);
        SELECT @id AS quote_draft_id;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json, company_id)
        VALUES ('commercial', 'sp_create_ai_quote_draft', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(),
                N'{"ai_model":"' + ISNULL(@ai_model, N'null') + N'"}', @company_id);
        THROW;
    END CATCH
END;
GO

DELETE FROM dbo.sp_quality_audit WHERE schema_name='commercial' AND procedure_name='sp_create_ai_quote_draft' AND issue_type='MISSING_TRY_CATCH';

IF EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('commercial.sp_create_ai_quote_draft') AND name='PENDING_TRY_CATCH_REFACTOR')
    EXEC sys.sp_dropextendedproperty @name=N'PENDING_TRY_CATCH_REFACTOR', @level0type=N'SCHEMA', @level0name=N'commercial', @level1type=N'PROCEDURE', @level1name=N'sp_create_ai_quote_draft';

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=OBJECT_ID('commercial.sp_create_ai_quote_draft') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Crea borrador de quote generado por IA. V340: TRY/CATCH + structured error logging.',
        @level0type=N'SCHEMA', @level0name=N'commercial', @level1type=N'PROCEDURE', @level1name=N'sp_create_ai_quote_draft';

PRINT 'sp_create_ai_quote_draft refactored OK.';
GO
