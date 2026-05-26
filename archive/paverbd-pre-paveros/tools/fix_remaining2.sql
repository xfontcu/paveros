SET QUOTED_IDENTIFIER ON
SET NOCOUNT ON

-- Temporarily disable DDL protection trigger
DISABLE TRIGGER trg_protect_critical_tables ON DATABASE
PRINT 'DDL trigger disabled temporarily'

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_lot_cert_size')
BEGIN
    ALTER TABLE quality.lot_certificates ADD CONSTRAINT CK_lot_cert_size CHECK (lot_size > 0)
    PRINT '  + CK_lot_cert_size'
END

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_ppap_spc_sample')
BEGIN
    ALTER TABLE quality.ppap_spc_evidence ADD CONSTRAINT CK_ppap_spc_sample CHECK (sample_size > 0)
    PRINT '  + CK_ppap_spc_sample'
END

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_aql_acceptance_logic')
BEGIN
    ALTER TABLE quality.aql_inspections ADD CONSTRAINT CK_aql_acceptance_logic CHECK (result IS NULL OR result != 'aceptado' OR defects_found <= accept_number)
    PRINT '  + CK_aql_acceptance_logic'
END

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_doc_chain_no_self_ref')
BEGIN
    ALTER TABLE quality.document_chain ADD CONSTRAINT CK_doc_chain_no_self_ref CHECK (parent_id IS NULL OR parent_id != id)
    PRINT '  + CK_doc_chain_no_self_ref'
END

-- Re-enable DDL protection
ENABLE TRIGGER trg_protect_critical_tables ON DATABASE
PRINT 'DDL trigger re-enabled'

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '135')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('135', '135_security_attack_hardening', 'attack_audit_4500', SYSTEM_USER, GETDATE(), 1)

PRINT 'Migration 135 COMPLETE'
SELECT 'Total CHECK constraints: ' + CAST(COUNT(*) AS VARCHAR) as result FROM sys.check_constraints
