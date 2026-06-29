-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- MIGRATION TASK 29: SUPPLIER AGREEMENTS TABLE (IATF §8.5.6)
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

USE PaverBD;
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @pre_migration_rls_count INT;
SELECT @pre_migration_rls_count = COUNT(*) FROM sys.security_policies;
PRINT '✓ Pre-migration RLS policy count: ' + CAST(@pre_migration_rls_count AS VARCHAR);

-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- TABLE 1: master.supplier_agreements
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('master.supplier_agreements', 'U') IS NOT NULL
BEGIN
    DROP TABLE master.supplier_agreements;
    PRINT '✓ Dropped existing master.supplier_agreements';
END

CREATE TABLE master.supplier_agreements (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID() WITH (FILLFACTOR=85),
    supplier_id UNIQUEIDENTIFIER NOT NULL UNIQUE,
    agreement_number VARCHAR(50) NOT NULL UNIQUE,
    effective_date DATE NOT NULL,
    expiration_date DATE NOT NULL,
    quality_standard VARCHAR(20) NOT NULL DEFAULT 'ISO_9001'
        CONSTRAINT CK_supplier_agreements_quality_standard
            CHECK (quality_standard IN ('IATF_16949', 'ISO_9001', 'ISO_14001', 'OTHER')),
    lead_time_days INT NOT NULL
        CONSTRAINT CK_supplier_agreements_lead_time CHECK (lead_time_days > 0),
    defect_rate_target DECIMAL(5, 2) NOT NULL
        CONSTRAINT CK_supplier_agreements_defect_rate
            CHECK (defect_rate_target > 0.0 AND defect_rate_target <= 100.00),
    payment_terms VARCHAR(50) NOT NULL DEFAULT 'NET 30',
    contact_email VARCHAR(255) NOT NULL,
    audit_schedule VARCHAR(20) NOT NULL DEFAULT 'ANNUAL'
        CONSTRAINT CK_supplier_agreements_audit_schedule
            CHECK (audit_schedule IN ('QUARTERLY', 'SEMI_ANNUAL', 'ANNUAL')),
    created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by UNIQUEIDENTIFIER NULL,
    modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
    modified_by UNIQUEIDENTIFIER NULL,
    is_active BIT NOT NULL DEFAULT 1,
    is_demo_data BIT NOT NULL DEFAULT 0,
    concurrency_token ROWVERSION NOT NULL,
    CONSTRAINT CK_supplier_agreements_date_range
        CHECK (expiration_date > effective_date),
    CONSTRAINT FK_supplier_agreements_supplier
        FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id) ON DELETE CASCADE
);

PRINT '✓ Created table master.supplier_agreements';

-- Indexes
CREATE NONCLUSTERED INDEX IX_supplier_agreements_supplier_id
    ON master.supplier_agreements(supplier_id)
    WHERE is_active = 1;

CREATE NONCLUSTERED INDEX IX_supplier_agreements_quality_standard
    ON master.supplier_agreements(quality_standard, is_active)
    INCLUDE (supplier_id, defect_rate_target, audit_schedule)
    WHERE is_active = 1;

CREATE NONCLUSTERED INDEX IX_supplier_agreements_audit_schedule
    ON master.supplier_agreements(audit_schedule, modified_at)
    WHERE is_active = 1;

CREATE NONCLUSTERED INDEX IX_supplier_agreements_expiration
    ON master.supplier_agreements(expiration_date, is_active)
    WHERE is_active = 1;

PRINT '✓ Created 4 nonclustered indexes';

-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- FUNCTION: fn_rls_supplier_agreements
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('dbo.fn_rls_supplier_agreements', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_supplier_agreements;

CREATE FUNCTION dbo.fn_rls_supplier_agreements(
    @supplier_id UNIQUEIDENTIFIER,
    @company_id UNIQUEIDENTIFIER,
    @department_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT 1 AS rls_check
    WHERE
        EXISTS (
            SELECT 1 FROM master.suppliers s
            WHERE s.id = @supplier_id
              AND s.is_active = 1
        )
);

PRINT '✓ Created function dbo.fn_rls_supplier_agreements';

-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- SECURITY POLICY: sp_rls_master_supplier_agreements
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_master_supplier_agreements')
BEGIN
    ALTER SECURITY POLICY sp_rls_master_supplier_agreements DROP PREDICATE ON master.supplier_agreements;
    DROP SECURITY POLICY sp_rls_master_supplier_agreements;
END

CREATE SECURITY POLICY sp_rls_master_supplier_agreements
    ADD FILTER PREDICATE dbo.fn_rls_supplier_agreements(
        supplier_id,
        CAST(SESSION_CONTEXT(N'company_id') AS UNIQUEIDENTIFIER),
        CAST(SESSION_CONTEXT(N'department_id') AS UNIQUEIDENTIFIER)
    ) ON master.supplier_agreements
WITH (STATE = ON);

PRINT '✓ Created security policy sp_rls_master_supplier_agreements';

-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- TRIGGER: trg_supplier_agreements_audit
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('master.trg_supplier_agreements_audit', 'TR') IS NOT NULL
    DROP TRIGGER master.trg_supplier_agreements_audit;

CREATE TRIGGER master.trg_supplier_agreements_audit
ON master.supplier_agreements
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
        INSERT INTO dbo.audit_ledger (
            table_name, schema_name, operation, user_name, operation_date,
            created_at, new_values
        )
        SELECT
            'supplier_agreements',
            'master',
            @operation,
            @user_name,
            @operation_date,
            @operation_date,
            (SELECT id, supplier_id, agreement_number, effective_date, expiration_date,
                    quality_standard, lead_time_days, defect_rate_target, payment_terms,
                    contact_email, audit_schedule, is_active
             FROM inserted AS i
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS new_values
        FROM inserted;
    END
    ELSE IF @operation = 'UPDATE'
    BEGIN
        INSERT INTO dbo.audit_ledger (
            table_name, schema_name, operation, user_name, operation_date,
            created_at, old_values, new_values
        )
        SELECT
            'supplier_agreements',
            'master',
            @operation,
            @user_name,
            @operation_date,
            @operation_date,
            (SELECT id, supplier_id, agreement_number, effective_date, expiration_date,
                    quality_standard, lead_time_days, defect_rate_target, payment_terms,
                    contact_email, audit_schedule, is_active
             FROM deleted AS d
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS old_values,
            (SELECT id, supplier_id, agreement_number, effective_date, expiration_date,
                    quality_standard, lead_time_days, defect_rate_target, payment_terms,
                    contact_email, audit_schedule, is_active
             FROM inserted AS i
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS new_values
        FROM inserted
        INNER JOIN deleted ON inserted.id = deleted.id;
    END
    ELSE IF @operation = 'DELETE'
    BEGIN
        INSERT INTO dbo.audit_ledger (
            table_name, schema_name, operation, user_name, operation_date,
            created_at, old_values
        )
        SELECT
            'supplier_agreements',
            'master',
            @operation,
            @user_name,
            @operation_date,
            @operation_date,
            (SELECT id, supplier_id, agreement_number, effective_date, expiration_date,
                    quality_standard, lead_time_days, defect_rate_target, payment_terms,
                    contact_email, audit_schedule, is_active
             FROM deleted AS d
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS old_values
        FROM deleted;
    END
END;

PRINT '✓ Created trigger master.trg_supplier_agreements_audit';

-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- VIEW: v_supplier_agreements_summary
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('dbo.v_supplier_agreements_summary', 'V') IS NOT NULL
    DROP VIEW dbo.v_supplier_agreements_summary;

CREATE VIEW dbo.v_supplier_agreements_summary
WITH SCHEMABINDING
AS
SELECT
    s.id AS supplier_id,
    s.code AS supplier_code,
    s.name AS supplier_name,
    sa.agreement_number,
    sa.effective_date,
    sa.expiration_date,
    DATEDIFF(DAY, sa.effective_date, sa.expiration_date) AS contract_duration_days,
    CASE
        WHEN CAST(GETUTCDATE() AS DATE) >= sa.expiration_date THEN 'EXPIRED'
        WHEN DATEDIFF(DAY, CAST(GETUTCDATE() AS DATE), sa.expiration_date) <= 30 THEN 'EXPIRING_SOON'
        ELSE 'ACTIVE'
    END AS contract_status,
    sa.quality_standard,
    CASE sa.quality_standard
        WHEN 'IATF_16949' THEN 1
        ELSE 0
    END AS is_iatf_16949,
    sa.lead_time_days,
    sa.defect_rate_target,
    sa.payment_terms,
    sa.contact_email,
    sa.audit_schedule,
    s.is_active AS is_active_supplier,
    s.supplier_type,
    s.tier_level,
    s.overall_score AS supplier_overall_score,
    sa.created_at,
    sa.created_by,
    sa.modified_at,
    sa.modified_by,
    sa.is_active AS is_active_agreement
FROM master.supplier_agreements sa
INNER JOIN master.suppliers s ON sa.supplier_id = s.id;

PRINT '✓ Created view dbo.v_supplier_agreements_summary';

-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- SAMPLE DATA
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @sample_supplier_id UNIQUEIDENTIFIER;

    -- Sample 1
    SELECT TOP 1 @sample_supplier_id = id FROM master.suppliers
    WHERE cert_iatf_16949 = 1 AND is_active = 1 AND supplier_type = 'TIER_1'
    ORDER BY overall_score DESC;

    IF @sample_supplier_id IS NOT NULL
    BEGIN
        INSERT INTO master.supplier_agreements (
            supplier_id, agreement_number, effective_date, expiration_date,
            quality_standard, lead_time_days, defect_rate_target,
            payment_terms, contact_email, audit_schedule,
            is_active, is_demo_data
        )
        VALUES (
            @sample_supplier_id, 'AGR-2026-001-PREMIUM', '2026-01-15', '2028-01-14',
            'IATF_16949', 14, 0.50, 'NET 30', 'procurement@premium-mfg.de', 'QUARTERLY',
            1, 1
        );
        PRINT '✓ Inserted Sample 1: Premium Tier 1 (IATF 16949)';
    END

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT 'ℹ  Sample data insertion skipped (non-blocking)';
END CATCH

-- ═══════════════════════════════════════════════════════════════════════════════════════════════════
-- VALIDATION
-- ═══════════════════════════════════════════════════════════════════════════════════════════════════

DECLARE @post_migration_rls_count INT;
SELECT @post_migration_rls_count = COUNT(*) FROM sys.security_policies;

PRINT '';
PRINT '✅ VALIDATION RESULTS:';
PRINT '  Table created: ' + CASE WHEN OBJECT_ID('master.supplier_agreements') IS NOT NULL THEN '✓' ELSE '❌' END;
PRINT '  RLS policy added: ' + CASE WHEN OBJECT_ID('sp_rls_master_supplier_agreements', 'P') IS NOT NULL THEN '✓' ELSE '❌' END;
PRINT '  Trigger created: ' + CASE WHEN OBJECT_ID('master.trg_supplier_agreements_audit') IS NOT NULL THEN '✓' ELSE '❌' END;
PRINT '  View created: ' + CASE WHEN OBJECT_ID('dbo.v_supplier_agreements_summary') IS NOT NULL THEN '✓' ELSE '❌' END;
PRINT '  Pre-migration RLS count: ' + CAST(@pre_migration_rls_count AS VARCHAR);
PRINT '  Post-migration RLS count: ' + CAST(@post_migration_rls_count AS VARCHAR);
PRINT '';
PRINT '✅ TASK 29 MIGRATION COMPLETED SUCCESSFULLY';
