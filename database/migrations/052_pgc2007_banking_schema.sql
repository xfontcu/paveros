-- ================================================================
-- MIGRATION 052: Banking Schema
-- ================================================================

CREATE SCHEMA banking;
GO

-- TABLE: banking.cuenta_bancaria
CREATE TABLE banking.cuenta_bancaria (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    company_id UNIQUEIDENTIFIER NOT NULL,

    numero_cuenta VARCHAR(50) NOT NULL UNIQUE,
    banco_id UNIQUEIDENTIFIER,
    titular NVARCHAR(255),

    saldo_actual DECIMAL(18, 2) DEFAULT 0,
    saldo_conciliado DECIMAL(18, 2) DEFAULT 0,

    estado VARCHAR(20) DEFAULT 'ACTIVA',
    created_at DATETIME2 DEFAULT GETDATE(),

    CONSTRAINT fk_bc_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id)
);

-- TABLE: banking.movimiento_bancario
CREATE TABLE banking.movimiento_bancario (
    id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    cuenta_bancaria_id UNIQUEIDENTIFIER NOT NULL,

    fecha_movimiento DATE NOT NULL,
    importe DECIMAL(18, 2),
    concepto NVARCHAR(500),
    referencia VARCHAR(50),

    tipo_movimiento VARCHAR(20),
    asiento_id UNIQUEIDENTIFIER,

    created_at DATETIME2 DEFAULT GETDATE(),

    CONSTRAINT fk_mb_cuenta FOREIGN KEY (cuenta_bancaria_id) REFERENCES banking.cuenta_bancaria(id),
    CONSTRAINT fk_mb_asiento FOREIGN KEY (asiento_id) REFERENCES accounting.asiento(id)
);

CREATE INDEX idx_movimiento_fecha ON banking.movimiento_bancario(fecha_movimiento);

PRINT 'Migration 052 Complete: Banking schema created'
GO
