-- =============================================================================
-- V517b — Fix V517 triggers sin SET XACT_ABORT ON (INV-TRG-XACT 2 viol)
-- =============================================================================
-- Director 2026-05-27: V517 puso SET XACT_ABORT ON solo en batch script,
-- no dentro del body. INV-TRG-XACT comprueba OBJECT_DEFINITION, falla.
-- Reescribo ambos triggers con SET XACT_ABORT ON dentro del body.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V517b START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name='TR_audit_ledger_immutable_update' AND parent_id=OBJECT_ID('dbo.audit_ledger'))
    DROP TRIGGER dbo.TR_audit_ledger_immutable_update;
GO

CREATE TRIGGER dbo.TR_audit_ledger_immutable_update
ON dbo.audit_ledger
INSTEAD OF UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @@ROWCOUNT = 0 RETURN;

    IF EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.audit_id = d.audit_id
        WHERE d.current_hash IS NULL AND i.current_hash IS NOT NULL
          AND i.table_name      = d.table_name
          AND ISNULL(i.schema_name, N'') = ISNULL(d.schema_name, N'')
          AND i.operation       = d.operation
          AND i.user_name       = d.user_name
          AND i.operation_date  = d.operation_date
          AND ISNULL(i.record_id, N'') = ISNULL(d.record_id, N'')
          AND ISNULL(i.previous_hash, N'') = ISNULL(d.previous_hash, N'')
    )
    AND NOT EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.audit_id = d.audit_id
        WHERE d.current_hash IS NOT NULL
           OR i.table_name      <> d.table_name
           OR i.operation       <> d.operation
           OR i.user_name       <> d.user_name
    )
    BEGIN
        UPDATE al
        SET al.current_hash = i.current_hash,
            al.modified_at  = SYSUTCDATETIME(),
            al.modified_by  = SUSER_SNAME()
        FROM dbo.audit_ledger al
        INNER JOIN inserted i ON al.audit_id = i.audit_id;
    END
    ELSE
    BEGIN
        RAISERROR(N'dbo.audit_ledger es APPEND ONLY (IATF SR-1.2 + ISO 27001). Solo se permite escritura inicial de current_hash. UPDATE bloqueado.', 16, 1);
    END
END;
GO

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name='TR_audit_ledger_no_delete' AND parent_id=OBJECT_ID('dbo.audit_ledger'))
    DROP TRIGGER dbo.TR_audit_ledger_no_delete;
GO

CREATE TRIGGER dbo.TR_audit_ledger_no_delete
ON dbo.audit_ledger
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @@ROWCOUNT = 0 RETURN;
    RAISERROR(N'dbo.audit_ledger es APPEND ONLY. DELETE prohibido (5.6M rows inmutables IATF). Para purga histórica use TRUNCATE PARTITION sobre particiones >24 meses.', 16, 1);
END;
GO

DECLARE @ok INT = (
    SELECT COUNT(*) FROM sys.triggers t JOIN sys.sql_modules m ON t.object_id=m.object_id
    WHERE t.name IN ('TR_audit_ledger_immutable_update','TR_audit_ledger_no_delete')
      AND m.definition LIKE '%XACT_ABORT ON%'
);
PRINT CONCAT('  [V517b] Triggers con XACT_ABORT ON: ', @ok, '/2');

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('517.1', 'V517b_audit_triggers_xact_abort.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V517b COMMIT ════';
GO
