-- V586 — Índice NONCLUSTERED audit_ledger.current_hash (cierra INV-MISSING-INDEX-MAX-IMPACT)
-- Impact estimado: 19995 (top recomendación sys.dm_db_missing_index_*)
-- Hash chain integrity checks escanean por current_hash → este índice elimina table scan.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_audit_ledger_current_hash' AND object_id=OBJECT_ID('dbo.audit_ledger'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_audit_ledger_current_hash
        ON dbo.audit_ledger(current_hash)
        WHERE current_hash IS NOT NULL;
    PRINT 'V586 — IX_audit_ledger_current_hash creado.';
END
ELSE PRINT 'V586 — índice ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='586')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('586', 'V586_idx_audit_ledger_current_hash.sql', '__V586_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
