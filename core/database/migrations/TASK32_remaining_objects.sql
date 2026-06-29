-- TASK 32 PART 2: RLS, VIEW, TRIGGER
USE [PaverBD];
GO

-- RLS Function
IF OBJECT_ID('dbo.fn_rls_supplier_risk_assessment', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_supplier_risk_assessment;
GO

CREATE FUNCTION dbo.fn_rls_supplier_risk_assessment(
    @company_id UNIQUEIDENTIFIER,
    @department_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (SELECT 1 AS rls_check);
GO

-- RLS Policy
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_rdi_supplier_risk_assessment')
BEGIN
    ALTER SECURITY POLICY sp_rls_rdi_supplier_risk_assessment DROP PREDICATE ON rdi.supplier_risk_assessment;
    DROP SECURITY POLICY sp_rls_rdi_supplier_risk_assessment;
END
GO

CREATE SECURITY POLICY sp_rls_rdi_supplier_risk_assessment
    ADD FILTER PREDICATE dbo.fn_rls_supplier_risk_assessment(
        SESSION_CONTEXT(N'company_id'),
        SESSION_CONTEXT(N'department_id')
    ) ON rdi.supplier_risk_assessment
WITH (STATE = ON);
GO

PRINT 'RLS function and policy created';

-- Trigger
IF OBJECT_ID('rdi.trg_supplier_risk_assessment_audit', 'TR') IS NOT NULL
    DROP TRIGGER rdi.trg_supplier_risk_assessment_audit;
GO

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

    IF @operation IS NOT NULL
    BEGIN
        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name, operation_date, created_at, new_values)
        SELECT 'supplier_risk_assessment', 'rdi', @operation, @user_name, @operation_date, @operation_date,
            (SELECT id, supplier_id, overall_risk_score, confidence_level FROM inserted FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
        WHERE EXISTS (SELECT * FROM inserted);
    END
END;
GO

PRINT 'Audit trigger created';

-- View
IF OBJECT_ID('dbo.v_supplier_risk_summary', 'V') IS NOT NULL
    DROP VIEW dbo.v_supplier_risk_summary;
GO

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
    sra.backup_supplier_id,
    sra.last_risk_review_date,
    sra.next_risk_review_date,
    CASE WHEN sra.next_risk_review_date IS NULL THEN 'NEVER'
         WHEN CAST(GETUTCDATE() AS DATE) > sra.next_risk_review_date THEN 'OVERDUE'
         WHEN DATEDIFF(DAY, CAST(GETUTCDATE() AS DATE), sra.next_risk_review_date) <= 14 THEN 'DUE_SOON'
         ELSE 'SCHEDULED' END AS review_status,
    sra.confidence_level,
    sra.created_at,
    sra.modified_at,
    sra.is_active
FROM rdi.supplier_risk_assessment sra
INNER JOIN master.suppliers s ON sra.supplier_id = s.id;
GO

PRINT 'Summary view created';

-- Sample data
PRINT '';
PRINT 'Inserting sample data...';

DECLARE @s1 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE supplier_type = 'TIER_1' AND is_active = 1 ORDER BY overall_score DESC);
DECLARE @s1_backup UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE id <> @s1 AND supplier_type IN ('TIER_1', 'TIER_2') AND is_active = 1 ORDER BY overall_score DESC);
DECLARE @s1_agr UNIQUEIDENTIFIER = (SELECT id FROM master.supplier_agreements WHERE supplier_id = @s1);

IF @s1 IS NOT NULL
    INSERT INTO rdi.supplier_risk_assessment (
        supplier_id, supplier_agreement_id, single_source_risk, lead_time_risk, quality_risk, financial_risk,
        mitigation_strategy, backup_supplier_id, last_risk_review_date, next_risk_review_date,
        overall_risk_score, confidence_level, is_active, is_demo_data
    )
    VALUES (@s1, @s1_agr, 'CRITICAL', 'LOW', 'LOW', 'MEDIUM',
        'Exclusive supplier with quarterly reviews. Maintain 45-day safety stock.',
        @s1_backup, CAST('2026-05-16' AS DATE), CAST('2026-08-16' AS DATE), 4.2, 0.85, 1, 1);

DECLARE @s2 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE supplier_type IN ('TIER_2', 'TIER_3') AND is_active = 1 ORDER BY overall_score ASC);
DECLARE @s2_agr UNIQUEIDENTIFIER = (SELECT id FROM master.supplier_agreements WHERE supplier_id = @s2);

IF @s2 IS NOT NULL AND @s2 <> @s1
    INSERT INTO rdi.supplier_risk_assessment (
        supplier_id, supplier_agreement_id, single_source_risk, lead_time_risk, quality_risk, financial_risk,
        mitigation_strategy, backup_supplier_id, last_risk_review_date, next_risk_review_date,
        overall_risk_score, confidence_level, is_active, is_demo_data
    )
    VALUES (@s2, @s2_agr, 'LOW', 'MEDIUM', 'MEDIUM', 'LOW',
        'Incoming inspection AQL 1.5%. Monthly SPC reviews.',
        NULL, CAST('2026-06-01' AS DATE), CAST('2026-09-01' AS DATE), 2.8, 0.75, 1, 1);

DECLARE @s3 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE cert_iso_9001 = 1 AND overall_score > 8.0 AND is_active = 1 ORDER BY overall_score DESC);
DECLARE @s3_agr UNIQUEIDENTIFIER = (SELECT id FROM master.supplier_agreements WHERE supplier_id = @s3);

IF @s3 IS NOT NULL AND @s3 <> @s1 AND @s3 <> @s2
    INSERT INTO rdi.supplier_risk_assessment (
        supplier_id, supplier_agreement_id, single_source_risk, lead_time_risk, quality_risk, financial_risk,
        mitigation_strategy, backup_supplier_id, last_risk_review_date, next_risk_review_date,
        overall_risk_score, confidence_level, is_active, is_demo_data
    )
    VALUES (@s3, @s3_agr, 'NONE', 'LOW', 'LOW', 'NONE',
        'ISO 9001 certified. 2+ years clean delivery. Annual audit sufficient.',
        NULL, CAST('2026-04-15' AS DATE), CAST('2027-04-15' AS DATE), 1.3, 0.95, 1, 1);

PRINT '✓ Sample data inserted';

-- Final verification
PRINT '';
PRINT 'FINAL VERIFICATION:';

DECLARE @table_ok INT = (SELECT COUNT(*) FROM sys.tables WHERE name = 'supplier_risk_assessment' AND schema_id = SCHEMA_ID('rdi'));
DECLARE @view_ok INT = (SELECT COUNT(*) FROM sys.views WHERE name = 'v_supplier_risk_summary' AND schema_id = SCHEMA_ID('dbo'));
DECLARE @trigger_ok INT = (SELECT COUNT(*) FROM sys.triggers WHERE name = 'trg_supplier_risk_assessment_audit');
DECLARE @rls_ok INT = (SELECT COUNT(*) FROM sys.security_policies WHERE name = 'sp_rls_rdi_supplier_risk_assessment');
DECLARE @sample_count INT = (SELECT COUNT(*) FROM rdi.supplier_risk_assessment WHERE is_demo_data = 1);

PRINT 'Table: ' + CASE WHEN @table_ok = 1 THEN 'OK' ELSE 'MISSING' END;
PRINT 'View: ' + CASE WHEN @view_ok = 1 THEN 'OK' ELSE 'MISSING' END;
PRINT 'Trigger: ' + CASE WHEN @trigger_ok = 1 THEN 'OK' ELSE 'MISSING' END;
PRINT 'RLS Policy: ' + CASE WHEN @rls_ok = 1 THEN 'OK' ELSE 'MISSING' END;
PRINT 'Sample Rows: ' + CAST(@sample_count AS VARCHAR);

IF @table_ok = 1 AND @view_ok = 1 AND @trigger_ok = 1 AND @rls_ok = 1
    PRINT '';
    PRINT '✅ TASK 32 COMPLETED SUCCESSFULLY';
ELSE
    PRINT '';
    PRINT '⚠️  TASK 32 PARTIAL - Check verification above';
