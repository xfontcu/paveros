-- V011 SIMPLE: Audit Log + Validation Procedure
USE PaverBD_STAGING;
GO

PRINT '[V011] Crear audit_log + procedures validación';

-- Crear tabla audit_log
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE SCHEMA_ID = SCHEMA_ID('paveros') AND name = 'audit_log')
BEGIN
    CREATE TABLE paveros.audit_log (
        audit_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        table_name NVARCHAR(100),
        operation NVARCHAR(20),
        record_id UNIQUEIDENTIFIER,
        changed_at DATETIME2 DEFAULT SYSUTCDATETIME()
    );
    PRINT '[V011] Tabla paveros.audit_log CREADA';
END
ELSE
BEGIN
    PRINT '[V011] Tabla paveros.audit_log ya existe';
END

GO

-- Crear procedure de validación
IF OBJECT_ID('paveros.sp_validate_recambios_referential_integrity', 'P') IS NOT NULL
    DROP PROCEDURE paveros.sp_validate_recambios_referential_integrity;

GO

CREATE PROCEDURE paveros.sp_validate_recambios_referential_integrity
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @orphan_count INT = 0;

    -- Validar que no hay registros huérfanos
    IF OBJECT_ID('master.manufacturers', 'U') IS NOT NULL
        AND OBJECT_ID('nexus.companies', 'U') IS NOT NULL
    BEGIN
        SELECT @orphan_count = COUNT(*)
        FROM master.manufacturers m
        WHERE m.company_id IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM nexus.companies nc WHERE nc.company_id = m.company_id);

        IF @orphan_count > 0
            PRINT 'WARN: ' + CAST(@orphan_count AS NVARCHAR(10)) + ' manufacturers huérfanos';
    END

    PRINT 'VALIDACIÓN COMPLETADA: ' + CAST(@orphan_count AS NVARCHAR(10)) + ' orphans';
END

GO

PRINT '[V011] Procedure sp_validate_recambios_referential_integrity CREADO';
PRINT '[V011] COMPLETADA';
GO
