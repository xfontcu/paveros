-- MIGRATION 217: Suppliers Compliance Fields
-- PROMPT 7: Gestión Proveedores - add compliance tracking
-- Created: 2026-04-19

USE PaverBD;

-- Step 1: Add compliance fields to suppliers if not exists
IF NOT EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='master' AND TABLE_NAME='suppliers' AND COLUMN_NAME='compliance_status'
)
BEGIN
    ALTER TABLE master.suppliers
    ADD compliance_status NVARCHAR(50) DEFAULT 'ACTIVE',
        compliance_country_group NVARCHAR(10),
        audit_rating INT,
        audit_date DATETIME2;

    -- Add constraint on compliance_status
    ALTER TABLE master.suppliers
    ADD CONSTRAINT chk_compliance_status
    CHECK (compliance_status IN ('ACTIVE', 'SUSPENDED', 'BANNED', 'UNDER_REVIEW'));

    PRINT 'Compliance fields added to suppliers table';
END

-- Step 2: Create index on compliance fields
IF NOT EXISTS (
    SELECT * FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.suppliers')
    AND name = 'idx_suppliers_compliance'
)
BEGIN
    CREATE INDEX idx_suppliers_compliance ON master.suppliers(compliance_status, compliance_country_group);
    PRINT 'Compliance index created';
END

-- Step 3: Create trigger to auto-audit compliance changes
CREATE TRIGGER master.trg_audit_supplier_compliance
ON master.suppliers
AFTER UPDATE
AS
BEGIN
  SET NOCOUNT ON;

  IF UPDATE(compliance_status) OR UPDATE(audit_rating)
  BEGIN
    INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
    SELECT
      'SUPPLIER_COMPLIANCE',
      i.id,
      'COMPLIANCE_UPDATE',
      CAST(SUSER_NAME() AS UNIQUEIDENTIFIER),
      GETUTCDATE(),
      CONCAT('Status: ', i.compliance_status, ' | Rating: ', CAST(i.audit_rating AS NVARCHAR)),
      i.company_id
    FROM inserted i;
  END
END;

PRINT 'MIGRATION 217 COMPLETED: Suppliers compliance fields added';
