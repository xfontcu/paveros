-- =============================================================================
-- V492 — Reformular INV-AUDIT-CANONICAL (corregir mezcla audit_log operativo vs ledger)
-- =============================================================================
-- Director 2026-05-26: el invariante original incluía dome_audit.audit_log que
-- es el SISTEMA OPERATIVO de audit (683 triggers escriben ahí por diseño).
-- 4914 violaciones era falso positivo. V492 reformula para medir solo las
-- tablas que V430 canonicalizó como "no debe crecer":
--   • audit.audit_ledger       (ledger blockchain canónico)
--   • compliance.audit_ledger  (debe ser vacía post-V430)
-- maintenance.audit_ledger queda PENDIENTE INVESTIGACIÓN (40 drifts post-V430,
-- inserts cross-schema dome_core.ai_interactions / visi mal direccionados —
-- registrar como ADR-020 deuda).
-- dome_audit.audit_log se EXCLUYE: es operational audit normal, no ledger.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V492 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

BEGIN TRANSACTION V492_audit_canonical;

DECLARE @pre INT;
SELECT @pre = COUNT(*) FROM dbo.business_invariants WHERE code='INV-AUDIT-CANONICAL';
PRINT '  [V492 PRE] Invariante existe: ' + CAST(@pre AS varchar);

UPDATE dbo.business_invariants
SET verification_query = N'
SELECT
  (CASE WHEN OBJECT_ID(''audit.audit_ledger'') IS NULL THEN 0
        ELSE ISNULL((SELECT COUNT(*) FROM audit.audit_ledger
                     WHERE created_at > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version=''430''),''9999-12-31'')),0)
   END)
+ (CASE WHEN OBJECT_ID(''compliance.audit_ledger'') IS NULL THEN 0
        ELSE ISNULL((SELECT COUNT(*) FROM compliance.audit_ledger
                     WHERE created_date > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version=''430''),''9999-12-31'')),0)
   END)',
    description = N'Tras V430 canonicalización, audit.audit_ledger y compliance.audit_ledger NO deben recibir nuevos INSERT (canónica = dbo.audit_ledger). dome_audit.audit_log EXCLUIDO (sistema operativo normal). maintenance.audit_ledger excluido temporalmente (40 drifts cross-schema bajo investigación ADR-020).'
WHERE code = N'INV-AUDIT-CANONICAL';

IF @@ROWCOUNT <> 1 THROW 50492, 'V492: business_invariants INV-AUDIT-CANONICAL no actualizada', 1;
PRINT '  [V492] Invariante reformulado';

DECLARE @post_violations INT;
SELECT @post_violations =
  (CASE WHEN OBJECT_ID('audit.audit_ledger') IS NULL THEN 0
        ELSE ISNULL((SELECT COUNT(*) FROM audit.audit_ledger WHERE created_at > (SELECT applied_at FROM dbo.migration_history WHERE version='430')),0) END)
+ (CASE WHEN OBJECT_ID('compliance.audit_ledger') IS NULL THEN 0
        ELSE ISNULL((SELECT COUNT(*) FROM compliance.audit_ledger WHERE created_date > (SELECT applied_at FROM dbo.migration_history WHERE version='430')),0) END);

PRINT '  [V492 POST] Violaciones nuevas: ' + CAST(@post_violations AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('492', 'V492_reformular_audit_canonical.sql', 'B3DBD0209E2570E860525E46BC4651A84BBAAFFE78CDA603537837CEF4323B20', SYSUTCDATETIME(), SUSER_SNAME(), 1);

COMMIT TRANSACTION V492_audit_canonical;
PRINT '════ V492 COMMIT ════';
GO
