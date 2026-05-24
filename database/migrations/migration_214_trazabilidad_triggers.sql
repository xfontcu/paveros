-- MIGRATION 214: Trazabilidad Triggers Complete
-- PROMPT 3: Trazabilidad Producción - add 3 missing triggers
-- Created: 2026-04-19

USE PaverBD;

-- Trigger 1: Audit machine changes (engineering)
CREATE TRIGGER engineering.trg_audit_machine_changes
ON engineering.machines
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
  SET NOCOUNT ON;

  INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
  SELECT
    'MACHINE',
    COALESCE(i.id, d.id),
    CASE WHEN i.id IS NOT NULL AND d.id IS NULL THEN 'INSERT'
         WHEN i.id IS NOT NULL AND d.id IS NOT NULL THEN 'UPDATE'
         ELSE 'DELETE' END,
    CAST(SUSER_NAME() AS UNIQUEIDENTIFIER),
    GETUTCDATE(),
    CONCAT('Machine: ', COALESCE(i.name, d.name)),
    COALESCE(i.company_id, d.company_id)
  FROM inserted i
  FULL OUTER JOIN deleted d ON i.id = d.id;
END;

-- Trigger 2: Audit supplier changes (master)
CREATE TRIGGER master.trg_audit_supplier_changes
ON master.suppliers
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
  SET NOCOUNT ON;

  INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
  SELECT
    'SUPPLIER',
    COALESCE(i.id, d.id),
    CASE WHEN i.id IS NOT NULL AND d.id IS NULL THEN 'INSERT'
         WHEN i.id IS NOT NULL AND d.id IS NOT NULL THEN 'UPDATE'
         ELSE 'DELETE' END,
    CAST(SUSER_NAME() AS UNIQUEIDENTIFIER),
    GETUTCDATE(),
    CONCAT('Supplier: ', COALESCE(i.name, d.name), ' | Compliance: ', COALESCE(i.compliance_status, d.compliance_status)),
    COALESCE(i.company_id, d.company_id)
  FROM inserted i
  FULL OUTER JOIN deleted d ON i.id = d.id;
END;

-- Trigger 3: Audit quality changes (quality)
CREATE TRIGGER quality.trg_audit_quality_changes
ON quality.non_conformities
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
  SET NOCOUNT ON;

  INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
  SELECT
    'NON_CONFORMITY',
    COALESCE(i.id, d.id),
    CASE WHEN i.id IS NOT NULL AND d.id IS NULL THEN 'INSERT'
         WHEN i.id IS NOT NULL AND d.id IS NOT NULL THEN 'UPDATE'
         ELSE 'DELETE' END,
    CAST(SUSER_NAME() AS UNIQUEIDENTIFIER),
    GETUTCDATE(),
    CONCAT('NC Status: ', COALESCE(i.status, d.status), ' | Severity: ', COALESCE(CAST(i.severity AS NVARCHAR), CAST(d.severity AS NVARCHAR))),
    COALESCE(i.company_id, d.company_id)
  FROM inserted i
  FULL OUTER JOIN deleted d ON i.id = d.id;
END;

PRINT 'MIGRATION 214 COMPLETED: 3 trazabilidad triggers created';
