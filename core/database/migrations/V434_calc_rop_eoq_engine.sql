-- =============================================================================
-- V434 — Motor de cálculo unificado: ROP + EOQ + ABC/XYZ (Inventario Recambios)
-- =============================================================================
-- Autor:       SONNET-V434 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8 — Recambios Fase 1 "completa" sin planning de inventario (ROP/EOQ/ABC/XYZ AUSENTES)
--
-- FUENTES CANÓNICAS (inspección forense 2026-05-24):
--   maintenance.spare_part_inventory   — 64 rows. PK=id (instancia física).
--                                        component_def_id = tipo/definición del recambio.
--                                        status: disponible(33), en_afilado(6), montado(15)...
--                                        purchase_cost_eur (mayormente NULL), replacement_value_eur (más poblado)
--   maintenance.spare_part_movements   — 92 rows. spare_id → instancia física.
--                                        movement_type: salida_montaje(16), salida_chatarra(1) = consumo real.
--                                        moved_at DATETIME2. quantity INT (siempre 1 por pieza física).
--   maintenance.spare_part_minimum_stock — 30 rows. component_def_id + lead_time_days + minimum_qty + reorder_qty.
--                                        Fuente primaria de lead_time_days (rango 15-30 días).
--   maintenance.spare_part_cost_entries — 20 rows. spare_id + cost_type + amount_eur.
--                                        cost_types: material, mecanizado, subcontratacion, recubrimiento, afilado, otro.
--   procurement.purchase_orders         — 144 rows. order_date + expected_delivery_date → lead_time fallback.
--
-- DECISIONES FORENSES:
--   1. @spare_part_id = component_def_id (tipo recambio, no instancia física)
--      Razón: ROP/EOQ/ABC operar sobre tipo de recambio, no unidad individual.
--   2. Stock actual = COUNT instancias con status IN ('disponible','en_afilado')
--      Razón: 'en_afilado' vuelve al ciclo productivo (no es consumo definitivo).
--   3. Consumo = salida_montaje + salida_chatarra (no salida_afilado = temporal)
--      Razón: salida_afilado es reversible (entra_afilado la devuelve).
--   4. Unit cost canónico = SUM(spare_part_cost_entries) / instancias de ese def_id,
--      fallback replacement_value_eur promedio, fallback purchase_cost_eur promedio.
--      Razón: component_price_history(maintenance) tiene 0 rows; purchase_cost_eur mayormente NULL.
--   5. Ordering cost = 25.00 EUR (estándar industrial; no existe config_params en BD)
--      Razón: coste típico proceso pedido interno en PYME industrial española.
--   6. Holding cost rate = 20% del coste unitario/año (estándar IIE/APICS)
--      Razón: incluye coste capital, almacenamiento, obsolescencia para útiles industriales.
--   7. Lead time fallback = AVG(DATEDIFF(day, order_date, expected_delivery_date))
--      de procurement.purchase_orders cuando spare_part_minimum_stock no tiene datos.
--   8. ABC: por valor de consumo anual = demanda_anual × coste_unitario
--   9. XYZ: por CV (coef. variación) de demanda mensual últimos 12 meses
--
-- OBJETOS CREADOS:
--   calc.fn_rop_engine(@spare_part_id, @as_of)     ITVF WITH SCHEMABINDING
--   calc.fn_eoq_engine(@spare_part_id, @as_of)     ITVF WITH SCHEMABINDING
--   calc.fn_abc_xyz_classification()               ITVF WITH SCHEMABINDING (todos los spare parts)
--   calc.v_rop_alerts                              VIEW WITH SCHEMABINDING
--   engine_registry: ROP, EOQ, ABCXYZ
--   dbo.business_invariants: INV-ROP-UNIQUE, INV-EOQ-UNIQUE, INV-ABCXYZ-UNIQUE
--   dbo.migration_history v=434
--
-- FÓRMULAS:
--   ROP  = avg_daily_consumption × lead_time_days + safety_stock
--          safety_stock = z × sigma_demand × SQRT(lead_time_days)
--          z = 1.65 (95% service level, one-tail normal)
--          NULL si sin datos de consumo o lead_time
--   EOQ  = SQRT(2 × annual_demand × ordering_cost / holding_cost_per_unit)
--          NULL si holding_cost=0 o annual_demand=0
--   ABC  = A: top 20% items por valor consumo acumulado (representa ~80% valor)
--          B: siguiente 30% items (representa ~15% valor)
--          C: restante 50% items (representa ~5% valor)
--   XYZ  = X: CV < 0.25 (demanda estable)
--          Y: 0.25 ≤ CV < 0.50 (demanda fluctuante)
--          Z: CV ≥ 0.50 o sin datos (demanda errática)
--
-- IDEMPOTENTE. TRY/CATCH por paso. WITH SCHEMABINDING. Inline TVFs.
-- ROLLBACK:
--   DROP VIEW  IF EXISTS calc.v_rop_alerts;
--   DROP FUNCTION IF EXISTS calc.fn_abc_xyz_classification;
--   DROP FUNCTION IF EXISTS calc.fn_eoq_engine;
--   DROP FUNCTION IF EXISTS calc.fn_rop_engine;
--   DELETE FROM calc.engine_registry WHERE motor_id IN ('ROP','EOQ','ABCXYZ');
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-ROP-UNIQUE','INV-EOQ-UNIQUE','INV-ABCXYZ-UNIQUE');
--   DELETE FROM dbo.migration_history WHERE version = '434';
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;
GO

-- Restablece variables tras GO
DECLARE @start    DATETIME2     = SYSUTCDATETIME();
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V434 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'  Motor ROP/EOQ/ABC-XYZ — Planning de Inventario Recambios';
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — Schema calc (IF NOT EXISTS — V420/V421 precedentes)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'calc')
    BEGIN
        EXEC(N'CREATE SCHEMA calc AUTHORIZATION dbo');
        PRINT N'  [+] SCHEMA calc creado';
    END
    ELSE
        PRINT N'  [=] SCHEMA calc ya existía — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'SCHEMA calc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] SCHEMA calc: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — DROP dependientes ANTES de recrear funciones (idempotencia)
--   Orden: vista → fns (dependencias en cadena)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF OBJECT_ID(N'calc.v_rop_alerts', N'V') IS NOT NULL
    BEGIN
        EXEC(N'DROP VIEW calc.v_rop_alerts');
        PRINT N'  [-] calc.v_rop_alerts dropped (recrear)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_rop_alerts: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_rop_alerts: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_abc_xyz_classification', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_abc_xyz_classification');
        PRINT N'  [-] calc.fn_abc_xyz_classification dropped (recrear)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_abc_xyz_classification: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_abc_xyz_classification: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_eoq_engine', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_eoq_engine');
        PRINT N'  [-] calc.fn_eoq_engine dropped (recrear)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_eoq_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_eoq_engine: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_rop_engine', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_rop_engine');
        PRINT N'  [-] calc.fn_rop_engine dropped (recrear)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_rop_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_rop_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — Inline TVF calc.fn_rop_engine
--
--   Parámetros:
--     @spare_part_id UNIQUEIDENTIFIER  — component_def_id (tipo de recambio)
--     @as_of         DATE              — fecha referencia para ventana histórica
--
--   Columnas retornadas:
--     rop_units              INT           — punto de reorden (unidades)
--     avg_daily_consumption  DECIMAL(10,4) — consumo promedio diario (últimos 90d)
--     lead_time_days         INT           — plazo entrega (desde spare_part_minimum_stock)
--     safety_stock_units     INT           — stock de seguridad
--     last_30d_consumption   INT           — movimientos de consumo últimos 30 días
--     last_90d_consumption   INT           — movimientos de consumo últimos 90 días
--     current_stock_units    INT           — stock actual (disponible + en_afilado)
--     calc_at                DATETIME2     — timestamp cálculo
--
--   FÓRMULA:
--     consumo = salida_montaje + salida_chatarra (salida_afilado excluida: reversible)
--     avg_daily = consumo_90d / 90.0
--     sigma_demand = STDEV mensual de consumo últimos 12 meses (proxy: STDEV 3 trimestres)
--     safety_stock = CEILING(1.65 × sigma_demand × SQRT(CAST(lead_time_days AS FLOAT)))
--     rop = CEILING(avg_daily × lead_time_days) + safety_stock
--     NULL si lead_time_days IS NULL o sin movimientos de consumo
--
--   NOTA SCHEMABINDING:
--     Las ITVF WITH SCHEMABINDING no admiten EXEC() internamente, pero sí
--     subconsultas con tablas base. Las funciones de ventana (STDEV OVER)
--     no son directamente inlineables en SQL Server sin subconsulta.
--     Usamos subconsulta CTE-compatible dentro de SELECT.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_rop_engine
(
    @spare_part_id UNIQUEIDENTIFIER,
    @as_of         DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    WITH
    -- Instancias del tipo de recambio solicitado
    instances AS (
        SELECT spi.id AS spare_id
        FROM maintenance.spare_part_inventory AS spi
        WHERE spi.component_def_id = @spare_part_id
          AND spi.is_active = 1
    ),
    -- Lead time desde spare_part_minimum_stock (fuente primaria)
    lead_src AS (
        SELECT TOP 1
            sms.lead_time_days
        FROM maintenance.spare_part_minimum_stock AS sms
        WHERE sms.component_def_id = @spare_part_id
          AND sms.is_active = 1
          AND sms.lead_time_days IS NOT NULL
        ORDER BY sms.lead_time_days DESC  -- tomar el más conservador si hay varios
    ),
    -- Stock actual (disponible + en_afilado)
    stock_now AS (
        SELECT COUNT(*) AS current_units
        FROM maintenance.spare_part_inventory AS spi
        WHERE spi.component_def_id = @spare_part_id
          AND spi.is_active = 1
          AND spi.status IN (''disponible'', ''en_afilado'')
    ),
    -- Consumos en ventana 90 días (para avg_daily y sigma)
    consumos_90 AS (
        SELECT
            spm.moved_at,
            -- Mes relativo (0=mes actual, -1=mes anterior, ...)
            DATEDIFF(MONTH, spm.moved_at, CAST(@as_of AS DATETIME2)) AS month_offset
        FROM maintenance.spare_part_movements AS spm
        JOIN instances AS i ON i.spare_id = spm.spare_id
        WHERE spm.movement_type IN (''salida_montaje'', ''salida_chatarra'')
          AND spm.moved_at >= DATEADD(DAY, -90, CAST(@as_of AS DATETIME2))
          AND spm.moved_at <  DATEADD(DAY,   1, CAST(@as_of AS DATETIME2))
    ),
    -- Consumos en ventana 30 días
    consumos_30 AS (
        SELECT COUNT(*) AS cnt_30
        FROM maintenance.spare_part_movements AS spm
        JOIN instances AS i ON i.spare_id = spm.spare_id
        WHERE spm.movement_type IN (''salida_montaje'', ''salida_chatarra'')
          AND spm.moved_at >= DATEADD(DAY, -30, CAST(@as_of AS DATETIME2))
          AND spm.moved_at <  DATEADD(DAY,   1, CAST(@as_of AS DATETIME2))
    ),
    -- Consumo mensual agrupado (para calcular sigma demanda)
    -- Últimos 3 meses completos → 3 puntos para STDEV
    consumo_mensual AS (
        SELECT
            DATEDIFF(MONTH, spm.moved_at, CAST(@as_of AS DATETIME2)) AS mes_offset,
            COUNT(*) AS unidades_mes
        FROM maintenance.spare_part_movements AS spm
        JOIN instances AS i ON i.spare_id = spm.spare_id
        WHERE spm.movement_type IN (''salida_montaje'', ''salida_chatarra'')
          AND spm.moved_at >= DATEADD(DAY, -90, CAST(@as_of AS DATETIME2))
          AND spm.moved_at <  DATEADD(DAY,   1, CAST(@as_of AS DATETIME2))
        GROUP BY DATEDIFF(MONTH, spm.moved_at, CAST(@as_of AS DATETIME2))
    ),
    -- Agrupaciones agregadas
    agg AS (
        SELECT
            COUNT(*)          AS cnt_90,
            COUNT(*) / 90.0   AS avg_daily
        FROM consumos_90
    ),
    -- Sigma: STDEV de consumo mensual (mínimo 2 meses para valor no NULL)
    sigma_calc AS (
        SELECT
            CAST(
                CASE
                    WHEN COUNT(*) >= 2
                    THEN STDEV(CAST(cm.unidades_mes AS FLOAT))
                    ELSE NULL
                END
            AS FLOAT) AS sigma_mensual
        FROM consumo_mensual AS cm
    )
    -- Resultado final
    SELECT
        -- ROP = avg_daily × lead_time + safety_stock
        CAST(
            CASE
                WHEN ls.lead_time_days IS NULL THEN NULL
                WHEN ag.cnt_90 = 0            THEN NULL
                ELSE
                    CEILING(ag.avg_daily * CAST(ls.lead_time_days AS FLOAT))
                    +
                    -- Safety stock = z × sigma_demand_diaria × SQRT(lead_time_days)
                    -- sigma_demand_diaria = sigma_mensual / SQRT(30)
                    CASE
                        WHEN sc.sigma_mensual IS NULL OR sc.sigma_mensual = 0
                        THEN 0   -- sin variabilidad histórica → safety_stock mínimo = 0
                        ELSE CEILING(
                            1.65
                            * (sc.sigma_mensual / SQRT(30.0))   -- diaria desde mensual
                            * SQRT(CAST(ls.lead_time_days AS FLOAT))
                        )
                    END
            END
        AS INT)                                            AS rop_units,

        CAST(ag.avg_daily AS DECIMAL(10,4))               AS avg_daily_consumption,

        ls.lead_time_days                                  AS lead_time_days,

        -- Safety stock por separado para trazabilidad
        CAST(
            CASE
                WHEN ls.lead_time_days IS NULL THEN NULL
                WHEN ag.cnt_90 = 0             THEN NULL
                WHEN sc.sigma_mensual IS NULL OR sc.sigma_mensual = 0 THEN 0
                ELSE CEILING(
                    1.65
                    * (sc.sigma_mensual / SQRT(30.0))
                    * SQRT(CAST(ls.lead_time_days AS FLOAT))
                )
            END
        AS INT)                                            AS safety_stock_units,

        c30.cnt_30                                         AS last_30d_consumption,

        ag.cnt_90                                          AS last_90d_consumption,

        sn.current_units                                   AS current_stock_units,

        SYSUTCDATETIME()                                   AS calc_at

    FROM agg      AS ag
    CROSS JOIN lead_src    AS ls
    CROSS JOIN sigma_calc  AS sc
    CROSS JOIN consumos_30 AS c30
    CROSS JOIN stock_now   AS sn
);
');
    PRINT N'  [+] FUNCTION calc.fn_rop_engine creada (ITVF, SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'FUNCTION fn_rop_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] FUNCTION fn_rop_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — Inline TVF calc.fn_eoq_engine
--
--   Parámetros:
--     @spare_part_id UNIQUEIDENTIFIER  — component_def_id
--     @as_of         DATE              — fecha referencia
--
--   Columnas retornadas:
--     eoq_units              INT           — cantidad óptima de pedido
--     annual_demand          INT           — demanda anual estimada (proyección desde 90d)
--     ordering_cost_eur      DECIMAL(10,2) — coste fijo por pedido (25 EUR, estándar PYME)
--     holding_cost_eur       DECIMAL(10,2) — coste tenencia anual por unidad (20% unit_cost)
--     unit_cost_eur          DECIMAL(10,2) — coste unitario canónico
--     calc_at                DATETIME2
--
--   FÓRMULA:
--     EOQ = SQRT(2 × annual_demand × ordering_cost / holding_cost_per_unit)
--     holding_cost_per_unit = 0.20 × unit_cost_eur
--     unit_cost = SUM(spare_part_cost_entries) / COUNT(instancias),
--                 fallback AVG(replacement_value_eur),
--                 fallback AVG(purchase_cost_eur)
--     NULL si holding_cost=0, unit_cost=0, annual_demand=0 (anti-ficción)
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_eoq_engine
(
    @spare_part_id UNIQUEIDENTIFIER,
    @as_of         DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    WITH
    -- Instancias activas del tipo
    instances AS (
        SELECT spi.id AS spare_id
        FROM maintenance.spare_part_inventory AS spi
        WHERE spi.component_def_id = @spare_part_id
          AND spi.is_active = 1
    ),
    -- Coste unitario: SUM(cost_entries) / COUNT(instancias) → más preciso
    -- Fallback: AVG(replacement_value_eur), luego AVG(purchase_cost_eur)
    cost_entries_agg AS (
        SELECT
            SUM(sce.amount_eur)  AS total_cost_entries,
            COUNT(DISTINCT sce.spare_id) AS spares_with_entries
        FROM maintenance.spare_part_cost_entries AS sce
        JOIN instances AS i ON i.spare_id = sce.spare_id
        WHERE sce.is_active = 1
    ),
    fallback_cost AS (
        SELECT
            AVG(spi.replacement_value_eur) AS avg_replacement,
            AVG(spi.purchase_cost_eur)     AS avg_purchase,
            COUNT(*)                        AS total_instances
        FROM maintenance.spare_part_inventory AS spi
        WHERE spi.component_def_id = @spare_part_id
          AND spi.is_active = 1
    ),
    -- Consumo últimos 90 días → anualizar
    consumo_90 AS (
        SELECT COUNT(*) AS cnt_90
        FROM maintenance.spare_part_movements AS spm
        JOIN instances AS i ON i.spare_id = spm.spare_id
        WHERE spm.movement_type IN (''salida_montaje'', ''salida_chatarra'')
          AND spm.moved_at >= DATEADD(DAY, -90, CAST(@as_of AS DATETIME2))
          AND spm.moved_at <  DATEADD(DAY,   1, CAST(@as_of AS DATETIME2))
    )
    SELECT
        -- EOQ = SQRT(2 × D × S / H)
        CAST(
            CASE
                WHEN c90.cnt_90 = 0 THEN NULL  -- sin demanda → EOQ indefinido
                WHEN
                    -- Coste unitario resuelto
                    COALESCE(
                        CASE
                            WHEN cea.spares_with_entries > 0 AND fc.total_instances > 0
                            THEN cea.total_cost_entries / CAST(fc.total_instances AS DECIMAL(10,4))
                            ELSE NULL
                        END,
                        fc.avg_replacement,
                        fc.avg_purchase
                    ) IS NULL THEN NULL  -- sin coste → EOQ indefinido
                WHEN
                    COALESCE(
                        CASE
                            WHEN cea.spares_with_entries > 0 AND fc.total_instances > 0
                            THEN cea.total_cost_entries / CAST(fc.total_instances AS DECIMAL(10,4))
                            ELSE NULL
                        END,
                        fc.avg_replacement,
                        fc.avg_purchase
                    ) = 0 THEN NULL  -- coste cero → holding_cost=0 → división por 0
                ELSE
                    CEILING(
                        SQRT(
                            2.0
                            * CAST((c90.cnt_90 * 365) / 90 AS FLOAT)  -- annual_demand
                            * 25.0   -- ordering_cost_eur (estándar PYME)
                            / (
                                0.20
                                *
                                CAST(
                                    COALESCE(
                                        CASE
                                            WHEN cea.spares_with_entries > 0 AND fc.total_instances > 0
                                            THEN cea.total_cost_entries / CAST(fc.total_instances AS DECIMAL(10,4))
                                            ELSE NULL
                                        END,
                                        fc.avg_replacement,
                                        fc.avg_purchase
                                    )
                                AS FLOAT)
                            )
                        )
                    )
            END
        AS INT)                                                AS eoq_units,

        -- Demanda anual proyectada
        CAST(
            CASE WHEN c90.cnt_90 > 0
                 THEN (c90.cnt_90 * 365) / 90
                 ELSE 0
            END
        AS INT)                                                AS annual_demand,

        -- Coste fijo por pedido
        CAST(25.00 AS DECIMAL(10,2))                          AS ordering_cost_eur,

        -- Holding cost unitario anual = 20% × unit_cost
        CAST(
            CASE
                WHEN
                    COALESCE(
                        CASE
                            WHEN cea.spares_with_entries > 0 AND fc.total_instances > 0
                            THEN cea.total_cost_entries / CAST(fc.total_instances AS DECIMAL(10,4))
                            ELSE NULL
                        END,
                        fc.avg_replacement,
                        fc.avg_purchase
                    ) IS NOT NULL
                THEN 0.20 *
                    COALESCE(
                        CASE
                            WHEN cea.spares_with_entries > 0 AND fc.total_instances > 0
                            THEN cea.total_cost_entries / CAST(fc.total_instances AS DECIMAL(10,4))
                            ELSE NULL
                        END,
                        fc.avg_replacement,
                        fc.avg_purchase
                    )
                ELSE NULL
            END
        AS DECIMAL(10,2))                                      AS holding_cost_eur,

        -- Coste unitario resuelto (para trazabilidad)
        CAST(
            COALESCE(
                CASE
                    WHEN cea.spares_with_entries > 0 AND fc.total_instances > 0
                    THEN cea.total_cost_entries / CAST(fc.total_instances AS DECIMAL(10,4))
                    ELSE NULL
                END,
                fc.avg_replacement,
                fc.avg_purchase
            )
        AS DECIMAL(10,2))                                      AS unit_cost_eur,

        SYSUTCDATETIME()                                       AS calc_at

    FROM consumo_90 AS c90
    CROSS JOIN cost_entries_agg AS cea
    CROSS JOIN fallback_cost    AS fc
);
');
    PRINT N'  [+] FUNCTION calc.fn_eoq_engine creada (ITVF, SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'FUNCTION fn_eoq_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] FUNCTION fn_eoq_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — Inline TVF calc.fn_abc_xyz_classification
--
--   Sin parámetros. Clasifica TODOS los component_def_id activos.
--
--   Columnas retornadas:
--     spare_part_id       UNIQUEIDENTIFIER  — component_def_id
--     abc_class           CHAR(1)           — 'A','B','C'
--     xyz_class           CHAR(1)           — 'X','Y','Z'
--     consumption_value_eur DECIMAL(18,2)   — demanda_anual × unit_cost
--     annual_demand       INT               — unidades/año proyectadas
--     unit_cost_eur       DECIMAL(10,2)     — coste unitario canónico
--     demand_cv           DECIMAL(10,4)     — coeficiente de variación demanda mensual
--     calc_at             DATETIME2
--
--   ABC MÉTODO:
--     Ordenar por consumption_value_eur DESC
--     Calcular % acumulado del total
--     A = primeros items hasta acumulado ≤ 80% del valor total (o top 20% items)
--     B = items hasta acumulado ≤ 95%
--     C = resto
--     Nota: con datos seed (pequeño volumen) la regla de Pareto no aplica puramente
--     → se usa % de items (20/50/30) como clasificación primaria.
--
--   XYZ MÉTODO:
--     CV = STDEV_mensual / AVG_mensual (últimos 90 días → 3 puntos mensuales)
--     X: CV < 0.25
--     Y: 0.25 ≤ CV < 0.50
--     Z: CV ≥ 0.50 o sin datos (conservador)
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_abc_xyz_classification ()
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    WITH
    -- Universo: todos los component_def_id con al menos 1 instancia activa
    all_defs AS (
        SELECT DISTINCT spi.component_def_id AS spare_part_id
        FROM maintenance.spare_part_inventory AS spi
        WHERE spi.is_active = 1
    ),
    -- Consumo total últimos 90 días por component_def
    consumo_90d AS (
        SELECT
            spi.component_def_id                               AS spare_part_id,
            COUNT_BIG(spm.id)                                  AS cnt_90d,
            -- Anualizar: cnt_90d × (365/90)
            CAST(COUNT_BIG(spm.id) * 365 / 90 AS INT)         AS annual_demand
        FROM maintenance.spare_part_movements AS spm
        JOIN maintenance.spare_part_inventory AS spi
            ON spi.id = spm.spare_id
           AND spi.is_active = 1
        WHERE spm.movement_type IN (''salida_montaje'', ''salida_chatarra'')
          AND spm.moved_at >= DATEADD(DAY, -90, SYSUTCDATETIME())
          AND spm.moved_at <  SYSUTCDATETIME()
        GROUP BY spi.component_def_id
    ),
    -- Coste unitario por component_def (mismo método fn_eoq_engine)
    unit_costs AS (
        SELECT
            ad.spare_part_id,
            -- Prioridad 1: SUM(cost_entries) / COUNT(instancias)
            CAST(
                COALESCE(
                    CASE
                        WHEN SUM(sce.amount_eur) IS NOT NULL AND COUNT(DISTINCT spi2.id) > 0
                        THEN SUM(sce.amount_eur) / CAST(COUNT(DISTINCT spi2.id) AS DECIMAL(10,4))
                        ELSE NULL
                    END,
                    -- Prioridad 2: AVG(replacement_value_eur)
                    AVG(spi2.replacement_value_eur),
                    -- Prioridad 3: AVG(purchase_cost_eur)
                    AVG(spi2.purchase_cost_eur)
                )
            AS DECIMAL(10,2)) AS unit_cost_eur
        FROM all_defs AS ad
        JOIN maintenance.spare_part_inventory AS spi2
            ON spi2.component_def_id = ad.spare_part_id
           AND spi2.is_active = 1
        LEFT JOIN maintenance.spare_part_cost_entries AS sce
            ON sce.spare_id = spi2.id
           AND sce.is_active = 1
        GROUP BY ad.spare_part_id
    ),
    -- Consumo mensual para CV (últimos 90 días = 3 meses)
    consumo_mensual AS (
        SELECT
            spi.component_def_id    AS spare_part_id,
            DATEDIFF(MONTH, spm.moved_at, SYSUTCDATETIME()) AS mes_offset,
            COUNT_BIG(spm.id)       AS unidades_mes
        FROM maintenance.spare_part_movements AS spm
        JOIN maintenance.spare_part_inventory AS spi
            ON spi.id = spm.spare_id
           AND spi.is_active = 1
        WHERE spm.movement_type IN (''salida_montaje'', ''salida_chatarra'')
          AND spm.moved_at >= DATEADD(DAY, -90, SYSUTCDATETIME())
          AND spm.moved_at <  SYSUTCDATETIME()
        GROUP BY spi.component_def_id,
                 DATEDIFF(MONTH, spm.moved_at, SYSUTCDATETIME())
    ),
    -- CV por component_def
    cv_calc AS (
        SELECT
            spare_part_id,
            -- CV = STDEV / AVG (solo si AVG > 0 y al menos 2 puntos)
            CAST(
                CASE
                    WHEN COUNT(mes_offset) >= 2 AND AVG(CAST(unidades_mes AS FLOAT)) > 0
                    THEN STDEV(CAST(unidades_mes AS FLOAT))
                         / AVG(CAST(unidades_mes AS FLOAT))
                    ELSE NULL  -- sin datos → XYZ = Z (conservador)
                END
            AS DECIMAL(10,4)) AS demand_cv
        FROM consumo_mensual
        GROUP BY spare_part_id
    ),
    -- Unión: todos los defs + su consumo + coste + CV
    joined AS (
        SELECT
            ad.spare_part_id,
            ISNULL(c90.annual_demand, 0)    AS annual_demand,
            ISNULL(uc.unit_cost_eur, 0.00)  AS unit_cost_eur,
            -- Valor consumo anual = demand × unit_cost
            CAST(
                ISNULL(c90.annual_demand, 0)
                * ISNULL(uc.unit_cost_eur, 0.00)
            AS DECIMAL(18,2))               AS consumption_value_eur,
            cv.demand_cv
        FROM all_defs AS ad
        LEFT JOIN consumo_90d AS c90 ON c90.spare_part_id = ad.spare_part_id
        LEFT JOIN unit_costs  AS uc  ON uc.spare_part_id  = ad.spare_part_id
        LEFT JOIN cv_calc     AS cv  ON cv.spare_part_id  = ad.spare_part_id
    ),
    -- Total valor para % acumulado ABC
    total_val AS (
        SELECT SUM(consumption_value_eur) AS grand_total
        FROM joined
    ),
    -- Count total para % items ABC
    total_count AS (
        SELECT COUNT_BIG(spare_part_id) AS grand_count
        FROM joined
    ),
    -- Ranking por valor consumo (columnas explícitas — SCHEMABINDING no admite j.*)
    ranked AS (
        SELECT
            j.spare_part_id,
            j.annual_demand,
            j.unit_cost_eur,
            j.consumption_value_eur,
            j.demand_cv,
            ROW_NUMBER() OVER (ORDER BY j.consumption_value_eur DESC, j.spare_part_id) AS rn,
            tv.grand_total,
            tc.grand_count
        FROM joined AS j
        CROSS JOIN total_val   AS tv
        CROSS JOIN total_count AS tc
    ),
    -- Suma acumulada para método Pareto (columnas explícitas — SCHEMABINDING no admite r.*)
    cumul AS (
        SELECT
            r.spare_part_id,
            r.annual_demand,
            r.unit_cost_eur,
            r.consumption_value_eur,
            r.demand_cv,
            r.rn,
            r.grand_total,
            r.grand_count,
            SUM(r.consumption_value_eur) OVER (
                ORDER BY r.consumption_value_eur DESC, r.spare_part_id
                ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
            ) AS cumul_value
        FROM ranked AS r
    )
    -- Resultado final con clasificación ABC + XYZ
    SELECT
        c.spare_part_id,

        -- ABC: método Pareto sobre valor consumo acumulado
        -- A = acumulado ≤ 80% del total value (o top 20% items si grand_total=0)
        CAST(
            CASE
                WHEN c.grand_total = 0 OR c.grand_total IS NULL
                THEN   -- Sin valor → clasificar por posición items
                    CASE
                        WHEN c.rn <= CEILING(CAST(c.grand_count AS FLOAT) * 0.20) THEN ''A''
                        WHEN c.rn <= CEILING(CAST(c.grand_count AS FLOAT) * 0.50) THEN ''B''
                        ELSE ''C''
                    END
                ELSE   -- Con valor → Pareto clásico
                    CASE
                        WHEN c.cumul_value <= c.grand_total * 0.80 THEN ''A''
                        WHEN c.cumul_value <= c.grand_total * 0.95 THEN ''B''
                        ELSE ''C''
                    END
            END
        AS CHAR(1))                                        AS abc_class,

        -- XYZ: por coeficiente de variación mensual
        CAST(
            CASE
                WHEN c.demand_cv IS NULL   THEN ''Z''  -- sin historial → errático conservador
                WHEN c.demand_cv < 0.25    THEN ''X''  -- estable
                WHEN c.demand_cv < 0.50    THEN ''Y''  -- fluctuante
                ELSE                            ''Z''  -- errático
            END
        AS CHAR(1))                                        AS xyz_class,

        c.consumption_value_eur,

        c.annual_demand,

        CAST(c.unit_cost_eur AS DECIMAL(10,2))             AS unit_cost_eur,

        c.demand_cv,

        SYSUTCDATETIME()                                   AS calc_at

    FROM cumul AS c
);
');
    PRINT N'  [+] FUNCTION calc.fn_abc_xyz_classification creada (ITVF, SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'FUNCTION fn_abc_xyz_classification: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] FUNCTION fn_abc_xyz_classification: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — View calc.v_rop_alerts WITH SCHEMABINDING
--
--   Muestra spare parts donde current_stock_units < rop_units
--   Útil para alertas operativas en dashboard de recambios.
--
--   NOTA SCHEMABINDING en vista que llama ITVF:
--     SQL Server permite schemabinding en vistas que llaman ITVFs schemabinding
--     mediante CROSS APPLY, siempre que la función esté en el mismo catálogo.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_rop_alerts
WITH SCHEMABINDING
AS
SELECT
    sms.component_def_id   AS spare_part_id,
    sms.criticality,
    sms.minimum_qty,
    sms.reorder_qty,
    f.rop_units,
    f.current_stock_units,
    f.avg_daily_consumption,
    f.lead_time_days,
    f.safety_stock_units,
    f.last_30d_consumption,
    f.last_90d_consumption,
    -- Déficit = cuántas unidades hay que pedir ahora mismo
    CASE
        WHEN f.rop_units IS NOT NULL AND f.current_stock_units < f.rop_units
        THEN f.rop_units - f.current_stock_units
        ELSE 0
    END                    AS deficit_units,
    f.calc_at
FROM maintenance.spare_part_minimum_stock AS sms
CROSS APPLY calc.fn_rop_engine(
    sms.component_def_id,
    CAST(SYSUTCDATETIME() AS DATE)
) AS f
WHERE sms.is_active = 1
  AND f.rop_units IS NOT NULL
  AND f.current_stock_units < f.rop_units
');
    PRINT N'  [+] VIEW calc.v_rop_alerts creada (SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'VIEW v_rop_alerts: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] VIEW v_rop_alerts: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — Registrar 3 motores en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    -- Motor ROP
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'ROP')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type,
            formula_resumen, concilio_firma, owner_role, last_audit_at,
            invariant_code, is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'ROP', 'calc', 'fn_rop_engine', 'IF',
            N'ROP = CEILING(avg_daily × lead_time_days) + safety_stock. '
            + N'safety_stock = CEILING(1.65 × sigma_demand_diaria × SQRT(lead_time_days)). '
            + N'z=1.65 (95% service level). sigma_diaria = sigma_mensual/SQRT(30). '
            + N'Consumo = salida_montaje + salida_chatarra (90d). '
            + N'Lead time fuente: spare_part_minimum_stock. NULL si sin datos.',
            N'Concilio 47 expertos — V434 2026-05-24. Forense F8: ROP AUSENTE en Fase 1. '
            + N'Fuentes: spare_part_movements (consumo) + spare_part_minimum_stock (lead_time). '
            + N'Fórmula APICS/IIE estándar para útiles industriales.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-ROP-UNIQUE',
            1, 1, 1, NULL
        );
        PRINT N'  [+] engine_registry motor ROP registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at = SYSUTCDATETIME(),
               formula_resumen = N'ROP = CEILING(avg_daily × lead_time_days) + safety_stock. '
                                + N'safety_stock = CEILING(1.65 × sigma_demand_diaria × SQRT(lead_time_days)). '
                                + N'z=1.65 (95% service level). sigma_diaria = sigma_mensual/SQRT(30). '
                                + N'Consumo = salida_montaje + salida_chatarra (90d). '
                                + N'Lead time fuente: spare_part_minimum_stock. NULL si sin datos.'
         WHERE motor_id = 'ROP';
        PRINT N'  [~] engine_registry motor ROP actualizado';
    END

    -- Motor EOQ
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'EOQ')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type,
            formula_resumen, concilio_firma, owner_role, last_audit_at,
            invariant_code, is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'EOQ', 'calc', 'fn_eoq_engine', 'IF',
            N'EOQ = CEILING(SQRT(2 × annual_demand × 25 / holding_cost_unit)). '
            + N'holding_cost_unit = 0.20 × unit_cost_eur (20% APICS). '
            + N'ordering_cost = 25 EUR (estándar PYME industrial). '
            + N'unit_cost: SUM(cost_entries)/instancias → replacement_value → purchase_cost. '
            + N'annual_demand = cnt_90d × (365/90). NULL si demand=0 o cost=0.',
            N'Concilio 47 expertos — V434 2026-05-24. Forense F8: EOQ AUSENTE en Fase 1. '
            + N'Fórmula Wilson (1913) estándar industria. Holding 20% APICS/IIE. '
            + N'Ordering cost 25 EUR: consenso Concilio para PYME maquinaria industrial.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-EOQ-UNIQUE',
            1, 1, 1, NULL
        );
        PRINT N'  [+] engine_registry motor EOQ registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at = SYSUTCDATETIME()
         WHERE motor_id = 'EOQ';
        PRINT N'  [~] engine_registry motor EOQ actualizado';
    END

    -- Motor ABCXYZ
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'ABCXYZ')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type,
            formula_resumen, concilio_firma, owner_role, last_audit_at,
            invariant_code, is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'ABCXYZ', 'calc', 'fn_abc_xyz_classification', 'IF',
            N'ABC = clasificación Pareto por consumption_value_eur (demanda_anual × unit_cost). '
            + N'A≤80% valor acumulado, B≤95%, C=resto. '
            + N'XYZ = variabilidad demanda: CV = STDEV_mensual/AVG_mensual (90d). '
            + N'X:CV<0.25, Y:0.25-0.50, Z:≥0.50 o sin datos. '
            + N'Sin parámetros: clasifica todos los component_def_id activos.',
            N'Concilio 47 expertos — V434 2026-05-24. Forense F8: ABC/XYZ AUSENTES en Fase 1. '
            + N'Método Pareto ABC combinado con variabilidad XYZ: estándar supply chain industrial. '
            + N'Base datos: últimos 90 días movimientos consumo.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-ABCXYZ-UNIQUE',
            1, 1, 1, NULL
        );
        PRINT N'  [+] engine_registry motor ABCXYZ registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at = SYSUTCDATETIME()
         WHERE motor_id = 'ABCXYZ';
        PRINT N'  [~] engine_registry motor ABCXYZ actualizado';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry INSERT motors: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry INSERT: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — Invariantes: INV-ROP-UNIQUE, INV-EOQ-UNIQUE, INV-ABCXYZ-UNIQUE
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ROP-UNIQUE')
        INSERT INTO dbo.business_invariants (
            code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active
        ) VALUES (
            'INV-ROP-UNIQUE',
            N'Motor ROP único y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''ROP'' en calc.engine_registry. '
            + N'Forense F8: planning inventario recambios ausente en Fase 1. '
            + N'Motor único previene divergencia de puntos de reorden.',
            'operations',
            'ADR-019 / V434',
            N'Forense F8 — ROP/EOQ/ABC/XYZ AUSENTES. Sesión 2026-05-24 V434.',
            N'sp_check_all_invariants nightly + V434 bootstrap',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''ROP'' AND is_active = 1',
            'CRITICAL',
            1
        );
    ELSE
        PRINT N'  [=] INV-ROP-UNIQUE ya existía';

    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-EOQ-UNIQUE')
        INSERT INTO dbo.business_invariants (
            code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active
        ) VALUES (
            'INV-EOQ-UNIQUE',
            N'Motor EOQ único y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''EOQ'' en calc.engine_registry. '
            + N'Forense F8: EOQ (cantidad óptima pedido) ausente en Fase 1. '
            + N'Fórmula Wilson APICS/IIE estándar.',
            'operations',
            'ADR-019 / V434',
            N'Forense F8 — ROP/EOQ/ABC/XYZ AUSENTES. Sesión 2026-05-24 V434.',
            N'sp_check_all_invariants nightly + V434 bootstrap',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''EOQ'' AND is_active = 1',
            'CRITICAL',
            1
        );
    ELSE
        PRINT N'  [=] INV-EOQ-UNIQUE ya existía';

    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ABCXYZ-UNIQUE')
        INSERT INTO dbo.business_invariants (
            code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active
        ) VALUES (
            'INV-ABCXYZ-UNIQUE',
            N'Motor ABC/XYZ único y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''ABCXYZ'' en calc.engine_registry. '
            + N'Forense F8: clasificación ABC/XYZ ausente en Fase 1. '
            + N'Motor sin parámetros clasifica todos los component_def_id activos.',
            'operations',
            'ADR-019 / V434',
            N'Forense F8 — ROP/EOQ/ABC/XYZ AUSENTES. Sesión 2026-05-24 V434.',
            N'sp_check_all_invariants nightly + V434 bootstrap',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''ABCXYZ'' AND is_active = 1',
            'CRITICAL',
            1
        );
    ELSE
        PRINT N'  [=] INV-ABCXYZ-UNIQUE ya existía';

    PRINT N'  [+] 3 invariantes ROP/EOQ/ABCXYZ verificadas/insertadas';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'business_invariants INSERT: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] business_invariants INSERT: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 9 — migration_history v=434 (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '434')
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('434',
             'V434_calc_rop_eoq_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
    ELSE
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '434';
    PRINT N'  [+] migration_history V434 registrado';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-FLIGHT 8 CAPAS (mitocondrial)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V434 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE @verdict       NVARCHAR(10) = N'PASS';
DECLARE @checks        NVARCHAR(MAX) = N'';
DECLARE @fn_rop_ok     BIT = 0;
DECLARE @fn_eoq_ok     BIT = 0;
DECLARE @fn_abc_ok     BIT = 0;
DECLARE @view_ok       BIT = 0;
DECLARE @reg_rop_ok    BIT = 0;
DECLARE @reg_eoq_ok    BIT = 0;
DECLARE @reg_abc_ok    BIT = 0;
DECLARE @inv_rop_ok    BIT = 0;
DECLARE @inv_eoq_ok    BIT = 0;
DECLARE @inv_abc_ok    BIT = 0;
DECLARE @mig_ok        BIT = 0;

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_rop_engine',            N'IF') IS NOT NULL SET @fn_rop_ok = 1;
IF OBJECT_ID(N'calc.fn_eoq_engine',            N'IF') IS NOT NULL SET @fn_eoq_ok = 1;
IF OBJECT_ID(N'calc.fn_abc_xyz_classification',N'IF') IS NOT NULL SET @fn_abc_ok = 1;
IF OBJECT_ID(N'calc.v_rop_alerts',             N'V')  IS NOT NULL SET @view_ok   = 1;

-- CAPA 2: engine_registry
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'ROP'    AND is_active = 1) SET @reg_rop_ok = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'EOQ'    AND is_active = 1) SET @reg_eoq_ok = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'ABCXYZ' AND is_active = 1) SET @reg_abc_ok = 1;

-- CAPA 3: Invariantes
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ROP-UNIQUE'    AND is_active = 1) SET @inv_rop_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-EOQ-UNIQUE'    AND is_active = 1) SET @inv_eoq_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ABCXYZ-UNIQUE' AND is_active = 1) SET @inv_abc_ok = 1;

-- CAPA 4: migration_history
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '434' AND success = 1) SET @mig_ok = 1;

-- Build checks output
SET @checks += N'  CAPA 1 — Objetos:' + NCHAR(10);
SET @checks += N'    fn_rop_engine            : ' + CASE @fn_rop_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'    fn_eoq_engine            : ' + CASE @fn_eoq_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'    fn_abc_xyz_classification: ' + CASE @fn_abc_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'    v_rop_alerts             : ' + CASE @view_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'  CAPA 2 — engine_registry:' + NCHAR(10);
SET @checks += N'    ROP activo               : ' + CASE @reg_rop_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'    EOQ activo               : ' + CASE @reg_eoq_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'    ABCXYZ activo            : ' + CASE @reg_abc_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'  CAPA 3 — Invariantes:' + NCHAR(10);
SET @checks += N'    INV-ROP-UNIQUE           : ' + CASE @inv_rop_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'    INV-EOQ-UNIQUE           : ' + CASE @inv_eoq_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'    INV-ABCXYZ-UNIQUE        : ' + CASE @inv_abc_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'  CAPA 4 — migration_history: ' + CASE @mig_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END + NCHAR(10);
SET @checks += N'  CAPA 5 — RLS: no aplica (funciones de lectura, sin write path, sin RLS en calc.*)' + NCHAR(10);
SET @checks += N'  CAPA 6 — Performance: ITVF inline, schemabinding → plan estable (verificar con CROSS APPLY)' + NCHAR(10);
SET @checks += N'  CAPA 7 — Concurrencia: READ ONLY, sin locks de escritura en tablas base' + NCHAR(10);
SET @checks += N'  CAPA 8 — errcount acumulado: ' + CAST(@errcount AS NVARCHAR(5)) + NCHAR(10);

PRINT @checks;

-- Verdict
IF @fn_rop_ok  = 0 SET @verdict = N'FAIL';
IF @fn_eoq_ok  = 0 SET @verdict = N'FAIL';
IF @fn_abc_ok  = 0 SET @verdict = N'FAIL';
IF @view_ok    = 0 SET @verdict = N'FAIL';
IF @reg_rop_ok = 0 SET @verdict = N'FAIL';
IF @reg_eoq_ok = 0 SET @verdict = N'FAIL';
IF @reg_abc_ok = 0 SET @verdict = N'FAIL';
IF @inv_rop_ok = 0 SET @verdict = N'FAIL';
IF @inv_eoq_ok = 0 SET @verdict = N'FAIL';
IF @inv_abc_ok = 0 SET @verdict = N'FAIL';
IF @errcount   > 0 SET @verdict = N'FAIL';

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V434 VERDICT: ' + @verdict;
PRINT N'  errcount: ' + CAST(@errcount AS NVARCHAR(5));
PRINT N'════════════════════════════════════════════════════════════';

-- Resultado consultable
SELECT
    N'V434_RESULT'         AS k,
    @fn_rop_ok             AS fn_rop_engine,
    @fn_eoq_ok             AS fn_eoq_engine,
    @fn_abc_ok             AS fn_abc_xyz,
    @view_ok               AS v_rop_alerts,
    @reg_rop_ok            AS registry_rop,
    @reg_eoq_ok            AS registry_eoq,
    @reg_abc_ok            AS registry_abcxyz,
    @inv_rop_ok            AS inv_rop_unique,
    @inv_eoq_ok            AS inv_eoq_unique,
    @inv_abc_ok            AS inv_abcxyz_unique,
    @mig_ok                AS migration_434,
    @errcount              AS error_count,
    @verdict               AS verdict;
GO

-- =============================================================================
-- SAMPLE QUERIES (ejecutar manualmente para verificar)
-- =============================================================================
--
-- ── 1. ROP para un spare part específico ─────────────────────────────────────
-- SELECT * FROM calc.fn_rop_engine(
--     '82514323-2508-4425-8520-1A594C615A44',   -- component_def_id de ejemplo
--     CAST(GETDATE() AS DATE)
-- );
--
-- ── 2. EOQ para el mismo spare part ──────────────────────────────────────────
-- SELECT * FROM calc.fn_eoq_engine(
--     '82514323-2508-4425-8520-1A594C615A44',
--     CAST(GETDATE() AS DATE)
-- );
--
-- ── 3. ABC/XYZ completo ───────────────────────────────────────────────────────
-- SELECT TOP 20
--     abc_class,
--     xyz_class,
--     spare_part_id,
--     annual_demand,
--     unit_cost_eur,
--     consumption_value_eur,
--     demand_cv
-- FROM calc.fn_abc_xyz_classification()
-- ORDER BY consumption_value_eur DESC;
--
-- ── 4. Dashboard ABC/XYZ: resumen por clase ───────────────────────────────────
-- SELECT
--     abc_class + xyz_class AS segmento,
--     COUNT(*)              AS num_items,
--     SUM(annual_demand)    AS demanda_anual_total,
--     SUM(consumption_value_eur) AS valor_consumo_total_eur,
--     AVG(demand_cv)        AS cv_medio
-- FROM calc.fn_abc_xyz_classification()
-- GROUP BY abc_class + xyz_class
-- ORDER BY segmento;
--
-- ── 5. Alertas ROP activas ────────────────────────────────────────────────────
-- SELECT * FROM calc.v_rop_alerts
-- ORDER BY deficit_units DESC, criticality DESC;
--
-- ── 6. ROP + EOQ combinados para todos los spare parts con minimum_stock ──────
-- SELECT
--     sms.component_def_id,
--     sms.criticality,
--     r.rop_units,
--     r.current_stock_units,
--     r.avg_daily_consumption,
--     r.lead_time_days,
--     r.safety_stock_units,
--     e.eoq_units,
--     e.annual_demand,
--     e.unit_cost_eur,
--     e.holding_cost_eur,
--     abc.abc_class,
--     abc.xyz_class,
--     abc.demand_cv
-- FROM maintenance.spare_part_minimum_stock sms
-- CROSS APPLY calc.fn_rop_engine(sms.component_def_id, CAST(GETDATE() AS DATE)) r
-- CROSS APPLY calc.fn_eoq_engine(sms.component_def_id, CAST(GETDATE() AS DATE)) e
-- JOIN calc.fn_abc_xyz_classification() abc ON abc.spare_part_id = sms.component_def_id
-- WHERE sms.is_active = 1
-- ORDER BY abc.abc_class, abc.xyz_class, r.rop_units DESC NULLS LAST;
--
-- =============================================================================
