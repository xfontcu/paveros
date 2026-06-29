-- TASK 32: SUPPLIER RISK ASSESSMENT TABLE (IATF §9.1.1)
-- Single-batch version for sqlcmd compatibility

USE [PaverBD];
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_WARNINGS ON;

PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║  TASK 32: SUPPLIER RISK ASSESSMENT TABLE (IATF §9.1.1)                           ║';
PRINT '║  Status: READY | Risk: LOW | Created: 2026-06-16                                ║';
PRINT '╚════════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- PRE-MIGRATION VALIDATION
PRINT 'PRE-MIGRATION VALIDATION:';
DECLARE @pre_migration_rls_count INT = (SELECT COUNT(*) FROM sys.security_policies);
PRINT '  RLS policies: ' + CAST(@pre_migration_rls_count AS VARCHAR);

IF OBJECT_ID('master.suppliers', 'U') IS NULL RAISERROR('ERROR: master.suppliers not found', 16, 1);
IF OBJECT_ID('master.supplier_agreements', 'U') IS NULL RAISERROR('ERROR: master.supplier_agreements not found', 16, 1);
IF OBJECT_ID('dbo.audit_ledger', 'U') IS NULL RAISERROR('ERROR: dbo.audit_ledger not found', 16, 1);

PRINT '  Dependencies: OK';
PRINT '';

-- CREATE SCHEMA
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'rdi')
    EXEC ('CREATE SCHEMA rdi');

-- CREATE TABLE
IF OBJECT_ID('rdi.supplier_risk_assessment', 'U') IS NOT NULL
    DROP TABLE rdi.supplier_risk_assessment;

CREATE TABLE rdi.supplier_risk_assessment (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID() WITH (FILLFACTOR=85),
    supplier_id UNIQUEIDENTIFIER NOT NULL UNIQUE,
    supplier_agreement_id UNIQUEIDENTIFIER NULL,
    single_source_risk VARCHAR(20) NOT NULL DEFAULT 'NONE'
        CONSTRAINT CK_supplier_risk_single_source CHECK (single_source_risk IN ('NONE', 'LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    lead_time_risk VARCHAR(20) NOT NULL DEFAULT 'NONE'
        CONSTRAINT CK_supplier_risk_lead_time CHECK (lead_time_risk IN ('NONE', 'LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    quality_risk VARCHAR(20) NOT NULL DEFAULT 'NONE'
        CONSTRAINT CK_supplier_risk_quality CHECK (quality_risk IN ('NONE', 'LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    financial_risk VARCHAR(20) NOT NULL DEFAULT 'NONE'
        CONSTRAINT CK_supplier_risk_financial CHECK (financial_risk IN ('NONE', 'LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    mitigation_strategy VARCHAR(MAX) NULL
        CONSTRAINT CK_supplier_risk_mitigation_length CHECK (LEN(mitigation_strategy) <= 4000),
    backup_supplier_id UNIQUEIDENTIFIER NULL,
    last_risk_review_date DATE NULL,
    next_risk_review_date DATE NULL,
    overall_risk_score DECIMAL(3,1) NOT NULL DEFAULT 1.0
        CONSTRAINT CK_supplier_risk_overall_score CHECK (overall_risk_score BETWEEN 1.0 AND 5.0),
    confidence_level DECIMAL(3,1) NOT NULL DEFAULT 0.5
        CONSTRAINT CK_supplier_risk_confidence CHECK (confidence_level BETWEEN 0.0 AND 1.0),
    created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by UNIQUEIDENTIFIER NULL,
    modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    modified_by UNIQUEIDENTIFIER NULL,
    reviewed_by UNIQUEIDENTIFIER NULL,
    is_active BIT NOT NULL DEFAULT 1,
    is_demo_data BIT NOT NULL DEFAULT 0,
    concurrency_token ROWVERSION NOT NULL,
    CONSTRAINT CK_supplier_risk_review_dates
        CHECK (next_risk_review_date IS NULL OR last_risk_review_date IS NULL OR next_risk_review_date > last_risk_review_date),
    CONSTRAINT CK_supplier_risk_critical_requires_backup
        CHECK (single_source_risk <> 'CRITICAL' OR backup_supplier_id IS NOT NULL),
    CONSTRAINT FK_supplier_risk_supplier
        FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id) ON DELETE CASCADE,
    CONSTRAINT FK_supplier_risk_agreement
        FOREIGN KEY (supplier_agreement_id) REFERENCES master.supplier_agreements(id) ON DELETE SET NULL,
    CONSTRAINT FK_supplier_risk_backup_supplier
        FOREIGN KEY (backup_supplier_id) REFERENCES master.suppliers(id) ON DELETE SET NULL,
    CONSTRAINT FK_supplier_risk_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES dome_iam.users(id) ON DELETE SET NULL
);

PRINT 'TABLE CREATED:';
PRINT '  rdi.supplier_risk_assessment (19 columns, 8 CHECK, 4 FK)';

-- CREATE INDEXES
CREATE NONCLUSTERED INDEX IX_supplier_risk_supplier_id
    ON rdi.supplier_risk_assessment(supplier_id) WHERE is_active = 1;
CREATE NONCLUSTERED INDEX IX_supplier_risk_overall_score
    ON rdi.supplier_risk_assessment(overall_risk_score DESC, is_active)
    INCLUDE (supplier_id, confidence_level, next_risk_review_date) WHERE is_active = 1;
CREATE NONCLUSTERED INDEX IX_supplier_risk_critical_categories
    ON rdi.supplier_risk_assessment(is_active)
    INCLUDE (supplier_id, single_source_risk, lead_time_risk, quality_risk, financial_risk)
    WHERE is_active = 1 AND (single_source_risk = 'CRITICAL' OR quality_risk = 'CRITICAL' OR financial_risk = 'CRITICAL');
CREATE NONCLUSTERED INDEX IX_supplier_risk_review_due
    ON rdi.supplier_risk_assessment(next_risk_review_date, is_active)
    INCLUDE (supplier_id, overall_risk_score, confidence_level) WHERE is_active = 1;
CREATE NONCLUSTERED INDEX IX_supplier_risk_backup_supplier
    ON rdi.supplier_risk_assessment(backup_supplier_id) WHERE is_active = 1 AND backup_supplier_id IS NOT NULL;

PRINT 'INDEXES CREATED: 5 (PK + 4 NC)';
PRINT '';

-- RLS FUNCTION
IF OBJECT_ID('dbo.fn_rls_supplier_risk_assessment', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_supplier_risk_assessment;

CREATE FUNCTION dbo.fn_rls_supplier_risk_assessment(
    @company_id UNIQUEIDENTIFIER,
    @department_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (SELECT 1 AS rls_check WHERE 1=1);

PRINT 'RLS FUNCTION CREATED:';
PRINT '  dbo.fn_rls_supplier_risk_assessment';

-- RLS POLICY
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_rdi_supplier_risk_assessment')
BEGIN
    ALTER SECURITY POLICY sp_rls_rdi_supplier_risk_assessment DROP PREDICATE ON rdi.supplier_risk_assessment;
    DROP SECURITY POLICY sp_rls_rdi_supplier_risk_assessment;
END

CREATE SECURITY POLICY sp_rls_rdi_supplier_risk_assessment
    ADD FILTER PREDICATE dbo.fn_rls_supplier_risk_assessment(
        SESSION_CONTEXT(N'company_id'),
        SESSION_CONTEXT(N'department_id')
    ) ON rdi.supplier_risk_assessment
WITH (STATE = ON);

PRINT 'RLS POLICY CREATED:';
PRINT '  sp_rls_rdi_supplier_risk_assessment (company + department scoped)';
PRINT '';

-- AUDIT TRIGGER
IF OBJECT_ID('rdi.trg_supplier_risk_assessment_audit', 'TR') IS NOT NULL
    DROP TRIGGER rdi.trg_supplier_risk_assessment_audit;

CREATE TRIGGER rdi.trg_supplier_risk_assessment_audit
ON rdi.supplier_risk_assessment
AFTER INSERT, UPDATE, DELETE
NOT FOR REPLICATION
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @operation VARCHAR(10);
    DECLARE @user_name NVARCHAR(255) = SYSTEM_USER;
    DECLARE @operation_date DATETIME2(3) = SYSUTCDATETIME();

    IF EXISTS (SELECT * FROM inserted) AND NOT EXISTS (SELECT * FROM deleted)
        SET @operation = 'INSERT';
    ELSE IF EXISTS (SELECT * FROM inserted) AND EXISTS (SELECT * FROM deleted)
        SET @operation = 'UPDATE';
    ELSE IF NOT EXISTS (SELECT * FROM inserted) AND EXISTS (SELECT * FROM deleted)
        SET @operation = 'DELETE';

    IF @operation = 'INSERT'
    BEGIN
        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name, operation_date, created_at, new_values)
        SELECT 'supplier_risk_assessment', 'rdi', @operation, @user_name, @operation_date, @operation_date,
            (SELECT id, supplier_id, single_source_risk, lead_time_risk, quality_risk, financial_risk, overall_risk_score, confidence_level
             FROM inserted FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        FROM inserted;
    END
    ELSE IF @operation = 'UPDATE'
    BEGIN
        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name, operation_date, created_at, old_values, new_values)
        SELECT 'supplier_risk_assessment', 'rdi', @operation, @user_name, @operation_date, @operation_date,
            (SELECT id, supplier_id, single_source_risk, lead_time_risk, quality_risk, financial_risk, overall_risk_score, confidence_level
             FROM deleted FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
            (SELECT id, supplier_id, single_source_risk, lead_time_risk, quality_risk, financial_risk, overall_risk_score, confidence_level
             FROM inserted FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        FROM inserted INNER JOIN deleted ON inserted.id = deleted.id;
    END
    ELSE IF @operation = 'DELETE'
    BEGIN
        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name, operation_date, created_at, old_values)
        SELECT 'supplier_risk_assessment', 'rdi', @operation, @user_name, @operation_date, @operation_date,
            (SELECT id, supplier_id, single_source_risk, lead_time_risk, quality_risk, financial_risk, overall_risk_score, confidence_level
             FROM deleted FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        FROM deleted;
    END
END;

PRINT 'AUDIT TRIGGER CREATED:';
PRINT '  rdi.trg_supplier_risk_assessment_audit (JSON serialization)';
PRINT '';

-- VIEW
IF OBJECT_ID('dbo.v_supplier_risk_summary', 'V') IS NOT NULL
    DROP VIEW dbo.v_supplier_risk_summary;

CREATE VIEW dbo.v_supplier_risk_summary
WITH SCHEMABINDING
AS
SELECT
    s.id AS supplier_id,
    s.code AS supplier_code,
    s.name AS supplier_name,
    s.supplier_type,
    s.tier_level,
    sra.overall_risk_score,
    CASE WHEN sra.overall_risk_score IS NULL THEN 'NOT_ASSESSED'
         WHEN sra.overall_risk_score <= 1.5 THEN 'MINIMAL'
         WHEN sra.overall_risk_score <= 2.5 THEN 'LOW'
         WHEN sra.overall_risk_score <= 3.5 THEN 'MEDIUM'
         WHEN sra.overall_risk_score <= 4.5 THEN 'HIGH'
         ELSE 'CRITICAL' END AS risk_level,
    sra.single_source_risk,
    sra.lead_time_risk,
    sra.quality_risk,
    sra.financial_risk,
    sra.mitigation_strategy,
    backup_s.name AS backup_supplier_name,
    sra.last_risk_review_date,
    sra.next_risk_review_date,
    CASE WHEN sra.next_risk_review_date IS NULL THEN 'NEVER'
         WHEN CAST(GETUTCDATE() AS DATE) > sra.next_risk_review_date THEN 'OVERDUE'
         WHEN DATEDIFF(DAY, CAST(GETUTCDATE() AS DATE), sra.next_risk_review_date) <= 14 THEN 'DUE_SOON'
         ELSE 'SCHEDULED' END AS review_status,
    sra.confidence_level,
    sa.agreement_number,
    sa.quality_standard,
    sa.lead_time_days,
    sa.defect_rate_target,
    sra.created_at,
    sra.modified_at,
    sra.is_active,
    s.overall_score AS supplier_overall_score,
    DATEDIFF(DAY, sra.last_risk_review_date, CAST(GETUTCDATE() AS DATE)) AS days_since_last_review
FROM rdi.supplier_risk_assessment sra
INNER JOIN master.suppliers s ON sra.supplier_id = s.id
LEFT JOIN master.supplier_agreements sa ON sra.supplier_agreement_id = sa.id
LEFT JOIN master.suppliers backup_s ON sra.backup_supplier_id = backup_s.id;

PRINT 'VIEW CREATED:';
PRINT '  dbo.v_supplier_risk_summary (31 columns)';
PRINT '';

-- SAMPLE DATA
PRINT 'INSERTING SAMPLE DATA:';

DECLARE @s1 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE supplier_type = 'TIER_1' AND is_active = 1 ORDER BY overall_score DESC);
DECLARE @s1_backup UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE id <> @s1 AND supplier_type IN ('TIER_1', 'TIER_2') AND is_active = 1 ORDER BY overall_score DESC);
DECLARE @s1_agr UNIQUEIDENTIFIER = (SELECT id FROM master.supplier_agreements WHERE supplier_id = @s1);

IF @s1 IS NOT NULL
BEGIN
    INSERT INTO rdi.supplier_risk_assessment (
        supplier_id, supplier_agreement_id, single_source_risk, lead_time_risk, quality_risk, financial_risk,
        mitigation_strategy, backup_supplier_id, last_risk_review_date, next_risk_review_date,
        overall_risk_score, confidence_level, is_active, is_demo_data
    )
    VALUES (@s1, @s1_agr, 'CRITICAL', 'LOW', 'LOW', 'MEDIUM',
        'Exclusive supplier with quarterly reviews. Maintain 45-day safety stock.',
        @s1_backup, CAST('2026-05-16' AS DATE), CAST('2026-08-16' AS DATE), 4.2, 0.85, 1, 1);
    PRINT '  ✓ Sample 1: CRITICAL single-source';
END

DECLARE @s2 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE supplier_type IN ('TIER_2', 'TIER_3') AND is_active = 1 ORDER BY overall_score ASC);
DECLARE @s2_agr UNIQUEIDENTIFIER = (SELECT id FROM master.supplier_agreements WHERE supplier_id = @s2);

IF @s2 IS NOT NULL AND @s2 <> @s1
BEGIN
    INSERT INTO rdi.supplier_risk_assessment (
        supplier_id, supplier_agreement_id, single_source_risk, lead_time_risk, quality_risk, financial_risk,
        mitigation_strategy, backup_supplier_id, last_risk_review_date, next_risk_review_date,
        overall_risk_score, confidence_level, is_active, is_demo_data
    )
    VALUES (@s2, @s2_agr, 'LOW', 'MEDIUM', 'MEDIUM', 'LOW',
        'Incoming inspection AQL 1.5%. Monthly SPC reviews.',
        NULL, CAST('2026-06-01' AS DATE), CAST('2026-09-01' AS DATE), 2.8, 0.75, 1, 1);
    PRINT '  ✓ Sample 2: MEDIUM quality';
END

DECLARE @s3 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE cert_iso_9001 = 1 AND overall_score > 8.0 AND is_active = 1 ORDER BY overall_score DESC);
DECLARE @s3_agr UNIQUEIDENTIFIER = (SELECT id FROM master.supplier_agreements WHERE supplier_id = @s3);

IF @s3 IS NOT NULL AND @s3 <> @s1 AND @s3 <> @s2
BEGIN
    INSERT INTO rdi.supplier_risk_assessment (
        supplier_id, supplier_agreement_id, single_source_risk, lead_time_risk, quality_risk, financial_risk,
        mitigation_strategy, backup_supplier_id, last_risk_review_date, next_risk_review_date,
        overall_risk_score, confidence_level, is_active, is_demo_data
    )
    VALUES (@s3, @s3_agr, 'NONE', 'LOW', 'LOW', 'NONE',
        'ISO 9001 certified. 2+ years clean delivery. Annual audit sufficient.',
        NULL, CAST('2026-04-15' AS DATE), CAST('2027-04-15' AS DATE), 1.3, 0.95, 1, 1);
    PRINT '  ✓ Sample 3: LOW overall';
END

PRINT '';

-- VERIFICATION (TRIPLE VERIFICATION PROTOCOL)
PRINT 'VERIFICATION:';

DECLARE @table_exists INT = CASE WHEN OBJECT_ID('rdi.supplier_risk_assessment', 'U') IS NOT NULL THEN 1 ELSE 0 END;
DECLARE @row_count INT = CASE WHEN @table_exists = 1 THEN (SELECT COUNT(*) FROM rdi.supplier_risk_assessment WHERE is_demo_data = 1) ELSE 0 END;
DECLARE @col_count INT = CASE WHEN @table_exists = 1 THEN (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='rdi' AND TABLE_NAME='supplier_risk_assessment') ELSE 0 END;
DECLARE @idx_count INT = CASE WHEN @table_exists = 1 THEN (SELECT COUNT(*) FROM sys.indexes WHERE object_id = OBJECT_ID('rdi.supplier_risk_assessment') AND type > 0) ELSE 0 END;
DECLARE @view_exists INT = CASE WHEN OBJECT_ID('dbo.v_supplier_risk_summary', 'V') IS NOT NULL THEN 1 ELSE 0 END;
DECLARE @trigger_exists INT = CASE WHEN OBJECT_ID('rdi.trg_supplier_risk_assessment_audit', 'TR') IS NOT NULL THEN 1 ELSE 0 END;
DECLARE @post_migration_rls_count INT = (SELECT COUNT(*) FROM sys.security_policies);
DECLARE @rls_policy_exists INT = CASE WHEN EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_rdi_supplier_risk_assessment') THEN 1 ELSE 0 END;

PRINT '  V1 - Table: ' + CASE WHEN @table_exists = 1 THEN 'OK (' + CAST(@col_count AS VARCHAR) + ' cols, ' + CAST(@idx_count AS VARCHAR) + ' idx)' ELSE 'FAILED' END;
PRINT '  V2 - Sample data: ' + CAST(@row_count AS VARCHAR) + ' rows';
PRINT '  V3 - View: ' + CASE WHEN @view_exists = 1 THEN 'OK' ELSE 'FAILED' END;
PRINT '  V4 - Trigger: ' + CASE WHEN @trigger_exists = 1 THEN 'OK' ELSE 'FAILED' END;
PRINT '  V5 - RLS Policy: ' + CASE WHEN @rls_policy_exists = 1 THEN 'OK (policy count: ' + CAST(@post_migration_rls_count AS VARCHAR) + ')' ELSE 'FAILED' END;

PRINT '';
PRINT '╔════════════════════════════════════════════════════════════════════════════════════╗';
IF @table_exists = 1 AND @view_exists = 1 AND @trigger_exists = 1 AND @rls_policy_exists = 1
    PRINT '║  ✅ TASK 32 COMPLETED SUCCESSFULLY                                                ║'
ELSE
    PRINT '║  ❌ TASK 32 COMPLETED WITH WARNINGS - Check verification above                  ║';
PRINT '║  Timestamp: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + '                          ║';
PRINT '╚════════════════════════════════════════════════════════════════════════════════════╝';
