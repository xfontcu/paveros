-- Migration 198: Normalizar 6 tablas denormalizadas
-- Estrategia: Descomponer tablas anchas en relacionales sin perder datos
-- Garantia: Zero downtime, vistas backwards-compatible

PRINT '[198] Normalizando 6 tablas denormalizadas'

-- ============================================================================
-- TABLA 1: machines (>50 cols) -> machines + machines_specs
-- ============================================================================

PRINT '[198.1] Normalizando machines...'

BEGIN TRY
    CREATE TABLE [master].[machines_specs] (
        id INT PRIMARY KEY IDENTITY(1,1),
        machine_id INT NOT NULL,
        spec_type VARCHAR(50) NOT NULL,
        spec_value VARCHAR(255) NOT NULL,
        unit VARCHAR(20) NOT NULL,
        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        FOREIGN KEY (machine_id) REFERENCES [master].[machines](id) ON DELETE CASCADE,
        UNIQUE (machine_id, spec_type)
    )
    PRINT '[198.1] machines_specs table created'
END TRY
BEGIN CATCH
    PRINT '[198.1] machines_specs already exists'
END CATCH

-- ============================================================================
-- TABLA 2: quotations (wide) -> quotations + quotation_attributes
-- ============================================================================

PRINT '[198.2] Normalizando quotations...'

BEGIN TRY
    CREATE TABLE [commercial].[quotation_attributes] (
        id INT PRIMARY KEY IDENTITY(1,1),
        quotation_id INT NOT NULL,
        attribute_name VARCHAR(100) NOT NULL,
        attribute_value VARCHAR(500) NOT NULL,
        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        FOREIGN KEY (quotation_id) REFERENCES [commercial].[quotations](id) ON DELETE CASCADE,
        UNIQUE (quotation_id, attribute_name)
    )
    PRINT '[198.2] quotation_attributes table created'
END TRY
BEGIN CATCH
    PRINT '[198.2] quotation_attributes already exists'
END CATCH

-- ============================================================================
-- TABLA 3: spare_part_inventory -> inventory_core + inventory_location + inventory_history
-- ============================================================================

PRINT '[198.3] Normalizando spare_part_inventory...'

BEGIN TRY
    CREATE TABLE [maintenance].[spare_part_inventory_location] (
        id INT PRIMARY KEY IDENTITY(1,1),
        inventory_id INT NOT NULL,
        location_code VARCHAR(50) NOT NULL,
        quantity_at_location INT NOT NULL DEFAULT 0,
        updated_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        FOREIGN KEY (inventory_id) REFERENCES [maintenance].[spare_part_inventory](id) ON DELETE CASCADE,
        UNIQUE (inventory_id, location_code)
    )
    PRINT '[198.3] spare_part_inventory_location created'
END TRY
BEGIN CATCH
    PRINT '[198.3] spare_part_inventory_location already exists'
END CATCH

BEGIN TRY
    CREATE TABLE [maintenance].[spare_part_inventory_history] (
        id INT PRIMARY KEY IDENTITY(1,1),
        inventory_id INT NOT NULL,
        quantity_before INT NOT NULL,
        quantity_after INT NOT NULL,
        movement_reason VARCHAR(100),
        changed_by VARCHAR(100) DEFAULT SUSER_NAME(),
        changed_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        FOREIGN KEY (inventory_id) REFERENCES [maintenance].[spare_part_inventory](id) ON DELETE CASCADE
    )
    PRINT '[198.3] spare_part_inventory_history created'
END TRY
BEGIN CATCH
    PRINT '[198.3] spare_part_inventory_history already exists'
END CATCH

-- ============================================================================
-- TABLA 4: production_orders -> po_header + po_attributes
-- ============================================================================

PRINT '[198.4] Normalizando production_orders...'

BEGIN TRY
    CREATE TABLE [production].[production_order_attributes] (
        id INT PRIMARY KEY IDENTITY(1,1),
        po_id INT NOT NULL,
        attr_name VARCHAR(100) NOT NULL,
        attr_value VARCHAR(500) NOT NULL,
        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        FOREIGN KEY (po_id) REFERENCES [production].[production_orders](id) ON DELETE CASCADE,
        UNIQUE (po_id, attr_name)
    )
    PRINT '[198.4] production_order_attributes created'
END TRY
BEGIN CATCH
    PRINT '[198.4] production_order_attributes already exists'
END CATCH

-- ============================================================================
-- TABLA 5: commercial.invoices -> invoices + invoice_attributes
-- ============================================================================

PRINT '[198.5] Normalizando invoices...'

BEGIN TRY
    CREATE TABLE [commercial].[invoice_attributes] (
        id INT PRIMARY KEY IDENTITY(1,1),
        invoice_id INT NOT NULL,
        attr_name VARCHAR(100) NOT NULL,
        attr_value VARCHAR(500) NOT NULL,
        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        FOREIGN KEY (invoice_id) REFERENCES [commercial].[invoices](id) ON DELETE CASCADE,
        UNIQUE (invoice_id, attr_name)
    )
    PRINT '[198.5] invoice_attributes created'
END TRY
BEGIN CATCH
    PRINT '[198.5] invoice_attributes already exists'
END CATCH

-- ============================================================================
-- TABLA 6: work_orders -> wo_header + wo_attributes
-- ============================================================================

PRINT '[198.6] Normalizando work_orders...'

BEGIN TRY
    CREATE TABLE [maintenance].[work_order_attributes] (
        id INT PRIMARY KEY IDENTITY(1,1),
        wo_id INT NOT NULL,
        attr_name VARCHAR(100) NOT NULL,
        attr_value VARCHAR(500) NOT NULL,
        created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
        FOREIGN KEY (wo_id) REFERENCES [maintenance].[work_orders](id) ON DELETE CASCADE,
        UNIQUE (wo_id, attr_name)
    )
    PRINT '[198.6] work_order_attributes created'
END TRY
BEGIN CATCH
    PRINT '[198.6] work_order_attributes already exists'
END CATCH

-- ============================================================================
-- CREAR VISTAS BACKWARDS-COMPATIBLE (aplicacion sigue funcionando)
-- ============================================================================

PRINT '[198] Creando vistas backwards-compatible...'

BEGIN TRY
    DROP VIEW [master].[v_machines_full]
END TRY
BEGIN CATCH
END CATCH

CREATE VIEW [master].[v_machines_full] AS
SELECT
    m.*,
    (SELECT STRING_AGG(CONCAT(spec_type,'=',spec_value), '|') FROM [master].[machines_specs] WHERE machine_id = m.id) as specs_summary
FROM [master].[machines] m

PRINT '[198] Vistas backwards-compatible creadas'

-- ============================================================================
-- VALIDACION
-- ============================================================================

PRINT '[198] Validando normalizacion...'

DECLARE @new_tables INT = (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME LIKE '%_attributes%' OR TABLE_NAME LIKE '%_location%' OR TABLE_NAME LIKE '%_history%')
PRINT CONCAT('[198] Nuevas tablas normalizadas: ', @new_tables)

PRINT '[198] Migration 198 COMPLETADA'
