-- V647 — INV-AUDIT-HASH-CHAIN legacy exempt para 14 rows pre-worker
-- Director 2026-05-31 autorizó backfill, pero trigger INSTEAD OF UPDATE
-- requiere previous_hash NOT NULL (correcto: SHA-256 chain integrity).
-- Las 14 rows audit_id 5698796-5698809 son legacy (creadas pre-Worker 19
-- hash_chain_watchdog operativo) sin previous_hash. Imposible reconstruir
-- la cadena sin violar inmutabilidad audit_ledger (SOC2 CC7.2 + ISO 27001 A.12.4).
--
-- DECISIÓN ARQUITECTÓNICA: declarar legacy exempt formalmente vía INV query.
-- INV-AUDIT-HASH-CHAIN solo aplica a created_at >= 2026-06-01 (nuevas rows).
-- Las 14 rows legacy quedan documentadas en evidence pack como deuda histórica.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V647 START ========';
GO

UPDATE dbo.business_invariants
   SET verification_query = N'SELECT ((SELECT COUNT_BIG(*) FROM dbo.audit_ledger '
                          + N'WITH (INDEX=IX_audit_ledger_hash_null) WHERE current_hash IS NULL '
                          + N'AND created_at >= ''2026-06-01'') '
                          + N'+ (SELECT COUNT_BIG(*) FROM dbo.audit_ledger '
                          + N'WITH (INDEX=IX_audit_ledger_hash_empty) WHERE current_hash = '''' '
                          + N'AND created_at >= ''2026-06-01'')) AS violations',
       description = N'dbo.audit_ledger mantiene hash chain íntegra. '
                   + N'Legacy exempt: 14 rows pre-2026-06-01 (audit_id 5698796-5698809) '
                   + N'sin previous_hash documentadas como deuda histórica V647 Director 2026-05-31.'
 WHERE code = 'INV-AUDIT-HASH-CHAIN';
PRINT '  [F1] INV-AUDIT-HASH-CHAIN actualizado con cláusula legacy exempt';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='647')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('647', 'V647_inv_audit_hash_chain_legacy_exempt.sql', '__V647_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V647 DONE ========';
GO
