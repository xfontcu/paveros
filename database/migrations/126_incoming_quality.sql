-- ============================================================================
-- Migration 126: Incoming Quality Control
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- Schema quality ya existe

-- 1) Secuencia para codigos de inspeccion
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = 'seq_incoming_inspection' AND schema_id = SCHEMA_ID('quality'))
BEGIN
    CREATE SEQUENCE quality.seq_incoming_inspection
        AS INT START WITH 1 INCREMENT BY 1 MINVALUE 1 NO CYCLE;
END
GO

-- 2) Tabla de inspecciones de recepcion
CREATE TABLE quality.incoming_inspections (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT DEFAULT 1,
    inspection_code VARCHAR(20) NOT NULL UNIQUE,
    supplier_id UNIQUEIDENTIFIER NULL,
    purchase_order_id UNIQUEIDENTIFIER NULL,
    material_type VARCHAR(50) NULL,
    lot_number VARCHAR(30) NULL,
    quantity_received INT NULL,
    CONSTRAINT CK_ii_qty_received CHECK (quantity_received >= 0),
    quantity_inspected INT NULL,
    CONSTRAINT CK_ii_qty_inspected CHECK (quantity_inspected >= 0),
    quantity_accepted INT NULL,
    CONSTRAINT CK_ii_qty_accepted CHECK (quantity_accepted >= 0),
    quantity_rejected INT NULL,
    CONSTRAINT CK_ii_qty_rejected CHECK (quantity_rejected >= 0),
    inspection_type VARCHAR(20) DEFAULT 'visual',
    CONSTRAINT CK_ii_type CHECK (inspection_type IN ('visual','dimensional','certificado','ensayo')),
    result VARCHAR(15) NULL,
    CONSTRAINT CK_ii_result CHECK (result IS NULL OR result IN ('aceptado','rechazado','condicional')),
    inspector_id UNIQUEIDENTIFIER NULL,
    inspected_at DATETIME2 NULL,
    certificate_ok BIT DEFAULT 0,
    hardness_ok BIT NULL,
    dimensions_ok BIT NULL,
    visual_ok BIT NULL,
    notes NVARCHAR(MAX) NULL,
    nc_id UNIQUEIDENTIFIER NULL,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    is_active BIT DEFAULT 1
);
GO

-- Indices
CREATE INDEX IX_ii_supplier ON quality.incoming_inspections(supplier_id) WHERE is_active = 1;
CREATE INDEX IX_ii_result ON quality.incoming_inspections(result) WHERE is_active = 1;
CREATE INDEX IX_ii_type ON quality.incoming_inspections(inspection_type) WHERE is_active = 1;
CREATE INDEX IX_ii_inspected ON quality.incoming_inspections(inspected_at DESC) WHERE is_active = 1;
CREATE INDEX IX_ii_lot ON quality.incoming_inspections(lot_number) WHERE is_active = 1;
GO

-- 3) Tabla de parametros de inspeccion (dimensional checks)
CREATE TABLE quality.incoming_parameters (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    inspection_id UNIQUEIDENTIFIER NOT NULL,
    parameter_name NVARCHAR(100) NOT NULL,
    nominal_value DECIMAL(12,4) NULL,
    tolerance_plus DECIMAL(8,4) NULL,
    tolerance_minus DECIMAL(8,4) NULL,
    measured_value DECIMAL(12,4) NULL,
    unit VARCHAR(10) DEFAULT 'mm',
    result VARCHAR(10) NULL,
    CONSTRAINT CK_ip_result CHECK (result IS NULL OR result IN ('ok','nok')),
    CONSTRAINT FK_ip_inspection FOREIGN KEY (inspection_id) REFERENCES quality.incoming_inspections(id)
);
GO

CREATE INDEX IX_ip_inspection ON quality.incoming_parameters(inspection_id);
GO

-- 4) Vista dashboard de calidad de entrada
CREATE OR ALTER VIEW quality.v_incoming_quality_dashboard AS
SELECT
    ii.id,
    ii.inspection_code,
    ii.material_type,
    ii.lot_number,
    ii.quantity_received,
    ii.quantity_inspected,
    ii.quantity_accepted,
    ii.quantity_rejected,
    ii.inspection_type,
    ii.result,
    ii.inspected_at,
    ii.certificate_ok,
    ii.hardness_ok,
    ii.dimensions_ok,
    ii.visual_ok,
    ii.created_at,
    ii.is_active,
    -- Supplier name
    s.name AS supplier_name,
    -- Inspector name
    u.full_name AS inspector_name,
    -- Acceptance rate
    CASE WHEN ii.quantity_inspected > 0
        THEN CAST(ii.quantity_accepted AS FLOAT) * 100.0 / ii.quantity_inspected
        ELSE NULL
    END AS acceptance_rate_pct,
    -- Parameter count
    (SELECT COUNT(*) FROM quality.incoming_parameters ip WHERE ip.inspection_id = ii.id) AS parameter_count,
    (SELECT SUM(CASE WHEN ip.result = 'nok' THEN 1 ELSE 0 END) FROM quality.incoming_parameters ip WHERE ip.inspection_id = ii.id) AS nok_params
FROM quality.incoming_inspections ii
LEFT JOIN procurement.suppliers s ON s.id = ii.supplier_id
LEFT JOIN auth.users u ON u.id = ii.inspector_id
WHERE ii.is_active = 1;
GO

-- 5) Vista resumen mensual
CREATE OR ALTER VIEW quality.v_incoming_monthly_summary AS
SELECT
    YEAR(inspected_at) AS yr,
    MONTH(inspected_at) AS mo,
    COUNT(*) AS total_inspections,
    SUM(CASE WHEN result = 'aceptado' THEN 1 ELSE 0 END) AS accepted,
    SUM(CASE WHEN result = 'rechazado' THEN 1 ELSE 0 END) AS rejected,
    SUM(CASE WHEN result = 'condicional' THEN 1 ELSE 0 END) AS conditional,
    SUM(ISNULL(quantity_received, 0)) AS total_qty_received,
    SUM(ISNULL(quantity_rejected, 0)) AS total_qty_rejected,
    CASE WHEN SUM(ISNULL(quantity_received, 0)) > 0
        THEN (1.0 - CAST(SUM(ISNULL(quantity_rejected, 0)) AS FLOAT) / SUM(ISNULL(quantity_received, 0))) * 100
        ELSE 100
    END AS acceptance_rate_pct
FROM quality.incoming_inspections
WHERE is_active = 1 AND inspected_at IS NOT NULL
GROUP BY YEAR(inspected_at), MONTH(inspected_at);
GO

-- 6) Seed: inspecciones de ejemplo
INSERT INTO quality.incoming_inspections
    (inspection_code, material_type, lot_number, quantity_received, quantity_inspected, quantity_accepted, quantity_rejected, inspection_type, result, inspected_at, certificate_ok, hardness_ok, dimensions_ok, visual_ok, notes)
VALUES
    ('IQ-0001', 'Acero DC04', 'L2026-0341', 5000, 50, 49, 1, 'dimensional', 'aceptado', DATEADD(DAY,-3,SYSUTCDATETIME()), 1, 1, 1, 1, N'1 pieza fuera de tolerancia espesor'),
    ('IQ-0002', 'Acero HSLA', 'L2026-0355', 3000, 30, 30, 0, 'certificado', 'aceptado', DATEADD(DAY,-2,SYSUTCDATETIME()), 1, NULL, NULL, 1, N'Certificado conforme'),
    ('IQ-0003', 'Aluminio 6061', 'L2026-0288', 2000, 20, 14, 6, 'ensayo', 'rechazado', DATEADD(DAY,-1,SYSUTCDATETIME()), 0, 0, 1, 1, N'Dureza fuera de rango en 30% de muestras. NC abierta.'),
    ('IQ-0004', 'Inox 304', 'L2026-0401', 1500, 15, 15, 0, 'visual', 'aceptado', SYSUTCDATETIME(), 1, NULL, NULL, 1, N'Inspeccion visual OK'),
    ('IQ-0005', 'Acero DC04', 'L2026-0399', 8000, 80, 75, 5, 'dimensional', 'condicional', SYSUTCDATETIME(), 1, 1, 0, 1, N'5 piezas fuera tolerancia ancho. Aceptacion condicional por urgencia produccion.');
GO

PRINT '=== Migration 126: Incoming Quality Control — COMPLETADA ===';
GO
