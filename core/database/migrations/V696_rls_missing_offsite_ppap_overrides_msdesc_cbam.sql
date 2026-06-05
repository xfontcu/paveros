-- =============================================================================
--  V696 - Fix INV-RLS-100 + INV-RLS-BLOCK-COV + INV-DOC-100 detectado por Sonnet JJ
--
--  Issues:
--    1. dome_dr.offsite_custody NO tiene RLS policy (V688 olvidó crearla)
--    2. quality.ppap_retention_overrides NO tiene RLS policy (V683 olvidó)
--    3. sustainability.cbam_declarations sin MS_Description (V692 con problema collation)
--    4. sustainability.cbam_embedded_emissions sin MS_Description
--    5. sustainability.cbam_certificates sin MS_Description
--
--  Author: Opus Concilio 5 expertos (Rol 1/3/18/19/35)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V696 fix RLS missing + MS_Description CBAM -------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '696' AND success = 1)
BEGIN
    PRINT '   [SKIP] V696 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE SECURITY POLICY dome_dr.sp_rls_offsite_custody (FILTER + 4 BLOCK)';
    PRINT '      2) CREATE SECURITY POLICY quality.sp_rls_ppap_retention_overrides (FILTER + 4 BLOCK)';
    PRINT '      3) MS_Description × 3 CBAM tables';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v696;

        -- 1. RLS dome_dr.offsite_custody
        IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_offsite_custody')
        BEGIN
            EXEC sp_executesql N'CREATE SECURITY POLICY dome_dr.sp_rls_offsite_custody ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON dome_dr.offsite_custody, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON dome_dr.offsite_custody AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON dome_dr.offsite_custody AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON dome_dr.offsite_custody BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON dome_dr.offsite_custody BEFORE DELETE WITH (STATE = ON);';
            PRINT '   [OK] sp_rls_offsite_custody (FILTER + 4 BLOCK)';
        END

        -- 2. RLS quality.ppap_retention_overrides
        IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_ppap_retention_overrides')
        BEGIN
            EXEC sp_executesql N'CREATE SECURITY POLICY quality.sp_rls_ppap_retention_overrides ADD FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.ppap_retention_overrides, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.ppap_retention_overrides AFTER INSERT, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.ppap_retention_overrides AFTER UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.ppap_retention_overrides BEFORE UPDATE, ADD BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON quality.ppap_retention_overrides BEFORE DELETE WITH (STATE = ON);';
            PRINT '   [OK] sp_rls_ppap_retention_overrides (FILTER + 4 BLOCK)';
        END

        -- 3. MS_Description x 3 CBAM (idempotent: skip si existe)
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('sustainability.cbam_declarations') AND minor_id = 0 AND name = 'MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V692 CBAM declaracion trimestral fase definitiva 2026. Reg (UE) 2023/956. EORI + status DRAFT/SUBMITTED/VERIFIED/REJECTED + total CO2e + certificates.', @level0type=N'SCHEMA', @level0name=N'sustainability', @level1type=N'TABLE', @level1name=N'cbam_declarations';
            PRINT '   [OK] MS_Description cbam_declarations';
        END

        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('sustainability.cbam_embedded_emissions') AND minor_id = 0 AND name = 'MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V692 CBAM emissions incorporadas por importacion. CN code + country origin + supplier installation + tons CO2e direct/indirect + factor_method ACTUAL/DEFAULT/TRANSITIONAL.', @level0type=N'SCHEMA', @level0name=N'sustainability', @level1type=N'TABLE', @level1name=N'cbam_embedded_emissions';
            PRINT '   [OK] MS_Description cbam_embedded_emissions';
        END

        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('sustainability.cbam_certificates') AND minor_id = 0 AND name = 'MS_Description')
        BEGIN
            EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=N'V692 CBAM certificates comprados. price_per_ton_eur + ETS reference week + linkable a declaration.', @level0type=N'SCHEMA', @level0name=N'sustainability', @level1type=N'TABLE', @level1name=N'cbam_certificates';
            PRINT '   [OK] MS_Description cbam_certificates';
        END

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('696', 'V696_rls_missing_offsite_ppap_overrides_msdesc_cbam.sql', '__V696_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v696;
        PRINT '   V696 APPLY OK';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v696;
        PRINT '   V696 FAILED: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END
GO
