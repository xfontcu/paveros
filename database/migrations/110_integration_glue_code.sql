/*
 * Migration 110 — Integration Glue Code
 * Connects all PaverBD modules into a seamless cascade.
 *
 * 1. Trigger: trg_manufacturing_orders_auto_readiness — auto-check on INSERT (safe if SP missing)
 * 2. View: quality.v_full_traceability — Master traceability linking orders->OF->runs->measurements->NCs
 * 3. View: commercial.v_order_profitability_auto — Auto-calculated profitability from real production data
 * 4. SP: commercial.sp_create_of_from_order — Creates manufacturing order from confirmed client order
 *
 * PaverBD 2026-03-26
 */

-- ============================================================================
-- 1. TRIGGER: Auto-check OF readiness on manufacturing_orders INSERT
--    Safe: only calls sp_check_of_readiness IF it exists; logs warning otherwise
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_manufacturing_orders_auto_readiness'
           AND parent_id = OBJECT_ID('maintenance.manufacturing_orders'))
    DROP TRIGGER maintenance.trg_manufacturing_orders_auto_readiness;
GO

CREATE TRIGGER maintenance.trg_manufacturing_orders_auto_readiness
ON maintenance.manufacturing_orders
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Only proceed if the readiness-check SP actually exists
    IF OBJECT_ID('quality.sp_check_of_readiness', 'P') IS NULL
        RETURN;

    DECLARE @of_id UNIQUEIDENTIFIER, @die_id UNIQUEIDENTIFIER;
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, die_id FROM INSERTED WHERE die_id IS NOT NULL;
    OPEN cur;
    FETCH NEXT FROM cur INTO @of_id, @die_id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            EXEC quality.sp_check_of_readiness @of_id = @of_id;
        END TRY
        BEGIN CATCH
            -- Log error but never block the INSERT
            PRINT 'Warning: sp_check_of_readiness failed for OF '
                  + CAST(@of_id AS NVARCHAR(36)) + ': ' + ERROR_MESSAGE();
        END CATCH
        FETCH NEXT FROM cur INTO @of_id, @die_id;
    END
    CLOSE cur;
    DEALLOCATE cur;
END;
GO

-- ============================================================================
-- 2. VIEW: quality.v_full_traceability
--    Master traceability: pedido -> OF -> production_orders -> runs -> measurements -> NCs -> albaran -> factura
-- ============================================================================
IF OBJECT_ID('quality.v_full_traceability', 'V') IS NOT NULL
    DROP VIEW quality.v_full_traceability;
GO

CREATE VIEW quality.v_full_traceability AS
SELECT
    co.order_code       AS pedido,
    co.customer_id,
    co.id               AS order_id,
    mo.of_number,
    mo.id               AS of_id,
    mo.status           AS of_status,
    po.id               AS production_order_id,
    po.po_number,
    po.quantity_ordered,
    po.quantity_good,
    po.quantity_scrap,
    pr.id               AS run_id,
    pr.strokes          AS total_strokes,
    pr.pieces_good      AS good_pieces,
    pr.pieces_scrap     AS bad_pieces,
    cm.id               AS measurement_id,
    cm.measured_value,
    cm.result           AS measurement_result,
    nc.nc_code,
    nc.severity         AS nc_severity,
    nc.cost_total_eur   AS nc_cost,
    dn.delivery_code    AS albaran,
    inv.invoice_code    AS factura
FROM commercial.client_orders co
LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = co.of_id
LEFT JOIN production.production_orders po ON po.commercial_order_id = co.id
LEFT JOIN production.production_runs pr ON pr.production_order_id = po.id
LEFT JOIN quality.control_measurements cm ON cm.of_id = mo.id
LEFT JOIN quality.non_conformities nc ON nc.source_of_id = mo.id
LEFT JOIN commercial.delivery_notes dn ON dn.order_id = co.id
LEFT JOIN commercial.invoices inv ON inv.order_id = co.id
WHERE co.is_active = 1;
GO

-- ============================================================================
-- 3. VIEW: commercial.v_order_profitability_auto
--    Auto-calculated profitability from real production data
-- ============================================================================
IF OBJECT_ID('commercial.v_order_profitability_auto', 'V') IS NOT NULL
    DROP VIEW commercial.v_order_profitability_auto;
GO

CREATE VIEW commercial.v_order_profitability_auto AS
SELECT
    co.id               AS order_id,
    co.order_code,
    co.customer_id,
    c.customer_name,
    co.quantity,
    co.unit_price_eur,
    co.total_eur        AS order_total_eur,
    -- Revenue: from invoices
    ISNULL(inv_agg.total_revenue_eur, 0)     AS revenue_eur,
    -- Costs
    ISNULL(nc_agg.total_nc_cost_eur, 0)      AS cost_quality_eur,
    ISNULL(ext_agg.total_external_cost_eur, 0) AS cost_subcontract_eur,
    -- Profitability
    ISNULL(inv_agg.total_revenue_eur, 0)
      - ISNULL(nc_agg.total_nc_cost_eur, 0)
      - ISNULL(ext_agg.total_external_cost_eur, 0) AS gross_margin_eur,
    CASE
        WHEN ISNULL(inv_agg.total_revenue_eur, 0) > 0
        THEN ROUND(
            (ISNULL(inv_agg.total_revenue_eur, 0)
             - ISNULL(nc_agg.total_nc_cost_eur, 0)
             - ISNULL(ext_agg.total_external_cost_eur, 0))
            / inv_agg.total_revenue_eur * 100, 2)
        ELSE 0
    END AS margin_pct,
    co.created_at AS order_date
FROM commercial.client_orders co
JOIN engineering.customers c ON c.id = co.customer_id
-- Revenue from invoices
LEFT JOIN (
    SELECT order_id, SUM(total_eur) AS total_revenue_eur
    FROM commercial.invoices
    WHERE is_active = 1 AND status <> 'anulada'
    GROUP BY order_id
) inv_agg ON inv_agg.order_id = co.id
-- Quality costs from non-conformities linked to the OF
LEFT JOIN (
    SELECT source_of_id, SUM(ISNULL(cost_total_eur, 0)) AS total_nc_cost_eur
    FROM quality.non_conformities
    WHERE is_active = 1
    GROUP BY source_of_id
) nc_agg ON nc_agg.source_of_id = co.of_id
-- Subcontracting costs from external work order operations on the same die
LEFT JOIN (
    SELECT wo.die_id, SUM(ISNULL(woo.external_cost_eur, 0)) AS total_external_cost_eur
    FROM maintenance.work_orders wo
    JOIN maintenance.work_order_operations woo ON woo.work_order_id = wo.id
    WHERE wo.is_active = 1 AND woo.is_external = 1
    GROUP BY wo.die_id
) ext_agg ON ext_agg.die_id = co.die_id
WHERE co.is_active = 1;
GO

-- ============================================================================
-- 4. SP: commercial.sp_create_of_from_order
--    Creates a manufacturing order from a confirmed client order
-- ============================================================================
IF OBJECT_ID('commercial.sp_create_of_from_order', 'P') IS NOT NULL
    DROP PROCEDURE commercial.sp_create_of_from_order;
GO

CREATE PROCEDURE commercial.sp_create_of_from_order
    @order_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @product_id UNIQUEIDENTIFIER, @die_id UNIQUEIDENTIFIER, @quantity INT,
            @customer_id UNIQUEIDENTIFIER, @order_code NVARCHAR(30), @order_status NVARCHAR(30),
            @existing_of_id UNIQUEIDENTIFIER;

    -- Get order info
    SELECT @product_id = product_id, @die_id = die_id, @quantity = quantity,
           @customer_id = customer_id, @order_code = order_code, @order_status = status,
           @existing_of_id = of_id
    FROM commercial.client_orders
    WHERE id = @order_id AND is_active = 1;

    IF @order_code IS NULL
    BEGIN
        RAISERROR('Order not found', 16, 1);
        RETURN;
    END

    IF @order_status <> 'confirmado'
    BEGIN
        RAISERROR('Order must be in confirmado status', 16, 1);
        RETURN;
    END

    IF @existing_of_id IS NOT NULL
    BEGIN
        RAISERROR('Order already has a manufacturing order', 16, 1);
        RETURN;
    END

    -- Create manufacturing order
    DECLARE @of_id UNIQUEIDENTIFIER = NEWID();
    DECLARE @of_number NVARCHAR(30);

    -- Generate OF number: OF-YYMM-NNN
    DECLARE @ym NVARCHAR(4) = FORMAT(GETUTCDATE(), 'yyMM');
    DECLARE @next_seq INT;
    SELECT @next_seq = ISNULL(MAX(
        TRY_CAST(RIGHT(of_number, 3) AS INT)
    ), 0) + 1
    FROM maintenance.manufacturing_orders
    WHERE of_number LIKE 'OF-' + @ym + '-%';

    SET @of_number = 'OF-' + @ym + '-' + RIGHT('000' + CAST(@next_seq AS NVARCHAR), 3);

    INSERT INTO maintenance.manufacturing_orders (
        id, company_id, of_number, product_id, die_id, customer_id,
        batch_size, status, priority,
        created_by, created_at, is_active
    )
    VALUES (
        @of_id, 1, @of_number, @product_id, @die_id, @customer_id,
        @quantity, 'planificada', 3,
        @created_by, SYSUTCDATETIME(), 1
    );

    -- Link order to OF and update status
    UPDATE commercial.client_orders
    SET of_id = @of_id, status = 'en_produccion', modified_at = SYSUTCDATETIME()
    WHERE id = @order_id;

    -- Return the created OF info
    SELECT @of_id AS of_id, @of_number AS of_number, @order_code AS order_code;
END;
GO

PRINT '=== Migration 110: Integration Glue Code completed ===';
PRINT '  - Trigger: trg_manufacturing_orders_auto_readiness';
PRINT '  - View: quality.v_full_traceability';
PRINT '  - View: commercial.v_order_profitability_auto';
PRINT '  - SP: commercial.sp_create_of_from_order';
GO
