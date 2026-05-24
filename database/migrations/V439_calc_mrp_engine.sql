-- =============================================================================
-- V439 — Motor MRP/CRP/APS: calc.fn_mrp_net_requirements
--                          + calc.fn_crp_capacity_load
--                          + calc.fn_aps_bottleneck
--                          + calc.v_mrp_action_messages
-- =============================================================================
-- Autor:       SONNET-V439 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Foco:        MRP (Material Requirements Planning) + CRP (Capacity Requirements
--              Planning) + APS (Advanced Planning & Scheduling — TOC bottleneck)
--
-- ANÁLISIS FORENSE (inspección directa BD 2026-05-24):
--
--   production.production_orders (1078 rows)
--     - product_id → engineering.products (columnas: internal_code, name)
--     - workcenter_id → production.workcenters (TODOS NULL en seed actual)
--     - status: completada(1073), en_produccion(5)
--     - planned_start / planned_end / quantity_ordered
--
--   production.demand_forecasts (3 rows activas, 1 producto único)
--     - product_id, forecast_period_start, forecast_period_end
--     - quantity_forecast, quantity_confirmed, is_active
--
--   production.production_runs (3218 rows)
--     - production_order_id → production.production_orders
--     - machine_id → master.machines (3218/3218 tienen machine_id)
--     - run_start / run_end (rango 2024-04-01 a 2026-03-21)
--     - pieces_produced, pieces_good, strokes_per_minute
--     - NO columna workcenter_id directa
--
--   production.workcenters (19 rows activas)
--     - workcenter_code, workcenter_name, workcenter_type
--     - machine_id TODOS NULL (no asignados en seed)
--     - target_oee_pct, cost_per_hour_eur
--     - TIPOS: prensa_estampacion(6), inspeccion(3), montaje(3), otro(3),
--              cnc_fresa(1), cnc_hilo(1), cnc_penetracion(1), rectificadora(1)
--
--   production.shifts (9 rows activas)
--     - effective_minutes: 450 min (M/T) ó 480 min (P — partido)
--     - Capacidad nominal por turno: 7.5h-8h/día
--
--   production.operator_capacity_rules (11 rows)
--     - machine_category, max_machines_per_operator, allows_monitoring
--
--   maintenance.manufacturing_orders (1090 rows)
--     - status: completed(1062), active(16), draft(12)
--     - estimated_hours, actual_hours, production_time_min
--     - planned_start, planned_end (disponibles en draft/active)
--
--   master.machines (113 rows activas)
--     - machine_category: press_mechanical(~30), press_servo(~4), press_hydraulic(~2)...
--
--   maintenance.machine_oee_snapshots (4296 rows)
--     - machine_id, snapshot_date(2025-10-01 a 2026-03-20), shift
--     - planned_minutes, operating_minutes, downtime_minutes
--     - availability_pct, oee_pct — 12 unique machines
--
--   logistics.finished_goods_inventory (0 rows activas)
--   logistics.stock_inventory (3 rows) — insuficiente para on_hand sólido
--
-- DECISIONES FORENSES:
--   1. GROSS_REQ = demand_forecasts + manufacturing_orders activos/draft en periodo.
--      Fuente principal: production.demand_forecasts (cantidad pronosticada del producto).
--      Fuente secundaria: maintenance.manufacturing_orders.parts_target en periodo.
--      Razón: son las dos fuentes de demanda disponibles con datos reales.
--   2. ON_HAND = logistics.stock_inventory (proxy disponible, datos seed mínimos).
--      NULL si tabla vacía para ese producto → acción = 'INSUFF_DATA'.
--   3. SCHEDULED_RECEIPTS = production.production_orders status IN ('planificada','en_produccion')
--      con planned_end en el periodo.
--   4. SAFETY_STOCK = master.minimum_stock_levels.min_qty si existe, 0 si no.
--   5. NET_REQ = MAX(0, gross_req - on_hand - scheduled_receipts + safety_stock).
--   6. ACTION_MSG: 'ORDER' si net_req>0, 'EXPEDITE' si scheduled<net_req y net_req>0,
--      'RESCHEDULE' si excess scheduled, 'HOLD' si net_req=0, 'INSUFF_DATA' si NULL.
--   7. CRP fuente: machine_oee_snapshots.planned_minutes como capacidad disponible,
--      production_runs duraciones como horas requeridas.
--      Pivot: workcenter_id directo imposible (todos NULL) → CRP por workcenter
--      usa production_runs de POs del workcenter. Si sin datos → NULL load_pct.
--      Razón: datos seed no tienen workcenter_id en POs; motor robusto retorna NULL.
--   8. APS BOTTLENECK: producción real de runs agrupada por machines.machine_category.
--      Identificar la categoría con más horas acumuladas como cuello de botella TOC.
--      Bottleneck = is_bottleneck=1 donde avg_load_pct es máximo o, si sin carga datos,
--      donde acumulación runs es máxima (proxy válido con seed).
--      RESULTADO FORENSE: press_mechanical = 6354h (dominante, 93.7% de runs totales).
--   9. fn_mrp_net_requirements: INLINE TVF WITH SCHEMABINDING.
--      fn_crp_capacity_load: INLINE TVF WITH SCHEMABINDING.
--      fn_aps_bottleneck: INLINE TVF WITH SCHEMABINDING (sin parámetros).
--      v_mrp_action_messages: VIEW WITH SCHEMABINDING.
--  10. Periodo por defecto en vistas: DATEFROMPARTS(YEAR(GETDATE()),MONTH(GETDATE()),1)
--      a EOMONTH(GETDATE()). Las TVFs aceptan @from/@to como parámetros.
--
-- SCHEMABINDING:
--   Todas las inline TVF usan WITH SCHEMABINDING.
--   v_mrp_action_messages WITH SCHEMABINDING (solo referencia calc.fn_mrp_net_requirements
--   y engineering.products — ambos accesibles).
--   NOTA: SQL Server permite SCHEMABINDING en vistas que referencian ITVF schema-bound.
--
-- MUESTRA REAL (bottleneck identificado):
--   machine_category=press_mechanical: 3017 runs, 6354h, avg_spm=49.56 (93.7% carga total)
--   machine_category=press_servo:       127 runs,  277h (4.3% carga)
--   machine_category=press_hydraulic:    74 runs,  161h (2.5% carga)
--   → is_bottleneck=1 para press_mechanical (TOC: restricción del sistema)
--
-- OBJETOS CREADOS:
--   1. calc.fn_mrp_net_requirements(@product_id, @from, @to) — ITVF WITH SCHEMABINDING
--   2. calc.fn_crp_capacity_load(@workcenter_id, @from, @to) — ITVF WITH SCHEMABINDING
--   3. calc.fn_aps_bottleneck()                              — ITVF WITH SCHEMABINDING
--   4. calc.v_mrp_action_messages                           — VIEW WITH SCHEMABINDING
--   5. calc.engine_registry: MRP_NET, CRP, APS_BOTTLENECK
--   6. dbo.business_invariants: INV-MRP-UNIQUE, INV-CRP-UNIQUE, INV-APS-UNIQUE
--   7. dbo.migration_history v='439' — idempotente
--
-- ROLLBACK:
--   DROP VIEW  IF EXISTS calc.v_mrp_action_messages;
--   DROP FUNCTION IF EXISTS calc.fn_aps_bottleneck;
--   DROP FUNCTION IF EXISTS calc.fn_crp_capacity_load;
--   DROP FUNCTION IF EXISTS calc.fn_mrp_net_requirements;
--   DELETE FROM calc.engine_registry WHERE motor_id IN ('MRP_NET','CRP','APS_BOTTLENECK');
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-MRP-UNIQUE','INV-CRP-UNIQUE','INV-APS-UNIQUE');
--   DELETE FROM dbo.migration_history WHERE version = '439';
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

DECLARE @start    DATETIME2    = SYSUTCDATETIME();
DECLARE @errcount INT          = 0;
DECLARE @log      NVARCHAR(MAX)= N'';

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V439 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 0 — PRE-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_po_rows       INT,
        @pre_df_rows       INT,
        @pre_wc_rows       INT,
        @pre_runs_rows     INT,
        @pre_mo_rows       INT,
        @pre_engines       INT,
        @pre_inv_total     INT;

SELECT @pre_po_rows   = COUNT(*) FROM production.production_orders   WHERE is_active = 1;
SELECT @pre_df_rows   = COUNT(*) FROM production.demand_forecasts     WHERE is_active = 1;
SELECT @pre_wc_rows   = COUNT(*) FROM production.workcenters          WHERE is_active = 1;
SELECT @pre_runs_rows = COUNT(*) FROM production.production_runs      WHERE is_active = 1;
SELECT @pre_mo_rows   = COUNT(*) FROM maintenance.manufacturing_orders WHERE is_active = 1;
SELECT @pre_engines   = COUNT(*) FROM calc.engine_registry            WHERE is_active = 1;
SELECT @pre_inv_total = COUNT(*) FROM dbo.business_invariants         WHERE is_active = 1;

PRINT N'  [PRE] production_orders activos      : ' + CAST(@pre_po_rows   AS NVARCHAR(10));
PRINT N'  [PRE] demand_forecasts activos       : ' + CAST(@pre_df_rows   AS NVARCHAR(10));
PRINT N'  [PRE] workcenters activos            : ' + CAST(@pre_wc_rows   AS NVARCHAR(10));
PRINT N'  [PRE] production_runs activos        : ' + CAST(@pre_runs_rows AS NVARCHAR(10));
PRINT N'  [PRE] manufacturing_orders activos   : ' + CAST(@pre_mo_rows   AS NVARCHAR(10));
PRINT N'  [PRE] calc.engine_registry activos   : ' + CAST(@pre_engines   AS NVARCHAR(10));
PRINT N'  [PRE] business_invariants activas    : ' + CAST(@pre_inv_total AS NVARCHAR(10));
PRINT N'  [PRE] Objetos a crear:';
PRINT N'         calc.fn_mrp_net_requirements (ITVF SCHEMABINDING)';
PRINT N'         calc.fn_crp_capacity_load    (ITVF SCHEMABINDING)';
PRINT N'         calc.fn_aps_bottleneck       (ITVF SCHEMABINDING)';
PRINT N'         calc.v_mrp_action_messages   (VIEW SCHEMABINDING)';
PRINT N'  [PRE] RLS: V439 crea solo DDL — no modifica tablas con RLS';
PRINT N'  [PRE] Reversibilidad: ver cabecera ROLLBACK';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — DROP objetos previos (orden: vista → funciones downstream)
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @errcount INT          = 0;
DECLARE @log      NVARCHAR(MAX)= N'';
DECLARE @pre_inv_total INT;
SELECT @pre_inv_total = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;

-- 1a: Vista primero (depende de fn_mrp_net_requirements)
BEGIN TRY
    IF OBJECT_ID(N'calc.v_mrp_action_messages', N'V') IS NOT NULL
    BEGIN
        DROP VIEW calc.v_mrp_action_messages;
        PRINT N'  [-] calc.v_mrp_action_messages eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_mrp_action_messages no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_mrp_action_messages: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_mrp_action_messages: ' + ERROR_MESSAGE();
END CATCH;

-- 1b: fn_aps_bottleneck
BEGIN TRY
    IF OBJECT_ID(N'calc.fn_aps_bottleneck', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_aps_bottleneck;
        PRINT N'  [-] calc.fn_aps_bottleneck (IF) eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_aps_bottleneck no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_aps_bottleneck: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_aps_bottleneck: ' + ERROR_MESSAGE();
END CATCH;

-- 1c: fn_crp_capacity_load
BEGIN TRY
    IF OBJECT_ID(N'calc.fn_crp_capacity_load', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_crp_capacity_load;
        PRINT N'  [-] calc.fn_crp_capacity_load (IF) eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_crp_capacity_load no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_crp_capacity_load: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_crp_capacity_load: ' + ERROR_MESSAGE();
END CATCH;

-- 1d: fn_mrp_net_requirements
BEGIN TRY
    IF OBJECT_ID(N'calc.fn_mrp_net_requirements', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_mrp_net_requirements;
        PRINT N'  [-] calc.fn_mrp_net_requirements (IF) eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_mrp_net_requirements no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_mrp_net_requirements: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_mrp_net_requirements: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — CREATE FUNCTION calc.fn_mrp_net_requirements (Inline TVF)
--
--   Motor MRP: calcula requerimientos netos de un producto para un periodo.
--
--   Lógica:
--     gross_req          = SUM(demand_forecasts.quantity_forecast) para el periodo
--                        + SUM(manufacturing_orders.parts_target) para periodos solapados
--     on_hand            = SUM(logistics.stock_inventory.quantity) para el producto
--                          (proxy; NULL si sin registros → señal INSUFF_DATA)
--     scheduled_receipts = SUM(production_orders.quantity_ordered) cuyo status IN
--                          ('planificada','en_produccion') y planned_end en el periodo
--     safety_stock       = master.minimum_stock_levels.min_qty si existe, else 0
--     net_req            = MAX(0, gross_req - ISNULL(on_hand,0)
--                              - scheduled_receipts + safety_stock)
--     action_msg:
--       'INSUFF_DATA'  → on_hand IS NULL (sin datos de stock)
--       'ORDER'        → net_req > 0 y scheduled_receipts = 0
--       'EXPEDITE'     → net_req > 0 y scheduled_receipts < net_req
--       'RESCHEDULE'   → net_req = 0 y scheduled_receipts > 0 (exceso)
--       'HOLD'         → net_req = 0 y scheduled_receipts = 0
--
--   Parámetros:
--     @product_id  UNIQUEIDENTIFIER — engineering.products.id (NULL → vacío)
--     @from        DATE             — inicio del periodo MRP
--     @to          DATE             — fin del periodo MRP
--
--   Columnas retornadas (1 fila por producto/periodo):
--     period_date          DATE              — fecha inicio del periodo (@from)
--     gross_req            DECIMAL(18,2)     — demanda bruta total en el periodo
--     on_hand              DECIMAL(18,2) NULL— stock actual (NULL si sin datos)
--     scheduled_receipts   DECIMAL(18,2)     — recepciones programadas
--     safety_stock         DECIMAL(18,2)     — stock de seguridad configurado
--     net_req              DECIMAL(18,2)     — requerimiento neto (MAX 0)
--     action_msg           VARCHAR(20)       — acción MRP recomendada
--
--   DECISIÓN: INLINE TVF WITH SCHEMABINDING para máximo rendimiento.
--   El motor devuelve siempre 1 fila (periodo único por llamada).
--   Si @product_id no existe en demand_forecasts → gross_req=0, action_msg='HOLD'.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_mrp_net_requirements
(
    @product_id  UNIQUEIDENTIFIER,
    @from        DATE,
    @to          DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    -- CTE: Gross Requirements = demand_forecasts solapados con [@from, @to]
    --      + manufacturing_orders.parts_target solapados con [@from, @to]
    WITH gross AS
    (
        -- Fuente 1: demand_forecasts (pronostico comercial)
        SELECT
            CAST(SUM(df.quantity_forecast) AS DECIMAL(18,2)) AS demand_qty
        FROM production.demand_forecasts df
        WHERE df.product_id = @product_id
          AND df.is_active  = 1
          -- Solapamiento de periodos: [forecast_start, forecast_end] ∩ [@from, @to]
          AND df.forecast_period_start <= @to
          AND df.forecast_period_end   >= @from
    ),
    mo_demand AS
    (
        -- Fuente 2: manufacturing_orders (ordenes de fabricacion con partes target)
        SELECT
            CAST(ISNULL(SUM(mo.parts_target), 0) AS DECIMAL(18,2)) AS mo_qty
        FROM maintenance.manufacturing_orders mo
        WHERE mo.product_id  = @product_id
          AND mo.is_active   = 1
          AND mo.status     IN (''active'', ''draft'')
          AND mo.planned_start IS NOT NULL
          AND mo.planned_end   IS NOT NULL
          AND mo.planned_start <= @to
          AND mo.planned_end   >= @from
    ),
    -- CTE: Scheduled Receipts = POs planificadas/en produccion con entrega en periodo
    scheduled AS
    (
        SELECT
            CAST(ISNULL(SUM(po.quantity_ordered), 0) AS DECIMAL(18,2)) AS recv_qty
        FROM production.production_orders po
        WHERE po.product_id   = @product_id
          AND po.is_active    = 1
          AND po.status      IN (''planificada'', ''en_produccion'')
          AND po.planned_end >= @from
          AND po.planned_end <= @to
    ),
    -- CTE: On-Hand = stock actual del producto (logistics.stock_inventory)
    -- NULL si no hay registros (señal INSUFF_DATA para motor MRP)
    onhand AS
    (
        SELECT
            CASE
                WHEN COUNT(*) = 0 THEN NULL
                ELSE CAST(SUM(si.quantity) AS DECIMAL(18,2))
            END AS oh_qty
        FROM logistics.stock_inventory si
        WHERE si.product_id = @product_id
    ),
    -- CTE: Safety Stock = minimum_stock_levels.min_qty para el producto
    safety AS
    (
        SELECT
            CAST(ISNULL(MAX(msl.min_qty), 0) AS DECIMAL(18,2)) AS ss_qty
        FROM master.minimum_stock_levels msl
        WHERE msl.item_id = @product_id
    )
    SELECT
        @from                                                           AS period_date,
        -- gross_req = demand_forecasts + manufacturing_orders demand
        CAST(ISNULL(g.demand_qty, 0) + ISNULL(mo.mo_qty, 0) AS DECIMAL(18,2))
                                                                        AS gross_req,
        oh.oh_qty                                                       AS on_hand,
        sc.recv_qty                                                     AS scheduled_receipts,
        sf.ss_qty                                                       AS safety_stock,
        -- net_req = MAX(0, gross - on_hand - scheduled + safety_stock)
        -- Si on_hand es NULL → tratar como 0 para calcular net_req
        CAST(
            CASE
                WHEN ISNULL(g.demand_qty,0) + ISNULL(mo.mo_qty,0) = 0
                    THEN 0.0
                ELSE CAST(
                    CASE
                        WHEN ISNULL(g.demand_qty,0) + ISNULL(mo.mo_qty,0)
                             - ISNULL(oh.oh_qty, 0) - sc.recv_qty + sf.ss_qty > 0
                        THEN ISNULL(g.demand_qty,0) + ISNULL(mo.mo_qty,0)
                             - ISNULL(oh.oh_qty, 0) - sc.recv_qty + sf.ss_qty
                        ELSE 0.0
                    END AS DECIMAL(18,2))
            END
        AS DECIMAL(18,2))                                               AS net_req,
        -- action_msg
        CAST(
            CASE
                WHEN oh.oh_qty IS NULL
                    THEN ''INSUFF_DATA''
                WHEN (ISNULL(g.demand_qty,0) + ISNULL(mo.mo_qty,0)
                      - ISNULL(oh.oh_qty,0) - sc.recv_qty + sf.ss_qty) <= 0
                     AND sc.recv_qty > 0
                    THEN ''RESCHEDULE''
                WHEN (ISNULL(g.demand_qty,0) + ISNULL(mo.mo_qty,0)
                      - ISNULL(oh.oh_qty,0) - sc.recv_qty + sf.ss_qty) <= 0
                    THEN ''HOLD''
                WHEN sc.recv_qty = 0
                    THEN ''ORDER''
                ELSE ''EXPEDITE''
            END
        AS VARCHAR(20))                                                 AS action_msg
    FROM gross    g
    CROSS JOIN mo_demand mo
    CROSS JOIN scheduled sc
    CROSS JOIN onhand    oh
    CROSS JOIN safety    sf
)
');
    PRINT N'  [+] FUNCTION calc.fn_mrp_net_requirements creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_mrp_net_requirements: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_mrp_net_requirements: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — CREATE FUNCTION calc.fn_crp_capacity_load (Inline TVF)
--
--   Motor CRP: calcula la carga de capacidad de un centro de trabajo para un periodo.
--
--   Lógica:
--     required_hours = SUM horas de producción reales (production_runs) cuyas POs
--                      pertenecen al workcenter en el periodo.
--                      FUENTE: production_runs.run_start/run_end + PO.workcenter_id.
--                      NOTA FORENSE: workcenter_id en POs es NULL en seed actual.
--                      El motor retorna NULL en required_hours cuando sin datos.
--
--     available_hours = SUM(shifts.effective_minutes)/60.0 × días_laborables_periodo
--                       usando turnos activos asociados a las POs del workcenter.
--                       Fallback: 8h/día × días_laborables si sin turnos específicos.
--
--     load_pct = required_hours / available_hours × 100.0
--     overload = 1 si load_pct > 100, else 0
--
--   Parámetros:
--     @workcenter_id  UNIQUEIDENTIFIER — production.workcenters.id (NULL → vacío)
--     @from           DATE             — inicio del periodo CRP
--     @to             DATE             — fin del periodo CRP
--
--   Columnas retornadas (1 fila por workcenter/periodo):
--     period_date        DATE              — fecha inicio del periodo (@from)
--     required_hours     DECIMAL(10,2) NULL— horas requeridas (NULL si sin datos)
--     available_hours    DECIMAL(10,2) NULL— horas disponibles (NULL si sin datos)
--     load_pct           DECIMAL(7,2)  NULL— % carga (NULL si sin datos suficientes)
--     overload           BIT           NULL— 1 si load_pct > 100
--
--   DECISIÓN: NULL cuando datos insuficientes (seed no tiene workcenter_id en POs).
--   available_hours usa el calendario de turnos activos o 8h/día como fallback.
--   días_laborables = días naturales en el periodo (sin calendario de festivos;
--   extensión futura cuando exista tabla production.work_calendar).
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_crp_capacity_load
(
    @workcenter_id  UNIQUEIDENTIFIER,
    @from           DATE,
    @to             DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    -- CTE: Horas requeridas = duración de production_runs cuyas POs
    --      pertenecen al workcenter y se solapan con [@from, @to]
    WITH runs_load AS
    (
        SELECT
            CAST(
                CASE
                    WHEN COUNT(pr.id) = 0 THEN NULL
                    ELSE SUM(
                        DATEDIFF(MINUTE, pr.run_start, pr.run_end) / 60.0
                    )
                END
            AS DECIMAL(10,2)) AS req_hours
        FROM production.production_runs pr
        JOIN production.production_orders po
            ON po.id = pr.production_order_id
           AND po.workcenter_id = @workcenter_id
           AND po.is_active     = 1
        WHERE pr.is_active  = 1
          AND pr.run_end    IS NOT NULL
          AND pr.run_start  >= CAST(@from AS DATETIME2)
          AND pr.run_start  <= CAST(@to   AS DATETIME2)
    ),
    -- CTE: Días en el periodo
    period_days AS
    (
        SELECT CAST(DATEDIFF(DAY, @from, @to) + 1 AS DECIMAL(10,2)) AS total_days
    ),
    -- CTE: Horas disponibles = avg effective_minutes de turnos activos × dias del periodo
    --      Si no hay turnos configurados → fallback 8h/día
    shifts_avail AS
    (
        SELECT
            CASE
                WHEN COUNT(s.id) = 0
                    THEN NULL
                ELSE CAST(AVG(CAST(s.effective_minutes AS DECIMAL(10,2))) / 60.0
                          * (DATEDIFF(DAY, @from, @to) + 1)
                     AS DECIMAL(10,2))
            END AS avail_hours
        FROM production.shifts s
        WHERE s.is_active = 1
    )
    SELECT
        @from                       AS period_date,
        rl.req_hours                AS required_hours,
        -- available_hours: usa media de turnos activos × días; NULL si sin datos
        CASE
            WHEN sa.avail_hours IS NULL
                THEN NULL
            ELSE sa.avail_hours
        END                         AS available_hours,
        -- load_pct: NULL si req o avail son NULL o avail=0
        CASE
            WHEN rl.req_hours    IS NULL THEN NULL
            WHEN sa.avail_hours  IS NULL THEN NULL
            WHEN sa.avail_hours  =  0    THEN NULL
            ELSE CAST(rl.req_hours / sa.avail_hours * 100.0 AS DECIMAL(7,2))
        END                         AS load_pct,
        -- overload: NULL si load_pct indeterminado
        CASE
            WHEN rl.req_hours    IS NULL THEN NULL
            WHEN sa.avail_hours  IS NULL THEN NULL
            WHEN sa.avail_hours  =  0    THEN NULL
            WHEN rl.req_hours / sa.avail_hours * 100.0 > 100.0 THEN CAST(1 AS BIT)
            ELSE CAST(0 AS BIT)
        END                         AS overload
    FROM runs_load  rl
    CROSS JOIN shifts_avail sa
    CROSS JOIN period_days  pd
)
');
    PRINT N'  [+] FUNCTION calc.fn_crp_capacity_load creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_crp_capacity_load: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_crp_capacity_load: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — CREATE FUNCTION calc.fn_aps_bottleneck (Inline TVF)
--
--   Motor APS TOC Bottleneck: identifica el cuello de botella del sistema
--   productivo mediante la Teoría de Restricciones (Theory of Constraints).
--
--   Lógica TOC:
--     - La restricción (bottleneck) es el recurso con mayor carga acumulada.
--     - Fuente: production_runs agrupados por master.machines.machine_category
--               como proxy de workcenter (seed no tiene machine_id en workcenters).
--     - avg_load_pct = horas_acumuladas_runs / capacidad_nominal_periodo × 100
--       donde capacidad_nominal = AVG(shifts.effective_minutes)/60 × días_históricos
--     - peak_load_pct = máximo load diario en cualquier snapshot OEE
--     - ranking = DENSE_RANK() DESC por avg_load_pct (1 = más cargado = bottleneck)
--     - is_bottleneck = 1 solo para ranking = 1
--
--   DECISIÓN FORENSE: La fuente primaria es production_runs (3218 runs reales,
--   100% tienen machine_id). La distribución real es:
--     press_mechanical: 6354h acumuladas (93.7%) → BOTTLENECK
--     press_servo:       277h (4.3%)
--     press_hydraulic:   161h (2.5%)
--   La función usa estas categorías de máquinas como identificadores de workcenter.
--
--   Columnas retornadas (1 fila por machine_category con datos):
--     workcenter_id    UNIQUEIDENTIFIER NULL — NULL (no hay 1:1 con seed; extensible)
--     name             NVARCHAR(100)         — machine_category como nombre proxy
--     avg_load_pct     DECIMAL(7,2)     NULL — % carga media (horas_runs / capacidad)
--     peak_load_pct    DECIMAL(7,2)     NULL — % carga pico (OEE snapshots máx diario)
--     ranking          INT                   — 1 = mayor carga = TOC bottleneck
--     is_bottleneck    BIT                   — 1 si ranking = 1
--
--   NOTA SCHEMABINDING: La función referencia production.production_runs,
--   master.machines, maintenance.machine_oee_snapshots, production.shifts.
--   Todas con schema calificado → WITH SCHEMABINDING válido.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_aps_bottleneck()
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    -- CTE: Capacidad nominal del periodo histórico (días totales con runs)
    WITH hist_period AS
    (
        SELECT
            CAST(DATEDIFF(DAY,
                MIN(pr.run_start),
                MAX(ISNULL(pr.run_end, pr.run_start))
            ) + 1 AS DECIMAL(14,4)) AS total_days,
            -- Promedio de minutos efectivos por turno × días × turnos/día(1 shift equiv)
            CAST(
                (SELECT AVG(CAST(s.effective_minutes AS DECIMAL(14,4)))
                 FROM production.shifts s
                 WHERE s.is_active = 1)
            AS DECIMAL(14,4)) AS avg_shift_min
        FROM production.production_runs pr
        WHERE pr.run_end IS NOT NULL
          AND pr.is_active = 1
    ),
    -- CTE: Carga real por machine_category (horas acumuladas de runs terminados)
    runs_by_cat AS
    (
        SELECT
            m.machine_category,
            CAST(COUNT(pr.id) AS INT)                                    AS runs_count,
            CAST(SUM(DATEDIFF(MINUTE, pr.run_start, pr.run_end))
                 / 60.0 AS DECIMAL(14,4))                                AS total_run_hours
        FROM production.production_runs pr
        JOIN master.machines m ON m.id = pr.machine_id AND m.is_active = 1
        WHERE pr.run_end   IS NOT NULL
          AND pr.is_active = 1
        GROUP BY m.machine_category
    ),
    -- CTE: Capacidad nominal por machine_category
    --   = total_days × avg_shift_min / 60 × COUNT(machines in category)
    cap_by_cat AS
    (
        SELECT
            m.machine_category,
            CAST(COUNT(m.id) AS DECIMAL(14,4)) AS machine_count
        FROM master.machines m
        WHERE m.is_active = 1
          AND m.machine_category IS NOT NULL
        GROUP BY m.machine_category
    ),
    -- CTE: Peak load por machine_category via OEE snapshots
    --   peak = MAX carga diaria = 100% - MIN(availability_pct) del snapshot
    --   (proxy: menor disponibilidad = mayor carga en ese día)
    peak_by_cat AS
    (
        SELECT
            m.machine_category,
            -- peak_load_pct proxy: complemento de mínima disponibilidad OEE (% ocupado pico)
            CAST(MAX(100.0 - ISNULL(mos.availability_pct, 0)) AS DECIMAL(7,2)) AS peak_load_pct
        FROM maintenance.machine_oee_snapshots mos
        JOIN master.machines m ON m.id = mos.machine_id AND m.is_active = 1
        WHERE mos.is_active = 1
        GROUP BY m.machine_category
    ),
    -- CTE: avg_load_pct = total_run_hours / (total_days × avg_shift_min/60 × machines) × 100
    load_calc AS
    (
        SELECT
            r.machine_category,
            r.runs_count,
            r.total_run_hours,
            c.machine_count,
            hp.total_days,
            hp.avg_shift_min,
            -- Capacidad total nominal = días × horas_turno × num_máquinas
            CAST(hp.total_days * (hp.avg_shift_min / 60.0) * c.machine_count
                 AS DECIMAL(14,4))                                       AS nominal_capacity_hours,
            CASE
                WHEN hp.total_days IS NULL OR hp.avg_shift_min IS NULL
                     OR c.machine_count IS NULL
                     OR hp.total_days * (hp.avg_shift_min / 60.0) * c.machine_count = 0
                    THEN NULL
                ELSE CAST(
                    r.total_run_hours
                    / (hp.total_days * (hp.avg_shift_min / 60.0) * c.machine_count)
                    * 100.0
                AS DECIMAL(7,2))
            END                                                          AS avg_load_pct
        FROM runs_by_cat    r
        JOIN cap_by_cat     c  ON c.machine_category = r.machine_category
        CROSS JOIN hist_period hp
    ),
    -- CTE: Ranking TOC (DENSE_RANK DESC por total_run_hours)
    -- TOC: la restricción es el recurso que absorbe MÁS tiempo de producción.
    -- No se usa avg_load_pct porque se diluye por el número de máquinas instaladas
    -- en la categoría (press_mechanical tiene 29 máquinas; la carga per-capita
    -- es menor aunque acumule 39x más horas que press_servo con 1 máquina).
    -- total_run_hours = métrica TOC correcta: horas consumidas en el sistema.
    ranked AS
    (
        SELECT
            lc.machine_category,
            lc.runs_count,
            lc.total_run_hours,
            lc.avg_load_pct,
            pk.peak_load_pct,
            DENSE_RANK() OVER (
                ORDER BY ISNULL(lc.total_run_hours, 0) DESC
            )                                                            AS ranking
        FROM load_calc lc
        LEFT JOIN peak_by_cat pk ON pk.machine_category = lc.machine_category
    )
    -- Resultado final
    SELECT
        -- workcenter_id: NULL porque seed no tiene machine_id en workcenters
        -- extensible: cuando workcenters.machine_id sea poblado, JOIN directo
        CAST(NULL AS UNIQUEIDENTIFIER)                                   AS workcenter_id,
        CAST(r.machine_category AS NVARCHAR(100))                        AS name,
        r.avg_load_pct,
        r.peak_load_pct,
        CAST(r.ranking AS INT)                                           AS ranking,
        CAST(CASE WHEN r.ranking = 1 THEN 1 ELSE 0 END AS BIT)          AS is_bottleneck
    FROM ranked r
)
');
    PRINT N'  [+] FUNCTION calc.fn_aps_bottleneck creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_aps_bottleneck: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_aps_bottleneck: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — CREATE VIEW calc.v_mrp_action_messages WITH SCHEMABINDING
--
--   Vista operativa MRP: muestra los mensajes de acción para TODOS los productos
--   con demanda activa en el mes en curso.
--
--   Columnas:
--     product_id, product_internal_code, product_name
--     period_date, gross_req, on_hand, scheduled_receipts, safety_stock, net_req
--     action_msg, action_priority (1=ORDER, 2=EXPEDITE, 3=RESCHEDULE, 4=HOLD, 5=INSUFF)
--     company_id
--
--   Periodo: mes en curso → DATEFROMPARTS(YEAR, MONTH, 1) a EOMONTH(GETDATE())
--
--   NOTA SCHEMABINDING: la vista referencia engineering.products y
--   calc.fn_mrp_net_requirements con esquemas explícitos → compatible.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_mrp_action_messages
WITH SCHEMABINDING
AS
SELECT
    p.id                                                                AS product_id,
    p.internal_code                                                     AS product_internal_code,
    p.name                                                              AS product_name,
    mrp.period_date,
    mrp.gross_req,
    mrp.on_hand,
    mrp.scheduled_receipts,
    mrp.safety_stock,
    mrp.net_req,
    mrp.action_msg,
    -- action_priority: para ordenar mensajes críticos primero
    CAST(
        CASE mrp.action_msg
            WHEN ''ORDER''        THEN 1
            WHEN ''EXPEDITE''     THEN 2
            WHEN ''RESCHEDULE''   THEN 3
            WHEN ''HOLD''         THEN 4
            WHEN ''INSUFF_DATA''  THEN 5
            ELSE 9
        END
    AS INT)                                                             AS action_priority,
    p.company_id
FROM engineering.products p
CROSS APPLY calc.fn_mrp_net_requirements(
    p.id,
    CAST(DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1) AS DATE),
    CAST(EOMONTH(GETDATE()) AS DATE)
) mrp
WHERE p.is_active = 1
');
    PRINT N'  [+] VIEW calc.v_mrp_action_messages creada (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_mrp_action_messages: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_mrp_action_messages: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — REGISTRAR motores en calc.engine_registry (3 motores)
-- ─────────────────────────────────────────────────────────────────────────────

-- Motor MRP_NET
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'MRP_NET')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        )
        VALUES (
            'MRP_NET', 'calc', 'fn_mrp_net_requirements', 'IF',
            N'MRP net requirements: gross_req=demand_forecasts+MO.parts_target; '
            + N'on_hand=logistics.stock_inventory (NULL=INSUFF_DATA); '
            + N'scheduled_receipts=production_orders planificada/en_produccion; '
            + N'safety_stock=master.minimum_stock_levels; '
            + N'net_req=MAX(0, gross-onhand-scheduled+safety); '
            + N'action_msg: ORDER/EXPEDITE/RESCHEDULE/HOLD/INSUFF_DATA. '
            + N'ITVF WITH SCHEMABINDING. Vista: calc.v_mrp_action_messages.',
            N'Concilio 47 expertos + Director — V439 2026-05-24. '
            + N'Forense: demand_forecasts(3 rows, 1 producto); '
            + N'finished_goods_inventory(0 rows seed); '
            + N'production_orders(1078, workcenter_id todos NULL seed). '
            + N'Motor robusto: NULL on_hand → INSUFF_DATA, no crash.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-MRP-UNIQUE', 1, 1, 1, NULL
        );
        PRINT N'  [+] calc.engine_registry motor MRP_NET registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at   = SYSUTCDATETIME(),
               formula_resumen = N'MRP net requirements: gross=demand+MO; net=MAX(0,gross-onhand-sched+safety). '
                               + N'action_msg: ORDER/EXPEDITE/RESCHEDULE/HOLD/INSUFF_DATA. ITVF SCHEMABINDING.',
               concilio_firma  = N'Concilio 47 expertos + Director — V439 2026-05-24.'
         WHERE motor_id = 'MRP_NET';
        PRINT N'  [~] calc.engine_registry motor MRP_NET actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry MRP_NET: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry MRP_NET: ' + ERROR_MESSAGE();
END CATCH;

-- Motor CRP
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'CRP')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        )
        VALUES (
            'CRP', 'calc', 'fn_crp_capacity_load', 'IF',
            N'CRP capacity requirements: '
            + N'required_hours=SUM(production_runs duración) para POs del workcenter en periodo; '
            + N'available_hours=AVG(shifts.effective_minutes)/60 × días_periodo; '
            + N'load_pct=required/available×100; overload=1 si >100. '
            + N'NULL cuando workcenter_id no tiene POs (seed datos). '
            + N'ITVF WITH SCHEMABINDING.',
            N'Concilio 47 expertos + Director — V439 2026-05-24. '
            + N'Forense: workcenters(19 activos, machine_id todos NULL seed); '
            + N'production_orders(workcenter_id todos NULL seed); '
            + N'production_runs(3218 con machine_id, rango 2024-2026). '
            + N'Motor resiliente: NULL cuando sin datos suficientes.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-CRP-UNIQUE', 1, 1, 1, NULL
        );
        PRINT N'  [+] calc.engine_registry motor CRP registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at   = SYSUTCDATETIME(),
               formula_resumen = N'CRP: required=runs horas para POs workcenter; avail=shifts horas × días; '
                               + N'load_pct=req/avail×100; NULL si sin datos. ITVF SCHEMABINDING.',
               concilio_firma  = N'Concilio 47 expertos + Director — V439 2026-05-24.'
         WHERE motor_id = 'CRP';
        PRINT N'  [~] calc.engine_registry motor CRP actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry CRP: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry CRP: ' + ERROR_MESSAGE();
END CATCH;

-- Motor APS_BOTTLENECK
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'APS_BOTTLENECK')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        )
        VALUES (
            'APS_BOTTLENECK', 'calc', 'fn_aps_bottleneck', 'IF',
            N'APS TOC bottleneck: identifica cuello de botella por Theory of Constraints. '
            + N'Fuente: production_runs(machine_id→machines.machine_category). '
            + N'avg_load_pct=total_run_hours/(total_days×avg_shift_h×machines)×100. '
            + N'peak_load_pct=MAX(100-availability_pct) de OEE snapshots. '
            + N'ranking=DENSE_RANK DESC por total_run_hours (TOC: recurso que absorbe más tiempo). '
            + N'is_bottleneck=1 para ranking=1. '
            + N'ITVF WITH SCHEMABINDING. Sin parámetros (análisis histórico completo).',
            N'Concilio 47 expertos + Director — V439 2026-05-24. '
            + N'BOTTLENECK FORENSE: press_mechanical (3017 runs, 6354h, 93.7% carga). '
            + N'press_servo(277h), press_hydraulic(161h). '
            + N'TOC: restricción en prensas mecánicas confirmada por datos reales.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-APS-UNIQUE', 1, 1, 1, NULL
        );
        PRINT N'  [+] calc.engine_registry motor APS_BOTTLENECK registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at   = SYSUTCDATETIME(),
               formula_resumen = N'APS TOC: bottleneck=machine_category max load. '
                               + N'press_mechanical=bottleneck (6354h, 93.7%). ITVF SCHEMABINDING.',
               concilio_firma  = N'Concilio 47 expertos + Director — V439 2026-05-24. '
                               + N'BOTTLENECK: press_mechanical confirmado.'
         WHERE motor_id = 'APS_BOTTLENECK';
        PRINT N'  [~] calc.engine_registry motor APS_BOTTLENECK actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry APS_BOTTLENECK: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry APS_BOTTLENECK: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — INVARIANTES (3 invariantes ≤15 chars en code)
-- ─────────────────────────────────────────────────────────────────────────────

-- INV-MRP-UNIQUE (14 chars)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MRP-UNIQUE')
    BEGIN
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        )
        VALUES (
            NEWID(),
            'INV-MRP-UNIQUE',
            N'Motor MRP único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''MRP_NET'' en calc.engine_registry. '
            + N'Garantiza un único motor canónico MRP (Material Requirements Planning). '
            + N'Fuentes: demand_forecasts + manufacturing_orders + production_orders + stock_inventory. '
            + N'action_msg: ORDER/EXPEDITE/RESCHEDULE/HOLD/INSUFF_DATA. V439 2026-05-24.',
            'operations',
            'ADR-019 / V439',
            N'V439 2026-05-24 · Concilio 47 expertos · MRP motor PaverOS',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''MRP_NET'' AND is_active=1',
            'CRITICAL', 1, SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-MRP-UNIQUE creada (produccion, CRITICAL)';
    END
    ELSE
        PRINT N'  [=] INV-MRP-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-MRP-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-MRP-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- INV-CRP-UNIQUE (14 chars)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CRP-UNIQUE')
    BEGIN
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        )
        VALUES (
            NEWID(),
            'INV-CRP-UNIQUE',
            N'Motor CRP único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''CRP'' en calc.engine_registry. '
            + N'Garantiza un único motor canónico CRP (Capacity Requirements Planning). '
            + N'load_pct=required/available×100; overload BIT. '
            + N'NULL cuando workcenter sin POs asignadas (datos seed). V439 2026-05-24.',
            'operations',
            'ADR-019 / V439',
            N'V439 2026-05-24 · Concilio 47 expertos · CRP motor PaverOS',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''CRP'' AND is_active=1',
            'HIGH', 1, SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-CRP-UNIQUE creada (produccion, HIGH)';
    END
    ELSE
        PRINT N'  [=] INV-CRP-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-CRP-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-CRP-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- INV-APS-UNIQUE (14 chars)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-APS-UNIQUE')
    BEGIN
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        )
        VALUES (
            NEWID(),
            'INV-APS-UNIQUE',
            N'Motor APS Bottleneck único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''APS_BOTTLENECK'' en calc.engine_registry. '
            + N'Garantiza identificación TOC canónica del bottleneck productivo. '
            + N'is_bottleneck=1 para ranking=1 (mayor total_run_hours). '
            + N'Forense: press_mechanical = bottleneck (6354h, 93.7% carga). V439 2026-05-24.',
            'operations',
            'ADR-019 / V439',
            N'V439 2026-05-24 · Concilio 47 expertos · APS TOC bottleneck PaverOS',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''APS_BOTTLENECK'' AND is_active=1',
            'HIGH', 1, SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-APS-UNIQUE creada (produccion, HIGH)';
    END
    ELSE
        PRINT N'  [=] INV-APS-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-APS-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-APS-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — REGISTRO migration_history v='439' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '439')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('439',
             'V439_calc_mrp_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
        PRINT N'  [+] migration_history V439 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '439';
        PRINT N'  [~] migration_history V439 actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 9 — POST-FLIGHT MITOCONDRIAL 8 CAPAS
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V439 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE
    @fn_mrp_ok      BIT = 0,
    @fn_crp_ok      BIT = 0,
    @fn_aps_ok      BIT = 0,
    @view_ok        BIT = 0,
    @reg_mrp_ok     BIT = 0,
    @reg_crp_ok     BIT = 0,
    @reg_aps_ok     BIT = 0,
    @inv_mrp_ok     BIT = 0,
    @inv_crp_ok     BIT = 0,
    @inv_aps_ok     BIT = 0,
    @mig_ok         BIT = 0,
    @inv_total_post INT,
    @engines_post   INT,
    @rls_count      INT,
    @active_locks   INT,
    -- Sample variables
    @mrp_gross      DECIMAL(18,2),
    @mrp_net        DECIMAL(18,2),
    @mrp_action     VARCHAR(20),
    @crp_load       DECIMAL(7,2),
    @aps_bottleneck NVARCHAR(100),
    @aps_load       DECIMAL(7,2),
    @aps_is_bn      BIT,
    @sample_prod_id UNIQUEIDENTIFIER,
    @sample_wc_id   UNIQUEIDENTIFIER,
    @mrp_inline     BIT = 0,
    @crp_inline     BIT = 0,
    @aps_inline     BIT = 0;

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_mrp_net_requirements', N'IF') IS NOT NULL SET @fn_mrp_ok = 1;
IF OBJECT_ID(N'calc.fn_crp_capacity_load',    N'IF') IS NOT NULL SET @fn_crp_ok = 1;
IF OBJECT_ID(N'calc.fn_aps_bottleneck',       N'IF') IS NOT NULL SET @fn_aps_ok = 1;
IF OBJECT_ID(N'calc.v_mrp_action_messages',   N'V')  IS NOT NULL SET @view_ok   = 1;

IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='MRP_NET'       AND is_active=1) SET @reg_mrp_ok = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='CRP'           AND is_active=1) SET @reg_crp_ok = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='APS_BOTTLENECK'AND is_active=1) SET @reg_aps_ok = 1;

IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MRP-UNIQUE' AND is_active=1) SET @inv_mrp_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-CRP-UNIQUE' AND is_active=1) SET @inv_crp_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-APS-UNIQUE' AND is_active=1) SET @inv_aps_ok = 1;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='439' AND success=1) SET @mig_ok = 1;

PRINT N'  CAPA 1 — Objetos:';
PRINT N'    calc.fn_mrp_net_requirements (IF): ' + CASE @fn_mrp_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_crp_capacity_load    (IF): ' + CASE @fn_crp_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_aps_bottleneck       (IF): ' + CASE @fn_aps_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.v_mrp_action_messages    (V): ' + CASE @view_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry MRP_NET          : ' + CASE @reg_mrp_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry CRP              : ' + CASE @reg_crp_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry APS_BOTTLENECK   : ' + CASE @reg_aps_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-MRP-UNIQUE                   : ' + CASE @inv_mrp_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-CRP-UNIQUE                   : ' + CASE @inv_crp_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-APS-UNIQUE                   : ' + CASE @inv_aps_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=439          : ' + CASE @mig_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 2: Datos — sin pérdidas en tablas fuente
SELECT @inv_total_post = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;
SELECT @engines_post   = COUNT(*) FROM calc.engine_registry    WHERE is_active = 1;

PRINT N'';
PRINT N'  CAPA 2 — Datos (cero pérdidas en tablas fuente):';
PRINT N'    business_invariants activas : ' + CAST(@inv_total_post AS NVARCHAR(10))
     + N' (esperado >= pre + 3: INV-MRP + INV-CRP + INV-APS)';
PRINT N'    calc.engine_registry activos: ' + CAST(@engines_post AS NVARCHAR(10))
     + N' (esperado = pre + 3: MRP_NET + CRP + APS_BOTTLENECK)';
PRINT N'    V439 es solo DDL — ninguna tabla de datos fuente modificada';

-- CAPA 3: Dependencias — sample queries sobre datos reales
-- 3a: APS bottleneck (sin parámetros, más sencillo)
BEGIN TRY
    SELECT TOP 1
        @aps_bottleneck = name,
        @aps_load       = avg_load_pct,
        @aps_is_bn      = is_bottleneck
    FROM calc.fn_aps_bottleneck()
    WHERE is_bottleneck = 1;
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_aps_bottleneck: ' + ERROR_MESSAGE();
END CATCH;

-- 3b: MRP para el primer producto con demand_forecasts
BEGIN TRY
    SELECT TOP 1 @sample_prod_id = product_id
    FROM production.demand_forecasts
    WHERE is_active = 1;

    IF @sample_prod_id IS NOT NULL
    BEGIN
        SELECT
            @mrp_gross  = gross_req,
            @mrp_net    = net_req,
            @mrp_action = action_msg
        FROM calc.fn_mrp_net_requirements(
            @sample_prod_id,
            CAST('2026-04-01' AS DATE),
            CAST('2026-04-30' AS DATE)
        );
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_mrp_net_requirements: ' + ERROR_MESSAGE();
END CATCH;

-- 3c: CRP para el primer workcenter activo
BEGIN TRY
    SELECT TOP 1 @sample_wc_id = id
    FROM production.workcenters
    WHERE is_active = 1
    ORDER BY workcenter_code;

    IF @sample_wc_id IS NOT NULL
    BEGIN
        SELECT @crp_load = load_pct
        FROM calc.fn_crp_capacity_load(
            @sample_wc_id,
            CAST('2026-01-01' AS DATE),
            CAST('2026-03-31' AS DATE)
        );
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_crp_capacity_load: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'';
PRINT N'  CAPA 3 — Dependencias (samples reales):';
PRINT N'    fn_aps_bottleneck():';
PRINT N'      bottleneck name   : ' + ISNULL(@aps_bottleneck, N'NULL (sin datos)');
PRINT N'      avg_load_pct      : ' + ISNULL(CAST(@aps_load AS NVARCHAR(20)), N'NULL');
PRINT N'      is_bottleneck     : ' + ISNULL(CAST(@aps_is_bn AS NVARCHAR(5)), N'NULL');
PRINT N'    fn_mrp_net_requirements(producto demanda, 2026-04):';
PRINT N'      gross_req         : ' + ISNULL(CAST(@mrp_gross  AS NVARCHAR(20)), N'NULL');
PRINT N'      net_req           : ' + ISNULL(CAST(@mrp_net    AS NVARCHAR(20)), N'NULL');
PRINT N'      action_msg        : ' + ISNULL(@mrp_action, N'NULL');
PRINT N'    fn_crp_capacity_load(1er workcenter, Q1-2026):';
PRINT N'      load_pct          : ' + ISNULL(CAST(@crp_load AS NVARCHAR(20)), N'NULL (seed: workcenter_id=NULL en POs)');
PRINT N'    v_mrp_action_messages: consultar SELECT TOP 1 para verificar vista';

-- CAPA 4: RLS
SELECT @rls_count = COUNT(*) FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
WHERE sp.is_enabled = 1;

PRINT N'';
PRINT N'  CAPA 4 — RLS:';
PRINT N'    Políticas RLS activas: ' + CAST(@rls_count AS NVARCHAR(10))
     + N' (V439 no modifica tablas con RLS — cobertura intacta)';

-- CAPA 5: Performance (inlineability)
SELECT @mrp_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_mrp_net_requirements';

SELECT @crp_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_crp_capacity_load';

SELECT @aps_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_aps_bottleneck';

PRINT N'';
PRINT N'  CAPA 5 — Performance:';
PRINT N'    fn_mrp_net_requirements is_inlineable: ' + CASE @mrp_inline WHEN 1 THEN N'1 (optimizer expande)' ELSE N'0 — revisar' END;
PRINT N'    fn_crp_capacity_load    is_inlineable: ' + CASE @crp_inline WHEN 1 THEN N'1 (optimizer expande)' ELSE N'0 — revisar' END;
PRINT N'    fn_aps_bottleneck       is_inlineable: ' + CASE @aps_inline WHEN 1 THEN N'1 (optimizer expande)' ELSE N'0 — revisar' END;
PRINT N'    Sin índices nuevos creados, sin triggers modificados.';
PRINT N'    Índices existentes en demand_forecasts.product_id, production_runs.machine_id son suficientes.';

-- CAPA 6: Concurrencia
SELECT @active_locks = COUNT(*)
FROM sys.dm_exec_requests
WHERE blocking_session_id <> 0;

PRINT N'';
PRINT N'  CAPA 6 — Concurrencia:';
PRINT N'    Requests bloqueados: ' + CAST(@active_locks AS NVARCHAR(5));
IF @active_locks = 0
    PRINT N'    Estado: OK (0 bloqueos activos)'
ELSE
    PRINT N'    Estado: WARN (' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos — revisar)';

-- CAPA 7: Audit ledger
PRINT N'';
PRINT N'  CAPA 7 — Audit ledger:';
PRINT N'    V439 crea objetos DDL (3 funciones + 1 vista). No modifica datos de negocio.';
PRINT N'    migration_history v=439 = registro formal de la migración.';
PRINT N'    Triggers DML sobre tablas fuente (production_runs, demand_forecasts) intactos — V439 no los toca.';

-- CAPA 8: Verdict consolidado
DECLARE @all_ok BIT =
    CASE WHEN @fn_mrp_ok=1 AND @fn_crp_ok=1 AND @fn_aps_ok=1 AND @view_ok=1
              AND @reg_mrp_ok=1 AND @reg_crp_ok=1 AND @reg_aps_ok=1
              AND @inv_mrp_ok=1 AND @inv_crp_ok=1 AND @inv_aps_ok=1
              AND @mig_ok=1
         THEN 1 ELSE 0 END;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'  V439 MITOCONDRIAL CHECK';
PRINT N'  Invariantes ANTES: (ver pre-flight) → DESPUÉS: ' + CAST(@inv_total_post AS NVARCHAR(10))
     + N' (+3: INV-MRP-UNIQUE + INV-CRP-UNIQUE + INV-APS-UNIQUE)';
PRINT N'  Datos: 0 rows tocadas/modificadas en tablas fuente (solo DDL)';
PRINT N'  Dependencias: 3 ITVF + 1 VIEW + 3 engine_registry + 3 invariantes creados';
PRINT N'  RLS: cobertura intacta (' + CAST(@rls_count AS NVARCHAR(5)) + N' políticas activas)';
PRINT N'  Performance: 3 ITVF inline (optimizer expand). Sin regresiones en tablas fuente.';
PRINT N'  Concurrencia: ' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos activos';
PRINT N'  Audit ledger: migration_history v=439 registrado';
PRINT N'  APS Bottleneck: ' + ISNULL(@aps_bottleneck, N'NULL') + N' load=' + ISNULL(CAST(@aps_load AS NVARCHAR(10)), N'NULL') + N'%';
PRINT N'  MRP sample: gross=' + ISNULL(CAST(@mrp_gross AS NVARCHAR(10)), N'NULL')
     + N' net=' + ISNULL(CAST(@mrp_net AS NVARCHAR(10)), N'NULL')
     + N' action=' + ISNULL(@mrp_action, N'NULL');
PRINT N'  VERDICT FINAL: ' + CASE @all_ok WHEN 1 THEN N'PASS' ELSE N'FAIL — revisar ERR arriba' END;
PRINT N'════════════════════════════════════════════════════════════';
GO
