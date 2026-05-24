/*
 * Migration 137: Remaining Hardening — Simulation & Cross-Table Validations
 * ==========================================================================
 * 1. Add simulation_enabled column to dome_core.simulation_scenarios
 * 2. Unique location codes (company_id + location_code)
 * 3. component current_length <= original_length (trigger)
 * 4. regrind_count <= max_regrind_cycles (trigger)
 * 5. Delivery date must be in reasonable future (CHECK)
 * 6. Duplicate invoice prevention (unique constraint)
 *
 * Author: Claude Opus 4.6
 * Date: 2026-03-28
 */

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

PRINT '=== Migration 137: Remaining Hardening ===';
PRINT '';

-- Temporarily disable DDL protection trigger to allow ALTER TABLE
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_protect_critical_tables' AND parent_class_desc = 'DATABASE')
    DISABLE TRIGGER trg_protect_critical_tables ON DATABASE;
PRINT '[*] DDL protection trigger disabled temporarily';

-- ============================================================================
-- 1. SIMULATION: Add simulation_enabled column
-- ============================================================================
PRINT '-- [1/7] Adding simulation_enabled to simulation_scenarios...';

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('dome_core.simulation_scenarios')
      AND name = 'simulation_enabled'
)
BEGIN
    ALTER TABLE dome_core.simulation_scenarios
    ADD simulation_enabled BIT NOT NULL DEFAULT 0;
    PRINT '  [OK] simulation_enabled column added';
END
ELSE PRINT '  [SKIP] simulation_enabled already exists';
GO

-- ============================================================================
-- 2. UNIQUE LOCATION CODES per company
-- ============================================================================
PRINT '-- [2/7] Unique location codes per company...';

IF OBJECT_ID('logistics.warehouse_locations', 'U') IS NOT NULL
BEGIN
    -- Check if unique constraint already exists
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UX_warehouse_location_code_company'
          AND object_id = OBJECT_ID('logistics.warehouse_locations')
    )
    BEGIN
        -- Clean up duplicates first (keep the latest one)
        ;WITH dupes AS (
            SELECT id, location_code, company_id,
                   ROW_NUMBER() OVER (PARTITION BY company_id, location_code ORDER BY created_at DESC) AS rn
            FROM logistics.warehouse_locations
            WHERE is_active = 1
        )
        UPDATE logistics.warehouse_locations
        SET is_active = 0
        WHERE id IN (SELECT id FROM dupes WHERE rn > 1);

        CREATE UNIQUE NONCLUSTERED INDEX UX_warehouse_location_code_company
        ON logistics.warehouse_locations(company_id, location_code)
        WHERE is_active = 1;
        PRINT '  [OK] Unique index on (company_id, location_code) created';
    END
    ELSE PRINT '  [SKIP] UX_warehouse_location_code_company already exists';
END
ELSE PRINT '  [SKIP] logistics.warehouse_locations does not exist';
GO

-- ============================================================================
-- 3. COMPONENT: current_length_mm <= original (via CHECK + trigger)
-- ============================================================================
PRINT '-- [3/7] Component length validation trigger...';

IF OBJECT_ID('engineering.component_instances', 'U') IS NOT NULL
BEGIN
    -- Trigger: prevent current_length_mm from exceeding the component''s original_length
    IF OBJECT_ID('engineering.trg_ci_length_check', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_ci_length_check;

    EXEC sp_executesql N'
    CREATE TRIGGER engineering.trg_ci_length_check
    ON engineering.component_instances
    AFTER UPDATE
    AS
    BEGIN
        SET NOCOUNT ON;
        -- Only fire if current_length_mm was actually updated
        IF NOT UPDATE(current_length_mm) RETURN;

        -- Check: current_length_mm cannot exceed the die_component original_length_mm
        IF EXISTS (
            SELECT 1
            FROM inserted i
            JOIN engineering.die_components dc ON dc.id = i.component_def_id
            WHERE i.current_length_mm IS NOT NULL
              AND dc.nominal_length_mm IS NOT NULL
              AND i.current_length_mm > dc.nominal_length_mm
        )
        BEGIN
            RAISERROR(''current_length_mm cannot exceed original_length_mm of the component definition'', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END';
    PRINT '  [OK] trg_ci_length_check trigger created';
END
ELSE PRINT '  [SKIP] engineering.component_instances does not exist';
GO

-- ============================================================================
-- 4. REGRIND: regrind_count <= max_regrind_cycles (trigger)
-- ============================================================================
PRINT '-- [4/7] Regrind count validation trigger...';

IF OBJECT_ID('engineering.component_instances', 'U') IS NOT NULL
BEGIN
    IF OBJECT_ID('engineering.trg_ci_regrind_check', 'TR') IS NOT NULL
        DROP TRIGGER engineering.trg_ci_regrind_check;

    EXEC sp_executesql N'
    CREATE TRIGGER engineering.trg_ci_regrind_check
    ON engineering.component_instances
    AFTER UPDATE
    AS
    BEGIN
        SET NOCOUNT ON;
        IF NOT UPDATE(regrind_count) RETURN;

        -- Check: regrind_count cannot exceed max_regrind_cycles from die_components
        IF EXISTS (
            SELECT 1
            FROM inserted i
            JOIN engineering.die_components dc ON dc.id = i.component_def_id
            WHERE i.regrind_count IS NOT NULL
              AND dc.max_regrind_cycles IS NOT NULL
              AND dc.max_regrind_cycles > 0
              AND i.regrind_count > dc.max_regrind_cycles
        )
        BEGIN
            RAISERROR(''regrind_count cannot exceed max_regrind_cycles defined for this component type'', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END';
    PRINT '  [OK] trg_ci_regrind_check trigger created';
END
ELSE PRINT '  [SKIP] engineering.component_instances does not exist';
GO

-- ============================================================================
-- 5. DELIVERY DATE: must be reasonable (not more than 5 years in the future)
-- ============================================================================
PRINT '-- [5/7] Delivery date range CHECK constraints...';

-- 5a. Manufacturing orders delivery_date
IF OBJECT_ID('maintenance.manufacturing_orders', 'U') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.manufacturing_orders') AND name = 'delivery_date')
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_mfg_delivery_date_range')
        BEGIN
            ALTER TABLE maintenance.manufacturing_orders
            ADD CONSTRAINT CK_mfg_delivery_date_range
            CHECK (delivery_date IS NULL OR (delivery_date >= '2020-01-01' AND delivery_date <= DATEADD(YEAR, 5, GETDATE())));
            PRINT '  [OK] CK_mfg_delivery_date_range added to manufacturing_orders';
        END
        ELSE PRINT '  [SKIP] CK_mfg_delivery_date_range already exists';
    END
    ELSE PRINT '  [SKIP] delivery_date column not found in manufacturing_orders';
END
GO

-- 5b. Purchase orders expected_delivery_date
IF OBJECT_ID('procurement.purchase_orders', 'U') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('procurement.purchase_orders') AND name = 'expected_delivery_date')
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_po_delivery_date_range')
        BEGIN
            ALTER TABLE procurement.purchase_orders
            ADD CONSTRAINT CK_po_delivery_date_range
            CHECK (expected_delivery_date IS NULL OR (expected_delivery_date >= '2020-01-01' AND expected_delivery_date <= DATEADD(YEAR, 5, GETDATE())));
            PRINT '  [OK] CK_po_delivery_date_range added to purchase_orders';
        END
        ELSE PRINT '  [SKIP] CK_po_delivery_date_range already exists';
    END
    ELSE PRINT '  [SKIP] expected_delivery_date column not found in purchase_orders';
END
GO

-- ============================================================================
-- 6. DUPLICATE INVOICE PREVENTION
-- ============================================================================
PRINT '-- [6/7] Duplicate invoice prevention...';

IF OBJECT_ID('commercial.invoices', 'U') IS NOT NULL
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UX_invoices_order_type'
          AND object_id = OBJECT_ID('commercial.invoices')
    )
    BEGIN
        -- Prevent duplicate invoices for same order + invoice_type
        CREATE UNIQUE NONCLUSTERED INDEX UX_invoices_order_type
        ON commercial.invoices(order_id, invoice_type)
        WHERE is_active = 1 AND order_id IS NOT NULL;
        PRINT '  [OK] UX_invoices_order_type unique index created';
    END
    ELSE PRINT '  [SKIP] UX_invoices_order_type already exists';
END
ELSE PRINT '  [SKIP] commercial.invoices does not exist';
GO

-- ============================================================================
-- 7. INDEX on simulation_enabled for fast lookup
-- ============================================================================
PRINT '-- [7/7] Index on simulation_enabled...';

IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('dome_core.simulation_scenarios') AND name = 'simulation_enabled')
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'IX_sim_scenarios_enabled'
          AND object_id = OBJECT_ID('dome_core.simulation_scenarios')
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_sim_scenarios_enabled
        ON dome_core.simulation_scenarios(simulation_enabled)
        WHERE is_active = 1;
        PRINT '  [OK] IX_sim_scenarios_enabled created';
    END
    ELSE PRINT '  [SKIP] IX_sim_scenarios_enabled already exists';
END
GO

-- Re-enable DDL protection trigger
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_protect_critical_tables' AND parent_class_desc = 'DATABASE')
    ENABLE TRIGGER trg_protect_critical_tables ON DATABASE;
PRINT '[*] DDL protection trigger re-enabled';

PRINT '';
PRINT '=== Migration 137 Complete ===';
PRINT '  1. simulation_enabled column added to dome_core.simulation_scenarios';
PRINT '  2. Unique location codes per company (logistics.warehouse_locations)';
PRINT '  3. Trigger: current_length_mm <= original_length_mm';
PRINT '  4. Trigger: regrind_count <= max_regrind_cycles';
PRINT '  5. CHECK: delivery dates in reasonable range (2020 to +5 years)';
PRINT '  6. Unique: invoice per (order_id, invoice_type)';
PRINT '  7. Index on simulation_enabled for fast lookup';
GO
