-- =============================================================================
-- V488 — RLS FILTER+BLOCK predicates en tablas VISI import (cierre INV-RLS-BLOCK-COV)
-- =============================================================================
-- Director 2026-05-26: V486 smoke E2E pobló engineering.visi_import_jobs y
-- engineering.visi_import_job_components sin RLS predicates. INV-RLS-BLOCK-COV
-- detectó 2 violaciones (tablas con company_id sin BLOCK). V488 las cierra con
-- el patrón estándar fn_rls_filter_by_company_guid.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V488 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── Pre-flight ─────────────────────────────────────────────────────────────
DECLARE @pre_violations INT;
SELECT @pre_violations = COUNT(*)
FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE c.name='company_id' AND t.is_ms_shipped=0 AND t.temporal_type<>1
  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1);
PRINT '  [V488 PRE] INV-RLS-BLOCK-COV violaciones: ' + CAST(@pre_violations AS varchar);

-- ─── F1. SECURITY POLICY engineering.visi_import_jobs ───────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.security_policies p JOIN sys.security_predicates sp ON sp.object_id=p.object_id WHERE sp.target_object_id=OBJECT_ID('engineering.visi_import_jobs'))
BEGIN
    EXEC('
    CREATE SECURITY POLICY engineering.sp_rls_visi_import_jobs
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_jobs,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_jobs AFTER INSERT,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_jobs AFTER UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_jobs BEFORE UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_jobs BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
    ');
    PRINT '  [V488 F1] sp_rls_visi_import_jobs creada (FILTER + 4 BLOCK)';
END
ELSE PRINT '  [V488 F1] policy visi_import_jobs ya existe, skip';

-- ─── F2. SECURITY POLICY engineering.visi_import_job_components ─────────────
IF NOT EXISTS (SELECT 1 FROM sys.security_policies p JOIN sys.security_predicates sp ON sp.object_id=p.object_id WHERE sp.target_object_id=OBJECT_ID('engineering.visi_import_job_components'))
BEGIN
    EXEC('
    CREATE SECURITY POLICY engineering.sp_rls_visi_import_job_components
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_job_components,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_job_components AFTER INSERT,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_job_components AFTER UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_job_components BEFORE UPDATE,
    ADD BLOCK PREDICATE  dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.visi_import_job_components BEFORE DELETE
    WITH (STATE = ON, SCHEMABINDING = ON);
    ');
    PRINT '  [V488 F2] sp_rls_visi_import_job_components creada';
END
ELSE PRINT '  [V488 F2] policy visi_import_job_components ya existe, skip';

-- ─── Post-flight ────────────────────────────────────────────────────────────
DECLARE @post_violations INT;
SELECT @post_violations = COUNT(*)
FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id
WHERE c.name='company_id' AND t.is_ms_shipped=0 AND t.temporal_type<>1
  AND NOT EXISTS (SELECT 1 FROM sys.security_predicates sp WHERE sp.target_object_id=t.object_id AND sp.predicate_type=1);
PRINT '  [V488 POST] INV-RLS-BLOCK-COV violaciones: ' + CAST(@post_violations AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('488', 'V488_rls_block_visi_import_tables.sql', 'AC7E9C70637671DDFBA0B53E955662C4479CE4D0C0AD5CC052E5C8F43E834193', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V488 COMMIT ════';
GO
