-- MIGRATION 213: Audit Ledger Schema Consolidation
-- PROMPT 1: Verificación de Hechos - centralize audit_ledger
-- Created: 2026-04-19

USE PaverBD_STAGING;

-- Step 1: Verify audit schema exists
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'audit')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA audit';
    PRINT 'Audit schema created';
END

-- Step 2: Create audit.audit_ledger if not exists
IF NOT EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='audit' AND TABLE_NAME='audit_ledger'
)
BEGIN
    CREATE TABLE audit.audit_ledger (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        entity_type NVARCHAR(100) NOT NULL,
        entity_id UNIQUEIDENTIFIER,
        action NVARCHAR(50) NOT NULL,
        changed_by UNIQUEIDENTIFIER,
        timestamp DATETIME2 DEFAULT GETUTCDATE(),
        details NVARCHAR(MAX),
        company_id UNIQUEIDENTIFIER,
        is_active BIT DEFAULT 1
    );

    -- Add indexes
    CREATE INDEX idx_audit_entity ON audit.audit_ledger(entity_type, entity_id);
    CREATE INDEX idx_audit_timestamp ON audit.audit_ledger(timestamp);
    CREATE INDEX idx_audit_company ON audit.audit_ledger(company_id);

    PRINT 'audit.audit_ledger table created';
END

-- Step 3: Copy data from maintenance.audit_ledger if exists and different
IF EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='audit_ledger'
)
BEGIN
    BEGIN TRANSACTION;

    INSERT INTO audit.audit_ledger
    SELECT * FROM maintenance.audit_ledger
    WHERE NOT EXISTS (SELECT 1 FROM audit.audit_ledger WHERE id = maintenance.audit_ledger.id);

    PRINT CONCAT('Copied ', @@ROWCOUNT, ' records to audit.audit_ledger');

    -- Drop old table
    DROP TABLE maintenance.audit_ledger;
    PRINT 'Dropped maintenance.audit_ledger';

    COMMIT TRANSACTION;
END

PRINT 'MIGRATION 213 COMPLETED: Audit schema consolidated';
