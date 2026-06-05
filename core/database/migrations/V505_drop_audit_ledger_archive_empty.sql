-- =============================================================================
-- V505 — DROP maintenance.audit_ledger_archive (0 rows, 0 deps)
-- =============================================================================
-- Director 2026-05-27: cierre tema "40 audit_ledger drift cross-schema" — Fase 1.
--
-- Estado pre-flight:
--   • dbo.audit_ledger              5,551,555 rows (V430 canonical)
--   • maintenance.audit_ledger        375 rows (legacy pre-V430, deuda Director)
--   • audit.audit_ledger                2 rows (test fixture 2026-04-20)
--   • compliance.audit_ledger           0 rows (gap7_compliance.py código zombi)
--   • maintenance.audit_ledger_archive  0 rows ← TARGET (safe DROP)
--
-- Solo se elimina lo que pasa los 5 chequeos perfección:
--   ✅ 0 filas
--   ✅ 0 dependencias SQL (vw_audit_ledger_archive_candidates apunta a la TABLA
--      `maintenance.audit_ledger` — es lista de candidatos a archivar, no destino)
--   ✅ 0 código vivo referencia la tabla destino
--   ✅ 0 RLS policies
--   ✅ 0 FKs salientes/entrantes
--
-- Pendientes Director sesión dedicada audit drift:
--   • Migración ETL 377 rows (audit:2 + maintenance:375) → dbo.audit_ledger
--     con JSON dump por incompatibilidad columnas (audit immutable principle)
--   • DROP compliance.audit_ledger BLOQUEADO por gap7_compliance.py
--     (servicio rota con columnas inexistentes: change_timestamp,
--      is_sensitive_data, hash_chain_valid, approval_status) — deuda CRITICAL
--   • DROP audit.audit_ledger + maintenance.audit_ledger tras migración ETL

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V505 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Pre-flight verificación ───────────────────────────────────────────
DECLARE @rows BIGINT;
SELECT @rows = SUM(rows) FROM sys.partitions WHERE object_id=OBJECT_ID('maintenance.audit_ledger_archive') AND index_id<=1;
IF @rows IS NULL
BEGIN
    PRINT '  [V505 PRE] Tabla NO existe — skip idempotente';
END
ELSE IF @rows > 0
BEGIN
    PRINT CONCAT('  [V505 PRE] ABORT — tabla con ', @rows, ' filas (esperaba 0)');
    THROW 50505, 'V505 abort: audit_ledger_archive con datos, no es safe drop', 1;
END
ELSE
BEGIN
    PRINT '  [V505 PRE] Tabla vacía (0 rows) — safe DROP';
END

-- ─── F2. DROP ───────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS maintenance.audit_ledger_archive;
PRINT '  [V505 F2] maintenance.audit_ledger_archive DROP';

-- ─── F3. Post-flight ───────────────────────────────────────────────────────
DECLARE @post INT;
SELECT @post = COUNT(*) FROM sys.tables
WHERE name='audit_ledger_archive' AND SCHEMA_NAME(schema_id)='maintenance';
PRINT CONCAT('  [V505 POST] Tabla restante (esperado 0): ', @post);

-- Migration history
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('505', 'V505_drop_audit_ledger_archive_empty.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V505 COMMIT ════';
GO
