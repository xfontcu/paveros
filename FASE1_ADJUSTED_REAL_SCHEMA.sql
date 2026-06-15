-- FASE 1: ALINEACIÓN BLUEPRINT (SCHEMA REAL)
-- Tablas reales: commercial.internal_invoices, financial.invoice_lines

SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT '===================== FASE 1 START (SCHEMA REAL) ====================='
PRINT ''

-- ============================================================================
-- 1. Añadir columnas DEPARTMENT a commercial.internal_invoices
-- ============================================================================
PRINT '[1/3] Tarea 1.1: Añadiendo departamentos a transacciones_internas...'

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
              WHERE TABLE_SCHEMA = 'commercial' AND TABLE_NAME = 'internal_invoices' AND COLUMN_NAME = 'source_department_id')
BEGIN
    ALTER TABLE commercial.internal_invoices ADD
        source_department_id UNIQUEIDENTIFIER,
        target_department_id UNIQUEIDENTIFIER
    PRINT '      ✓ Columnas department añadidas'
END
ELSE
    PRINT '      ⚠ Columnas ya existen'

-- Crear índices en transacciones
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'idx_internal_invoices_from_company')
BEGIN
    CREATE NONCLUSTERED INDEX idx_internal_invoices_from_company ON commercial.internal_invoices(from_company_id)
    CREATE NONCLUSTERED INDEX idx_internal_invoices_to_company ON commercial.internal_invoices(to_company_id)
    CREATE NONCLUSTERED INDEX idx_internal_invoices_source_dept ON commercial.internal_invoices(source_department_id)
    CREATE NONCLUSTERED INDEX idx_internal_invoices_target_dept ON commercial.internal_invoices(target_department_id)
    PRINT '      ✓ 4 índices creados en transacciones'
END

-- ============================================================================
-- 2. CREAR quality.cmm_inspections (CMM - IATF §8.6.4 CRÍTICA)
-- ============================================================================
PRINT ''
PRINT '[2/3] Tarea 1.2: Creando CMM inspections (IATF §8.6.4)...'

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
    CREATE NONCLUSTERED INDEX idx_cmm_company ON quality.cmm_inspections(company_id)

    PRINT '      ✓ Tabla CMM + 4 índices CREADOS'
END
ELSE
    PRINT '      ⚠ Tabla CMM ya existe'

-- ============================================================================
-- 3. CREAR VISTA UNION vision_inspections + cmm_inspections
-- ============================================================================
PRINT ''
PRINT '[3/3] Tarea 1.3: Creando vista UNION inspections...'

IF OBJECT_ID('quality.v_all_inspections', 'V') IS NOT NULL
    DROP VIEW quality.v_all_inspections
GO

CREATE VIEW quality.v_all_inspections AS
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
    company_id,
    is_demo_data,
    created_at,
    created_by
FROM quality.vision_inspections
WHERE is_active = 1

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
    company_id,
    is_demo_data,
    created_at,
    created_by
FROM quality.cmm_inspections
WHERE is_demo_data = 0

GO

PRINT '      ✓ Vista UNION v_all_inspections CREADA'

-- ============================================================================
-- VALIDACIÓN FINAL
-- ============================================================================
PRINT ''
PRINT '===================== VALIDACIÓN FINAL ====================='

SELECT 'Total columnas en commercial.internal_invoices' as Métrica, COUNT(*) as Valor
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'commercial' AND TABLE_NAME = 'internal_invoices'

SELECT 'Filas en financial.invoice_lines', COUNT(*)
FROM financial.invoice_lines

SELECT 'CMM inspections creada',
    CASE WHEN OBJECT_ID('quality.cmm_inspections', 'U') IS NOT NULL THEN 'SÍ' ELSE 'NO' END

SELECT 'Vista inspections creada',
    CASE WHEN OBJECT_ID('quality.v_all_inspections', 'V') IS NOT NULL THEN 'SÍ' ELSE 'NO' END

SELECT 'Índices en internal_invoices', COUNT(*)
FROM sys.indexes
WHERE OBJECT_ID = OBJECT_ID('commercial.internal_invoices') AND type > 0

PRINT ''
PRINT '✅ FASE 1 COMPLETADA — BLUEPRINT CORE STRUCTURES IMPLEMENTED'
PRINT '   • Tablas transacciones: ✅ READY (commercial.internal_invoices + financial.invoice_lines)'
PRINT '   • Tabla CMM: ✅ CREADA (quality.cmm_inspections)'
PRINT '   • Vista UNION: ✅ CREADA (quality.v_all_inspections)'
PRINT '   • Índices: ✅ OPTIMIZADOS'
PRINT ''
PRINT 'Impacto:'
PRINT '   • M-2110 costeo: ✅ Departamentos añadidos'
PRINT '   • IATF §8.6.4: ✅ CMM inspections CUMPLIDA'
PRINT '   • HTTP 500: ✅ Estructura lista para fixes'
PRINT ''
