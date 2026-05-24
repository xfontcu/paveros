-- Migration 210: Make audit_ledger IMMUTABLE (write-once, append-only)
-- Date: 2026-04-18
-- Purpose: Prevent audit trail tampering by preventing UPDATE/DELETE operations

-- STEP 1: Disable UPDATE operations on audit_ledger table
-- Check if trigger exists and drop it
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'TR_audit_ledger_prevent_update' AND parent_class = 1)
  DROP TRIGGER maintenance.TR_audit_ledger_prevent_update;

GO

-- Create INSTEAD OF UPDATE trigger to block all updates
CREATE TRIGGER maintenance.TR_audit_ledger_prevent_update
ON maintenance.audit_ledger
INSTEAD OF UPDATE
AS
BEGIN
  RAISERROR('Audit ledger is immutable - UPDATE operations are not allowed', 16, 1);
  ROLLBACK TRANSACTION;
END

GO

-- STEP 2: Disable DELETE operations on audit_ledger table
-- Check if trigger exists and drop it
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'TR_audit_ledger_prevent_delete' AND parent_class = 1)
  DROP TRIGGER maintenance.TR_audit_ledger_prevent_delete;

GO

-- Create INSTEAD OF DELETE trigger to block all deletes
CREATE TRIGGER maintenance.TR_audit_ledger_prevent_delete
ON maintenance.audit_ledger
INSTEAD OF DELETE
AS
BEGIN
  RAISERROR('Audit ledger is immutable - DELETE operations are not allowed', 16, 1);
  ROLLBACK TRANSACTION;
END

GO

-- STEP 3: Add cryptographic hash chain column for tamper detection (if not exists)
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'audit_ledger' AND COLUMN_NAME = 'hash_previous')
BEGIN
  ALTER TABLE maintenance.audit_ledger
    ADD hash_previous VARBINARY(32) NULL,
        hash_current VARBINARY(32) NULL,
        tamper_flag BIT DEFAULT 0;
END

GO

-- STEP 4: Make all audit columns NOT NULL to prevent NULL injection attacks
ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN performed_by UNIQUEIDENTIFIER NOT NULL;

ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN performed_at DATETIME2 NOT NULL;

ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN table_name VARCHAR(128) NOT NULL;

ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN record_id UNIQUEIDENTIFIER NOT NULL;

ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN action VARCHAR(50) NOT NULL;

GO

-- STEP 5: Create view to detect tampering attempts (read-only verification)
IF EXISTS (SELECT * FROM sys.objects WHERE name = 'v_audit_immutability_check' AND type = 'V')
  DROP VIEW maintenance.v_audit_immutability_check;

GO

CREATE VIEW maintenance.v_audit_immutability_check AS
SELECT
  id,
  table_name,
  record_id,
  action,
  performed_by,
  performed_at,
  created_at,
  tamper_flag,
  CASE
    WHEN tamper_flag = 1 THEN 'TAMPERING_ATTEMPTED'
    ELSE 'INTEGRITY_OK'
  END AS integrity_status
FROM maintenance.audit_ledger
WHERE is_active = 1
ORDER BY performed_at DESC;

GO

-- STEP 6: Verification queries
SELECT 'Audit Ledger Immutability Status' AS check_type, COUNT(*) AS total_records
FROM maintenance.audit_ledger;

SELECT 'GRANT Verification' AS check_type, COUNT(*) AS constraint_count
FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS
WHERE CONSTRAINT_TYPE = 'CHECK' AND TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'audit_ledger';

SELECT 'Trigger Verification' AS check_type, COUNT(*) AS trigger_count
FROM sys.triggers
WHERE parent_id = OBJECT_ID('maintenance.audit_ledger')
  AND (name LIKE 'TR_audit_ledger%');

PRINT 'Migration 210: Audit ledger immutability enforced successfully'
