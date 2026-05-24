/*
GAP 13 - Supply Chain Optimization: Supplier KPI, EOQ calculation, inventory optimization
Migration 255
*/

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'supply_chain')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA supply_chain'
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'suppliers' AND schema_id = SCHEMA_ID('supply_chain'))
BEGIN
    CREATE TABLE supply_chain.suppliers (
        supplier_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        supplier_name VARCHAR(255) NOT NULL,
        supplier_code VARCHAR(50) NOT NULL UNIQUE,
        contact_email VARCHAR(255) NULL,
        contact_phone VARCHAR(20) NULL,
        payment_terms_days INT DEFAULT 30,
        lead_time_days INT DEFAULT 7,
        quality_rating DECIMAL(5,2) DEFAULT 0,
        on_time_delivery_rate DECIMAL(5,2) DEFAULT 0,
        price_competitiveness DECIMAL(5,2) DEFAULT 0,
        is_active BIT DEFAULT 1,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_by VARCHAR(100) DEFAULT 'SYSTEM',
        
        CONSTRAINT FK_suppliers_company FOREIGN KEY (company_id)
            REFERENCES org.companies(company_id)
    )
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'supplier_kpi' AND schema_id = SCHEMA_ID('supply_chain'))
BEGIN
    CREATE TABLE supply_chain.supplier_kpi (
        kpi_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        supplier_id INT NOT NULL,
        kpi_date DATE NOT NULL,
        orders_placed INT DEFAULT 0,
        orders_delivered_on_time INT DEFAULT 0,
        quality_issues INT DEFAULT 0,
        total_spend DECIMAL(12,2) DEFAULT 0,
        lead_time_actual_avg DECIMAL(10,2) DEFAULT 0,
        price_variance_pct DECIMAL(5,2) DEFAULT 0,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        
        CONSTRAINT FK_supplier_kpi_company FOREIGN KEY (company_id)
            REFERENCES org.companies(company_id),
        CONSTRAINT FK_supplier_kpi_supplier FOREIGN KEY (supplier_id)
            REFERENCES supply_chain.suppliers(supplier_id)
    )
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'material_eoq' AND schema_id = SCHEMA_ID('supply_chain'))
BEGIN
    CREATE TABLE supply_chain.material_eoq (
        eoq_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        material_id VARCHAR(100) NOT NULL,
        supplier_id INT NOT NULL,
        annual_demand INT DEFAULT 0,
        unit_cost DECIMAL(12,4) DEFAULT 0,
        holding_cost_pct DECIMAL(5,2) DEFAULT 0.25,
        ordering_cost DECIMAL(12,2) DEFAULT 50,
        economic_order_quantity INT DEFAULT 0,
        reorder_point INT DEFAULT 0,
        safety_stock INT DEFAULT 0,
        lead_time_days INT DEFAULT 7,
        calculated_date DATETIME2 DEFAULT GETUTCDATE(),
        next_recalculation_date DATETIME2 NULL,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        
        CONSTRAINT FK_eoq_company FOREIGN KEY (company_id)
            REFERENCES org.companies(company_id),
        CONSTRAINT FK_eoq_supplier FOREIGN KEY (supplier_id)
            REFERENCES supply_chain.suppliers(supplier_id)
    )
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'purchase_orders' AND schema_id = SCHEMA_ID('supply_chain'))
BEGIN
    CREATE TABLE supply_chain.purchase_orders (
        po_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        po_number VARCHAR(50) NOT NULL UNIQUE,
        supplier_id INT NOT NULL,
        po_date DATE NOT NULL,
        expected_delivery_date DATE NOT NULL,
        actual_delivery_date DATE NULL,
        total_amount DECIMAL(12,2) NOT NULL,
        status VARCHAR(50) DEFAULT 'DRAFT',
        is_expedited BIT DEFAULT 0,
        notes NVARCHAR(2000) NULL,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_by VARCHAR(100) DEFAULT 'SYSTEM',
        
        CONSTRAINT FK_po_company FOREIGN KEY (company_id)
            REFERENCES org.companies(company_id),
        CONSTRAINT FK_po_supplier FOREIGN KEY (supplier_id)
            REFERENCES supply_chain.suppliers(supplier_id),
        CONSTRAINT CK_po_status CHECK (status IN ('DRAFT', 'SENT', 'CONFIRMED', 'RECEIVED', 'INVOICED', 'PAID', 'CANCELLED'))
    )
END
GO

IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_supplier_scorecard')
    DROP VIEW supply_chain.v_supplier_scorecard
GO

CREATE VIEW supply_chain.v_supplier_scorecard AS
SELECT
    s.supplier_id,
    s.company_id,
    s.supplier_name,
    s.supplier_code,
    AVG(k.quality_issues) AS avg_quality_issues_per_month,
    AVG(k.lead_time_actual_avg) AS avg_lead_time,
    AVG(k.orders_delivered_on_time) * 100.0 / NULLIF(AVG(k.orders_placed), 0) AS on_time_pct,
    SUM(k.total_spend) AS ytd_spend,
    CAST(
        (AVG(k.orders_delivered_on_time) * 100.0 / NULLIF(AVG(k.orders_placed), 0) * 0.4) +
        ((100 - AVG(k.quality_issues)) * 0.4) +
        (CASE WHEN AVG(k.price_variance_pct) < 5 THEN 100 ELSE 80 END * 0.2)
        AS DECIMAL(5,2)
    ) AS overall_score
FROM supply_chain.suppliers s
LEFT JOIN supply_chain.supplier_kpi k ON s.supplier_id = k.supplier_id
    AND k.kpi_date >= DATEADD(MONTH, -12, CAST(GETUTCDATE() AS DATE))
WHERE s.company_id = CONTEXT_INFO()
GROUP BY s.supplier_id, s.company_id, s.supplier_name, s.supplier_code
GO

IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_inventory_optimization')
    DROP VIEW supply_chain.v_inventory_optimization
GO

CREATE VIEW supply_chain.v_inventory_optimization AS
SELECT
    eoq.material_id,
    eoq.company_id,
    eoq.economic_order_quantity,
    eoq.reorder_point,
    eoq.safety_stock,
    eoq.lead_time_days,
    CAST(eoq.unit_cost * eoq.economic_order_quantity AS DECIMAL(12,2)) AS avg_inventory_value,
    CASE
        WHEN eoq.economic_order_quantity <= 0 THEN 'ERROR'
        WHEN eoq.annual_demand = 0 THEN 'LOW_DEMAND'
        WHEN eoq.unit_cost > 1000 THEN 'EXPENSIVE'
        ELSE 'NORMAL'
    END AS inventory_status
FROM supply_chain.material_eoq eoq
WHERE eoq.company_id = CONTEXT_INFO()
GO

IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_calculate_eoq')
    DROP PROCEDURE supply_chain.sp_calculate_eoq
GO

CREATE PROCEDURE supply_chain.sp_calculate_eoq
    @company_id UNIQUEIDENTIFIER,
    @material_id VARCHAR(100),
    @supplier_id INT,
    @annual_demand INT,
    @unit_cost DECIMAL(12,4),
    @ordering_cost DECIMAL(12,2),
    @holding_cost_pct DECIMAL(5,2),
    @eoq_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    
    BEGIN TRANSACTION
    
    BEGIN TRY
        DECLARE @eoq INT
        DECLARE @holding_cost DECIMAL(12,4)
        DECLARE @reorder_point INT
        DECLARE @safety_stock INT
        DECLARE @lead_time INT
        
        SELECT @lead_time = lead_time_days FROM supply_chain.suppliers WHERE supplier_id = @supplier_id
        
        SET @holding_cost = @unit_cost * @holding_cost_pct
        
        IF @holding_cost > 0
            SET @eoq = CAST(SQRT((2.0 * @annual_demand * @ordering_cost) / @holding_cost) AS INT)
        ELSE
            SET @eoq = 0
        
        SET @reorder_point = (@annual_demand / 365.0) * @lead_time
        SET @safety_stock = CAST(0.1 * @reorder_point AS INT)
        
        IF EXISTS (SELECT 1 FROM supply_chain.material_eoq 
                   WHERE company_id = @company_id AND material_id = @material_id AND supplier_id = @supplier_id)
        BEGIN
            UPDATE supply_chain.material_eoq
            SET
                annual_demand = @annual_demand,
                unit_cost = @unit_cost,
                economic_order_quantity = @eoq,
                reorder_point = CAST(@reorder_point AS INT),
                safety_stock = @safety_stock,
                holding_cost_pct = @holding_cost_pct,
                ordering_cost = @ordering_cost,
                calculated_date = GETUTCDATE(),
                next_recalculation_date = DATEADD(MONTH, 1, GETUTCDATE())
            WHERE company_id = @company_id AND material_id = @material_id AND supplier_id = @supplier_id
            
            SELECT @eoq_id = eoq_id FROM supply_chain.material_eoq
            WHERE company_id = @company_id AND material_id = @material_id AND supplier_id = @supplier_id
        END
        ELSE
        BEGIN
            INSERT INTO supply_chain.material_eoq
            (company_id, material_id, supplier_id, annual_demand, unit_cost, holding_cost_pct,
             ordering_cost, economic_order_quantity, reorder_point, safety_stock, lead_time_days)
            VALUES
            (@company_id, @material_id, @supplier_id, @annual_demand, @unit_cost, @holding_cost_pct,
             @ordering_cost, @eoq, CAST(@reorder_point AS INT), @safety_stock, @lead_time)
            
            SET @eoq_id = SCOPE_IDENTITY()
        END
        
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, operation_type, record_id, changed_values, user_id)
        VALUES
        (@company_id, 'material_eoq', 'INSERT', @eoq_id,
         CONCAT('material_id=', @material_id, ',eoq=', @eoq),
         SYSTEM_USER)
        
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_create_purchase_order')
    DROP PROCEDURE supply_chain.sp_create_purchase_order
GO

CREATE PROCEDURE supply_chain.sp_create_purchase_order
    @company_id UNIQUEIDENTIFIER,
    @supplier_id INT,
    @po_number VARCHAR(50),
    @po_date DATE,
    @expected_delivery_date DATE,
    @total_amount DECIMAL(12,2),
    @is_expedited BIT = 0,
    @po_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    
    BEGIN TRANSACTION
    
    BEGIN TRY
        INSERT INTO supply_chain.purchase_orders
        (company_id, supplier_id, po_number, po_date, expected_delivery_date, total_amount, is_expedited, status)
        VALUES
        (@company_id, @supplier_id, @po_number, @po_date, @expected_delivery_date, @total_amount, @is_expedited, 'DRAFT')
        
        SET @po_id = SCOPE_IDENTITY()
        
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, operation_type, record_id, changed_values, user_id)
        VALUES
        (@company_id, 'purchase_orders', 'INSERT', @po_id,
         CONCAT('supplier_id=', @supplier_id, ',po_number=', @po_number, ',amount=', @total_amount),
         SYSTEM_USER)
        
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_record_supplier_kpi')
    DROP PROCEDURE supply_chain.sp_record_supplier_kpi
GO

CREATE PROCEDURE supply_chain.sp_record_supplier_kpi
    @company_id UNIQUEIDENTIFIER,
    @supplier_id INT,
    @kpi_date DATE,
    @orders_placed INT,
    @orders_delivered_on_time INT,
    @quality_issues INT,
    @total_spend DECIMAL(12,2),
    @lead_time_actual_avg DECIMAL(10,2),
    @price_variance_pct DECIMAL(5,2)
AS
BEGIN
    SET NOCOUNT ON
    
    BEGIN TRANSACTION
    
    BEGIN TRY
        INSERT INTO supply_chain.supplier_kpi
        (company_id, supplier_id, kpi_date, orders_placed, orders_delivered_on_time,
         quality_issues, total_spend, lead_time_actual_avg, price_variance_pct)
        VALUES
        (@company_id, @supplier_id, @kpi_date, @orders_placed, @orders_delivered_on_time,
         @quality_issues, @total_spend, @lead_time_actual_avg, @price_variance_pct)
        
        UPDATE supply_chain.suppliers
        SET
            quality_rating = (100 - (@quality_issues * 10)),
            on_time_delivery_rate = (@orders_delivered_on_time * 100.0 / NULLIF(@orders_placed, 1)),
            price_competitiveness = (100 - CAST(@price_variance_pct AS INT))
        WHERE supplier_id = @supplier_id
        
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, operation_type, record_id, changed_values, user_id)
        VALUES
        (@company_id, 'supplier_kpi', 'INSERT', @@IDENTITY,
         CONCAT('supplier_id=', @supplier_id, ',on_time_pct=', @orders_delivered_on_time),
         SYSTEM_USER)
        
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_suppliers_company_active')
    CREATE INDEX IX_suppliers_company_active ON supply_chain.suppliers(company_id, is_active)
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_supplier_kpi_company_date')
    CREATE INDEX IX_supplier_kpi_company_date ON supply_chain.supplier_kpi(company_id, kpi_date DESC)
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_material_eoq_company_material')
    CREATE INDEX IX_material_eoq_company_material ON supply_chain.material_eoq(company_id, material_id)
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_purchase_orders_company_status')
    CREATE INDEX IX_purchase_orders_company_status ON supply_chain.purchase_orders(company_id, status, po_date DESC)
GO

GRANT SELECT, INSERT, UPDATE ON supply_chain.suppliers TO [dome_iam]
GRANT SELECT, INSERT, UPDATE ON supply_chain.supplier_kpi TO [dome_iam]
GRANT SELECT, INSERT, UPDATE ON supply_chain.material_eoq TO [dome_iam]
GRANT SELECT, INSERT, UPDATE ON supply_chain.purchase_orders TO [dome_iam]
GRANT EXECUTE ON supply_chain.sp_calculate_eoq TO [dome_iam]
GRANT EXECUTE ON supply_chain.sp_create_purchase_order TO [dome_iam]
GRANT EXECUTE ON supply_chain.sp_record_supplier_kpi TO [dome_iam]
GO

INSERT INTO _schema_migration_history (migration_version, migration_name, applied_date)
VALUES (255, 'gap13_supply_chain_optimization', GETUTCDATE())
GO
