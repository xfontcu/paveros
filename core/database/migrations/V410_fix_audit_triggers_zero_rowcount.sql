-- =============================================================================
-- V410 — Fix triggers tr_*_audit que insertan NULL en audit_ledger.operation
--       cuando UPDATE/DELETE afecta 0 filas.
-- =============================================================================
-- Causa raíz:
--   Triggers AFTER INSERT, UPDATE, DELETE calculan @op con CASE basado en
--   EXISTS(inserted)/EXISTS(deleted). Si la operación no afecta filas,
--   ambas tablas virtuales están vacías → @op = NULL → INSERT en
--   audit_ledger viola NOT NULL en columna 'operation'.
--
-- Fix:
--   Añadir IF @@ROWCOUNT = 0 RETURN al inicio de cada trigger.
--   Equivalente al guard que ya tienen los triggers
--   trg_audit_engineering_* (otro estilo de auditoría).
--
-- Alcance V410:
--   Solo los 2 triggers que afectan al endpoint /api/v1/visi/full-import:
--     - engineering.tr_die_components_audit
--     - engineering.tr_part_analysis_audit
--
-- TODO ADR-019 (épica BD perfecta):
--   Hay >100 triggers similares con el mismo bug latente. Cuando se ejercite
--   alguna operación 0-row sobre ellos, fallará igual. Próxima sesión:
--   barrido masivo + ALTER TRIGGER en todos los tr_*_audit afectados.
-- =============================================================================

-- SQL Server requiere ALTER TRIGGER como primera instrucción del batch.
-- Cada ALTER va en su propio batch separado por GO; sin transacción
-- explícita global (cada GO commit implícito).
GO

ALTER TRIGGER [engineering].[tr_die_components_audit] ON [engineering].[die_components]
AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;     -- skip si la operación no afectó filas
    SET NOCOUNT ON
    DECLARE @op NVARCHAR(10) = CASE
        WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
        WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
        WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE'
    END
    IF @op IS NULL RETURN;        -- guard defensivo adicional
    DECLARE @id INT = 0
    INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
    VALUES (N'die_components', @id, @op, SYSTEM_USER, N'engineering')
END
GO

ALTER TRIGGER [engineering].[tr_part_analysis_audit] ON [engineering].[part_analysis]
AFTER INSERT, UPDATE, DELETE
AS BEGIN
    IF @@ROWCOUNT = 0 RETURN;     -- skip si la operación no afectó filas
    SET NOCOUNT ON
    DECLARE @op NVARCHAR(10) = CASE
        WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
        WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
        WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE'
    END
    IF @op IS NULL RETURN;        -- guard defensivo adicional
    DECLARE @id INT = 0
    INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
    VALUES (N'part_analysis', @id, @op, SYSTEM_USER, N'engineering')
END
GO

INSERT INTO dbo.migration_history
    (version, file_name, sha256_hash, applied_by, applied_at, succeeded)
VALUES
    (410, 'V410_fix_audit_triggers_zero_rowcount.sql',
     'pending', SYSTEM_USER, SYSDATETIME(), 1);
GO

PRINT 'V410 OK: triggers tr_die_components_audit + tr_part_analysis_audit con guard @@ROWCOUNT=0.';
GO
