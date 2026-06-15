-- FASE 1: ALINEACIÓN BLUEPRINT 100%
-- Ejecutar paso a paso en SSMS

SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON
SET XACT_ABORT ON

-- ============================================================================
-- TAREA 1.1: Columnas a transacciones_internas
-- ============================================================================
PRINT 'Tarea 1.1: Añadiendo columnas a transacciones_internas...'

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
              WHERE TABLE_NAME = 'internal_invoices' AND COLUMN_NAME = 'source_department_id')
BEGIN
    ALTER TABLE maintenance.internal_invoices ADD
        source_department_id UNIQUEIDENTIFIER,
        target_department_id UNIQUEIDENTIFIER,
        is_demo_data BIT DEFAULT 0,
        approval_by_user_id UNIQUEIDENTIFIER,
        approval_date DATETIME2
    PRINT '✓ Columnas añadidas'
END
ELSE
    PRINT '⚠ Columnas ya existen'

-- ============================================================================
-- TAREA 1.2: CREAR transacciones_detalles
-- ============================================================================
PRINT ''
PRINT 'Tarea 1.2: Creando transacciones_detalles...'

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
              WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'internal_invoice_lines')
BEGIN
    CREATE TABLE maintenance.internal_invoice_lines (
        id_linea UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        id_factura UNIQUEIDENTIFIER NOT NULL,
        component_id UNIQUEIDENTIFIER,
        quantity INT NOT NULL CHECK (quantity > 0),
        unit_price DECIMAL(12,4) NOT NULL,
        total_line DECIMAL(12,4) NOT NULL,
        cost_center_id VARCHAR(50),
        gl_account_code VARCHAR(20),
        is_demo_data BIT DEFAULT 0,
        created_at DATETIME2 DEFAULT GETDATE(),
        created_by UNIQUEIDENTIFIER,
        modified_at DATETIME2,
        modified_by UNIQUEIDENTIFIER,
        FOREIGN KEY (id_factura) REFERENCES maintenance.internal_invoices(id) ON DELETE CASCADE
    )

    CREATE NONCLUSTERED INDEX idx_lineas_factura ON maintenance.internal_invoice_lines(id_factura)
    CREATE NONCLUSTERED INDEX idx_lineas_componente ON maintenance.internal_invoice_lines(component_id)
    CREATE NONCLUSTERED INDEX idx_lineas_centro_coste ON maintenance.internal_invoice_lines(cost_center_id)

    PRINT '✓ Tabla y 3 índices creados'
END
ELSE
    PRINT '⚠ Tabla ya existe'

-- ============================================================================
-- TAREA 1.3: CREAR CMM inspections (IATF §8.6.4)
-- ============================================================================
PRINT ''
PRINT 'Tarea 1.3: Creando CMM inspections...'

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
              WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'cmm_inspections')
BEGIN
    CREATE TABLE quality.cmm_inspections (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        component_instance_id UNIQUEIDENTIFIER NOT NULL,
        machine_id UNIQUEIDENTIFIER,
        feature_name VARCHAR(100) NOT NULL,
        measured_mm DECIMAL(8,5) NOT NULL,
        nominal_mm DECIMAL(8,5) NOT NULL,
        tolerance_plus_um INT,
        tolerance_minus_um INT,
        violation_flag BIT DEFAULT 0,
        department_id UNIQUEIDENTIFIER,
        company_id UNIQUEIDENTIFIER NOT NULL,
        is_demo_data BIT DEFAULT 0,
        created_at DATETIME2 DEFAULT GETDATE(),
        created_by UNIQUEIDENTIFIER NOT NULL,
        modified_at DATETIME2,
        modified_by UNIQUEIDENTIFIER
    )

    CREATE NONCLUSTERED INDEX idx_cmm_component ON quality.cmm_inspections(component_instance_id)
    CREATE NONCLUSTERED INDEX idx_cmm_machine ON quality.cmm_inspections(machine_id)
    CREATE NONCLUSTERED INDEX idx_cmm_violation ON quality.cmm_inspections(violation_flag)

    PRINT '✓ Tabla CMM y 3 índices creados'
END
ELSE
    PRINT '⚠ Tabla CMM ya existe'

-- ============================================================================
-- TAREA 1.4: VISTA UNION vision + CMM
-- ============================================================================
PRINT ''
PRINT 'Tarea 1.4: Creando vista UNION vision+CMM...'

IF OBJECT_ID('quality.v_inspections_combined', 'V') IS NOT NULL
    DROP VIEW quality.v_inspections_combined

GO

CREATE VIEW quality.v_inspections_combined AS
SELECT
    id,
    'VISION_AI' as inspection_type,
    component_instance_id,
    NULL as machine_id,
    NULL as feature_name,
    NULL as measured_mm,
    NULL as nominal_mm,
    NULL as tolerance_plus_um,
    NULL as tolerance_minus_um,
    NULL as violation_flag,
    department_id,
    company_id,
    is_demo_data,
    created_at,
    created_by
FROM quality.vision_inspections

UNION ALL

SELECT
    id,
    'CMM' as inspection_type,
    component_instance_id,
    machine_id,
    feature_name,
    measured_mm,
    nominal_mm,
    tolerance_plus_um,
    tolerance_minus_um,
    violation_flag,
    department_id,
    company_id,
    is_demo_data,
    created_at,
    created_by
FROM quality.cmm_inspections

GO

PRINT '✓ Vista UNION creada'

-- ============================================================================
-- VALIDACIÓN
-- ============================================================================
PRINT ''
PRINT '===================== VALIDACIÓN FINAL ====================='

SELECT 'internal_invoices columns' as Validacion, COUNT(*) as Cantidad
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'internal_invoices'

SELECT 'internal_invoice_lines exists', COUNT(*)
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'internal_invoice_lines'

SELECT 'cmm_inspections exists', COUNT(*)
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'cmm_inspections'

SELECT 'v_inspections_combined exists', COUNT(*)
FROM INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'v_inspections_combined'

PRINT ''
PRINT '✅ FASE 1 BLUEPRINT 100% COMPLETADA'
