-- V272: ISA-95 Mapping completo Level 0-4
-- Cierra obsesión experto #37 ISA-95 Integración — "Mismo dato, mismo significado"
-- Antes: 1 sola tabla (equipment_hierarchy). Después: estructura completa Level 0→4 + adapters.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== V272: ISA-95 Level 0-4 mapping ===';
GO

-- ─── Level 4: Business Planning (ERP) ──────────────────────────────────────
IF OBJECT_ID('isa95.l4_business_orders') IS NULL
BEGIN
    CREATE TABLE isa95.l4_business_orders (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        l4_order_code   VARCHAR(50) NOT NULL,
        order_type      VARCHAR(20) NOT NULL,    -- 'manufacturing' | 'maintenance' | 'engineering'
        company_id      UNIQUEIDENTIFIER NOT NULL,
        customer_id     UNIQUEIDENTIFIER NULL,   -- vinculo commercial.customers
        external_ref    NVARCHAR(200) NULL,      -- referencia ERP externo
        priority        INT NOT NULL DEFAULT 5,  -- 1=highest, 10=lowest
        promised_date   DATE NULL,
        status          VARCHAR(20) NOT NULL DEFAULT 'planned',
        created_at      DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_l4_business_orders PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_l4_business_orders_code UNIQUE (l4_order_code),
        CONSTRAINT CK_l4_business_orders_type CHECK (order_type IN ('manufacturing','maintenance','engineering','commercial')),
        CONSTRAINT CK_l4_business_orders_status CHECK (status IN ('planned','released','in_progress','completed','cancelled'))
    );
    PRINT 'OK: isa95.l4_business_orders';
END
GO

-- ─── Level 3: Manufacturing Operations Management (MES) ────────────────────
IF OBJECT_ID('isa95.l3_operations_definition') IS NULL
BEGIN
    CREATE TABLE isa95.l3_operations_definition (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        operation_code      VARCHAR(50) NOT NULL,
        operation_type      VARCHAR(20) NOT NULL,  -- production | quality | maintenance | inventory
        l4_order_id         UNIQUEIDENTIFIER NULL,
        manufacturing_order_id UNIQUEIDENTIFIER NULL, -- vinculo a maintenance.manufacturing_orders
        equipment_id        UNIQUEIDENTIFIER NULL,    -- vinculo master.machines
        scheduled_start     DATETIME2 NULL,
        scheduled_end       DATETIME2 NULL,
        actual_start        DATETIME2 NULL,
        actual_end          DATETIME2 NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        status              VARCHAR(20) NOT NULL DEFAULT 'planned',
        CONSTRAINT PK_l3_operations PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_l3_operations_code UNIQUE (operation_code),
        CONSTRAINT CK_l3_operations_type CHECK (operation_type IN ('production','quality','maintenance','inventory'))
    );
    PRINT 'OK: isa95.l3_operations_definition';
END
GO

-- ─── Level 2: Supervisory Control (SCADA) ──────────────────────────────────
IF OBJECT_ID('isa95.l2_control_loops') IS NULL
BEGIN
    CREATE TABLE isa95.l2_control_loops (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        loop_code           VARCHAR(50) NOT NULL,
        equipment_id        UNIQUEIDENTIFIER NOT NULL,  -- master.machines
        setpoint_value      DECIMAL(18,4) NULL,
        process_variable    DECIMAL(18,4) NULL,
        control_mode        VARCHAR(20) NULL,  -- 'auto' | 'manual' | 'cascade'
        last_reading_at     DATETIME2 NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        CONSTRAINT PK_l2_control PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_l2_control_code UNIQUE (loop_code)
    );
    PRINT 'OK: isa95.l2_control_loops';
END
GO

-- ─── Level 1: Sensing & Manipulating (PLC/I&C) ─────────────────────────────
IF OBJECT_ID('isa95.l1_io_signals') IS NULL
BEGIN
    CREATE TABLE isa95.l1_io_signals (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        signal_code         VARCHAR(50) NOT NULL,
        equipment_id        UNIQUEIDENTIFIER NOT NULL,
        signal_type         VARCHAR(20) NOT NULL,  -- 'analog_in' | 'analog_out' | 'digital_in' | 'digital_out'
        opc_ua_node_id      NVARCHAR(500) NULL,    -- OPC-UA address
        modbus_register     INT NULL,
        unit_of_measure     VARCHAR(20) NULL,
        min_value           DECIMAL(18,4) NULL,
        max_value           DECIMAL(18,4) NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        CONSTRAINT PK_l1_io_signals PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_l1_io_code UNIQUE (signal_code),
        CONSTRAINT CK_l1_io_type CHECK (signal_type IN ('analog_in','analog_out','digital_in','digital_out'))
    );
    PRINT 'OK: isa95.l1_io_signals';
END
GO

-- ─── Level 0: Physical Process (sensors/actuators) ─────────────────────────
IF OBJECT_ID('isa95.l0_physical_devices') IS NULL
BEGIN
    CREATE TABLE isa95.l0_physical_devices (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        device_code         VARCHAR(50) NOT NULL,
        device_type         VARCHAR(50) NOT NULL,  -- 'sensor_vibration' | 'sensor_temperature' |
                                                    -- 'actuator_valve' | 'limit_switch' | etc.
        equipment_id        UNIQUEIDENTIFIER NOT NULL,
        manufacturer        NVARCHAR(100) NULL,
        model               NVARCHAR(100) NULL,
        serial_number       NVARCHAR(100) NULL,
        installation_date   DATE NULL,
        calibration_due     DATE NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        CONSTRAINT PK_l0_physical PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_l0_physical_code UNIQUE (device_code)
    );
    PRINT 'OK: isa95.l0_physical_devices';
END
GO

-- ─── Adapter views: ISA-95 → tablas existentes PaverBD ──────────────────────
-- Estas vistas exponen tablas existentes con nombres y schemas ISA-95 estándar.

EXEC('
CREATE OR ALTER VIEW isa95.v_equipment_master AS
SELECT
    m.id AS equipment_id,
    m.asset_code AS equipment_code,
    m.name AS equipment_name,
    m.category AS equipment_category,
    m.status AS equipment_status,
    m.power_kw,
    m.max_rpm,
    m.precision_mm,
    m.oee_target_pct,
    m.maintenance_interval_hours,
    m.iot_device_id,
    m.company_id,
    m.is_active
FROM master.machines m
');
PRINT 'OK: isa95.v_equipment_master (vista sobre master.machines)';
GO

EXEC('
CREATE OR ALTER VIEW isa95.v_material_master AS
SELECT
    m.id AS material_id,
    m.code AS material_code,
    m.name AS material_name,
    m.material_type,
    m.unit_of_measure,
    m.company_id
FROM master.materials m
');
PRINT 'OK: isa95.v_material_master (vista sobre master.materials)';
GO

EXEC('
CREATE OR ALTER VIEW isa95.v_personnel_master AS
SELECT
    s.id AS personnel_id,
    s.employee_code AS personnel_code,
    s.first_name + N'' '' + s.last_name AS personnel_name,
    s.department_id,
    s.company_id,
    s.is_active
FROM box00_adn.staff s
');
PRINT 'OK: isa95.v_personnel_master (vista sobre box00_adn.staff)';
GO

EXEC('
CREATE OR ALTER VIEW isa95.v_operations_schedule AS
SELECT
    mo.id AS operation_id,
    mo.order_code AS operation_code,
    ''production'' AS operation_type,
    NULL AS equipment_id,
    mo.created_at AS scheduled_start,
    mo.deadline AS scheduled_end,
    mo.status,
    mo.company_id
FROM maintenance.manufacturing_orders mo
WHERE mo.is_active = 1
');
PRINT 'OK: isa95.v_operations_schedule (vista sobre maintenance.manufacturing_orders)';
GO

EXEC('
CREATE OR ALTER VIEW isa95.v_operations_performance AS
SELECT
    oms.id AS operation_id,
    oms.machine_id AS equipment_id,
    oms.operator_id AS personnel_id,
    oms.started_at AS actual_start,
    oms.ended_at AS actual_end,
    DATEDIFF(MINUTE, oms.started_at, oms.ended_at) AS duration_minutes,
    oms.is_active AS active,
    oms.company_id
FROM production.operator_machine_sessions oms
');
PRINT 'OK: isa95.v_operations_performance (vista sobre production.operator_machine_sessions)';
GO

-- ─── SP: Reconciliación L4 ↔ L3 ────────────────────────────────────────────
CREATE OR ALTER PROCEDURE isa95.sp_link_l4_to_l3
    @l4_order_id UNIQUEIDENTIFIER,
    @manufacturing_order_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE isa95.l3_operations_definition
       SET l4_order_id = @l4_order_id
     WHERE manufacturing_order_id = @manufacturing_order_id;
END
GO
PRINT 'OK: isa95.sp_link_l4_to_l3';

PRINT '';
PRINT '=== V272 COMPLETADA — ISA-95 Level 0-4 mapping completo ===';
PRINT 'Estructura ISA-95 alineada con tablas existentes vía vistas adapter.';
GO
