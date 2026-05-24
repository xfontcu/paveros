-- ============================================================================
-- Migration 127: Supplier Framework Contracts
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- Schema procurement ya existe

-- 1) Secuencia para codigos de contrato
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = 'seq_contract_code' AND schema_id = SCHEMA_ID('procurement'))
BEGIN
    CREATE SEQUENCE procurement.seq_contract_code
        AS INT START WITH 1 INCREMENT BY 1 MINVALUE 1 NO CYCLE;
END
GO

-- 2) Contratos marco con proveedores
CREATE TABLE procurement.framework_contracts (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT DEFAULT 1,
    contract_code VARCHAR(20) NOT NULL UNIQUE,
    supplier_id UNIQUEIDENTIFIER NOT NULL,
    title NVARCHAR(300) NOT NULL,
    contract_type VARCHAR(20) DEFAULT 'marco',
    CONSTRAINT CK_fc_type CHECK (contract_type IN ('marco','puntual','anual')),
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    CONSTRAINT CK_fc_dates CHECK (end_date >= start_date),
    status VARCHAR(20) DEFAULT 'activo',
    CONSTRAINT CK_fc_status CHECK (status IN ('borrador','activo','vencido','cancelado')),
    total_value_eur DECIMAL(12,2) NULL,
    consumed_value_eur DECIMAL(12,2) DEFAULT 0,
    CONSTRAINT CK_fc_consumed CHECK (consumed_value_eur >= 0),
    payment_terms_days INT DEFAULT 30,
    CONSTRAINT CK_fc_payment CHECK (payment_terms_days > 0),
    notes NVARCHAR(MAX) NULL,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    is_active BIT DEFAULT 1
);
GO

-- Indices
CREATE INDEX IX_fc_supplier ON procurement.framework_contracts(supplier_id) WHERE is_active = 1;
CREATE INDEX IX_fc_status ON procurement.framework_contracts(status) WHERE is_active = 1;
CREATE INDEX IX_fc_dates ON procurement.framework_contracts(start_date, end_date) WHERE is_active = 1;
GO

-- 3) Lista de precios por contrato
CREATE TABLE procurement.contract_price_list (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    contract_id UNIQUEIDENTIFIER NOT NULL,
    service_code VARCHAR(30) NULL,
    service_name NVARCHAR(200) NOT NULL,
    unit_price_eur DECIMAL(10,2) NOT NULL,
    CONSTRAINT CK_cpl_price CHECK (unit_price_eur >= 0),
    price_unit VARCHAR(20) DEFAULT 'hora',
    CONSTRAINT CK_cpl_unit CHECK (price_unit IN ('hora','pieza','kg','lote','unidad','m2','ml')),
    min_quantity INT NULL,
    valid_from DATE NULL,
    valid_to DATE NULL,
    is_active BIT DEFAULT 1,
    CONSTRAINT FK_cpl_contract FOREIGN KEY (contract_id) REFERENCES procurement.framework_contracts(id)
);
GO

CREATE INDEX IX_cpl_contract ON procurement.contract_price_list(contract_id) WHERE is_active = 1;
GO

-- 4) Vista estado de contratos
CREATE OR ALTER VIEW procurement.v_contract_status AS
SELECT
    fc.id,
    fc.contract_code,
    fc.title,
    fc.contract_type,
    fc.start_date,
    fc.end_date,
    fc.status,
    fc.total_value_eur,
    fc.consumed_value_eur,
    fc.payment_terms_days,
    fc.created_at,
    fc.is_active,
    -- Supplier info
    s.name AS supplier_name,
    s.fiscal_id AS supplier_nif,
    -- Consumed percentage
    CASE WHEN fc.total_value_eur > 0
        THEN CAST(fc.consumed_value_eur AS FLOAT) * 100.0 / fc.total_value_eur
        ELSE 0
    END AS consumed_pct,
    -- Remaining value
    CASE WHEN fc.total_value_eur IS NOT NULL
        THEN fc.total_value_eur - fc.consumed_value_eur
        ELSE NULL
    END AS remaining_eur,
    -- Days to expiry
    DATEDIFF(DAY, GETDATE(), fc.end_date) AS days_to_expiry,
    -- Expiring soon flag (< 30 days)
    CASE WHEN DATEDIFF(DAY, GETDATE(), fc.end_date) <= 30 AND fc.status = 'activo' THEN 1 ELSE 0 END AS expiring_soon,
    -- Price list item count
    (SELECT COUNT(*) FROM procurement.contract_price_list cpl WHERE cpl.contract_id = fc.id AND cpl.is_active = 1) AS price_items_count
FROM procurement.framework_contracts fc
LEFT JOIN procurement.suppliers s ON s.id = fc.supplier_id
WHERE fc.is_active = 1;
GO

-- 5) Seed: contratos de ejemplo
INSERT INTO procurement.framework_contracts
    (contract_code, supplier_id, title, contract_type, start_date, end_date, status, total_value_eur, consumed_value_eur, payment_terms_days, notes)
SELECT
    'CM-' + FORMAT(ROW_NUMBER() OVER (ORDER BY s.name), '0000'),
    s.id,
    N'Contrato Marco ' + CAST(YEAR(GETDATE()) AS VARCHAR) + N' — ' + s.name,
    CASE ROW_NUMBER() OVER (ORDER BY s.name) % 3
        WHEN 0 THEN 'marco' WHEN 1 THEN 'anual' ELSE 'puntual' END,
    DATEFROMPARTS(YEAR(GETDATE()), 1, 1),
    DATEFROMPARTS(YEAR(GETDATE()), 12, 31),
    'activo',
    CAST((ROW_NUMBER() OVER (ORDER BY s.name)) * 15000 + 10000 AS DECIMAL(12,2)),
    CAST((ROW_NUMBER() OVER (ORDER BY s.name)) * 4000 AS DECIMAL(12,2)),
    CASE ROW_NUMBER() OVER (ORDER BY s.name) % 3
        WHEN 0 THEN 30 WHEN 1 THEN 60 ELSE 45 END,
    N'Contrato generado automaticamente por migracion 127'
FROM (SELECT TOP 5 id, name FROM procurement.suppliers WHERE is_active = 1 ORDER BY name) s;
GO

PRINT '=== Migration 127: Supplier Framework Contracts — COMPLETADA ===';
GO
