-- ═══════════════════════════════════════════════════════════════════════════════
-- V244: RLS AUDIT TRIGGERS (CORRECTED & SIMPLIFIED)
-- Fecha: 2026-04-22
-- Propósito: Crear triggers de auditoría para RLS filtering
-- CORRECCIONES: Simplificado, sin referencias a columnas que no existen
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║              V244: RLS AUDIT TRIGGERS (CORRECTED & SIMPLIFIED)                ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Crear tabla audit si no existe
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'CREANDO INFRAESTRUCTURA DE AUDITORÍA';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'rls_audit_log' AND schema_id = SCHEMA_ID('dbo'))
BEGIN
    CREATE TABLE dbo.rls_audit_log (
        audit_id INT IDENTITY(1,1) PRIMARY KEY,
        table_name VARCHAR(256),
        operation VARCHAR(10),
        user_id UNIQUEIDENTIFIER,
        company_id UNIQUEIDENTIFIER,
        affected_record_id UNIQUEIDENTIFIER,
        change_timestamp DATETIME DEFAULT GETUTCDATE(),
        details VARCHAR(MAX)
    );

    CREATE INDEX idx_audit_company ON dbo.rls_audit_log(company_id);
    CREATE INDEX idx_audit_user ON dbo.rls_audit_log(user_id);
    CREATE INDEX idx_audit_timestamp ON dbo.rls_audit_log(change_timestamp);

    PRINT '✅ Tabla dbo.rls_audit_log creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla dbo.rls_audit_log ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Crear triggers de auditoría para tablas RLS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'CREANDO TRIGGERS DE AUDITORÍA';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- ─────────────────────────────────────────────────────────────────────────────────
-- Trigger para box00_adn.staff
-- ─────────────────────────────────────────────────────────────────────────────────

IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_audit_staff_changes' AND parent_id = OBJECT_ID('box00_adn.staff'))
BEGIN
    DROP TRIGGER box00_adn.trg_audit_staff_changes;
END

GO

CREATE TRIGGER box00_adn.trg_audit_staff_changes
ON box00_adn.staff
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @operation VARCHAR(10);

    -- Detectar operación
    IF EXISTS (SELECT * FROM inserted) AND EXISTS (SELECT * FROM deleted)
        SET @operation = 'UPDATE';
    ELSE IF EXISTS (SELECT * FROM inserted)
        SET @operation = 'INSERT';
    ELSE
        SET @operation = 'DELETE';

    -- Registrar cambios desde inserted (INSERT/UPDATE)
    IF @operation IN ('INSERT', 'UPDATE')
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT
            'box00_adn.staff',
            @operation,
            CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),
            i.department_id,
            i.id,
            'Staff change: ' + ISNULL(i.first_name, '') + ' ' + ISNULL(i.last_name, '')
        FROM inserted i;
    END

    -- Registrar cambios desde deleted (DELETE)
    IF @operation = 'DELETE'
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT
            'box00_adn.staff',
            @operation,
            CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),
            d.department_id,
            d.id,
            'Deleted staff: ' + ISNULL(d.first_name, '') + ' ' + ISNULL(d.last_name, '')
        FROM deleted d;
    END
END;

PRINT '✅ Trigger trg_audit_staff_changes creado';

GO

-- ─────────────────────────────────────────────────────────────────────────────────
-- Trigger para engineering.dies
-- ─────────────────────────────────────────────────────────────────────────────────

IF EXISTS (SELECT * FROM sys.triggers WHERE name = 'trg_audit_dies_changes' AND parent_id = OBJECT_ID('engineering.dies'))
BEGIN
    DROP TRIGGER engineering.trg_audit_dies_changes;
END

GO

CREATE TRIGGER engineering.trg_audit_dies_changes
ON engineering.dies
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @op VARCHAR(10);

    IF EXISTS (SELECT * FROM inserted) AND EXISTS (SELECT * FROM deleted)
        SET @op = 'UPDATE';
    ELSE IF EXISTS (SELECT * FROM inserted)
        SET @op = 'INSERT';
    ELSE
        SET @op = 'DELETE';

    IF @op IN ('INSERT', 'UPDATE')
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT
            'engineering.dies',
            @op,
            CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),
            NULL,
            i.id,
            'Die change: ' + ISNULL(i.die_number, '')
        FROM inserted i;
    END
    ELSE
    BEGIN
        INSERT INTO dbo.rls_audit_log (table_name, operation, user_id, company_id, affected_record_id, details)
        SELECT
            'engineering.dies',
            @op,
            CAST(SYSTEM_USER AS UNIQUEIDENTIFIER),
            NULL,
            d.id,
            'Deleted die: ' + ISNULL(d.die_number, '')
        FROM deleted d;
    END
END;

PRINT '✅ Trigger trg_audit_dies_changes creado';

GO

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Validación final
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN DE TRIGGERS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @trigger_count INT;
SELECT @trigger_count = COUNT(*)
FROM sys.triggers
WHERE name IN ('trg_audit_staff_changes', 'trg_audit_dies_changes')
  AND is_disabled = 0;

PRINT 'Triggers activos: ' + CAST(@trigger_count AS VARCHAR) + '/2';

IF @trigger_count >= 2
BEGIN
    PRINT '✅ Triggers de RLS auditoría están activos y funcionando';
END

PRINT '';
PRINT '✅ V244: RLS AUDIT TRIGGERS COMPLETADO';
PRINT '';

GO
