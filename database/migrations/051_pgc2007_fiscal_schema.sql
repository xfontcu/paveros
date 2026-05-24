-- ================================================================
-- MIGRATION 051: PGC 2007 Fiscal Schema (VAT & Tax)
-- ================================================================

CREATE SCHEMA fiscal;
GO

-- TABLE: fiscal.modelo_303 (VAT Return - Quarterly)
CREATE TABLE fiscal.modelo_303 (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    company_id UNIQUEIDENTIFIER NOT NULL,

    periodo_trimestre INT CHECK (periodo_trimestre BETWEEN 1 AND 4),
    periodo_ano INT NOT NULL,

    iva_repercutido DECIMAL(18, 2) DEFAULT 0,
    iva_deducible DECIMAL(18, 2) DEFAULT 0,
    cuota_diferencial DECIMAL(18, 2) GENERATED ALWAYS AS (iva_repercutido - iva_deducible) STORED,

    estado_declaracion VARCHAR(30) DEFAULT 'NO_PRESENTADA',
    created_at DATETIME2 DEFAULT GETDATE(),

    CONSTRAINT fk_303_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
    CONSTRAINT uk_303 UNIQUE (company_id, periodo_trimestre, periodo_ano)
);

-- TABLE: fiscal.modelo_130 (Monthly Self-Assessment)
CREATE TABLE fiscal.modelo_130 (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    company_id UNIQUEIDENTIFIER NOT NULL,

    periodo_mes INT CHECK (periodo_mes BETWEEN 1 AND 12),
    periodo_ano INT NOT NULL,

    cifra_negocios DECIMAL(18, 2) DEFAULT 0,
    cuota_tributaria DECIMAL(18, 2) DEFAULT 0,
    pagos_a_cuenta DECIMAL(18, 2) DEFAULT 0,
    resultado DECIMAL(18, 2) GENERATED ALWAYS AS (cuota_tributaria - pagos_a_cuenta) STORED,

    estado_declaracion VARCHAR(30) DEFAULT 'NO_PRESENTADA',
    created_at DATETIME2 DEFAULT GETDATE(),

    CONSTRAINT fk_130_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
    CONSTRAINT uk_130 UNIQUE (company_id, periodo_mes, periodo_ano)
);

CREATE INDEX idx_modelo303_periodo ON fiscal.modelo_303(company_id, periodo_ano);
CREATE INDEX idx_modelo130_periodo ON fiscal.modelo_130(company_id, periodo_ano);

PRINT 'Migration 051 Complete: Fiscal schema and VAT tables created'
GO
