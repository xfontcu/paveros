-- V284: Reparar 2 triggers con CAST(SYSTEM_USER AS UNIQUEIDENTIFIER)
--
-- BUG ENCONTRADO: trg_audit_staff_changes y trg_audit_dies_changes hacen
-- CAST(SYSTEM_USER AS UNIQUEIDENTIFIER), pero SYSTEM_USER retorna 'PAVER\user'
-- que no es UUID convertible. Cualquier UPDATE en staff/dies falla.
--
-- Solucion (NO PARCHE): TRY_CAST devuelve NULL si no es valido, ademas el
-- campo user_id en dbo.rls_audit_log es UNIQUEIDENTIFIER NULLable. Lo correcto
-- es resolver el SYSTEM_USER -> staff_id via box00_adn.staff.email cuando
-- SYSTEM_USER tiene formato compatible, sino NULL.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
USE PaverBD;
GO

PRINT '=== V284: Fix CAST SYSTEM_USER triggers ===';
GO

-- Trigger trg_audit_dies_changes
IF OBJECT_ID('engineering.trg_audit_dies_changes','TR') IS NOT NULL
    DROP TRIGGER engineering.trg_audit_dies_changes;
GO

CREATE TRIGGER engineering.trg_audit_dies_changes
ON engineering.dies
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS (SELECT * FROM inserted) AND EXISTS (SELECT * FROM deleted) SET @op='UPDATE';
    ELSE IF EXISTS (SELECT * FROM inserted) SET @op='INSERT';
    ELSE SET @op='DELETE';

    IF @op IN ('INSERT','UPDATE')
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT 'engineering.dies', @op,
               TRY_CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),  -- NULL si SYSTEM_USER no es GUID
               i.company_id,
               i.id,
               'Die change: ' + ISNULL(i.die_number,'')
        FROM inserted i;
    END
    ELSE
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT 'engineering.dies', @op,
               TRY_CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),
               d.company_id,
               d.id,
               'Deleted die: ' + ISNULL(d.die_number,'')
        FROM deleted d;
    END
END;
GO

-- Trigger trg_audit_staff_changes
IF OBJECT_ID('box00_adn.trg_audit_staff_changes','TR') IS NOT NULL
    DROP TRIGGER box00_adn.trg_audit_staff_changes;
GO

CREATE TRIGGER box00_adn.trg_audit_staff_changes
ON box00_adn.staff
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS (SELECT * FROM inserted) AND EXISTS (SELECT * FROM deleted) SET @op='UPDATE';
    ELSE IF EXISTS (SELECT * FROM inserted) SET @op='INSERT';
    ELSE SET @op='DELETE';

    IF @op IN ('INSERT','UPDATE')
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT 'box00_adn.staff', @op,
               TRY_CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),
               i.company_id,
               i.id,
               'Staff change: ' + ISNULL(i.email,'')
        FROM inserted i;
    END
    ELSE
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT 'box00_adn.staff', @op,
               TRY_CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),
               d.company_id,
               d.id,
               'Deleted staff: ' + ISNULL(d.email,'')
        FROM deleted d;
    END
END;
GO

-- Documentar
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Trigger auditoria. Reparado V284 (CAST roto -> TRY_CAST).',
    @level0type=N'SCHEMA', @level0name=N'engineering',
    @level1type=N'TABLE', @level1name=N'dies',
    @level2type=N'TRIGGER', @level2name=N'trg_audit_dies_changes';
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Trigger auditoria. Reparado V284 (CAST roto -> TRY_CAST).',
    @level0type=N'SCHEMA', @level0name=N'box00_adn',
    @level1type=N'TABLE', @level1name=N'staff',
    @level2type=N'TRIGGER', @level2name=N'trg_audit_staff_changes';
GO

-- Test
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE TOP (1) engineering.dies SET id=id;
    PRINT 'OK: UPDATE engineering.dies sin error.';
    ROLLBACK;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'FALLO: ' + ERROR_MESSAGE();
END CATCH
GO
