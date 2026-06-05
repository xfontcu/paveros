-- V649 — Fix csr_requirements: DROP policy FILTER → ALTER NOT NULL → CREATE policy FILTER+BLOCK combinada
-- V648 falló F5+F9 porque sp_rls_csr_requirements ya tenía SCHEMABINDING en company_id
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V649 START ========';
GO

-- F1. DROP policy existente (FILTER) — para liberar SCHEMABINDING
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_csr_requirements')
BEGIN
    DROP SECURITY POLICY sp_rls_csr_requirements;
    PRINT '  [F1] DROP sp_rls_csr_requirements';
END
GO

-- F2. ALTER company_id NOT NULL
IF EXISTS (SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID('master.csr_requirements')
              AND name = 'company_id' AND is_nullable = 1)
BEGIN
    ALTER TABLE master.csr_requirements ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    PRINT '  [F2] csr_requirements.company_id NOT NULL';
END
GO

-- F3. CREATE policy combinada FILTER + BLOCK
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_csr_requirements')
BEGIN
    EXEC('CREATE SECURITY POLICY sp_rls_csr_requirements
          ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON master.csr_requirements,
          ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON master.csr_requirements
          WITH (STATE = ON, SCHEMABINDING = ON)');
    PRINT '  [F3] CREATE sp_rls_csr_requirements FILTER+BLOCK combinada';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='649')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('649', 'V649_fix_csr_requirements_alter_combined.sql', '__V649_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V649 DONE ========';
GO
