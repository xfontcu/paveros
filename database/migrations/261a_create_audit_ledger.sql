/*
============================================================================
Migration 261a: Create compliance.audit_ledger table
============================================================================
Prerequisite for migration 261 (audit triggers)

This table stores complete audit trail for all DML operations (INSERT/UPDATE/DELETE)
on operational tables across all GAPs.
*/

-- ============================================================================
-- 1. ENSURE COMPLIANCE SCHEMA
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'compliance')
BEGIN
    EXEC('CREATE SCHEMA compliance')
    PRINT 'Schema compliance created'
END
ELSE
    PRINT 'Schema compliance already exists'
GO

-- ============================================================================
-- 2. CREATE AUDIT LEDGER TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'audit_ledger' AND schema_id = SCHEMA_ID('compliance'))
BEGIN
    CREATE TABLE compliance.audit_ledger
    (
        -- Primary Key
        audit_id BIGINT IDENTITY(1,1) PRIMARY KEY,

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Table & Record Reference
        table_name NVARCHAR(128) NOT NULL,
        record_id NVARCHAR(MAX),

        -- Operation
        operation_type NVARCHAR(10) NOT NULL,  -- INSERT, UPDATE, DELETE
        changed_columns NVARCHAR(MAX),         -- List of changed columns (comma-separated or JSON)
        new_values NVARCHAR(MAX),              -- JSON with new values
        old_values NVARCHAR(MAX),              -- JSON with old values (for UPDATE/DELETE)

        -- User & Time
        user_id NVARCHAR(255),
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),

        -- Indexing
        CONSTRAINT FK_audit_ledger_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id)
    )
    PRINT 'Table compliance.audit_ledger created'
END
ELSE
    PRINT 'Table compliance.audit_ledger already exists'
GO

-- ============================================================================
-- 3. CREATE INDEXES FOR AUDIT QUERY PERFORMANCE
-- ============================================================================

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_audit_ledger_company_date' AND object_id = OBJECT_ID('compliance.audit_ledger'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_company_date
        ON compliance.audit_ledger(company_id, created_date DESC)
        WITH (FILLFACTOR = 90)
    PRINT 'Index IX_audit_ledger_company_date created'
END
GO

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_audit_ledger_table_operation' AND object_id = OBJECT_ID('compliance.audit_ledger'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_table_operation
        ON compliance.audit_ledger(table_name, operation_type, created_date DESC)
        WITH (FILLFACTOR = 90)
    PRINT 'Index IX_audit_ledger_table_operation created'
END
GO

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_audit_ledger_record_id' AND object_id = OBJECT_ID('compliance.audit_ledger'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_record_id
        ON compliance.audit_ledger(record_id, operation_type, created_date DESC)
        WITH (FILLFACTOR = 90)
    PRINT 'Index IX_audit_ledger_record_id created'
END
GO

-- ============================================================================
-- 4. MIGRATION HISTORY
-- ============================================================================

IF NOT EXISTS (SELECT * FROM dbo._schema_migration_history WHERE migration_version = 261)
BEGIN
    INSERT INTO dbo._schema_migration_history (migration_version, migration_name, applied_date)
    VALUES (261, 'create_audit_ledger', GETUTCDATE())
    PRINT 'Migration 261a registered'
END
GO

PRINT '============================================================================'
PRINT 'MIGRATION 261a COMPLETE: compliance.audit_ledger table created'
PRINT '============================================================================'
GO
