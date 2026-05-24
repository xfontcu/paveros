-- ============================================================================
-- Migration 121: Finished Goods Warehouse (Almacen Producto Terminado)
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- Crear schema logistics si no existe
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'logistics')
    EXEC('CREATE SCHEMA logistics');
GO

-- 1) Inventario de producto terminado
CREATE TABLE logistics.finished_goods_inventory (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT DEFAULT 1,
    product_id UNIQUEIDENTIFIER NULL,
    of_id UNIQUEIDENTIFIER NULL,
    lot_code VARCHAR(30) NOT NULL,

    quantity INT NOT NULL,
    CONSTRAINT CK_fgi_qty CHECK (quantity >= 0),
    location_code VARCHAR(30) NULL,
    pallet_id VARCHAR(20) NULL,

    status VARCHAR(20) DEFAULT 'disponible',
    CONSTRAINT CK_fgi_status CHECK (status IN ('disponible','reservado','expedido','devuelto','bloqueado')),

    quality_approved BIT DEFAULT 0,
    quality_certificate_id UNIQUEIDENTIFIER NULL,

    weight_kg DECIMAL(10,2) NULL,
    boxes_count INT NULL,

    received_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    shipped_at DATETIME2 NULL,
    delivery_note_id UNIQUEIDENTIFIER NULL,

    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    is_active BIT DEFAULT 1
);
GO

-- 2) Ordenes de picking
CREATE TABLE logistics.picking_orders (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT DEFAULT 1,
    picking_code VARCHAR(20) NOT NULL UNIQUE,
    order_id UNIQUEIDENTIFIER NULL,
    delivery_note_id UNIQUEIDENTIFIER NULL,

    status VARCHAR(20) DEFAULT 'pendiente',
    CONSTRAINT CK_po_status CHECK (status IN ('pendiente','en_preparacion','preparado','expedido')),

    items_count INT DEFAULT 0,
    total_boxes INT DEFAULT 0,
    total_weight_kg DECIMAL(10,2) DEFAULT 0,

    assigned_to UNIQUEIDENTIFIER NULL,
    started_at DATETIME2 NULL,
    completed_at DATETIME2 NULL,
    shipped_at DATETIME2 NULL,
    carrier NVARCHAR(100) NULL,
    tracking_number VARCHAR(50) NULL,

    notes NVARCHAR(500) NULL,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    is_active BIT DEFAULT 1
);
GO

-- 3) Lineas de picking
CREATE TABLE logistics.picking_lines (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    picking_id UNIQUEIDENTIFIER NOT NULL,
    inventory_id UNIQUEIDENTIFIER NOT NULL,
    requested_qty INT NOT NULL,
    picked_qty INT DEFAULT 0,
    location_code VARCHAR(30) NULL,
    picked_at DATETIME2 NULL,
    picked_by UNIQUEIDENTIFIER NULL,

    CONSTRAINT FK_pl_picking FOREIGN KEY (picking_id) REFERENCES logistics.picking_orders(id),
    CONSTRAINT FK_pl_inventory FOREIGN KEY (inventory_id) REFERENCES logistics.finished_goods_inventory(id)
);
GO

-- 4) Vista stock resumen
CREATE VIEW logistics.v_finished_goods_stock AS
SELECT
    fgi.product_id,
    SUM(CASE WHEN fgi.status = 'disponible' THEN fgi.quantity ELSE 0 END) AS qty_available,
    SUM(CASE WHEN fgi.status = 'reservado' THEN fgi.quantity ELSE 0 END) AS qty_reserved,
    SUM(CASE WHEN fgi.status = 'bloqueado' THEN fgi.quantity ELSE 0 END) AS qty_blocked,
    SUM(fgi.quantity) AS qty_total,
    COUNT(DISTINCT fgi.lot_code) AS lot_count,
    SUM(ISNULL(fgi.weight_kg, 0)) AS total_weight_kg
FROM logistics.finished_goods_inventory fgi
WHERE fgi.is_active = 1 AND fgi.status NOT IN ('expedido')
GROUP BY fgi.product_id;
GO

-- Indices
CREATE INDEX IX_fgi_product ON logistics.finished_goods_inventory(product_id) WHERE is_active = 1;
CREATE INDEX IX_fgi_lot ON logistics.finished_goods_inventory(lot_code);
CREATE INDEX IX_fgi_status ON logistics.finished_goods_inventory(status) WHERE is_active = 1;
CREATE INDEX IX_fgi_location ON logistics.finished_goods_inventory(location_code) WHERE is_active = 1;
CREATE INDEX IX_po_status ON logistics.picking_orders(status) WHERE is_active = 1;
CREATE INDEX IX_pl_picking ON logistics.picking_lines(picking_id);
GO

PRINT '=== Migration 121: Finished Goods Warehouse OK ===';
GO
