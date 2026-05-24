-- ================================================================
-- MIGRATION 050: PGC 2007 Accounting Schema + Core Tables
-- ================================================================

CREATE SCHEMA accounting;
GO

-- TABLE: accounting.plan_cuentas (Chart of Accounts)
CREATE TABLE accounting.plan_cuentas (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    company_id UNIQUEIDENTIFIER NOT NULL,
    codigo_cuenta VARCHAR(20) NOT NULL UNIQUE,
    descripcion NVARCHAR(255) NOT NULL,
    tipo_cuenta VARCHAR(50),
    grupo_cuenta VARCHAR(20),
    nivel_digitos INT,

    saldo_inicial_debe DECIMAL(18, 2) DEFAULT 0,
    saldo_inicial_haber DECIMAL(18, 2) DEFAULT 0,
    saldo_actual_debe DECIMAL(18, 2) DEFAULT 0,
    saldo_actual_haber DECIMAL(18, 2) DEFAULT 0,

    is_active BIT DEFAULT 1,
    created_at DATETIME2 DEFAULT GETDATE(),
    created_by UNIQUEIDENTIFIER,
    modified_at DATETIME2,
    modified_by UNIQUEIDENTIFIER,

    CONSTRAINT fk_pc_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
    CONSTRAINT chk_codigo_format CHECK (codigo_cuenta LIKE '[0-9][0-9][0-9][0-9]')
);

-- TABLE: accounting.asiento (Journal Entry)
CREATE TABLE accounting.asiento (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    company_id UNIQUEIDENTIFIER NOT NULL,
    numero_asiento INT IDENTITY(1000, 1),
    fecha_asiento DATE NOT NULL,
    concepto NVARCHAR(500),

    total_debe DECIMAL(18, 2) DEFAULT 0,
    total_haber DECIMAL(18, 2) DEFAULT 0,

    estado VARCHAR(20) DEFAULT 'BORRADOR',
    created_by UNIQUEIDENTIFIER,
    created_at DATETIME2 DEFAULT GETDATE(),
    modified_at DATETIME2,

    CONSTRAINT fk_asiento_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
    CONSTRAINT chk_debe_haber CHECK (ABS(total_debe - total_haber) < 0.01)
);

-- TABLE: accounting.linea_asiento (Journal Entry Lines)
CREATE TABLE accounting.linea_asiento (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    asiento_id UNIQUEIDENTIFIER NOT NULL,
    plan_cuentas_id UNIQUEIDENTIFIER NOT NULL,

    numero_linea INT,
    debe DECIMAL(18, 2) DEFAULT 0,
    haber DECIMAL(18, 2) DEFAULT 0,
    concepto NVARCHAR(255),
    origen_id VARCHAR(50),

    created_at DATETIME2 DEFAULT GETDATE(),

    CONSTRAINT fk_linea_asiento FOREIGN KEY (asiento_id) REFERENCES accounting.asiento(id),
    CONSTRAINT fk_linea_cuenta FOREIGN KEY (plan_cuentas_id) REFERENCES accounting.plan_cuentas(id),
    CONSTRAINT chk_linea_debe_haber CHECK ((debe > 0 AND haber = 0) OR (debe = 0 AND haber > 0))
);

-- Create Indexes
CREATE INDEX idx_plan_cuentas_codigo ON accounting.plan_cuentas(codigo_cuenta);
CREATE INDEX idx_asiento_fecha ON accounting.asiento(fecha_asiento, company_id);
CREATE INDEX idx_linea_asiento_cuenta ON accounting.linea_asiento(plan_cuentas_id);

-- Populate Sample Data
INSERT INTO accounting.plan_cuentas (company_id, codigo_cuenta, descripcion, tipo_cuenta, grupo_cuenta)
VALUES
    ('1960BF0D-541E-F111-BD92-3CE9F7C1ABEB', '1000', 'Capital Social', 'PASIVO', '1'),
    ('1960BF0D-541E-F111-BD92-3CE9F7C1ABEB', '2100', 'Construcciones', 'ACTIVO', '2'),
    ('1960BF0D-541E-F111-BD92-3CE9F7C1ABEB', '5700', 'Gastos de Transporte', 'RESULTADO_NEGATIVO', '5'),
    ('1960BF0D-541E-F111-BD92-3CE9F7C1ABEB', '6010', 'Compra de Materiales', 'RESULTADO_NEGATIVO', '6'),
    ('1960BF0D-541E-F111-BD92-3CE9F7C1ABEB', '7001', 'Ingresos Ventas', 'RESULTADO_POSITIVO', '7');

PRINT 'Migration 050 Complete: Accounting schema and 3 core tables created'
GO
