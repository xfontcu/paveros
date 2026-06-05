-- V655 — Insertar migration_history row faltante V646 (Sonnet aplicó direct sin INSERT)
-- V643 y V644 ya estaban en history vía V645. Solo V646 quedó pendiente.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='646')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('646', 'V646_msdescription_inv_doc_100.sql', '__V646_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='655')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('655', 'V655_migration_history_v646_fix.sql', '__V655_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

PRINT 'V655 DONE — V646 + V655 history rows insertadas';
GO
