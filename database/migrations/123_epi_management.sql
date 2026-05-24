-- ============================================================================
-- Migration 123: EPI Management (Equipos de Proteccion Individual)
-- PaverBD — Revisar y ejecutar manualmente en SSMS
-- ============================================================================

-- Crear schema safety si no existe
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'safety')
    EXEC('CREATE SCHEMA safety');
GO

-- 1) Catalogo de EPIs
CREATE TABLE safety.epi_catalog (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    epi_code VARCHAR(20) NOT NULL UNIQUE,
    name NVARCHAR(200) NOT NULL,
    category VARCHAR(30) NOT NULL,
    CONSTRAINT CK_epi_category CHECK (category IN ('cabeza','ojos','oidos','respiratorio','manos','pies','cuerpo','caidas')),
    description NVARCHAR(500) NULL,
    brand NVARCHAR(100) NULL,
    model NVARCHAR(100) NULL,
    certification NVARCHAR(100) NULL,
    expiry_months INT NULL,
    stock_minimum INT DEFAULT 5,
    stock_current INT DEFAULT 0,
    CONSTRAINT CK_epi_stock CHECK (stock_current >= 0),
    unit_cost_eur DECIMAL(8,2) NULL,
    supplier_id UNIQUEIDENTIFIER NULL,
    is_active BIT DEFAULT 1,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME()
);
GO

-- 2) Entregas de EPIs
CREATE TABLE safety.epi_deliveries (
    id UNIQUEIDENTIFIER DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
    epi_id UNIQUEIDENTIFIER NOT NULL,
    staff_id UNIQUEIDENTIFIER NOT NULL,
    quantity INT NOT NULL DEFAULT 1,
    CONSTRAINT CK_epid_qty CHECK (quantity > 0),
    delivered_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    expiry_date DATE NULL,
    size VARCHAR(10) NULL,
    delivered_by UNIQUEIDENTIFIER NULL,
    signature_obtained BIT DEFAULT 0,
    notes NVARCHAR(500) NULL,

    CONSTRAINT FK_epid_epi FOREIGN KEY (epi_id) REFERENCES safety.epi_catalog(id)
);
GO

-- 3) Vista alertas de stock
CREATE VIEW safety.v_epi_stock_alert AS
SELECT
    e.id, e.epi_code, e.name, e.category, e.certification,
    e.stock_current, e.stock_minimum, e.unit_cost_eur, e.brand, e.model,
    CASE WHEN e.stock_current <= 0 THEN 'sin_stock'
         WHEN e.stock_current < e.stock_minimum THEN 'bajo_minimo'
         ELSE 'ok' END AS stock_status,
    (SELECT MAX(d.delivered_at) FROM safety.epi_deliveries d WHERE d.epi_id = e.id) AS last_delivery,
    (SELECT COUNT(*) FROM safety.epi_deliveries d WHERE d.epi_id = e.id) AS total_deliveries
FROM safety.epi_catalog e
WHERE e.is_active = 1;
GO

-- 4) Vista historial por trabajador
CREATE VIEW safety.v_epi_staff_history AS
SELECT
    d.staff_id,
    s.first_name + ' ' + s.last_name AS staff_name,
    e.epi_code, e.name AS epi_name, e.category,
    d.quantity, d.delivered_at, d.expiry_date, d.size,
    d.signature_obtained
FROM safety.epi_deliveries d
JOIN safety.epi_catalog e ON e.id = d.epi_id
LEFT JOIN box00_adn.staff s ON s.id = d.staff_id;
GO

-- 5) Indices
CREATE INDEX IX_epi_category ON safety.epi_catalog(category) WHERE is_active = 1;
CREATE INDEX IX_epid_epi ON safety.epi_deliveries(epi_id);
CREATE INDEX IX_epid_staff ON safety.epi_deliveries(staff_id);
CREATE INDEX IX_epid_delivered ON safety.epi_deliveries(delivered_at);
GO

-- 6) Seed: 15 EPIs comunes
INSERT INTO safety.epi_catalog (epi_code, name, category, certification, stock_minimum, stock_current, unit_cost_eur) VALUES
('EPI-001', 'Guantes anticorte nivel 5', 'manos', 'EN 388:2016', 20, 45, 8.50),
('EPI-002', 'Gafas proteccion transparentes', 'ojos', 'EN 166:2001', 15, 30, 5.20),
('EPI-003', 'Tapones oidos desechables', 'oidos', 'EN 352-2:2002', 100, 250, 0.35),
('EPI-004', 'Casco seguridad industrial', 'cabeza', 'EN 397:2012', 10, 18, 12.00),
('EPI-005', 'Botas seguridad S3 SRC', 'pies', 'EN ISO 20345:2011', 10, 22, 42.00),
('EPI-006', 'Mascarilla FFP2 con valvula', 'respiratorio', 'EN 149:2001+A1:2009', 50, 120, 1.80),
('EPI-007', 'Mandil cuero soldador', 'cuerpo', 'EN ISO 11611:2015', 5, 8, 28.00),
('EPI-008', 'Pantalla facial completa', 'ojos', 'EN 166:2001', 8, 12, 15.50),
('EPI-009', 'Guantes nitrilo desechables (caja 100)', 'manos', 'EN 374-1:2016', 20, 35, 9.50),
('EPI-010', 'Protector auditivo tipo copa', 'oidos', 'EN 352-1:2002', 10, 15, 18.00),
('EPI-011', 'Chaleco alta visibilidad clase 2', 'cuerpo', 'EN ISO 20471:2013', 15, 25, 6.00),
('EPI-012', 'Arnes anticaidas con enganche dorsal', 'caidas', 'EN 361:2002', 5, 7, 65.00),
('EPI-013', 'Guantes soldador largo', 'manos', 'EN 407:2004', 10, 14, 12.00),
('EPI-014', 'Gafas oxicorte tonalidad 5', 'ojos', 'EN 175:1997', 5, 8, 9.80),
('EPI-015', 'Rodilleras proteccion trabajo', 'cuerpo', 'EN 14404:2004', 8, 10, 14.50);
GO

PRINT '=== Migration 123: EPI Management OK ===';
GO
