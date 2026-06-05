-- V269: Fix tr_maintenance_schedules_audit — referenciaba columna inexistente record_id
-- Bug bloqueaba TODOS los INSERT/UPDATE/DELETE en maintenance.maintenance_schedules

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V269: Fix maintenance_schedules audit trigger ===';
GO

DROP TRIGGER IF EXISTS maintenance.tr_maintenance_schedules_audit;
GO

CREATE TRIGGER maintenance.tr_maintenance_schedules_audit
ON maintenance.maintenance_schedules
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @op NVARCHAR(10) = CASE
        WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N'UPDATE'
        WHEN EXISTS(SELECT 1 FROM inserted) THEN N'INSERT'
        WHEN EXISTS(SELECT 1 FROM deleted) THEN N'DELETE'
    END;
    INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
    VALUES (N'maintenance_schedules', N'maintenance', @op, SYSTEM_USER);
END
GO

PRINT 'OK: trigger recreado sin referencia a record_id';
PRINT '=== V269 COMPLETADA ===';
GO
