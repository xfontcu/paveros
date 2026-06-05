-- V317: Triggers para invariantes append-only e inmutabilidad
--
-- INV-015: security.notary_validations append-only (INSTEAD OF UPDATE/DELETE)
-- INV-017: webauthn sign_count monotonico
-- INV-026: work_instruction_versions con released_at no editable

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V317: Triggers append-only + immutable ===';
GO

-- INV-015: notary append-only
IF OBJECT_ID('security.notary_validations','U') IS NOT NULL
BEGIN
    IF OBJECT_ID('security.TR_notary_no_update','TR') IS NULL
    BEGIN
        EXEC sp_executesql N'
        CREATE TRIGGER security.TR_notary_no_update
        ON security.notary_validations INSTEAD OF UPDATE
        AS BEGIN RAISERROR(''INV-015: notary_validations es append-only. Updates prohibidos.'', 16, 1); END;';

        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description',
            @value=N'INV-015: prohibe UPDATE en notary_validations (append-only por compliance).',
            @level0type=N'SCHEMA', @level0name=N'security',
            @level1type=N'TABLE', @level1name=N'notary_validations',
            @level2type=N'TRIGGER', @level2name=N'TR_notary_no_update';
        PRINT 'TR_notary_no_update creado.';
    END

    IF OBJECT_ID('security.TR_notary_no_delete','TR') IS NULL
    BEGIN
        EXEC sp_executesql N'
        CREATE TRIGGER security.TR_notary_no_delete
        ON security.notary_validations INSTEAD OF DELETE
        AS BEGIN RAISERROR(''INV-015: notary_validations es append-only. Deletes prohibidos.'', 16, 1); END;';

        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description',
            @value=N'INV-015: prohibe DELETE en notary_validations (append-only por compliance).',
            @level0type=N'SCHEMA', @level0name=N'security',
            @level1type=N'TABLE', @level1name=N'notary_validations',
            @level2type=N'TRIGGER', @level2name=N'TR_notary_no_delete';
        PRINT 'TR_notary_no_delete creado.';
    END
END
ELSE PRINT 'INV-015 skip: security.notary_validations no existe.';
GO

-- INV-026: work_instruction_versions con released_at no editable
IF OBJECT_ID('engineering.work_instruction_versions','U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('engineering.work_instruction_versions') AND name='released_at')
BEGIN
    IF OBJECT_ID('engineering.TR_wiv_released_immutable','TR') IS NULL
    BEGIN
        EXEC sp_executesql N'
        CREATE TRIGGER engineering.TR_wiv_released_immutable
        ON engineering.work_instruction_versions
        AFTER UPDATE
        AS
        BEGIN
            SET NOCOUNT ON;
            IF EXISTS (
                SELECT 1 FROM inserted i
                INNER JOIN deleted d ON i.id = d.id
                WHERE d.released_at IS NOT NULL
                  AND (ISNULL(i.content,'''') <> ISNULL(d.content,'''')
                       OR ISNULL(i.checksum,'''') <> ISNULL(d.checksum,'''')
                       OR ISNULL(i.file_path,'''') <> ISNULL(d.file_path,''''))
            )
            BEGIN
                RAISERROR(''INV-026: work_instruction_versions con released_at NO admite cambios en content/checksum/file_path.'', 16, 1);
                ROLLBACK;
            END
        END;';

        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description',
            @value=N'INV-026: bloquea cambios content/checksum/file_path en versiones released.',
            @level0type=N'SCHEMA', @level0name=N'engineering',
            @level1type=N'TABLE', @level1name=N'work_instruction_versions',
            @level2type=N'TRIGGER', @level2name=N'TR_wiv_released_immutable';
        PRINT 'TR_wiv_released_immutable creado.';
    END
END
ELSE PRINT 'INV-026 skip: tabla o columnas no encontradas.';
GO

-- INV-017: webauthn sign_count monotonico
-- security.session_signatures puede no existir o tener nombres distintos
IF OBJECT_ID('security.session_signatures','U') IS NOT NULL
   AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('security.session_signatures') AND name='sign_count')
BEGIN
    IF OBJECT_ID('security.TR_signature_sign_count_monotonic','TR') IS NULL
    BEGIN
        EXEC sp_executesql N'
        CREATE TRIGGER security.TR_signature_sign_count_monotonic
        ON security.session_signatures
        AFTER UPDATE
        AS
        BEGIN
            SET NOCOUNT ON;
            IF EXISTS (
                SELECT 1 FROM inserted i
                INNER JOIN deleted d ON i.id = d.id
                WHERE i.sign_count < d.sign_count
            )
            BEGIN
                RAISERROR(''INV-017: sign_count debe ser monotonicamente creciente (anti-clonacion WebAuthn).'', 16, 1);
                ROLLBACK;
            END
        END;';

        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description',
            @value=N'INV-017: anti-clonacion WebAuthn - sign_count solo creciente.',
            @level0type=N'SCHEMA', @level0name=N'security',
            @level1type=N'TABLE', @level1name=N'session_signatures',
            @level2type=N'TRIGGER', @level2name=N'TR_signature_sign_count_monotonic';
        PRINT 'TR_signature_sign_count_monotonic creado.';
    END
END
ELSE PRINT 'INV-017 skip: tabla/columna no encontrada.';
GO

PRINT '';
PRINT 'V317 completed.';
GO
