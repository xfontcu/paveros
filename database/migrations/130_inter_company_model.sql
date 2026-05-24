-- ============================================================================
-- MIGRACION 130: Inter-Company Die/Production Model
-- PaverBD Omega v27
-- Fecha: 2026-03-27
-- Descripcion: Modelo interempresarial troquel/produccion.
--   - Cada troquel tiene una empresa PROPIETARIA (quien factura al cliente final)
--   - Cada OF puede ser PRODUCIDA por una empresa diferente
--   - Materia prima suministrada por: propietario, productor o cliente
--   - Si owner != producer => factura interna automatica
--   - Margen = precio_cliente - coste_produccion - coste_material
-- ============================================================================

SET NOCOUNT ON;
GO

PRINT '=== MIGRACION 130: Inter-Company Die/Production Model ===';
GO

-- ============================================================================
-- 1) NUEVAS COLUMNAS en maintenance.manufacturing_orders
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders') AND name = 'owner_company_id')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders ADD
        owner_company_id UNIQUEIDENTIFIER NULL;
    PRINT '  + Columna owner_company_id anadida a manufacturing_orders';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders') AND name = 'producer_company_id')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders ADD
        producer_company_id UNIQUEIDENTIFIER NULL;
    PRINT '  + Columna producer_company_id anadida a manufacturing_orders';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders') AND name = 'material_supplier')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders ADD
        material_supplier VARCHAR(20) DEFAULT 'owner'
            CONSTRAINT CK_mo_material_supplier CHECK (material_supplier IN ('owner', 'producer', 'customer'));
    PRINT '  + Columna material_supplier anadida a manufacturing_orders';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders') AND name = 'material_supplier_company_id')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders ADD
        material_supplier_company_id UNIQUEIDENTIFIER NULL;
    PRINT '  + Columna material_supplier_company_id anadida a manufacturing_orders';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders') AND name = 'internal_invoice_required')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders ADD
        internal_invoice_required BIT DEFAULT 0;
    PRINT '  + Columna internal_invoice_required anadida a manufacturing_orders';
END
GO

-- FK owner_company_id -> box00_adn.companies
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_mo_owner_company')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders
        ADD CONSTRAINT FK_mo_owner_company
        FOREIGN KEY (owner_company_id) REFERENCES box00_adn.companies(id);
    PRINT '  + FK owner_company_id -> companies';
END
GO

-- FK producer_company_id -> box00_adn.companies
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_mo_producer_company')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders
        ADD CONSTRAINT FK_mo_producer_company
        FOREIGN KEY (producer_company_id) REFERENCES box00_adn.companies(id);
    PRINT '  + FK producer_company_id -> companies';
END
GO

-- FK material_supplier_company_id -> box00_adn.companies
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_mo_material_supplier_company')
BEGIN
    ALTER TABLE maintenance.manufacturing_orders
        ADD CONSTRAINT FK_mo_material_supplier_company
        FOREIGN KEY (material_supplier_company_id) REFERENCES box00_adn.companies(id);
    PRINT '  + FK material_supplier_company_id -> companies';
END
GO

-- ============================================================================
-- 2) TABLA: commercial.internal_invoices
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'commercial')
BEGIN
    EXEC('CREATE SCHEMA commercial');
    PRINT '  + Schema commercial creado';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.objects WHERE object_id = OBJECT_ID('commercial.internal_invoices'))
BEGIN
    CREATE TABLE commercial.internal_invoices (
        id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
        company_id TINYINT DEFAULT 1,
        invoice_code VARCHAR(20) NOT NULL,

        from_company_id UNIQUEIDENTIFIER NOT NULL,  -- quien factura (ej: Fontime)
        to_company_id UNIQUEIDENTIFIER NOT NULL,     -- quien paga (ej: Paver)
        of_id UNIQUEIDENTIFIER NULL,                 -- OF vinculada

        concept VARCHAR(30) NOT NULL
            CONSTRAINT CK_ii_concept CHECK (concept IN ('produccion', 'materia_prima', 'subcontratacion', 'uso_troquel')),
        description NVARCHAR(500) NULL,

        -- Importes
        quantity INT NULL CONSTRAINT CK_ii_quantity CHECK (quantity > 0),
        unit_price_eur DECIMAL(10,2) NULL CONSTRAINT CK_ii_unit_price CHECK (unit_price_eur >= 0),
        subtotal_eur DECIMAL(12,2) NOT NULL CONSTRAINT CK_ii_subtotal CHECK (subtotal_eur >= 0),
        tax_rate DECIMAL(4,2) DEFAULT 21.00 CONSTRAINT CK_ii_tax_rate CHECK (tax_rate >= 0 AND tax_rate <= 100),
        tax_eur AS (CAST(subtotal_eur * tax_rate / 100 AS DECIMAL(12,2))) PERSISTED,
        total_eur AS (CAST(subtotal_eur * (1 + tax_rate / 100) AS DECIMAL(12,2))) PERSISTED,

        -- Desglose costes (JSON)
        cost_breakdown NVARCHAR(MAX) NULL,

        -- Estado workflow
        status VARCHAR(20) DEFAULT 'borrador'
            CONSTRAINT CK_ii_status CHECK (status IN ('borrador', 'enviada', 'aceptada', 'pagada', 'anulada')),

        issued_at DATETIME2 NULL,
        accepted_at DATETIME2 NULL,
        paid_at DATETIME2 NULL,

        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        created_by UNIQUEIDENTIFIER NULL,
        is_active BIT DEFAULT 1,

        -- Unique invoice code
        CONSTRAINT UQ_ii_invoice_code UNIQUE (invoice_code)
    );
    PRINT '  + Tabla commercial.internal_invoices creada';
END
GO

-- FKs for internal_invoices
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_ii_from_company')
BEGIN
    ALTER TABLE commercial.internal_invoices
        ADD CONSTRAINT FK_ii_from_company
        FOREIGN KEY (from_company_id) REFERENCES box00_adn.companies(id);
    PRINT '  + FK from_company_id -> companies';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_ii_to_company')
BEGIN
    ALTER TABLE commercial.internal_invoices
        ADD CONSTRAINT FK_ii_to_company
        FOREIGN KEY (to_company_id) REFERENCES box00_adn.companies(id);
    PRINT '  + FK to_company_id -> companies';
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_ii_of')
BEGIN
    ALTER TABLE commercial.internal_invoices
        ADD CONSTRAINT FK_ii_of
        FOREIGN KEY (of_id) REFERENCES maintenance.manufacturing_orders(id);
    PRINT '  + FK of_id -> manufacturing_orders';
END
GO

-- Indices
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ii_from_company' AND object_id = OBJECT_ID('commercial.internal_invoices'))
    CREATE INDEX IX_ii_from_company ON commercial.internal_invoices(from_company_id) WHERE is_active = 1;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ii_to_company' AND object_id = OBJECT_ID('commercial.internal_invoices'))
    CREATE INDEX IX_ii_to_company ON commercial.internal_invoices(to_company_id) WHERE is_active = 1;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ii_of_id' AND object_id = OBJECT_ID('commercial.internal_invoices'))
    CREATE INDEX IX_ii_of_id ON commercial.internal_invoices(of_id) WHERE is_active = 1;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ii_status' AND object_id = OBJECT_ID('commercial.internal_invoices'))
    CREATE INDEX IX_ii_status ON commercial.internal_invoices(status) WHERE is_active = 1;

PRINT '  + Indices internal_invoices creados';
GO

-- ============================================================================
-- 3) SEQUENCE para codigos de factura interna
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = 'seq_internal_invoice' AND schema_id = SCHEMA_ID('commercial'))
BEGIN
    CREATE SEQUENCE commercial.seq_internal_invoice START WITH 1 INCREMENT BY 1;
    PRINT '  + Sequence commercial.seq_internal_invoice creada';
END
GO

-- ============================================================================
-- 4) VISTA: Resumen produccion interempresarial
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.views WHERE object_id = OBJECT_ID('commercial.v_inter_company_summary'))
    DROP VIEW commercial.v_inter_company_summary;
GO

CREATE VIEW commercial.v_inter_company_summary AS
SELECT
    mo.id AS of_id,
    mo.of_number,
    oc.name AS owner_company,
    mo.owner_company_id,
    pc.name AS producer_company,
    mo.producer_company_id,
    mo.material_supplier,
    mc.name AS material_company,
    d.die_number,
    mo.batch_size AS quantity,
    mo.status,
    mo.internal_invoice_required,
    -- Costes internos
    (SELECT ISNULL(SUM(ii.subtotal_eur), 0)
     FROM commercial.internal_invoices ii
     WHERE ii.of_id = mo.id AND ii.concept = 'produccion' AND ii.is_active = 1
    ) AS production_cost_internal,
    (SELECT ISNULL(SUM(ii.subtotal_eur), 0)
     FROM commercial.internal_invoices ii
     WHERE ii.of_id = mo.id AND ii.concept = 'materia_prima' AND ii.is_active = 1
    ) AS material_cost_internal,
    (SELECT ISNULL(SUM(ii.total_eur), 0)
     FROM commercial.internal_invoices ii
     WHERE ii.of_id = mo.id AND ii.is_active = 1
    ) AS total_internal_cost,
    mo.created_at
FROM maintenance.manufacturing_orders mo
LEFT JOIN box00_adn.companies oc ON oc.id = mo.owner_company_id
LEFT JOIN box00_adn.companies pc ON pc.id = mo.producer_company_id
LEFT JOIN box00_adn.companies mc ON mc.id = mo.material_supplier_company_id
LEFT JOIN engineering.dies d ON d.id = mo.die_id
WHERE mo.is_active = 1;
GO

PRINT '  + Vista commercial.v_inter_company_summary creada';
GO

-- ============================================================================
-- 5) VISTA: Margen por empresa
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.views WHERE object_id = OBJECT_ID('commercial.v_margin_by_company'))
    DROP VIEW commercial.v_margin_by_company;
GO

CREATE VIEW commercial.v_margin_by_company AS
SELECT
    oc.id AS company_id,
    oc.name AS company,
    COUNT(DISTINCT mo.id) AS total_ofs,
    SUM(CASE WHEN mo.status = 'completada' THEN 1 ELSE 0 END) AS completed,
    SUM(CASE WHEN mo.status = 'active' THEN 1 ELSE 0 END) AS active,
    ISNULL(SUM(
        (SELECT ISNULL(SUM(ii.subtotal_eur), 0)
         FROM commercial.internal_invoices ii
         WHERE ii.of_id = mo.id AND ii.is_active = 1)
    ), 0) AS total_internal_cost,
    ISNULL(SUM(
        (SELECT ISNULL(SUM(ii.subtotal_eur), 0)
         FROM commercial.internal_invoices ii
         WHERE ii.from_company_id = oc.id AND ii.of_id = mo.id AND ii.is_active = 1)
    ), 0) AS total_invoiced_to_others,
    ISNULL(SUM(
        (SELECT ISNULL(SUM(ii.subtotal_eur), 0)
         FROM commercial.internal_invoices ii
         WHERE ii.to_company_id = oc.id AND ii.of_id = mo.id AND ii.is_active = 1)
    ), 0) AS total_paid_to_others
FROM maintenance.manufacturing_orders mo
JOIN box00_adn.companies oc ON oc.id = mo.owner_company_id
WHERE mo.is_active = 1
GROUP BY oc.id, oc.name;
GO

PRINT '  + Vista commercial.v_margin_by_company creada';
GO

-- ============================================================================
-- 6) TRIGGER: auto-set internal_invoice_required
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_mo_internal_invoice' AND parent_id = OBJECT_ID('maintenance.manufacturing_orders'))
    DROP TRIGGER maintenance.trg_mo_internal_invoice;
GO

CREATE TRIGGER maintenance.trg_mo_internal_invoice
ON maintenance.manufacturing_orders
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE mo
    SET internal_invoice_required = CASE
        WHEN mo.owner_company_id IS NOT NULL
             AND mo.producer_company_id IS NOT NULL
             AND mo.owner_company_id != mo.producer_company_id
        THEN 1
        ELSE 0
    END
    FROM maintenance.manufacturing_orders mo
    INNER JOIN inserted i ON i.id = mo.id
    WHERE mo.owner_company_id IS NOT NULL;
END;
GO

PRINT '  + Trigger trg_mo_internal_invoice creado';
GO

-- ============================================================================
-- 7) INDICES en manufacturing_orders para nuevas columnas
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_mo_owner_company' AND object_id = OBJECT_ID('maintenance.manufacturing_orders'))
    CREATE INDEX IX_mo_owner_company ON maintenance.manufacturing_orders(owner_company_id) WHERE is_active = 1;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_mo_producer_company' AND object_id = OBJECT_ID('maintenance.manufacturing_orders'))
    CREATE INDEX IX_mo_producer_company ON maintenance.manufacturing_orders(producer_company_id) WHERE is_active = 1;

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_mo_internal_invoice' AND object_id = OBJECT_ID('maintenance.manufacturing_orders'))
    CREATE INDEX IX_mo_internal_invoice ON maintenance.manufacturing_orders(internal_invoice_required)
        WHERE internal_invoice_required = 1 AND is_active = 1;

PRINT '  + Indices manufacturing_orders inter-company creados';
GO

PRINT '=== MIGRACION 130 COMPLETADA ===';
GO
