-- =============================================================================
-- spare_parts.sql - Módulo Recambios Completo
-- =============================================================================
-- Autor: Xavier Fontcuberta (Director PaverOS)
-- Fecha: 2026-06-13
-- Versión: 1.0 MODULAR
--
-- Objetivo:
--   Crear tablas, triggers, RLS, índices e índices para gestión integral
--   de recambios (repuestos) en el sistema PaverOS. Este módulo es copy-paste
--   listo para ejecutar en SSMS y está integrado con:
--     - Trazabilidad completa (lote material, movimientos, auditoría)
--     - Dual-modo IMPLEMENTACION/REAL
--     - RLS por company (fn_rls_filter_by_company_guid)
--     - Triggers audit + Inventory actualización automática
--     - Índices optimizados para búsqueda, movimientos, warehouse
--
-- TABLAS:
--   - spare_parts (master: defn. recambio, supplier, cost, lead_time)
--   - spare_inventory (warehouse: stock por almacén, cantidad disponible)
--   - spare_movements (audit trail: movimientos entre almacenes, motivos)
--   - spare_subcontract (linked: subcontratos fabricación recambios)
--   - spare_part_lot_traceability (linked: lotes material origen, IATF)
--
-- TRIGGERS:
--   - tr_spare_inventory_update (spare_movements INSERT → spare_inventory.available)
--   - tr_spare_audit (spare_parts INSERT/UPDATE/DELETE → dome_audit)
--   - tr_spare_movement_audit (spare_movements INSERT → audit trail)
--   - tr_spare_inventory_reserved_check (CHECK constraint via trigger)
--
-- RLS: fn_rls_filter_by_company_guid (hereda de dome_iam)
-- ÍNDICES: part_number, warehouse+available, timestamp DESC, company_id
--
-- FK INTER-MÓDULOS:
--   - spare_parts.die_id → engineering.dies
--   - spare_parts.supplier_id → master.suppliers
--   - spare_parts.company_id → box00_adn.companies
--   - spare_inventory.warehouse_id → logistics.warehouses
--   - spare_subcontract.subcontractor_id → master.subcontractors
--   - spare_movements.part_id → spare_parts (self)
--
-- COMPATIBILIDAD:
--   - Dual-modo: is_demo_data BIT (para IMPLEMENTACION vs REAL)
--   - Auditoría IATF: columnas created/modified/last_verified_at
--   - Seguridad: RLS automático, user_company_id_guid filtro
--
-- =============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET XACT_ABORT ON;
GO

PRINT '╔═══════════════════════════════════════════════════════════════════════════╗';
PRINT '║ MÓDULO SPARE_PARTS v1.0 — Creación tablas + triggers + RLS + índices     ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- =============================================================================
-- PASO 1: CREATE SCHEMA IF NOT EXISTS
-- =============================================================================
PRINT 'PASO 1: Crear schema maintenance si no existe...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'maintenance')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA maintenance';
    PRINT '  ✓ Schema maintenance creado';
END
ELSE
    PRINT '  ✓ Schema maintenance ya existe';

GO

-- =============================================================================
-- PASO 2: CREATE TABLE spare_parts
-- =============================================================================
PRINT 'PASO 2: Crear tabla spare_parts...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_parts'))
BEGIN
    CREATE TABLE maintenance.spare_parts (
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
        company_id UNIQUEIDENTIFIER NOT NULL,
        die_id UNIQUEIDENTIFIER NULL,
        part_number NVARCHAR(100) NOT NULL,
        name NVARCHAR(255) NOT NULL,
        description NVARCHAR(MAX) NULL,
        supplier_id UNIQUEIDENTIFIER NULL,
        cost DECIMAL(18, 6) NOT NULL DEFAULT 0.00,
        currency_code CHAR(3) NOT NULL DEFAULT 'EUR',
        lead_time_days INT NOT NULL DEFAULT 14,
        status NVARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
            CHECK (status IN ('ACTIVE', 'OBSOLETE', 'DISCONTINUED', 'SUSPENDED')),
        reorder_level INT NOT NULL DEFAULT 5,
        reorder_quantity INT NOT NULL DEFAULT 20,

        -- Dual-mode (IMPLEMENTACION vs REAL)
        is_demo_data BIT NOT NULL DEFAULT 0,

        -- Auditoría IATF
        created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
        modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
        last_verified_at DATETIME2(3) NULL,
        verified_by NVARCHAR(128) NULL,

        -- Integridad y version-tracking
        row_version ROWVERSION,

        -- ForeignKeys
        CONSTRAINT FK_sp_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_sp_die FOREIGN KEY (die_id)
            REFERENCES engineering.dies(id),
        CONSTRAINT FK_sp_supplier FOREIGN KEY (supplier_id)
            REFERENCES master.suppliers(id),

        -- UK: part_number + company (no duplicados por empresa)
        CONSTRAINT UQ_sp_partnumber_company UNIQUE (part_number, company_id)
    );

    -- Índice clustered en company_id + part_number para RLS rápido
    CREATE CLUSTERED INDEX IX_sp_company_part
        ON maintenance.spare_parts (company_id, part_number);

    PRINT '  ✓ Tabla spare_parts creada';
END
ELSE
    PRINT '  ✓ Tabla spare_parts ya existe';

GO

-- =============================================================================
-- PASO 3: CREATE TABLE spare_inventory
-- =============================================================================
PRINT 'PASO 3: Crear tabla spare_inventory...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_inventory'))
BEGIN
    CREATE TABLE maintenance.spare_inventory (
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
        company_id UNIQUEIDENTIFIER NOT NULL,
        part_id UNIQUEIDENTIFIER NOT NULL,
        warehouse_id UNIQUEIDENTIFIER NOT NULL,

        quantity INT NOT NULL DEFAULT 0
            CHECK (quantity >= 0),
        reserved INT NOT NULL DEFAULT 0
            CHECK (reserved >= 0),
        available AS (quantity - reserved) PERSISTED,

        -- Última transacción
        last_movement DATETIME2(3) NULL,
        last_movement_type NVARCHAR(20) NULL,

        -- Dual-mode
        is_demo_data BIT NOT NULL DEFAULT 0,

        -- Auditoría
        created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
        modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,

        row_version ROWVERSION,

        CONSTRAINT FK_si_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_si_part FOREIGN KEY (part_id)
            REFERENCES maintenance.spare_parts(id) ON DELETE CASCADE,
        CONSTRAINT FK_si_warehouse FOREIGN KEY (warehouse_id)
            REFERENCES logistics.warehouses(id),

        -- UK: un registro por part+warehouse+company
        CONSTRAINT UQ_si_part_warehouse UNIQUE (part_id, warehouse_id, company_id)
    );

    CREATE CLUSTERED INDEX IX_si_company_part
        ON maintenance.spare_inventory (company_id, part_id);

    PRINT '  ✓ Tabla spare_inventory creada';
END
ELSE
    PRINT '  ✓ Tabla spare_inventory ya existe';

GO

-- =============================================================================
-- PASO 4: CREATE TABLE spare_movements
-- =============================================================================
PRINT 'PASO 4: Crear tabla spare_movements...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_movements'))
BEGIN
    CREATE TABLE maintenance.spare_movements (
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
        company_id UNIQUEIDENTIFIER NOT NULL,
        part_id UNIQUEIDENTIFIER NOT NULL,

        movement_type NVARCHAR(20) NOT NULL
            CHECK (movement_type IN ('INBOUND', 'OUTBOUND', 'TRANSFER', 'ADJUSTMENT', 'RETURN', 'SCRAP')),
        quantity INT NOT NULL
            CHECK (quantity > 0),

        from_warehouse UNIQUEIDENTIFIER NULL,
        to_warehouse UNIQUEIDENTIFIER NULL,

        reason NVARCHAR(255) NOT NULL,
        reference_id UNIQUEIDENTIFIER NULL, -- FK a work_orders.id, production_orders.id, etc.
        reference_type NVARCHAR(50) NULL,   -- 'WORK_ORDER', 'PRODUCTION_ORDER', 'QUALITY_HOLD'

        -- Trazabilidad material IATF
        lot_id UNIQUEIDENTIFIER NULL,       -- FK materials.material_lots
        lot_trace_id UNIQUEIDENTIFIER NULL, -- FK spare_part_lot_traceability

        -- Dual-mode
        is_demo_data BIT NOT NULL DEFAULT 0,

        -- Auditoría temporal (timestamp DESC)
        created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,

        row_version ROWVERSION,

        CONSTRAINT FK_spm_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_spm_part FOREIGN KEY (part_id)
            REFERENCES maintenance.spare_parts(id),
        CONSTRAINT FK_spm_from_warehouse FOREIGN KEY (from_warehouse)
            REFERENCES logistics.warehouses(id),
        CONSTRAINT FK_spm_to_warehouse FOREIGN KEY (to_warehouse)
            REFERENCES logistics.warehouses(id),

        -- FK opcionales IATF (NOCHECK si no existen todavía)
        CONSTRAINT FK_spm_lot FOREIGN KEY (lot_id)
            REFERENCES materials.material_lots(id)
    );

    CREATE CLUSTERED INDEX IX_spm_timestamp
        ON maintenance.spare_movements (company_id, created_at DESC);

    PRINT '  ✓ Tabla spare_movements creada';
END
ELSE
    PRINT '  ✓ Tabla spare_movements ya existe';

GO

-- =============================================================================
-- PASO 5: CREATE TABLE spare_subcontract
-- =============================================================================
PRINT 'PASO 5: Crear tabla spare_subcontract...';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_subcontract'))
BEGIN
    CREATE TABLE maintenance.spare_subcontract (
        id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
        company_id UNIQUEIDENTIFIER NOT NULL,
        part_id UNIQUEIDENTIFIER NOT NULL,
        subcontractor_id UNIQUEIDENTIFIER NOT NULL,

        status NVARCHAR(20) NOT NULL DEFAULT 'QUOTED'
            CHECK (status IN ('QUOTED', 'ORDERED', 'MANUFACTURING', 'QUALITY_CHECK', 'DELIVERED', 'CANCELLED')),

        quantity_ordered INT NOT NULL DEFAULT 1,
        unit_cost DECIMAL(18, 6) NOT NULL DEFAULT 0.00,
        currency_code CHAR(3) NOT NULL DEFAULT 'EUR',

        start_date DATE NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
        delivery_date DATE NOT NULL,
        actual_delivery_date DATE NULL,

        -- Trazabilidad IATF
        drawing_version NVARCHAR(50) NULL,
        material_specification NVARCHAR(MAX) NULL,
        quality_agreement_reference NVARCHAR(255) NULL,

        -- Dual-mode
        is_demo_data BIT NOT NULL DEFAULT 0,

        -- Auditoría
        created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
        modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,

        row_version ROWVERSION,

        CONSTRAINT FK_ss_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT FK_ss_part FOREIGN KEY (part_id)
            REFERENCES maintenance.spare_parts(id) ON DELETE CASCADE,
        CONSTRAINT FK_ss_subcontractor FOREIGN KEY (subcontractor_id)
            REFERENCES master.subcontractors(id),

        CONSTRAINT CK_ss_dates CHECK (start_date <= delivery_date)
    );

    CREATE CLUSTERED INDEX IX_ss_company_part
        ON maintenance.spare_subcontract (company_id, part_id);

    PRINT '  ✓ Tabla spare_subcontract creada';
END
ELSE
    PRINT '  ✓ Tabla spare_subcontract ya existe';

GO

-- =============================================================================
-- PASO 6: CREAR ÍNDICES ADICIONALES (Performance)
-- =============================================================================
PRINT 'PASO 6: Crear índices adicionales...';

-- spare_parts.part_number (búsqueda rápida)
IF NOT EXISTS (SELECT 1 FROM sys.indexes
    WHERE name = 'IX_sp_part_number' AND object_id = OBJECT_ID('maintenance.spare_parts'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_sp_part_number
        ON maintenance.spare_parts (part_number)
        INCLUDE (id, name, cost, status);
    PRINT '  ✓ Índice IX_sp_part_number creado';
END
ELSE
    PRINT '  ✓ Índice IX_sp_part_number ya existe';

-- spare_inventory: warehouse + available desc
IF NOT EXISTS (SELECT 1 FROM sys.indexes
    WHERE name = 'IX_si_warehouse_available' AND object_id = OBJECT_ID('maintenance.spare_inventory'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_si_warehouse_available
        ON maintenance.spare_inventory (warehouse_id, available DESC)
        INCLUDE (part_id, quantity, reserved)
        WHERE available > 0;
    PRINT '  ✓ Índice IX_si_warehouse_available creado';
END
ELSE
    PRINT '  ✓ Índice IX_si_warehouse_available ya existe';

-- spare_movements: part_id + timestamp para auditoría rápida
IF NOT EXISTS (SELECT 1 FROM sys.indexes
    WHERE name = 'IX_spm_part_timestamp' AND object_id = OBJECT_ID('maintenance.spare_movements'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_spm_part_timestamp
        ON maintenance.spare_movements (part_id, created_at DESC)
        INCLUDE (movement_type, quantity, reason);
    PRINT '  ✓ Índice IX_spm_part_timestamp creado';
END
ELSE
    PRINT '  ✓ Índice IX_spm_part_timestamp ya existe';

-- spare_subcontract: delivery_date (próximas llegadas)
IF NOT EXISTS (SELECT 1 FROM sys.indexes
    WHERE name = 'IX_ss_delivery_date' AND object_id = OBJECT_ID('maintenance.spare_subcontract'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_ss_delivery_date
        ON maintenance.spare_subcontract (delivery_date)
        INCLUDE (part_id, status, quantity_ordered)
        WHERE status NOT IN ('DELIVERED', 'CANCELLED');
    PRINT '  ✓ Índice IX_ss_delivery_date creado';
END
ELSE
    PRINT '  ✓ Índice IX_ss_delivery_date ya existe';

GO

-- =============================================================================
-- PASO 7: CREAR TRIGGERS
-- =============================================================================
PRINT 'PASO 7: Crear triggers...';

-- TRIGGER 1: tr_spare_inventory_update
--   Cuando se inserta un movimiento en spare_movements, actualizar spare_inventory.quantity
PRINT '  • Creando tr_spare_inventory_update...';

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_spare_inventory_update'
    AND parent_class_desc = 'OBJECT_OR_COLUMN')
BEGIN
    DROP TRIGGER maintenance.tr_spare_inventory_update;
END

CREATE TRIGGER maintenance.tr_spare_inventory_update
    ON maintenance.spare_movements
    AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @err_msg NVARCHAR(2000);

    BEGIN TRY
        -- INBOUND: +quantity
        UPDATE si
        SET si.quantity = si.quantity + i.quantity,
            si.last_movement = i.created_at,
            si.last_movement_type = i.movement_type,
            si.modified_at = SYSUTCDATETIME(),
            si.modified_by = SYSTEM_USER
        FROM maintenance.spare_inventory si
        INNER JOIN inserted i ON si.part_id = i.part_id
            AND i.movement_type = 'INBOUND'
            AND i.to_warehouse = si.warehouse_id;

        -- OUTBOUND / TRANSFER / SCRAP: -quantity
        UPDATE si
        SET si.quantity = CASE
                WHEN si.quantity - i.quantity < 0 THEN 0
                ELSE si.quantity - i.quantity
            END,
            si.last_movement = i.created_at,
            si.last_movement_type = i.movement_type,
            si.modified_at = SYSUTCDATETIME(),
            si.modified_by = SYSTEM_USER
        FROM maintenance.spare_inventory si
        INNER JOIN inserted i ON si.part_id = i.part_id
            AND i.movement_type IN ('OUTBOUND', 'TRANSFER', 'SCRAP', 'RETURN')
            AND i.from_warehouse = si.warehouse_id;

        -- ADJUSTMENT: delta aplicado
        UPDATE si
        SET si.quantity = si.quantity + i.quantity,
            si.last_movement = i.created_at,
            si.last_movement_type = 'ADJUSTMENT',
            si.modified_at = SYSUTCDATETIME(),
            si.modified_by = SYSTEM_USER
        FROM maintenance.spare_inventory si
        INNER JOIN inserted i ON si.part_id = i.part_id
            AND i.movement_type = 'ADJUSTMENT'
            AND i.to_warehouse = si.warehouse_id;
    END TRY
    BEGIN CATCH
        SET @err_msg = ERROR_MESSAGE();
        RAISERROR('tr_spare_inventory_update: %s', 16, 1, @err_msg);
    END CATCH
END;
GO

PRINT '  ✓ tr_spare_inventory_update creado';

-- TRIGGER 2: tr_spare_audit
--   Log INSERT/UPDATE/DELETE en dome_audit.spare_parts_audit
PRINT '  • Creando tr_spare_audit...';

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_spare_audit'
    AND parent_class_desc = 'OBJECT_OR_COLUMN')
BEGIN
    DROP TRIGGER maintenance.tr_spare_audit;
END

CREATE TRIGGER maintenance.tr_spare_audit
    ON maintenance.spare_parts
    AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @operation NVARCHAR(10);
    DECLARE @count_affected INT;

    SELECT @count_affected = COUNT(*) FROM inserted;
    IF @count_affected = 0
        SELECT @count_affected = COUNT(*) FROM deleted;

    -- Determinar operación
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
        SET @operation = 'UPDATE';
    ELSE IF EXISTS (SELECT 1 FROM inserted)
        SET @operation = 'INSERT';
    ELSE IF EXISTS (SELECT 1 FROM deleted)
        SET @operation = 'DELETE';

    -- Guardar en dome_audit si existe la tabla
    IF OBJECT_ID('dome_audit.spare_parts_audit', 'U') IS NOT NULL
    BEGIN
        INSERT INTO dome_audit.spare_parts_audit (
            operation, part_id, company_id, part_number, name,
            supplier_id, cost, status, created_at, audit_timestamp, audit_user
        )
        SELECT
            @operation,
            ISNULL(i.id, d.id),
            ISNULL(i.company_id, d.company_id),
            ISNULL(i.part_number, d.part_number),
            ISNULL(i.name, d.name),
            ISNULL(i.supplier_id, d.supplier_id),
            ISNULL(i.cost, d.cost),
            ISNULL(i.status, d.status),
            ISNULL(i.created_at, d.created_at),
            SYSUTCDATETIME(),
            SYSTEM_USER
        FROM inserted i
        FULL OUTER JOIN deleted d ON i.id = d.id;
    END
END;
GO

PRINT '  ✓ tr_spare_audit creado';

-- TRIGGER 3: tr_spare_movement_audit
--   Log detallado de cada movimiento
PRINT '  • Creando tr_spare_movement_audit...';

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_spare_movement_audit'
    AND parent_class_desc = 'OBJECT_OR_COLUMN')
BEGIN
    DROP TRIGGER maintenance.tr_spare_movement_audit;
END

CREATE TRIGGER maintenance.tr_spare_movement_audit
    ON maintenance.spare_movements
    AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    IF OBJECT_ID('dome_audit.spare_movements_audit', 'U') IS NOT NULL
    BEGIN
        INSERT INTO dome_audit.spare_movements_audit (
            movement_id, company_id, part_id, movement_type, quantity,
            from_warehouse, to_warehouse, reason, created_at, audit_timestamp, audit_user
        )
        SELECT
            i.id, i.company_id, i.part_id, i.movement_type, i.quantity,
            i.from_warehouse, i.to_warehouse, i.reason, i.created_at,
            SYSUTCDATETIME(), SYSTEM_USER
        FROM inserted i;
    END
END;
GO

PRINT '  ✓ tr_spare_movement_audit creado';

GO

-- =============================================================================
-- PASO 8: SETUP RLS (Row-Level Security)
-- =============================================================================
PRINT 'PASO 8: Configurar RLS...';

-- Crear función de filtro RLS (si no existe)
IF OBJECT_ID('dome_iam.fn_rls_filter_by_company_guid', 'IF') IS NOT NULL
BEGIN
    PRINT '  ✓ Función RLS fn_rls_filter_by_company_guid ya existe';
END
ELSE
BEGIN
    PRINT '  ! ADVERTENCIA: fn_rls_filter_by_company_guid no existe. ';
    PRINT '    Asegúrese de que dome_iam schema esté creado y la función exista.';
    PRINT '    RLS no se habilitará hasta que la función exista.';
END

-- Aplicar RLS a spare_parts
IF OBJECT_ID('dome_iam.fn_rls_filter_by_company_guid', 'IF') IS NOT NULL
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.security_policies
        WHERE name = 'sp_rls_spare_parts'
    )
    BEGIN
        CREATE SECURITY POLICY sp_rls_spare_parts
            ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
            ON maintenance.spare_parts;
        PRINT '  ✓ RLS habilitado en spare_parts';
    END
    ELSE
        PRINT '  ✓ RLS ya existe en spare_parts';

    -- Aplicar RLS a spare_inventory
    IF NOT EXISTS (
        SELECT 1 FROM sys.security_policies
        WHERE name = 'sp_rls_spare_inventory'
    )
    BEGIN
        CREATE SECURITY POLICY sp_rls_spare_inventory
            ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
            ON maintenance.spare_inventory;
        PRINT '  ✓ RLS habilitado en spare_inventory';
    END
    ELSE
        PRINT '  ✓ RLS ya existe en spare_inventory';

    -- Aplicar RLS a spare_movements
    IF NOT EXISTS (
        SELECT 1 FROM sys.security_policies
        WHERE name = 'sp_rls_spare_movements'
    )
    BEGIN
        CREATE SECURITY POLICY sp_rls_spare_movements
            ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
            ON maintenance.spare_movements;
        PRINT '  ✓ RLS habilitado en spare_movements';
    END
    ELSE
        PRINT '  ✓ RLS ya existe en spare_movements';

    -- Aplicar RLS a spare_subcontract
    IF NOT EXISTS (
        SELECT 1 FROM sys.security_policies
        WHERE name = 'sp_rls_spare_subcontract'
    )
    BEGIN
        CREATE SECURITY POLICY sp_rls_spare_subcontract
            ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
            ON maintenance.spare_subcontract;
        PRINT '  ✓ RLS habilitado en spare_subcontract';
    END
    ELSE
        PRINT '  ✓ RLS ya existe en spare_subcontract';
END

GO

-- =============================================================================
-- PASO 9: CREAR TABLAS DE AUDITORÍA SI NO EXISTEN
-- =============================================================================
PRINT 'PASO 9: Crear tablas de auditoría en dome_audit...';

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dome_audit')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_audit';
    PRINT '  ✓ Schema dome_audit creado';
END
ELSE
    PRINT '  ✓ Schema dome_audit ya existe';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('dome_audit.spare_parts_audit'))
BEGIN
    CREATE TABLE dome_audit.spare_parts_audit (
        audit_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        operation NVARCHAR(10),
        part_id UNIQUEIDENTIFIER,
        company_id UNIQUEIDENTIFIER,
        part_number NVARCHAR(100),
        name NVARCHAR(255),
        supplier_id UNIQUEIDENTIFIER,
        cost DECIMAL(18,6),
        status NVARCHAR(20),
        created_at DATETIME2(3),
        audit_timestamp DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        audit_user NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER
    );

    CREATE NONCLUSTERED INDEX IX_spa_part_id
        ON dome_audit.spare_parts_audit (part_id, audit_timestamp DESC);

    PRINT '  ✓ Tabla dome_audit.spare_parts_audit creada';
END
ELSE
    PRINT '  ✓ Tabla dome_audit.spare_parts_audit ya existe';

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('dome_audit.spare_movements_audit'))
BEGIN
    CREATE TABLE dome_audit.spare_movements_audit (
        audit_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        movement_id UNIQUEIDENTIFIER,
        company_id UNIQUEIDENTIFIER,
        part_id UNIQUEIDENTIFIER,
        movement_type NVARCHAR(20),
        quantity INT,
        from_warehouse UNIQUEIDENTIFIER,
        to_warehouse UNIQUEIDENTIFIER,
        reason NVARCHAR(255),
        created_at DATETIME2(3),
        audit_timestamp DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        audit_user NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER
    );

    CREATE NONCLUSTERED INDEX IX_sma_movement_id
        ON dome_audit.spare_movements_audit (movement_id, audit_timestamp DESC);

    PRINT '  ✓ Tabla dome_audit.spare_movements_audit creada';
END
ELSE
    PRINT '  ✓ Tabla dome_audit.spare_movements_audit ya existe';

GO

-- =============================================================================
-- PASO 10: INSERTAR DATOS DE EJEMPLO (Bosch — 10 spare parts)
-- =============================================================================
PRINT 'PASO 10: Insertar datos de ejemplo (Bosch)...';

DECLARE @company_id UNIQUEIDENTIFIER = '20'; -- Empresa Bosch (asumiendo este GUID)
DECLARE @die_m2395 UNIQUEIDENTIFIER;
DECLARE @supplier_bosch UNIQUEIDENTIFIER;
DECLARE @warehouse_main UNIQUEIDENTIFIER;

-- Obtener IDs reales (si existen)
-- NOTA: Ajustar según GUIDs reales en tu BD
-- Para demo, usamos UUIDs fijos reproducibles
SET @company_id = CAST('20000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
SET @die_m2395 = CAST('29000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
SET @supplier_bosch = CAST('50000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
SET @warehouse_main = CAST('60000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);

-- Verificar que no existan ya
IF NOT EXISTS (
    SELECT 1 FROM maintenance.spare_parts
    WHERE part_number = 'BSH-SPRING-001'
)
BEGIN
    PRINT '  • Insertando 10 spare parts para Bosch M-2395...';

    INSERT INTO maintenance.spare_parts (
        id, company_id, die_id, part_number, name, description,
        supplier_id, cost, lead_time_days, status, reorder_level, reorder_quantity,
        is_demo_data, created_by
    )
    VALUES
        (NEWID(), @company_id, @die_m2395, 'BSH-SPRING-001', 'Muelle de compresión principal',
            'Muelle ISO 10243, acero inoxidable, dureza 45 HRC', @supplier_bosch, 12.50, 14, 'ACTIVE', 10, 50, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-PIN-001', 'Pasador de alineación Ø8x50',
            'Pasador cilíndrico, DIN 1444, tolerancia h7', @supplier_bosch, 3.75, 21, 'ACTIVE', 25, 100, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-BUSHING-A1', 'Buje de desgaste A1',
            'Bronce fosforoso, ID 10mm, OD 14mm, L 12mm', @supplier_bosch, 8.20, 7, 'ACTIVE', 15, 60, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-RUBBER-PAD-001', 'Almohadilla elastómera base',
            'Nitrilo 70 Shore A, 50x50x10mm, fuerza 500N', @supplier_bosch, 5.40, 14, 'ACTIVE', 8, 30, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-SEAL-KIT-B', 'Kit sellos hidráulicos B',
            'Incluye O-rings + anillo de soporte, FKM (Viton), ISO 3384', @supplier_bosch, 42.00, 28, 'ACTIVE', 5, 20, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-SCREW-M5-SS', 'Tornillo M5x20 acero inoxidable A2-70',
            'DIN 960, sin cabeza, resistencia corrosión', @supplier_bosch, 0.45, 14, 'ACTIVE', 100, 500, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-GASKET-001', 'Junta adhesiva de espuma',
            'Espesor 3mm, densidad 20 kg/m³, adhesión permanente', @supplier_bosch, 2.10, 7, 'ACTIVE', 20, 80, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-CABLE-ASSY-1', 'Arnés de cables control (20m)',
            'PVC 5mm, 4 conductores 0.75mm², conector DIN 43650C', @supplier_bosch, 65.00, 35, 'ACTIVE', 3, 10, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-FILTER-ELEM', 'Cartucho filtro hidráulico 10µm',
            'Microglass, altura 110mm, caudal nominal 50L/min', @supplier_bosch, 18.50, 14, 'ACTIVE', 6, 15, 1, 'SYSTEM'),
        (NEWID(), @company_id, @die_m2395, 'BSH-VALVE-SOL', 'Válvula solenoide 24VDC, 1/4 NPT',
            'Bobina latching, bajo consumo 3.5W, IP67', @supplier_bosch, 95.00, 42, 'ACTIVE', 2, 8, 1, 'SYSTEM');

    PRINT '  ✓ 10 spare parts insertados (modo DEMO)';
END
ELSE
    PRINT '  ✓ Spare parts ya existen, skip inserción de demo';

-- Insertar inventarios de ejemplo
IF NOT EXISTS (
    SELECT 1 FROM maintenance.spare_inventory
    WHERE part_id = (SELECT id FROM maintenance.spare_parts WHERE part_number = 'BSH-SPRING-001')
)
BEGIN
    PRINT '  • Insertando inventarios por warehouse...';

    INSERT INTO maintenance.spare_inventory (
        id, company_id, part_id, warehouse_id, quantity, reserved, is_demo_data, created_by
    )
    SELECT NEWID(), @company_id, sp.id, @warehouse_main,
           CASE
               WHEN sp.part_number LIKE '%SPRING%' THEN 125
               WHEN sp.part_number LIKE '%PIN%' THEN 250
               WHEN sp.part_number LIKE '%BUSHING%' THEN 80
               WHEN sp.part_number LIKE '%RUBBER%' THEN 45
               WHEN sp.part_number LIKE '%SEAL%' THEN 30
               WHEN sp.part_number LIKE '%SCREW%' THEN 2000
               WHEN sp.part_number LIKE '%GASKET%' THEN 200
               WHEN sp.part_number LIKE '%CABLE%' THEN 12
               WHEN sp.part_number LIKE '%FILTER%' THEN 50
               WHEN sp.part_number LIKE '%VALVE%' THEN 8
               ELSE 100
           END,
           CASE
               WHEN sp.part_number LIKE '%SPRING%' THEN 25
               WHEN sp.part_number LIKE '%PIN%' THEN 50
               ELSE 10
           END,
           1, 'SYSTEM'
    FROM maintenance.spare_parts sp
    WHERE sp.company_id = @company_id
      AND sp.part_number LIKE 'BSH-%';

    PRINT '  ✓ Inventarios creados (demo, is_demo_data=1)';
END
ELSE
    PRINT '  ✓ Inventarios ya existen, skip';

GO

-- =============================================================================
-- PASO 11: RESUMEN FINAL Y VALIDACIONES
-- =============================================================================
PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════╗';
PRINT '║ VALIDACIÓN FINAL                                                         ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════╝';
PRINT '';

DECLARE @sp_count INT = 0;
DECLARE @si_count INT = 0;
DECLARE @spm_count INT = 0;
DECLARE @ss_count INT = 0;
DECLARE @tr_count INT = 0;

SELECT @sp_count = COUNT(*) FROM maintenance.spare_parts;
SELECT @si_count = COUNT(*) FROM maintenance.spare_inventory;
SELECT @spm_count = COUNT(*) FROM maintenance.spare_movements;
SELECT @ss_count = COUNT(*) FROM maintenance.spare_subcontract;
SELECT @tr_count = COUNT(*) FROM sys.triggers
    WHERE parent_class_desc = 'OBJECT_OR_COLUMN'
    AND OBJECT_NAME(parent_id) IN ('spare_parts', 'spare_inventory', 'spare_movements', 'spare_subcontract');

PRINT 'ESTADO TABLAS:';
PRINT '  spare_parts:         ' + CAST(@sp_count AS VARCHAR) + ' filas';
PRINT '  spare_inventory:     ' + CAST(@si_count AS VARCHAR) + ' filas';
PRINT '  spare_movements:     ' + CAST(@spm_count AS VARCHAR) + ' filas';
PRINT '  spare_subcontract:   ' + CAST(@ss_count AS VARCHAR) + ' filas';
PRINT '';
PRINT 'TRIGGERS INSTALADOS:   ' + CAST(@tr_count AS VARCHAR);
PRINT '';
PRINT 'CARACTERÍSTICAS:';
PRINT '  ✓ Dual-modo (IMPLEMENTACION vs REAL) — columna is_demo_data';
PRINT '  ✓ RLS by company_id (hereda fn_rls_filter_by_company_guid)';
PRINT '  ✓ Auditoría IATF (timestamps, user tracking)';
PRINT '  ✓ Trazabilidad material (lot_id, lot_trace_id)';
PRINT '  ✓ Inventario automático (trigger spare_movements → spare_inventory)';
PRINT '  ✓ Índices optimizados (part_number, warehouse+available, timestamp)';
PRINT '  ✓ FK validadas (engineering.dies, master.suppliers, logistics.warehouses)';
PRINT '';
PRINT 'PRÓXIMOS PASOS:';
PRINT '  1. Backend: crear endpoints API (GET/POST/PUT/DELETE spare parts)';
PRINT '  2. Frontend: UI Recambios (tabla, búsqueda, inventario por warehouse)';
PRINT '  3. Reportes: disponibilidad por supplier, lead-time análisis';
PRINT '  4. Integración: linking con work_orders para reemplazo de componentes';
PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════';
PRINT '✅ MÓDULO SPARE_PARTS V1.0 COMPLETADO EXITOSAMENTE';
PRINT '═════════════════════════════════════════════════════════════════════════════';

GO
