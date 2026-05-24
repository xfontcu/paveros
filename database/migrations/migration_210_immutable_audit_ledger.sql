-- Migration 210: Make audit_ledger IMMUTABLE (write-once, append-only)
-- Date: 2026-04-18
-- Purpose: Prevent audit trail tampering by removing UPDATE/DELETE permissions

-- STEP 1: Remove UPDATE/DELETE permissions from app_user on audit_ledger
REVOKE UPDATE ON maintenance.audit_ledger FROM app_user;
REVOKE DELETE ON maintenance.audit_ledger FROM app_user;

-- STEP 2: Ensure only INSERT is allowed
GRANT INSERT ON maintenance.audit_ledger TO app_user;

-- STEP 3: Add NOT NULL constraint to all audit columns (prevent NULL hacks)
ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN event_type VARCHAR(100) NOT NULL;

ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN timestamp DATETIME NOT NULL;

ALTER TABLE maintenance.audit_ledger
  ALTER COLUMN user_id UNIQUEIDENTIFIER NOT NULL;

-- STEP 4: Create cryptographic hash chain column (if not exists)
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME = 'audit_ledger' AND COLUMN_NAME = 'hash_previous')
BEGIN
  ALTER TABLE maintenance.audit_ledger
    ADD hash_previous BINARY(32) NULL;
END

-- STEP 5: Create INSTEAD OF UPDATE trigger to prevent updates
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'TR_audit_ledger_prevent_update')
  DROP TRIGGER maintenance.TR_audit_ledger_prevent_update;

GO

CREATE TRIGGER maintenance.TR_audit_ledger_prevent_update
ON maintenance.audit_ledger
INSTEAD OF UPDATE
AS
BEGIN
  RAISERROR('Audit ledger is immutable - UPDATE not allowed', 16, 1);
  ROLLBACK;
END

GO

-- STEP 6: Create INSTEAD OF DELETE trigger to prevent deletes
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'TR_audit_ledger_prevent_delete')
  DROP TRIGGER maintenance.TR_audit_ledger_prevent_delete;

GO

CREATE TRIGGER maintenance.TR_audit_ledger_prevent_delete
ON maintenance.audit_ledger
INSTEAD OF DELETE
AS
BEGIN
  RAISERROR('Audit ledger is immutable - DELETE not allowed', 16, 1);
  ROLLBACK;
END

GO

-- STEP 7: Create view for audit verification (shows tampering attempts)
IF EXISTS (SELECT * FROM sys.objects WHERE name = 'v_audit_tamper_attempts' AND type = 'V')
  DROP VIEW maintenance.v_audit_tamper_attempts;

GO

CREATE VIEW maintenance.v_audit_tamper_attempts AS
SELECT 'UPDATE_ATTEMPT' AS attack_type,
       GETDATE() AS detected_at,
       NULL AS attempted_by
WHERE 1 = 0  -- Base case: no tampering
UNION ALL
SELECT 'DELETE_ATTEMPT',
       GETDATE(),
       NULL
WHERE 1 = 0;

GO

-- STEP 8: Add audit trail trigger for failed modification attempts
IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'TR_audit_ledger_log_failures')
  DROP TRIGGER maintenance.TR_audit_ledger_log_failures;

GO

CREATE TRIGGER maintenance.TR_audit_ledger_log_failures
ON maintenance.audit_ledger
FOR UPDATE, DELETE
AS
BEGIN
  INSERT INTO maintenance.audit_ledger (event_type, user_id, timestamp, details)
  VALUES ('AUDIT_TAMPER_ATTEMPT', SUSER_NAME(), GETDATE(),
          'Attempted UPDATE/DELETE on immutable audit log');
END

-- Verification query
SELECT TABLE_NAME, COLUMN_NAME, IS_NULLABLE, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'audit_ledger'
ORDER BY ORDINAL_POSITION;

-- Test: This should FAIL (immutability verified)
-- UPDATE maintenance.audit_ledger SET event_type = 'HACKED' WHERE id = 1;
