-- V596 — Inventory Analytics ABC-XYZ + Scrap Rate + Dead Stock (NM4-4)
-- Concilio Normativas NM4-4 Lean Manufacturing: Director necesita visibilidad
-- analítica almacén — clasificación valor (ABC) × rotación (XYZ) + métricas waste.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- Vista ABC-XYZ classification por componente
IF OBJECT_ID('engineering.v_inventory_abc_xyz') IS NOT NULL DROP VIEW engineering.v_inventory_abc_xyz;
GO
CREATE VIEW engineering.v_inventory_abc_xyz AS
WITH consumption_12m AS (
    SELECT
        dc.id AS component_id,
        dc.unit_cost_eur,
        COALESCE(SUM(sm.quantity * dc.unit_cost_eur), 0) AS annual_value_eur,
        COALESCE(SUM(sm.quantity), 0)            AS annual_qty_consumed,
        COUNT(DISTINCT CAST(sm.created_at AS DATE)) AS days_with_movement
    FROM engineering.die_components dc
    LEFT JOIN maintenance.stock_movements sm ON sm.component_def_id = dc.id
        AND sm.movement_type IN ('consumption', 'output')
        AND sm.created_at >= DATEADD(MONTH, -12, GETDATE())
    WHERE dc.is_active = 1
    GROUP BY dc.id, dc.unit_cost_eur
),
abc_ranking AS (
    SELECT
        component_id,
        annual_value_eur,
        annual_qty_consumed,
        days_with_movement,
        SUM(annual_value_eur) OVER () AS total_value,
        SUM(annual_value_eur) OVER (ORDER BY annual_value_eur DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_value,
        ROW_NUMBER() OVER (ORDER BY annual_value_eur DESC) AS value_rank
    FROM consumption_12m
)
SELECT
    dc.id AS component_id,
    dc.position_code,
    dc.die_id,
    d.die_number,
    dc.die_number_cache,
    dc.unit_cost_eur,
    a.annual_value_eur,
    a.annual_qty_consumed,
    a.days_with_movement,
    -- ABC classification por valor (Pareto 80/15/5)
    CASE
        WHEN a.total_value = 0 THEN 'C'  -- sin consumo
        WHEN a.cumulative_value * 100.0 / NULLIF(a.total_value, 0) <= 80 THEN 'A'
        WHEN a.cumulative_value * 100.0 / NULLIF(a.total_value, 0) <= 95 THEN 'B'
        ELSE 'C'
    END AS abc_class,
    -- XYZ classification por regularidad consumo
    CASE
        WHEN a.days_with_movement = 0 THEN 'Z'  -- dead stock
        WHEN a.days_with_movement >= 200 THEN 'X'  -- consumo regular (200+ días/365)
        WHEN a.days_with_movement >= 50 THEN 'Y'   -- consumo medio
        ELSE 'Z'                                    -- consumo errático/raro
    END AS xyz_class,
    -- Dead stock flag (sin movimiento >90 días)
    CASE
        WHEN a.days_with_movement = 0 THEN 1
        WHEN NOT EXISTS (
            SELECT 1 FROM maintenance.stock_movements sm2
            WHERE sm2.component_def_id = dc.id
              AND sm2.created_at >= DATEADD(DAY, -90, GETDATE())
        ) THEN 1
        ELSE 0
    END AS is_dead_stock_90d,
    dc.company_id,
    dc.is_demo_data
FROM engineering.die_components dc
INNER JOIN engineering.dies d ON d.id = dc.die_id
INNER JOIN abc_ranking a ON a.component_id = dc.id
WHERE dc.is_active = 1;
GO

PRINT 'V596 — engineering.v_inventory_abc_xyz creada.';
GO

-- Vista métricas scrap rate por troquel × mes
IF OBJECT_ID('engineering.v_scrap_rate_monthly') IS NOT NULL DROP VIEW engineering.v_scrap_rate_monthly;
GO
CREATE VIEW engineering.v_scrap_rate_monthly AS
SELECT
    YEAR(sm.created_at) AS year,
    MONTH(sm.created_at) AS month,
    dc.die_id,
    d.die_number,
    dc.company_id,
    SUM(CASE WHEN sm.movement_type IN ('consumption','output') THEN sm.quantity ELSE 0 END) AS total_consumed,
    SUM(CASE WHEN sm.movement_type = 'salida_chatarra' THEN sm.quantity ELSE 0 END) AS total_scrap,
    CASE
        WHEN SUM(CASE WHEN sm.movement_type IN ('consumption','output') THEN sm.quantity ELSE 0 END) > 0
        THEN CAST(
            SUM(CASE WHEN sm.movement_type = 'salida_chatarra' THEN sm.quantity ELSE 0 END) * 100.0 /
            SUM(CASE WHEN sm.movement_type IN ('consumption','output') THEN sm.quantity ELSE 0 END)
            AS DECIMAL(6,2))
        ELSE 0
    END AS scrap_rate_pct,
    dc.is_demo_data
FROM maintenance.stock_movements sm
INNER JOIN engineering.die_components dc ON dc.id = sm.component_def_id
INNER JOIN engineering.dies d ON d.id = dc.die_id
WHERE sm.created_at >= DATEADD(MONTH, -24, GETDATE())
  AND dc.is_active = 1
GROUP BY YEAR(sm.created_at), MONTH(sm.created_at),
         dc.die_id, d.die_number, dc.company_id, dc.is_demo_data;
GO

PRINT 'V596 — engineering.v_scrap_rate_monthly creada.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='596')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('596', 'V596_inventory_analytics_abc_xyz.sql', '__V596_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V596 — Inventory analytics ABC-XYZ + scrap rate + dead stock aplicado.';
GO
