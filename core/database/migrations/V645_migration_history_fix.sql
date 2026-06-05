-- V645 — Insertar migration_history rows faltantes (V636/V637/V643/V644)
-- Tablas/datos ya aplicados pero history sin row -> trazabilidad incompleta
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V645 START ========';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='636')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('636', 'V636_interchangeability_groups.sql', '__V636_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='637')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('637', 'V637_csr_customer_requirements.sql', '__V637_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='643')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('643', 'V643_fix_inv_query_drift.sql', '__V643_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='644')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('644', 'V644_fix_more_inv_drift.sql', '__V644_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='645')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('645', 'V645_migration_history_fix.sql', '__V645_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V645 DONE ========';
GO
