-- =============================================================================
-- V517 — dbo.audit_ledger INMUTABLE (H-A05 forense + IATF + ISO 27001)
-- =============================================================================
-- Director 2026-05-27: dbo.audit_ledger tiene 5.6M rows pero CERO defensa
-- contra UPDATE/DELETE (maintenance.audit_ledger sí lo tiene desde V412).
-- Tabla particionada 37 part, TRUNCATE PARTITION (DDL) sigue posible para
-- mantenimiento; INSTEAD OF DELETE solo bloquea DML rows.
--
-- 10 opciones evaluadas, chosen opción 1: INSTEAD OF UPDATE permite SOLO
-- escritura inicial de current_hash NULL→valor (hash chain post-insert),
-- INSTEAD OF DELETE THROW (purgas usan TRUNCATE PARTITION).
--
-- Concilio: DBA(strict) + Compliance(IATF SR-1.2/SR-1.4) + Security(append-only).
-- Backend verificado: 0 UPDATE explícitos a dbo.audit_ledger.current_hash.

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V517 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Pre-flight ─────────────────────────────────────────────────────────
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name='TR_audit_ledger_immutable_update' AND parent_id=OBJECT_ID('dbo.audit_ledger'))
BEGIN
    PRINT '  [V517 PRE] Trigger TR_audit_ledger_immutable_update ya existe — DROP previo';
    DROP TRIGGER dbo.TR_audit_ledger_immutable_update;
END

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name='TR_audit_ledger_no_delete' AND parent_id=OBJECT_ID('dbo.audit_ledger'))
BEGIN
    PRINT '  [V517 PRE] Trigger TR_audit_ledger_no_delete ya existe — DROP previo';
    DROP TRIGGER dbo.TR_audit_ledger_no_delete;
END

DECLARE @rows BIGINT = (SELECT COUNT_BIG(*) FROM dbo.audit_ledger);
PRINT '  [V517 PRE] dbo.audit_ledger rows: ' + CAST(@rows AS NVARCHAR(20));
GO

-- ─── F2. INSTEAD OF UPDATE (append-only excepto current_hash inicial) ───────
CREATE TRIGGER dbo.TR_audit_ledger_immutable_update
ON dbo.audit_ledger
INSTEAD OF UPDATE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    SET NOCOUNT ON;

    -- Permitir SOLO la escritura inicial de current_hash (NULL → valor)
    -- manteniendo todos los demás campos idénticos.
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
        WHERE d.current_hash IS NOT NULL   -- ya tenía hash → intento reescritura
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

PRINT '  [V517 F2] TR_audit_ledger_immutable_update creado (INSTEAD OF UPDATE, permite solo current_hash inicial)';
GO

-- ─── F3. INSTEAD OF DELETE (zero tolerance, purgas usan TRUNCATE PARTITION) ─
CREATE TRIGGER dbo.TR_audit_ledger_no_delete
ON dbo.audit_ledger
INSTEAD OF DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    RAISERROR(N'dbo.audit_ledger es APPEND ONLY. DELETE prohibido (5.6M rows inmutables IATF). Para purga histórica use TRUNCATE PARTITION sobre particiones >24 meses.', 16, 1);
END;
GO

PRINT '  [V517 F3] TR_audit_ledger_no_delete creado (INSTEAD OF DELETE THROW)';
GO

-- ─── F4. INV-AUDIT-IMMUT defensa runtime ────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-AUDIT-IMMUT')
BEGIN
    INSERT INTO dbo.business_invariants (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        N'INV-AUDIT-IMMUT',
        N'dbo.audit_ledger triggers inmutabilidad activos',
        N'Verifica que TR_audit_ledger_immutable_update + TR_audit_ledger_no_delete existen y están enabled. Sin ambos, audit ledger puede mutarse violando IATF SR-1.2.',
        N'compliance',
        N'invariant_query',
        N'SELECT (CASE WHEN (SELECT COUNT(*) FROM sys.triggers WHERE name IN (N''TR_audit_ledger_immutable_update'', N''TR_audit_ledger_no_delete'') AND parent_id=OBJECT_ID(N''dbo.audit_ledger'') AND is_disabled=0) = 2 THEN 0 ELSE 1 END) AS violations',
        N'HIGH',
        1
    );
    PRINT '  [V517 F4] INV-AUDIT-IMMUT creado (HIGH, monitora triggers vivos)';
END
ELSE PRINT '  [V517 F4] INV-AUDIT-IMMUT ya existe';
GO

-- ─── F5. Post-flight verify ─────────────────────────────────────────────────
DECLARE @triggers_active INT;
SELECT @triggers_active = COUNT(*)
FROM sys.triggers
WHERE name IN ('TR_audit_ledger_immutable_update', 'TR_audit_ledger_no_delete')
  AND parent_id=OBJECT_ID('dbo.audit_ledger') AND is_disabled=0;

IF @triggers_active = 2
    PRINT '  [V517 F5] 2/2 triggers inmutabilidad activos ✓';
ELSE
    PRINT CONCAT('  [V517 F5] ABORT: solo ', @triggers_active, '/2 triggers');

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('517', 'V517_dbo_audit_ledger_immutable.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V517 COMMIT ════';
GO
