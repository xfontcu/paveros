-- ============================================================================
-- Migration 128: Shipping / Expeditions
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- Schema logistics ya existe

-- 1) Secuencia para codigos de envio
IF NOT EXISTS (SELECT 1 FROM sys.sequences WHERE name = 'seq_shipment_code' AND schema_id = SCHEMA_ID('logistics'))
BEGIN
    CREATE SEQUENCE logistics.seq_shipment_code
        AS INT START WITH 1 INCREMENT BY 1 MINVALUE 1 NO CYCLE;
END
GO

-- 2) Tabla de expediciones
CREATE TABLE logistics.shipments_v2 (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    company_id TINYINT DEFAULT 1,
    shipment_code VARCHAR(20) NOT NULL UNIQUE,
    delivery_note_id UNIQUEIDENTIFIER NULL,
    order_id UNIQUEIDENTIFIER NULL,
    customer_id UNIQUEIDENTIFIER NULL,

    carrier_name NVARCHAR(100) NULL,
    carrier_phone VARCHAR(20) NULL,
    tracking_number VARCHAR(50) NULL,
    vehicle_plate VARCHAR(20) NULL,

    total_pallets INT DEFAULT 0,
    CONSTRAINT CK_sv2_pallets CHECK (total_pallets >= 0),
    total_boxes INT DEFAULT 0,
    CONSTRAINT CK_sv2_boxes CHECK (total_boxes >= 0),
    total_weight_kg DECIMAL(10,2) DEFAULT 0,
    CONSTRAINT CK_sv2_weight CHECK (total_weight_kg >= 0),

    pickup_date DATETIME2 NULL,
    estimated_delivery DATE NULL,
    actual_delivery DATE NULL,

    status VARCHAR(20) DEFAULT 'preparando',
    CONSTRAINT CK_sv2_status CHECK (status IN ('preparando','cargado','en_transito','entregado','incidencia')),

    delivery_confirmed BIT DEFAULT 0,
    delivery_signed_by NVARCHAR(100) NULL,

    notes NVARCHAR(500) NULL,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    is_active BIT DEFAULT 1
);
GO

-- Indices
CREATE INDEX IX_sv2_status ON logistics.shipments_v2(status) WHERE is_active = 1;
CREATE INDEX IX_sv2_customer ON logistics.shipments_v2(customer_id) WHERE is_active = 1;
CREATE INDEX IX_sv2_carrier ON logistics.shipments_v2(carrier_name) WHERE is_active = 1;
CREATE INDEX IX_sv2_pickup ON logistics.shipments_v2(pickup_date DESC) WHERE is_active = 1;
CREATE INDEX IX_sv2_estimated ON logistics.shipments_v2(estimated_delivery) WHERE is_active = 1;
GO

-- 3) Lineas de expedicion (items por envio)
CREATE TABLE logistics.shipment_lines (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    shipment_id UNIQUEIDENTIFIER NOT NULL,
    product_id UNIQUEIDENTIFIER NULL,
    description NVARCHAR(300) NOT NULL,
    quantity INT NOT NULL DEFAULT 1,
    CONSTRAINT CK_sl_qty CHECK (quantity > 0),
    weight_kg DECIMAL(8,2) NULL,
    pallet_number INT NULL,
    CONSTRAINT FK_sl_shipment FOREIGN KEY (shipment_id) REFERENCES logistics.shipments_v2(id)
);
GO

CREATE INDEX IX_sl_shipment ON logistics.shipment_lines(shipment_id);
GO

-- 4) Vista dashboard de expediciones
CREATE OR ALTER VIEW logistics.v_shipping_dashboard AS
SELECT
    s.id,
    s.shipment_code,
    s.carrier_name,
    s.tracking_number,
    s.vehicle_plate,
    s.total_pallets,
    s.total_boxes,
    s.total_weight_kg,
    s.pickup_date,
    s.estimated_delivery,
    s.actual_delivery,
    s.status,
    s.delivery_confirmed,
    s.delivery_signed_by,
    s.notes,
    s.created_at,
    s.is_active,
    -- Customer info
    c.name AS customer_name,
    -- Line count
    (SELECT COUNT(*) FROM logistics.shipment_lines sl WHERE sl.shipment_id = s.id) AS line_count,
    -- Delivery delay
    CASE
        WHEN s.actual_delivery IS NOT NULL AND s.estimated_delivery IS NOT NULL
        THEN DATEDIFF(DAY, s.estimated_delivery, s.actual_delivery)
        WHEN s.estimated_delivery IS NOT NULL AND s.actual_delivery IS NULL AND s.status != 'entregado'
        THEN DATEDIFF(DAY, s.estimated_delivery, GETDATE())
        ELSE 0
    END AS delay_days,
    -- On time flag
    CASE
        WHEN s.actual_delivery IS NOT NULL AND s.estimated_delivery IS NOT NULL
            AND s.actual_delivery <= s.estimated_delivery THEN 1
        WHEN s.actual_delivery IS NULL AND s.estimated_delivery IS NOT NULL
            AND GETDATE() <= s.estimated_delivery THEN 1
        WHEN s.estimated_delivery IS NULL THEN 1
        ELSE 0
    END AS on_time
FROM logistics.shipments_v2 s
LEFT JOIN commercial.customers c ON c.id = s.customer_id
WHERE s.is_active = 1;
GO

-- 5) Seed: expediciones de ejemplo
INSERT INTO logistics.shipments_v2
    (shipment_code, carrier_name, carrier_phone, tracking_number, vehicle_plate, total_pallets, total_boxes, total_weight_kg, pickup_date, estimated_delivery, status, notes)
VALUES
    ('EXP-0001', N'Seur Express', '+34 902 101 010', 'SEUR2026034100', '1234-BCD', 2, 8, 450.00, DATEADD(DAY,-2,SYSUTCDATETIME()), DATEADD(DAY,1,CAST(GETDATE() AS DATE)), 'en_transito', N'Envio urgente cliente Volkswagen'),
    ('EXP-0002', N'MRW Transporte', '+34 900 88 88 88', 'MRW20260342', '5678-FGH', 1, 3, 120.50, DATEADD(DAY,-1,SYSUTCDATETIME()), CAST(GETDATE() AS DATE), 'en_transito', N'Muestras para homologacion'),
    ('EXP-0003', N'Nacex', '+34 900 100 000', NULL, NULL, 4, 16, 1200.00, NULL, DATEADD(DAY,3,CAST(GETDATE() AS DATE)), 'preparando', N'Pedido grande — pendiente carga'),
    ('EXP-0004', N'Seur Express', '+34 902 101 010', 'SEUR2026034050', '9012-JKL', 1, 2, 85.00, DATEADD(DAY,-5,SYSUTCDATETIME()), DATEADD(DAY,-3,CAST(GETDATE() AS DATE)), 'entregado', N'Entregado y firmado');
GO

-- Actualizar entregado
UPDATE logistics.shipments_v2
SET delivery_confirmed = 1, delivery_signed_by = N'J. Martinez', actual_delivery = DATEADD(DAY,-3,CAST(GETDATE() AS DATE))
WHERE shipment_code = 'EXP-0004';
GO

PRINT '=== Migration 128: Shipping / Expeditions — COMPLETADA ===';
GO
