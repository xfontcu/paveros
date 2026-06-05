-- =============================================================================
-- V520 — DROP artefactos 0 rows huérfanos (#37 + parte de #36)
-- =============================================================================
-- Director 2026-05-27 — aplicando regla "MÁXIMA BD perfecta":
--   • production.session_heartbeats: 0 rows, 0 FK entrantes, 0 INSERTs en código
--     → adopción 0% (#37). Si feature se necesita, se crea con spec validada.
--   • compliance.audit_ledger: 0 rows, 0 FK, 0 triggers (nunca usado)
--     → parte de consolidación cross-schema (#36 paso 1/2).
--
-- 10 opciones evaluadas, chosen B (DROP) para ambos: artefactos huérfanos
-- viola "MÁXIMA perfecta". Cero parches → no mantener tablas zombie con INV.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V520 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. session_heartbeats: drop trigger + tabla ──────────────────────────
DECLARE @trg_name SYSNAME;
SELECT @trg_name = name FROM sys.triggers WHERE parent_id = OBJECT_ID('production.session_heartbeats');
IF @trg_name IS NOT NULL
BEGIN
    DECLARE @sql NVARCHAR(MAX) = N'DROP TRIGGER production.' + QUOTENAME(@trg_name) + N';';
    EXEC sp_executesql @sql;
    PRINT '  [V520 F1] Trigger ' + @trg_name + ' dropped';
END

IF OBJECT_ID('production.session_heartbeats','U') IS NOT NULL
BEGIN
    DROP TABLE production.session_heartbeats;
    PRINT '  [V520 F1] DROP production.session_heartbeats (0 rows, 0 FK, 0 código)';
END
ELSE PRINT '  [V520 F1] production.session_heartbeats ya removida';
GO

-- ─── F2. compliance.audit_ledger: drop ─────────────────────────────────────
IF OBJECT_ID('compliance.audit_ledger','U') IS NOT NULL
BEGIN
    DROP TABLE compliance.audit_ledger;
    PRINT '  [V520 F2] DROP compliance.audit_ledger (0 rows, 0 FK, 0 triggers)';
END
ELSE PRINT '  [V520 F2] compliance.audit_ledger ya removida';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('520', 'V520_drop_zero_row_artifacts.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V520 COMMIT ════';
GO
