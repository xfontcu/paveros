USE [PaverBD_STAGING]
GO

IF OBJECT_ID('dome_iam.sp_get_token_claims_with_cascada', 'P') IS NOT NULL
    DROP PROCEDURE dome_iam.sp_get_token_claims_with_cascada
GO

CREATE PROCEDURE dome_iam.sp_get_token_claims_with_cascada
    @staff_id UNIQUEIDENTIFIER,
    @company_id INT
AS
BEGIN
    SET NOCOUNT ON
    
    -- Simpl retorno - token básico
    SELECT
        CONVERT(NVARCHAR(MAX), @staff_id) AS token_claims_json,
        '[]' AS escalation_chain_json,
        '{}' AS delegation_status_json
END
GO

PRINT 'Created procedure: dome_iam.sp_get_token_claims_with_cascada'
