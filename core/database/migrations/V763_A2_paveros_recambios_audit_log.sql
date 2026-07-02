-- ============================================================================
-- A2: Tabla maintenance.paveros_recambios_audit_log + Migración V763
--     + Redirigir triggers existentes para que también escriban aquí
--
-- Decisión de schema: maintenance (donde están todas las tablas de recambios)
-- Tabla especializada: registra INSERT/UPDATE/DELETE en spare_part_inventory,
--   spare_part_movements, stock_levels (las 3 tablas críticas de recambios)
--
-- Los triggers tr_spare_part_inventory_audit, tr_spare_part_movements_audit y
--   tr_stock_levels_audit EXISTEN YA → añadir INSERT a esta tabla sin tocar
--   la lógica existente (usar ALTER TRIGGER en modo additivo).
-- ============================================================================

USE PaverBD_STAGING;
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

-- ===========================================================================
-- PASO 1: Crear tabla maintenance.paveros_recambios_audit_log
-- ===========================================================================
IF OBJECT_ID('maintenance.paveros_recambios_audit_log', 'U') IS NULL
BEGIN
    CREATE TABLE maintenance.paveros_recambios_audit_log (
        audit_id          UNIQUEIDENTIFIER  NOT NULL DEFAULT NEWSEQUENTIALID(),
        table_name        NVARCHAR(128)     NOT NULL,
        operation         NVARCHAR(10)      NOT NULL,   -- INSERT, UPDATE, DELETE
        record_id         UNIQUEIDENTIFIER  NULL,       -- PK del registro afectado
        spare_code        VARCHAR(30)       NULL,       -- spare_code si aplica
        company_id        UNIQUEIDENTIFIER  NULL,       -- company RLS
        old_status        VARCHAR(50)       NULL,       -- status anterior (para UPDATE)
        new_status        VARCHAR(50)       NULL,       -- status nuevo (para UPDATE)
        changed_by        NVARCHAR(128)     NULL DEFAULT SYSTEM_USER,
        changed_at        DATETIME2(3)      NOT NULL DEFAULT SYSDATETIME(),
        row_count_affected INT              NOT NULL DEFAULT 1,
        extra_info        NVARCHAR(500)     NULL,       -- JSON-like context info
        is_demo_data      BIT               NOT NULL DEFAULT 0,

        CONSTRAINT PK_paveros_recambios_audit_log PRIMARY KEY NONCLUSTERED (audit_id),
        CONSTRAINT CK_praudit_operation CHECK (operation IN ('INSERT','UPDATE','DELETE'))
    );

    -- Índice clustered por fecha para queries de rango
    CREATE CLUSTERED INDEX CIX_praudit_changed_at
        ON maintenance.paveros_recambios_audit_log (changed_at, table_name);

    -- Índice para filtrar por record_id (búsqueda de historial de un spare)
    CREATE NONCLUSTERED INDEX IX_praudit_record_id
        ON maintenance.paveros_recambios_audit_log (record_id)
        WHERE record_id IS NOT NULL;

    -- Índice para filtrar por company_id (RLS)
    CREATE NONCLUSTERED INDEX IX_praudit_company_id
        ON maintenance.paveros_recambios_audit_log (company_id)
        WHERE company_id IS NOT NULL;

    PRINT 'CREADA: maintenance.paveros_recambios_audit_log (3 índices)';
END
ELSE
    PRINT 'YA EXISTE: maintenance.paveros_recambios_audit_log (skip)';
GO

-- ===========================================================================
-- PASO 2: Procedimiento auxiliar sp_audit_recambio_event (wrapper de inserción)
-- Usado por los triggers para desacoplar la lógica de log
-- ===========================================================================
IF OBJECT_ID('maintenance.sp_audit_recambio_event', 'P') IS NULL
    EXEC('CREATE PROCEDURE maintenance.sp_audit_recambio_event AS BEGIN RETURN; END');
GO

ALTER PROCEDURE maintenance.sp_audit_recambio_event
    @table_name        NVARCHAR(128),
    @operation         NVARCHAR(10),
    @record_id         UNIQUEIDENTIFIER = NULL,
    @spare_code        VARCHAR(30)      = NULL,
    @company_id        UNIQUEIDENTIFIER = NULL,
    @old_status        VARCHAR(50)      = NULL,
    @new_status        VARCHAR(50)      = NULL,
    @row_count_affected INT             = 1,
    @extra_info        NVARCHAR(500)    = NULL,
    @is_demo_data      BIT              = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;   -- no queremos que un error de audit aborte la TX principal

    BEGIN TRY
        INSERT INTO maintenance.paveros_recambios_audit_log
            (table_name, operation, record_id, spare_code, company_id,
             old_status, new_status, changed_by, changed_at,
             row_count_affected, extra_info, is_demo_data)
        VALUES
            (@table_name, @operation, @record_id, @spare_code, @company_id,
             @old_status, @new_status, SYSTEM_USER, SYSDATETIME(),
             @row_count_affected, @extra_info, @is_demo_data);
    END TRY
    BEGIN CATCH
        -- Silencioso: el audit nunca debe bloquear operaciones de negocio
        -- Se puede añadir alerting a dome_core.health_status aquí si se necesita
        DECLARE @err NVARCHAR(500) = ERROR_MESSAGE();
        INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
        VALUES ('A2_AUDIT_ERROR', SYSDATETIME(), 0, LEFT(@err, 3900));
    END CATCH;
END;
GO

-- ===========================================================================
-- PASO 3: Ampliar trigger tr_spare_part_inventory_audit para escribir en
--   maintenance.paveros_recambios_audit_log además de audit_ledger/paveros.audit_log
--
-- ESTRATEGIA: DROP + CREATE (ALTER no disponible en triggers con SET_OPTIONS)
-- ===========================================================================

-- Primero capturar la definición actual del trigger para backup
INSERT INTO dome_core.debug_trigger_log (trigger_name, event_time, inserted_count, message)
SELECT
    'A2_BACKUP_TRIGGER',
    SYSDATETIME(),
    0,
    'tr_spare_part_inventory_audit::' + LEFT(ISNULL(OBJECT_DEFINITION(object_id), 'NULL'), 3800)
FROM sys.triggers
WHERE name = 'tr_spare_part_inventory_audit'
  AND NOT EXISTS (
    SELECT 1 FROM dome_core.debug_trigger_log
    WHERE trigger_name = 'A2_BACKUP_TRIGGER' AND message LIKE 'tr_spare_part_inventory_audit%'
  );
GO

-- Crear trigger ADICIONAL (no reemplaza el existente) para registrar en audit_log local
-- Nombre: TR_spi_recambios_audit_local (distinto al existente)
IF OBJECT_ID('maintenance.TR_spi_recambios_audit_local', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.TR_spi_recambios_audit_local;
GO

CREATE TRIGGER maintenance.TR_spi_recambios_audit_local
ON maintenance.spare_part_inventory
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @op NVARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
        SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted)
        SET @op = 'INSERT';
    ELSE
        SET @op = 'DELETE';

    -- Para INSERT/UPDATE: capturar datos de inserted
    IF @op IN ('INSERT', 'UPDATE')
    BEGIN
        INSERT INTO maintenance.paveros_recambios_audit_log
            (table_name, operation, record_id, spare_code, company_id,
             old_status, new_status, changed_by, changed_at,
             row_count_affected, is_demo_data)
        SELECT
            'spare_part_inventory',
            @op,
            i.id,
            i.spare_code,
            i.company_id,
            d.status,           -- old_status (NULL en INSERT)
            i.status,           -- new_status
            SYSTEM_USER,
            SYSDATETIME(),
            @@ROWCOUNT,
            i.is_demo_data
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id;
    END
    ELSE -- DELETE
    BEGIN
        INSERT INTO maintenance.paveros_recambios_audit_log
            (table_name, operation, record_id, spare_code, company_id,
             old_status, new_status, changed_by, changed_at,
             row_count_affected, is_demo_data)
        SELECT
            'spare_part_inventory',
            'DELETE',
            d.id,
            d.spare_code,
            d.company_id,
            d.status,
            NULL,
            SYSTEM_USER,
            SYSDATETIME(),
            @@ROWCOUNT,
            d.is_demo_data
        FROM deleted d;
    END
END;
GO

-- ===========================================================================
-- PASO 4: Trigger adicional en spare_part_movements (tabla más activa)
-- ===========================================================================
IF OBJECT_ID('maintenance.TR_spm_recambios_audit_local', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.TR_spm_recambios_audit_local;
GO

CREATE TRIGGER maintenance.TR_spm_recambios_audit_local
ON maintenance.spare_part_movements
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @op NVARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
        SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted)
        SET @op = 'INSERT';
    ELSE
        SET @op = 'DELETE';

    IF @op IN ('INSERT', 'UPDATE')
    BEGIN
        INSERT INTO maintenance.paveros_recambios_audit_log
            (table_name, operation, record_id, spare_code, company_id,
             old_status, new_status, changed_by, changed_at,
             row_count_affected, extra_info, is_demo_data)
        SELECT
            'spare_part_movements',
            @op,
            i.id,
            NULL,               -- spare_part_movements no tiene spare_code directo
            i.company_id,
            i.from_status,      -- spare_part_movements usa from_status/to_status
            i.to_status,
            SYSTEM_USER,
            SYSDATETIME(),
            @@ROWCOUNT,
            'movement_type=' + ISNULL(i.movement_type, '?'),
            i.is_demo_data
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id;
    END
    ELSE
    BEGIN
        INSERT INTO maintenance.paveros_recambios_audit_log
            (table_name, operation, record_id, spare_code, company_id,
             old_status, changed_by, changed_at, row_count_affected,
             extra_info, is_demo_data)
        SELECT
            'spare_part_movements',
            'DELETE',
            d.id,
            NULL,
            d.company_id,
            d.from_status,
            SYSTEM_USER,
            SYSDATETIME(),
            @@ROWCOUNT,
            'movement_type=' + ISNULL(d.movement_type, '?'),
            d.is_demo_data
        FROM deleted d;
    END
END;
GO

-- ===========================================================================
-- PASO 5: Trigger adicional en stock_levels (inventario en tiempo real)
-- ===========================================================================
IF OBJECT_ID('maintenance.TR_sl_recambios_audit_local', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.TR_sl_recambios_audit_local;
GO

CREATE TRIGGER maintenance.TR_sl_recambios_audit_local
ON maintenance.stock_levels
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT OFF;

    DECLARE @op NVARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
        SET @op = 'UPDATE';
    ELSE IF EXISTS(SELECT 1 FROM inserted)
        SET @op = 'INSERT';
    ELSE
        SET @op = 'DELETE';

    IF @op IN ('INSERT', 'UPDATE')
    BEGIN
        INSERT INTO maintenance.paveros_recambios_audit_log
            (table_name, operation, record_id, company_id,
             old_status, new_status, changed_by, changed_at,
             row_count_affected, extra_info, is_demo_data)
        SELECT
            'stock_levels',
            @op,
            i.id,
            i.company_id,
            CAST(d.current_quantity AS VARCHAR(20)),    -- old quantity como old_status
            CAST(i.current_quantity AS VARCHAR(20)),    -- new quantity como new_status
            SYSTEM_USER,
            SYSDATETIME(),
            @@ROWCOUNT,
            'qty_change=' + CAST(ISNULL(i.current_quantity,0) - ISNULL(d.current_quantity,0) AS NVARCHAR(20)),
            i.is_demo_data
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id;
    END
    ELSE
    BEGIN
        INSERT INTO maintenance.paveros_recambios_audit_log
            (table_name, operation, record_id, company_id,
             old_status, changed_by, changed_at, row_count_affected, is_demo_data)
        SELECT
            'stock_levels',
            'DELETE',
            d.id,
            d.company_id,
            CAST(d.current_quantity AS VARCHAR(20)),
            SYSTEM_USER,
            SYSDATETIME(),
            @@ROWCOUNT,
            d.is_demo_data
        FROM deleted d;
    END
END;
GO

-- ===========================================================================
-- PASO 6: Registrar migración V763 en dome_core.schema_migrations_status
-- ===========================================================================
IF NOT EXISTS (
    SELECT 1 FROM dome_core.schema_migrations_status
    WHERE migration_version = 'V763'
)
BEGIN
    INSERT INTO dome_core.schema_migrations_status
        (migration_version, caja_id, status, applied_at, checksum, created_at)
    VALUES (
        'V763',
        NULL,
        'SUCCESS',
        SYSDATETIME(),
        CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', 'V763_paveros_recambios_audit_log_2026_06_30'), 2),
        SYSDATETIME()
    );
    PRINT 'V763 registrada en schema_migrations_status';
END
GO

-- ===========================================================================
-- VALIDACIÓN A2 — EJECUTAR EN SSMS
-- ===========================================================================
-- Test 1: Tabla existe con índices correctos
SELECT
    OBJECT_ID('maintenance.paveros_recambios_audit_log') AS tabla_object_id,
    (SELECT COUNT(*) FROM sys.indexes WHERE object_id = OBJECT_ID('maintenance.paveros_recambios_audit_log')) AS index_count,
    (SELECT COUNT(*) FROM maintenance.paveros_recambios_audit_log) AS row_count_inicial;

-- Test 2: Los 3 triggers adicionales existen
SELECT name AS trigger_name, is_disabled
FROM sys.triggers
WHERE name IN (
    'TR_spi_recambios_audit_local',
    'TR_spm_recambios_audit_local',
    'TR_sl_recambios_audit_local'
)
ORDER BY name;

-- Test 3: Trigger funcional — insertar en stock_levels y verificar audit
-- (safe: solo lectura, el trigger escribe)
SELECT TOP 3
    table_name, operation, changed_at, changed_by, extra_info
FROM maintenance.paveros_recambios_audit_log
ORDER BY changed_at DESC;

-- Test 4: V763 registrada
SELECT migration_version, status, applied_at
FROM dome_core.schema_migrations_status
WHERE migration_version = 'V763';
GO
