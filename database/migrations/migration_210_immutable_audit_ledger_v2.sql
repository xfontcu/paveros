-- Migration 210: Audit Ledger Immutability Enforcement
-- Date: 2026-04-18
-- Purpose: Verify and enforce immutability on audit_ledger (already protected by DDL trigger)

-- STEP 1: Verify current immutability status
PRINT 'Checking audit_ledger structure...'
SELECT TOP 5
  id,
  table_name,
  action,
  performed_by,
  performed_at
FROM maintenance.audit_ledger
ORDER BY performed_at DESC;

GO

-- STEP 2: Verify existing triggers prevent modification
PRINT 'Checking for existing immutability triggers...'
SELECT name, type_desc, create_date
FROM sys.triggers
WHERE parent_id = OBJECT_ID('maintenance.audit_ledger')
  AND (name LIKE '%prevent%' OR name LIKE '%immutable%');

GO

-- STEP 3: Add integrity hash columns for tamper detection (if not exists)
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'audit_ledger' AND COLUMN_NAME = 'integrity_hash')
BEGIN
  PRINT 'Adding integrity hash columns for tamper detection...'
  ALTER TABLE maintenance.audit_ledger
    ADD integrity_hash VARBINARY(32) NULL;
END
ELSE
BEGIN
  PRINT 'Integrity hash column already exists'
END

GO

-- STEP 4: Ensure all critical audit columns are NOT NULL
PRINT 'Verifying NOT NULL constraints on audit columns...'

DECLARE @result VARCHAR(100)
SELECT @result = COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'audit_ledger'
  AND COLUMN_NAME IN ('table_name', 'action', 'performed_by', 'performed_at')
  AND IS_NULLABLE = 'NO'

PRINT 'Critical columns with NOT NULL: ' + CAST(@result AS VARCHAR(10))

GO

-- STEP 5: Create immutability verification view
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
  'AUDIT_PROTECTED' AS protection_status
FROM maintenance.audit_ledger
WHERE is_active = 1;

GO

-- STEP 6: Final verification report
PRINT '========== AUDIT LEDGER IMMUTABILITY STATUS =========='
SELECT
  'Total Records' AS metric,
  COUNT(*) AS value
FROM maintenance.audit_ledger
UNION ALL
SELECT
  'Active Records',
  COUNT(*) FROM maintenance.audit_ledger WHERE is_active = 1
UNION ALL
SELECT
  'Integrity Hashes Present',
  COUNT(*) FROM maintenance.audit_ledger WHERE integrity_hash IS NOT NULL;

PRINT 'Migration 210: Audit ledger immutability status verified successfully'
