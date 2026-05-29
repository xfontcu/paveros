-- ============================================================================
-- V566c — XACT_ABORT en 1 trigger residual (tr_migration_history_audit)
-- ============================================================================
-- V566 + V566b dejaron tr_migration_history_audit como residual porque
-- V563 (mismo sprint) lo había arreglado SIN incluir SET XACT_ABORT ON.
-- Esta es la "limpieza después de la limpieza" — cerrar 100% impecable.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

ALTER TRIGGER [dbo].[tr_migration_history_audit]
    ON [dbo].[migration_history]
    AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET XACT_ABORT ON;
    IF @@ROWCOUNT = 0 RETURN;

    DECLARE @operation NVARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
        SET @operation = N'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted)
        SET @operation = N'INSERT';
    ELSE
        SET @operation = N'DELETE';

    INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
    VALUES ('migration_history', 'dbo', @operation, CURRENT_USER);
END;
GO

DECLARE @residual INT;
SELECT @residual = COUNT(*)
FROM sys.triggers tr
JOIN sys.sql_modules sm ON sm.object_id=tr.object_id
WHERE tr.is_disabled=0 AND tr.parent_class=1
  AND sm.uses_quoted_identifier=1
  AND OBJECT_DEFINITION(tr.object_id) NOT LIKE '%XACT_ABORT ON%';
PRINT 'Triggers sin XACT_ABORT residuales: ' + CAST(@residual AS varchar) + ' (esperado: 0)';
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='566.2')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('566.2', 'V566c_xact_abort_residual_3.sql', '__V566c_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V566c COMPLETADA — Sprint 2 cierre 100% triggers';
