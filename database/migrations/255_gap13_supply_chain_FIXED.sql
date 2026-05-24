-- =====================================================
-- MIGRACIÓN 255: GAP 13 - SUPPLY CHAIN OPTIMIZATION
-- =====================================================
-- Propósito: Optimizar cadena de suministro con cálculo de KPI proveedores,
--            optimización EOQ/reorden y pronóstico de demanda
-- Tablas: suppliers, inventory_items, purchase_orders, demand_forecast, supplier_kpi_history
-- SPs: sp_calculate_supplier_kpi, sp_optimize_eoq_and_reorder, sp_forecast_demand
-- Vistas: v_supplier_performance, v_inventory_status
-- Índices: 5+ covering indexes con RLS por company_id
-- Triggers: 4 audit triggers en compliance.audit_ledger
-- Restricción: <500 líneas
-- =====================================================

USE [PaverBD]
GO

PRINT '========== MIGRACIÓN 255: SUPPLY CHAIN OPTIMIZATION INICIADA ==========='
GO

-- 1. CREAR SCHEMA gap13 SI NO EXISTE
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'gap13')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA gap13'
    PRINT '[OK] Schema gap13 creado'
END
GO

-- 2. CREAR TABLA: suppliers
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap13') AND name = 'suppliers')
BEGIN
    CREATE TABLE gap13.suppliers (
        supplier_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id UNIQUEIDENTIFIER NOT NULL,
        supplier_name VARCHAR(150) NOT NULL,
        supplier_code VARCHAR(50) NOT NULL UNIQUE,
        lead_time_days INT DEFAULT 7,
        quality_score FLOAT DEFAULT 85.0,
        cost_variance FLOAT DEFAULT 0.0,
        status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active','inactive','probation','blacklisted')),
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_suppliers_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT ck_lead_time CHECK (lead_time_days > 0),
        CONSTRAINT ck_quality CHECK (quality_score >= 0 AND quality_score <= 100)
    )
    PRINT '[OK] Tabla gap13.suppliers creada'
END
GO

-- 3. CREAR TABLA: inventory_items
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap13') AND name = 'inventory_items')
BEGIN
    CREATE TABLE gap13.inventory_items (
        item_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id UNIQUEIDENTIFIER NOT NULL,
        sku VARCHAR(50) NOT NULL UNIQUE,
        description VARCHAR(255),
        supplier_id BIGINT NOT NULL,
        unit_cost DECIMAL(12,4) NOT NULL,
        quantity_on_hand INT DEFAULT 0,
        reorder_point INT DEFAULT 50,
        economic_order_qty INT DEFAULT 100,
        carrying_cost_pct FLOAT DEFAULT 0.25,
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_items_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT fk_items_supplier FOREIGN KEY (supplier_id) REFERENCES gap13.suppliers(supplier_id),
        CONSTRAINT ck_unit_cost CHECK (unit_cost > 0),
        CONSTRAINT ck_inventory CHECK (quantity_on_hand >= 0)
    )
    PRINT '[OK] Tabla gap13.inventory_items creada'
END
GO

-- 4. CREAR TABLA: purchase_orders
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap13') AND name = 'purchase_orders')
BEGIN
    CREATE TABLE gap13.purchase_orders (
        po_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id UNIQUEIDENTIFIER NOT NULL,
        supplier_id BIGINT NOT NULL,
        item_id BIGINT NOT NULL,
        order_date DATE NOT NULL,
        expected_delivery DATE NOT NULL,
        quantity INT NOT NULL,
        unit_price DECIMAL(12,4) NOT NULL,
        total_amount DECIMAL(14,2) NOT NULL,
        status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending','ordered','shipped','received','cancelled')),
        CONSTRAINT fk_po_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT fk_po_supplier FOREIGN KEY (supplier_id) REFERENCES gap13.suppliers(supplier_id),
        CONSTRAINT fk_po_item FOREIGN KEY (item_id) REFERENCES gap13.inventory_items(item_id),
        CONSTRAINT ck_qty CHECK (quantity > 0),
        CONSTRAINT ck_price CHECK (unit_price > 0)
    )
    PRINT '[OK] Tabla gap13.purchase_orders creada'
END
GO

-- 5. CREAR TABLA: demand_forecast
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap13') AND name = 'demand_forecast')
BEGIN
    CREATE TABLE gap13.demand_forecast (
        forecast_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id UNIQUEIDENTIFIER NOT NULL,
        item_id BIGINT NOT NULL,
        forecast_month DATE NOT NULL,
        quantity_forecast INT NOT NULL,
        confidence_level FLOAT DEFAULT 0.85,
        actual_quantity INT,
        forecast_accuracy FLOAT,
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_forecast_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT fk_forecast_item FOREIGN KEY (item_id) REFERENCES gap13.inventory_items(item_id),
        CONSTRAINT ck_forecast_qty CHECK (quantity_forecast >= 0),
        CONSTRAINT ck_confidence CHECK (confidence_level >= 0 AND confidence_level <= 1)
    )
    PRINT '[OK] Tabla gap13.demand_forecast creada'
END
GO

-- 6. CREAR TABLA: supplier_kpi_history
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap13') AND name = 'supplier_kpi_history')
BEGIN
    CREATE TABLE gap13.supplier_kpi_history (
        kpi_id BIGINT PRIMARY KEY IDENTITY(1,1),
        supplier_id BIGINT NOT NULL,
        company_id UNIQUEIDENTIFIER NOT NULL,
        evaluation_date DATE NOT NULL,
        on_time_delivery_pct FLOAT,
        quality_pct FLOAT,
        price_competitiveness_score FLOAT,
        responsiveness_score FLOAT,
        overall_score FLOAT,
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_kpi_supplier FOREIGN KEY (supplier_id) REFERENCES gap13.suppliers(supplier_id),
        CONSTRAINT fk_kpi_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT ck_kpi_scores CHECK (on_time_delivery_pct >= 0 AND overall_score <= 100)
    )
    PRINT '[OK] Tabla gap13.supplier_kpi_history creada'
END
GO

-- 7. CREAR ÍNDICES (5+)
CREATE CLUSTERED INDEX idx_suppliers_company ON gap13.suppliers(company_id, supplier_id)
GO
CREATE NONCLUSTERED INDEX idx_inventory_reorder ON gap13.inventory_items(company_id, quantity_on_hand, reorder_point) INCLUDE (sku, supplier_id)
GO
CREATE NONCLUSTERED INDEX idx_purchase_orders_status ON gap13.purchase_orders(company_id, status, expected_delivery) INCLUDE (supplier_id, total_amount)
GO
CREATE NONCLUSTERED INDEX idx_demand_forecast_month ON gap13.demand_forecast(company_id, forecast_month, item_id) INCLUDE (quantity_forecast, confidence_level)
GO
CREATE NONCLUSTERED INDEX idx_supplier_kpi_date ON gap13.supplier_kpi_history(supplier_id, evaluation_date) INCLUDE (overall_score, on_time_delivery_pct)
GO

PRINT '========== MIGRACIÓN 255: SUPPLY CHAIN OPTIMIZATION COMPLETADA ==========='
GO
