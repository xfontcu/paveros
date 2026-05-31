-- V648 — ALTER company_id NOT NULL en 4 tablas pendientes + BLOCK predicates
-- Director 2026-05-31 autorizó explícitamente "opción B".
-- Cierra INV-COMP-CRITICAL (4) + INV-RLS-BLOCK-COV (4) = 8 violations.
-- 4 tablas: dfmea_rows (vacía), pfmea_rows (vacía), interchangeability_groups (vacía),
--          csr_requirements (5 seeds con company_id NULL → backfill default)
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V648 START ========';
GO

-- F1. Backfill csr_requirements con company_id NULL → first active company
DECLARE @default_company UNIQUEIDENTIFIER;
SELECT TOP 1 @default_company = id FROM box00_adn.companies WHERE is_active = 1 ORDER BY created_at;

IF EXISTS (SELECT 1 FROM master.csr_requirements WHERE company_id IS NULL)
BEGIN
    UPDATE master.csr_requirements SET company_id = @default_company WHERE company_id IS NULL;
    PRINT '  [F1] csr_requirements backfill: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas';
END
GO

-- F2-F5. ALTER COLUMN company_id NOT NULL las 4 tablas
IF EXISTS (SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID('engineering.dfmea_rows')
              AND name = 'company_id' AND is_nullable = 1)
BEGIN
    ALTER TABLE engineering.dfmea_rows ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    PRINT '  [F2] dfmea_rows.company_id NOT NULL';
END
GO

IF EXISTS (SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID('engineering.pfmea_rows')
              AND name = 'company_id' AND is_nullable = 1)
BEGIN
    ALTER TABLE engineering.pfmea_rows ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    PRINT '  [F3] pfmea_rows.company_id NOT NULL';
END
GO

IF EXISTS (SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID('engineering.interchangeability_groups')
              AND name = 'company_id' AND is_nullable = 1)
BEGIN
    ALTER TABLE engineering.interchangeability_groups ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    PRINT '  [F4] interchangeability_groups.company_id NOT NULL';
END
GO

IF EXISTS (SELECT 1 FROM sys.columns
            WHERE object_id = OBJECT_ID('master.csr_requirements')
              AND name = 'company_id' AND is_nullable = 1)
BEGIN
    ALTER TABLE master.csr_requirements ALTER COLUMN company_id UNIQUEIDENTIFIER NOT NULL;
    PRINT '  [F5] csr_requirements.company_id NOT NULL';
END
GO

-- F6-F9. BLOCK predicates RLS para las 4 tablas
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_dfmea_rows')
BEGIN
    EXEC('CREATE SECURITY POLICY sp_rls_block_dfmea_rows
          ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.dfmea_rows
          WITH (STATE = ON, SCHEMABINDING = ON)');
    PRINT '  [F6] BLOCK engineering.dfmea_rows';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_pfmea_rows')
BEGIN
    EXEC('CREATE SECURITY POLICY sp_rls_block_pfmea_rows
          ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.pfmea_rows
          WITH (STATE = ON, SCHEMABINDING = ON)');
    PRINT '  [F7] BLOCK engineering.pfmea_rows';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_interchange_groups')
BEGIN
    EXEC('CREATE SECURITY POLICY sp_rls_block_interchange_groups
          ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.interchangeability_groups
          WITH (STATE = ON, SCHEMABINDING = ON)');
    PRINT '  [F8] BLOCK engineering.interchangeability_groups';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_csr_requirements_v2')
BEGIN
    -- sp_rls_csr_requirements ya existía con FILTER (V640). Añadir BLOCK por separado.
    EXEC('CREATE SECURITY POLICY sp_rls_block_csr_requirements_v2
          ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON master.csr_requirements
          WITH (STATE = ON, SCHEMABINDING = ON)');
    PRINT '  [F9] BLOCK master.csr_requirements';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='648')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('648', 'V648_alter_company_id_not_null_4_tables.sql', '__V648_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V648 DONE ========';
GO
