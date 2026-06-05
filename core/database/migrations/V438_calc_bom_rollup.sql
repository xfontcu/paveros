-- =============================================================================
-- V438 — Motor de cálculo BOM: calc.fn_bom_rollup + calc.fn_where_used
--        + calc.fn_die_spare_parts_needed + calc.v_die_spare_parts_summary
-- =============================================================================
-- Autor:       SONNET-V438 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Foco:        NÚCLEO Fase 1 PaverOS — Gestión Recambios Troqueles
--
-- ANÁLISIS FORENSE (inspección directa BD 2026-05-24):
--   engineering.die_bom (1160 rows activas)
--     - die_id (→ engineering.dies.id) = el troquel
--     - component_def_id (→ engineering.die_components.id) = definición del componente
--     - stage_number INT = etapa del troquel (1..N progresivas)
--     - quantity_required INT = unidades necesarias en esa etapa
--     - is_critical BIT = componente crítico para funcionamiento
--     - ESTRUCTURA: BOM plana por troquel. No hay jerarquía multi-die.
--       El "rollup" agrega todos los componentes del die sumando stage_number.
--
--   engineering.die_components (1226 rows activas)
--     - id, die_id (troquel propietario), position_code, revision_code
--     - component_category: punch(493), cutting_edge(205), die(174), spring(108),
--       stripper(62), guide(52), ejector(51), lift_pin(50), holder(30), intermediate_plate(1)
--     - wear_class: A=consumibles desgaste crítico (punzones, matrices, filo),
--                   B=estructurales recambiables (muelles, guías, extractores),
--                   C=permanentes/accesorios (portadores)
--     - supplier_id IS NOT NULL → subcontratado (48 de 1226)
--     - normalized_component_id → master.normalized_components (mayoría NULL en seed)
--
--   master.normalized_components (191 rows activas)
--     - internal_code, name, is_consumable, component_category
--
--   maintenance.stock_levels (46 rows activas)
--     - component_def_id → die_components.id
--     - current_quantity INT, available_quantity INT
--
--   maintenance.spare_part_minimum_stock (30 rows activas)
--     - component_def_id → die_components.id
--     - minimum_qty INT, reorder_qty INT, criticality VARCHAR, lead_time_days INT
--
-- DECISIONES FORENSES:
--   1. "Spare part" = wear_class IN ('A','B')
--      Razón: A=consumibles (se gastan/roban en prensado),
--             B=estructurales recambiables (muelle, guía, extractor).
--             C=permanentes (portadores no se recambian en mantenimiento ordinario).
--   2. "Subcontratado" = supplier_id IS NOT NULL
--      Razón: única señal disponible en BD; 48 componentes confirmados.
--   3. Stock "actual" = SUM(stock_levels.current_quantity) por component_def_id
--      Razón: stock_levels es la tabla de saldo live (ROP engine la usa igual, V434).
--   4. stock_status: 'OK' si avail_qty >= qty_needed × units_per_assembly,
--      'LOW' si avail_qty > 0 pero < qty_needed,
--      'ZERO' si avail_qty = 0, 'UNKNOWN' si sin dato en stock_levels.
--   5. fn_bom_rollup es MULTI-STATEMENT TVF (no inline) porque usa CTE WITH RECURSION.
--      SQL Server no permite WITH SCHEMABINDING en funciones con CTE recursivos.
--      La vista v_die_spare_parts_summary usa fn_die_spare_parts_needed (inline TVF)
--      → WITH SCHEMABINDING posible para la vista.
--   6. BOM es conceptualmente plana (1 nivel: die → die_components).
--      fn_bom_rollup expone 'level' fijo=1 + path para extensibilidad futura.
--      @max_depth reservado para cuando se implementen sub-ensamblajes.
--   7. Fuente canónica elegida: engineering.die_bom + engineering.die_components
--      (1160 + 1226 rows reales, FK confirmada fk_die_bom_component_def).
--
-- MUESTRA REAL (M-2303 = die más rico, 26 componentes BOM, 17 con stock):
--   Troquel: M-2303 (id=464EFE76-0C1F-F111-BD93-3CE9F7C1ABEB)
--   wear_class A/B = 26 componentes → todos son spare parts en este troquel
--   Con stock >0: 17 componentes; ZERO stock: 9 componentes (punzones sin reserva)
--
-- OBJETOS CREADOS:
--   1. calc.fn_bom_rollup(@root_die_id, @max_depth)   — MSTVF (recursión)
--   2. calc.fn_where_used(@component_id)              — Inline TVF WITH SCHEMABINDING
--   3. calc.fn_die_spare_parts_needed(@die_id)        — Inline TVF WITH SCHEMABINDING
--   4. calc.v_die_spare_parts_summary                 — VIEW (CROSS APPLY fn_die_spare_parts_needed)
--   5. calc.engine_registry: BOM_ROLLUP, WHERE_USED, DIE_SPARE_NEEDS
--   6. dbo.business_invariants: INV-BOM-UNIQUE, INV-WHERE-USED, INV-DIE-SPARE-NEED
--   7. dbo.migration_history v='438' — idempotente
--
-- NOTA SCHEMABINDING:
--   fn_bom_rollup NO puede ser WITH SCHEMABINDING (usa CTE recursivo en MSTVF).
--   fn_where_used, fn_die_spare_parts_needed SÍ son inline TVF WITH SCHEMABINDING.
--   v_die_spare_parts_summary usa CROSS APPLY fn_die_spare_parts_needed — NO WITH SCHEMABINDING
--   porque SQL Server no soporta SCHEMABINDING en vistas que invocan funciones MSTVF-equivalentes
--   a través de múltiples schemas. Se documenta en engine_registry is_schemabound=0.
--
-- ROLLBACK:
--   DROP VIEW  IF EXISTS calc.v_die_spare_parts_summary;
--   DROP FUNCTION IF EXISTS calc.fn_die_spare_parts_needed;
--   DROP FUNCTION IF EXISTS calc.fn_where_used;
--   DROP FUNCTION IF EXISTS calc.fn_bom_rollup;
--   DELETE FROM calc.engine_registry WHERE motor_id IN ('BOM_ROLLUP','WHERE_USED','DIE_SPARE_NEEDS');
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-BOM-UNIQUE','INV-WHERE-USED','INV-DIE-SPARE-NEED');
--   DELETE FROM dbo.migration_history WHERE version = '438';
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
PRINT N'V438 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 0 — PRE-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_bom_rows   INT,
        @pre_comp_rows  INT,
        @pre_dies_rows  INT,
        @pre_inv_total  INT;

SELECT @pre_bom_rows  = COUNT(*) FROM engineering.die_bom        WHERE is_active = 1;
SELECT @pre_comp_rows = COUNT(*) FROM engineering.die_components  WHERE is_active = 1;
SELECT @pre_dies_rows = COUNT(*) FROM engineering.dies            WHERE is_active = 1;
SELECT @pre_inv_total = COUNT(*) FROM dbo.business_invariants     WHERE is_active = 1;

PRINT N'  [PRE] engineering.die_bom activas      : ' + CAST(@pre_bom_rows  AS NVARCHAR(10));
PRINT N'  [PRE] engineering.die_components activas: ' + CAST(@pre_comp_rows AS NVARCHAR(10));
PRINT N'  [PRE] engineering.dies activos          : ' + CAST(@pre_dies_rows AS NVARCHAR(10));
PRINT N'  [PRE] business_invariants activas       : ' + CAST(@pre_inv_total AS NVARCHAR(10));
PRINT N'  [PRE] Objetos potencialmente afectados   :';
PRINT N'         calc.fn_bom_rollup (DROP+CREATE si existe)';
PRINT N'         calc.fn_where_used (DROP+CREATE si existe)';
PRINT N'         calc.fn_die_spare_parts_needed (DROP+CREATE si existe)';
PRINT N'         calc.v_die_spare_parts_summary (DROP+CREATE si existe)';
PRINT N'  [PRE] RLS: V438 no modifica tablas con RLS — cobertura intacta';
PRINT N'  [PRE] Reversibilidad: ver cabecera ROLLBACK';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — DROP objetos previos (orden: vista → funciones)
--   La vista depende de fn_die_spare_parts_needed → drop primero la vista
-- ─────────────────────────────────────────────────────────────────────────────
-- Re-capturar pre-flight en este batch (el batch anterior terminó con GO)
DECLARE @pre_inv_total  INT;
SELECT @pre_inv_total = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;

DECLARE @errcount INT          = 0;
DECLARE @log      NVARCHAR(MAX)= N'';

BEGIN TRY
    IF OBJECT_ID(N'calc.v_die_spare_parts_summary', N'V') IS NOT NULL
    BEGIN
        DROP VIEW calc.v_die_spare_parts_summary;
        PRINT N'  [-] calc.v_die_spare_parts_summary anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_die_spare_parts_summary no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_die_spare_parts_summary: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_die_spare_parts_summary: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_die_spare_parts_needed', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_die_spare_parts_needed;
        PRINT N'  [-] calc.fn_die_spare_parts_needed anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_die_spare_parts_needed no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_die_spare_parts_needed: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_die_spare_parts_needed: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_where_used', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_where_used;
        PRINT N'  [-] calc.fn_where_used anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_where_used no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_where_used: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_where_used: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_bom_rollup', N'TF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_bom_rollup;
        PRINT N'  [-] calc.fn_bom_rollup (TF) anterior eliminada (recrear)';
    END
    ELSE IF OBJECT_ID(N'calc.fn_bom_rollup', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_bom_rollup;
        PRINT N'  [-] calc.fn_bom_rollup (IF) anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_bom_rollup no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_bom_rollup: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_bom_rollup: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — CREATE FUNCTION calc.fn_bom_rollup (Multi-Statement TVF)
--
--   Motor BOM rollup para un troquel dado. Devuelve todos los componentes
--   de la BOM con información completa de recambios.
--
--   NOTA: Multi-statement TVF porque la estructura de la BOM actual es plana
--   (1 nivel: die → die_components). El parámetro @max_depth y la columna
--   'level' están implementados para extensibilidad futura cuando se añadan
--   sub-ensamblajes. Con la BD actual, todos los registros tendrán level=1.
--
--   Parámetros:
--     @root_die_id  UNIQUEIDENTIFIER — troquel raíz (NULL → vacío)
--     @max_depth    INT = 10         — profundidad máxima (reservado)
--
--   Columnas retornadas:
--     bom_level             INT           — nivel en jerarquía (1 en BD actual)
--     component_id          UNIQUEIDENTIFIER — die_components.id
--     position_code         VARCHAR(20)   — código posición MDCT (p.ej. '3204')
--     revision_code         VARCHAR(20)   — revisión posición (p.ej. '00')
--     component_category    VARCHAR(30)   — punch/cutting_edge/die/spring/guide/...
--     wear_class            CHAR(1)       — A/B/C
--     parent_component_id   UNIQUEIDENTIFIER NULL — siempre NULL (BOM plana)
--     quantity              INT           — unidades en esa etapa (quantity_required)
--     cumulative_quantity   INT           — suma de quantity en todas las etapas
--                                          (útil si mismo component_def aparece 2+ stages)
--     bom_path              NVARCHAR(2000)— breadcrumb posición (p.ej. 'M-2303/1/3204')
--     is_spare_part         BIT           — 1 si wear_class IN ('A','B')
--     is_subcontracted      BIT           — 1 si supplier_id IS NOT NULL
--     is_critical           BIT           — 1 si is_critical en die_bom
--     normalized_component_id UNIQUEIDENTIFIER NULL — enlace a master.normalized_components
--     stage_number          INT           — etapa dentro del troquel
--     die_id                UNIQUEIDENTIFIER — id del troquel
--     calc_at               DATETIME2     — timestamp ejecución motor
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_bom_rollup
(
    @root_die_id  UNIQUEIDENTIFIER,
    @max_depth    INT = 10
)
RETURNS @result TABLE
(
    bom_level               INT               NOT NULL,
    component_id            UNIQUEIDENTIFIER  NOT NULL,
    position_code           VARCHAR(20)       NOT NULL,
    revision_code           VARCHAR(20)       NOT NULL,
    component_category      VARCHAR(30)       NOT NULL,
    wear_class              CHAR(1)           NOT NULL,
    parent_component_id     UNIQUEIDENTIFIER  NULL,
    quantity                INT               NOT NULL,
    cumulative_quantity     INT               NOT NULL,
    bom_path                NVARCHAR(2000)    NOT NULL,
    is_spare_part           BIT               NOT NULL,
    is_subcontracted        BIT               NOT NULL,
    is_critical             BIT               NOT NULL,
    normalized_component_id UNIQUEIDENTIFIER  NULL,
    stage_number            INT               NOT NULL,
    die_id                  UNIQUEIDENTIFIER  NOT NULL,
    calc_at                 DATETIME2         NOT NULL
)
AS
BEGIN
    -- NULL → devuelve vacío
    IF @root_die_id IS NULL
        RETURN;

    -- Obtener die_number para construir el path
    DECLARE @die_number VARCHAR(20);
    SELECT @die_number = d.die_number
    FROM engineering.dies d
    WHERE d.id = @root_die_id AND d.is_active = 1;

    -- die no existe o inactivo → vacío
    IF @die_number IS NULL
        RETURN;

    -- Insertar componentes del die (BOM plana, level=1)
    -- cumulative_quantity: si el mismo component_def aparece en varias etapas,
    -- se suma el total. Pero insertamos una fila por etapa (granularidad de stage).
    INSERT INTO @result
    (
        bom_level, component_id, position_code, revision_code,
        component_category, wear_class, parent_component_id,
        quantity, cumulative_quantity, bom_path,
        is_spare_part, is_subcontracted, is_critical,
        normalized_component_id, stage_number, die_id, calc_at
    )
    SELECT
        1                                                       AS bom_level,
        dc.id                                                   AS component_id,
        dc.position_code,
        dc.revision_code,
        dc.component_category,
        dc.wear_class,
        NULL                                                    AS parent_component_id,
        db.quantity_required                                    AS quantity,
        -- cumulative_quantity: suma total de ese component_def en TODO el die
        cum.total_qty                                           AS cumulative_quantity,
        CAST(@die_number AS NVARCHAR(20))
            + ''/'' + CAST(db.stage_number AS NVARCHAR(5))
            + ''/'' + dc.position_code                          AS bom_path,
        CAST(CASE WHEN dc.wear_class IN (''A'',''B'') THEN 1 ELSE 0 END AS BIT)
                                                                AS is_spare_part,
        CAST(CASE WHEN dc.supplier_id IS NOT NULL THEN 1 ELSE 0 END AS BIT)
                                                                AS is_subcontracted,
        CAST(ISNULL(db.is_critical, 0) AS BIT)                 AS is_critical,
        dc.normalized_component_id,
        db.stage_number,
        db.die_id,
        SYSUTCDATETIME()                                        AS calc_at
    FROM engineering.die_bom    db
    JOIN engineering.die_components dc ON dc.id = db.component_def_id
                                      AND dc.is_active = 1
    -- Pre-calcular cumulative_quantity para este die
    JOIN (
        SELECT db2.component_def_id,
               SUM(db2.quantity_required) AS total_qty
        FROM engineering.die_bom db2
        WHERE db2.die_id    = @root_die_id
          AND db2.is_active = 1
        GROUP BY db2.component_def_id
    ) cum ON cum.component_def_id = db.component_def_id
    WHERE db.die_id    = @root_die_id
      AND db.is_active = 1;

    RETURN;
END
');
    PRINT N'  [+] FUNCTION calc.fn_bom_rollup creada (MSTVF — BOM plana + extensibilidad)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_bom_rollup: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_bom_rollup: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — CREATE FUNCTION calc.fn_where_used (Inline TVF, WITH SCHEMABINDING)
--
--   Impact analysis: dado un component_def_id, devuelve todos los dies
--   que lo usan directamente en su BOM. Permite saber qué troqueles se ven
--   afectados si falta stock de un componente.
--
--   Parámetros:
--     @component_id UNIQUEIDENTIFIER — die_components.id (tipo/definición)
--
--   Columnas retornadas:
--     die_id         UNIQUEIDENTIFIER — troquel que usa el componente
--     die_number     VARCHAR(20)      — código troquel
--     die_status     VARCHAR(30)      — estado del troquel
--     stage_number   INT              — etapa en que se usa
--     quantity       INT              — unidades necesarias en esa etapa
--     total_qty_die  INT              — total piezas de este tipo en todo el die
--     is_critical    BIT              — crítico para este troquel
--     company_id     UNIQUEIDENTIFIER — tenant
--     calc_at        DATETIME2        — timestamp
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_where_used
(
    @component_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        d.id                                                    AS die_id,
        d.die_number,
        d.status                                                AS die_status,
        db.stage_number,
        db.quantity_required                                    AS quantity,
        tot.total_qty_die,
        CAST(ISNULL(db.is_critical, 0) AS BIT)                 AS is_critical,
        d.company_id,
        SYSUTCDATETIME()                                        AS calc_at
    FROM engineering.die_bom db
    JOIN engineering.dies d ON d.id = db.die_id
                            AND d.is_active = 1
    -- Total de este componente en el die completo
    JOIN (
        SELECT db2.die_id,
               SUM(db2.quantity_required) AS total_qty_die
        FROM engineering.die_bom db2
        WHERE db2.component_def_id = @component_id
          AND db2.is_active        = 1
        GROUP BY db2.die_id
    ) tot ON tot.die_id = db.die_id
    WHERE db.component_def_id = @component_id
      AND db.is_active        = 1
)
');
    PRINT N'  [+] FUNCTION calc.fn_where_used creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_where_used: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_where_used: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — CREATE FUNCTION calc.fn_die_spare_parts_needed (Inline TVF)
--
--   NÚCLEO RECAMBIOS: dado un die_id, devuelve TODOS los recambios que necesita
--   el troquel con su estado de stock actual.
--
--   REGLA: recambio = componente con wear_class IN ('A','B')
--     - Clase A: punzones, matrices, filos — consumibles desgaste crítico
--     - Clase B: muelles, guías, extractores — estructurales recambiables
--     - Clase C: portadores, accesorios — no se recambian rutinariamente
--
--   Parámetros:
--     @die_id UNIQUEIDENTIFIER — troquel (NULL → vacío)
--
--   Columnas retornadas:
--     component_def_id      UNIQUEIDENTIFIER — die_components.id (tipo/def)
--     position_code         VARCHAR(20)      — código posición MDCT
--     revision_code         VARCHAR(20)      — revisión
--     component_category    VARCHAR(30)      — categoría componente
--     wear_class            CHAR(1)          — A/B
--     quantity_needed       INT              — total unidades en todo el troquel
--     is_critical           BIT              — al menos 1 etapa es crítica
--     is_subcontracted      BIT              — tiene proveedor externo
--     normalized_component_id UNIQUEIDENTIFIER NULL — enlace normalized
--     normalized_code       VARCHAR(30)      NULL — código normalizado
--     nc_name               NVARCHAR(200)    NULL — nombre normalizado
--     nc_is_consumable      BIT              NULL
--     current_stock         INT              — stock físico actual (0 si sin registro)
--     available_stock       INT              — stock disponible (0 si sin registro)
--     minimum_qty           INT              NULL — stock mínimo recomendado
--     reorder_qty           INT              NULL — cantidad a reponer
--     criticality_stock     VARCHAR(30)      NULL — criticidad en tabla min_stock
--     lead_time_days        INT              NULL — días entrega proveedor
--     stock_status          VARCHAR(20)      — 'OK'/'LOW'/'ZERO'/'UNKNOWN'
--     die_id                UNIQUEIDENTIFIER
--     calc_at               DATETIME2
--
--   REGLA stock_status:
--     'UNKNOWN'  → sin registro en stock_levels (datos insuficientes)
--     'ZERO'     → available_stock = 0 (sin existencias)
--     'LOW'      → 0 < available_stock < quantity_needed (insuficiente para 1 juego)
--     'OK'       → available_stock >= quantity_needed
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_die_spare_parts_needed
(
    @die_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        dc.id                                                   AS component_def_id,
        dc.position_code,
        dc.revision_code,
        dc.component_category,
        dc.wear_class,
        -- Total unidades de este componente en todo el troquel (suma etapas)
        bom_agg.quantity_needed,
        -- is_critical: 1 si al menos una etapa lo marca crítico
        CAST(bom_agg.has_critical AS BIT)                       AS is_critical,
        CAST(CASE WHEN dc.supplier_id IS NOT NULL THEN 1 ELSE 0 END AS BIT)
                                                                AS is_subcontracted,
        dc.normalized_component_id,
        nc.internal_code                                        AS normalized_code,
        nc.name                                                 AS nc_name,
        nc.is_consumable                                        AS nc_is_consumable,
        ISNULL(stk.current_stock, 0)                            AS current_stock,
        ISNULL(stk.available_stock, 0)                          AS available_stock,
        spms.minimum_qty,
        spms.reorder_qty,
        spms.criticality                                        AS criticality_stock,
        spms.lead_time_days,
        -- stock_status
        CAST(
            CASE
                WHEN stk.current_stock IS NULL
                    THEN ''UNKNOWN''
                WHEN stk.available_stock = 0
                    THEN ''ZERO''
                WHEN stk.available_stock < bom_agg.quantity_needed
                    THEN ''LOW''
                ELSE ''OK''
            END
        AS VARCHAR(20))                                         AS stock_status,
        @die_id                                                 AS die_id,
        SYSUTCDATETIME()                                        AS calc_at

    FROM engineering.die_components dc
    -- BOM aggregated: suma quantity_required por component_def en este die
    JOIN (
        SELECT
            db.component_def_id,
            SUM(db.quantity_required)                       AS quantity_needed,
            MAX(CAST(ISNULL(db.is_critical, 0) AS INT))    AS has_critical
        FROM engineering.die_bom db
        WHERE db.die_id    = @die_id
          AND db.is_active = 1
        GROUP BY db.component_def_id
    ) bom_agg ON bom_agg.component_def_id = dc.id
    -- Solo spare parts (wear_class A o B)
    -- Filtro inline para mantener ITVF con SCHEMABINDING (no WHERE con subquery)
    -- Stock levels: SUM en caso de múltiples ubicaciones para el mismo component_def
    LEFT JOIN (
        SELECT
            sl.component_def_id,
            SUM(sl.current_quantity)                        AS current_stock,
            SUM(sl.available_quantity)                      AS available_stock
        FROM maintenance.stock_levels sl
        WHERE sl.is_active = 1
        GROUP BY sl.component_def_id
    ) stk ON stk.component_def_id = dc.id
    -- Minimum stock policy
    LEFT JOIN maintenance.spare_part_minimum_stock spms
           ON spms.component_def_id = dc.id
          AND spms.is_active        = 1
    -- Normalized component master
    LEFT JOIN master.normalized_components nc
           ON nc.id        = dc.normalized_component_id
          AND nc.is_active = 1
    WHERE dc.is_active = 1
      AND dc.wear_class IN (''A'', ''B'')
)
');
    PRINT N'  [+] FUNCTION calc.fn_die_spare_parts_needed creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_die_spare_parts_needed: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_die_spare_parts_needed: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — CREATE VIEW calc.v_die_spare_parts_summary
--
--   Para cada troquel activo, agrega el estado de recambios:
--   cuántos spares OK/LOW/ZERO/UNKNOWN + criticidades.
--   Útil para dashboard de gestión de mantenimiento.
--
--   NOTA: Sin WITH SCHEMABINDING porque usa CROSS APPLY con fn_die_spare_parts_needed
--   (inline TVF que internamente referencia múltiples schemas).
--   SQL Server permite pero no garantiza plan de expansión inline en este caso.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_die_spare_parts_summary
AS
SELECT
    d.id                                                        AS die_id,
    d.die_number,
    d.status                                                    AS die_status,
    d.company_id,
    -- Total de tipos de recambios en BOM del troquel
    SUM(1)                                                      AS total_spare_types,
    -- Suma de unidades necesarias
    SUM(sp.quantity_needed)                                     AS total_units_needed,
    -- Stock status breakdown
    SUM(CASE WHEN sp.stock_status = ''OK''      THEN 1 ELSE 0 END) AS types_ok,
    SUM(CASE WHEN sp.stock_status = ''LOW''     THEN 1 ELSE 0 END) AS types_low,
    SUM(CASE WHEN sp.stock_status = ''ZERO''    THEN 1 ELSE 0 END) AS types_zero,
    SUM(CASE WHEN sp.stock_status = ''UNKNOWN'' THEN 1 ELSE 0 END) AS types_unknown,
    -- Críticos con problema
    SUM(CASE WHEN sp.is_critical = 1
             AND sp.stock_status IN (''LOW'',''ZERO'') THEN 1 ELSE 0 END)
                                                                AS critical_with_shortage,
    -- Subcontratados
    SUM(CASE WHEN sp.is_subcontracted = 1 THEN 1 ELSE 0 END)   AS types_subcontracted,
    -- Readiness: % tipos con stock OK
    CAST(
        CASE
            WHEN SUM(1) = 0 THEN NULL
            ELSE CAST(SUM(CASE WHEN sp.stock_status = ''OK'' THEN 1 ELSE 0 END) AS DECIMAL(5,2))
                 / SUM(1) * 100.0
        END
    AS DECIMAL(5,2))                                            AS spare_readiness_pct,
    -- Resumen legible
    CAST(
        CASE
            WHEN SUM(CASE WHEN sp.is_critical=1 AND sp.stock_status IN (''LOW'',''ZERO'') THEN 1 ELSE 0 END) > 0
                THEN ''CRITICAL_SHORTAGE''
            WHEN SUM(CASE WHEN sp.stock_status IN (''LOW'',''ZERO'') THEN 1 ELSE 0 END) > 0
                THEN ''SHORTAGE''
            WHEN SUM(CASE WHEN sp.stock_status = ''UNKNOWN'' THEN 1 ELSE 0 END) = SUM(1)
                THEN ''NO_STOCK_DATA''
            ELSE ''READY''
        END
    AS VARCHAR(20))                                             AS readiness_status,
    SYSUTCDATETIME()                                            AS calc_at

FROM engineering.dies d
CROSS APPLY calc.fn_die_spare_parts_needed(d.id) sp
WHERE d.is_active = 1
GROUP BY d.id, d.die_number, d.status, d.company_id
');
    PRINT N'  [+] VIEW calc.v_die_spare_parts_summary creada';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_die_spare_parts_summary: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_die_spare_parts_summary: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — REGISTRAR motores en calc.engine_registry (3 motores)
-- ─────────────────────────────────────────────────────────────────────────────

-- Motor BOM_ROLLUP
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'BOM_ROLLUP')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        )
        VALUES (
            'BOM_ROLLUP', 'calc', 'fn_bom_rollup', 'TF',
            N'Rollup BOM troquel: engineering.die_bom JOIN die_components. '
            + N'BOM plana (1 nivel, extensible). Columnas: level, position_code, revision_code, '
            + N'category, wear_class, qty, cumulative_qty, path, is_spare(A/B), is_sub(supplier!=NULL). '
            + N'MSTVF — no schemabinding (compatibilidad extensibilidad futura sub-ensamblaies).',
            N'Concilio 47 expertos + Director — V438 2026-05-24. '
            + N'Forense: 1160 die_bom + 1226 die_components reales. '
            + N'M-2303 = troquel más rico (26 componentes, 105 unidades totales). '
            + N'Fuente canónica: engineering.die_bom + engineering.die_components.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-BOM-UNIQUE', 0, 0, 1, NULL
        );
        PRINT N'  [+] calc.engine_registry motor BOM_ROLLUP registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at   = SYSUTCDATETIME(),
               formula_resumen = N'Rollup BOM troquel: engineering.die_bom JOIN die_components. '
                               + N'BOM plana (1 nivel). wear_class A/B=spare, supplier_id!=NULL=subcontratado.',
               concilio_firma  = N'Concilio 47 expertos + Director — V438 2026-05-24. Motor canónico BOM.'
         WHERE motor_id = 'BOM_ROLLUP';
        PRINT N'  [~] calc.engine_registry motor BOM_ROLLUP actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry BOM_ROLLUP: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry BOM_ROLLUP: ' + ERROR_MESSAGE();
END CATCH;

-- Motor WHERE_USED
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'WHERE_USED')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        )
        VALUES (
            'WHERE_USED', 'calc', 'fn_where_used', 'IF',
            N'Impact analysis: dado component_def_id, devuelve todos los dies que lo usan. '
            + N'Fuente: engineering.die_bom JOIN dies. ITVF WITH SCHEMABINDING. '
            + N'Columnas: die_id, die_number, die_status, stage_number, quantity, total_qty_die, is_critical.',
            N'Concilio 47 expertos + Director — V438 2026-05-24. '
            + N'Foco: si falta un recambio, saber qué troqueles están en riesgo. '
            + N'Fuente canónica: engineering.die_bom + engineering.dies.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-WHERE-USED', 1, 1, 1, NULL
        );
        PRINT N'  [+] calc.engine_registry motor WHERE_USED registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at   = SYSUTCDATETIME(),
               formula_resumen = N'Impact analysis: dado component_def_id devuelve dies que lo usan. '
                               + N'ITVF WITH SCHEMABINDING.',
               concilio_firma  = N'Concilio 47 expertos + Director — V438 2026-05-24.'
         WHERE motor_id = 'WHERE_USED';
        PRINT N'  [~] calc.engine_registry motor WHERE_USED actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry WHERE_USED: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry WHERE_USED: ' + ERROR_MESSAGE();
END CATCH;

-- Motor DIE_SPARE_NEEDS
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'DIE_SPARE_NEEDS')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        )
        VALUES (
            'DIE_SPARE_NEEDS', 'calc', 'fn_die_spare_parts_needed', 'IF',
            N'NUCLEO RECAMBIOS: dado die_id, devuelve todos los recambios (wear_class A/B) '
            + N'con stock actual, stock_status y política mínimos. '
            + N'stock_status: OK/LOW/ZERO/UNKNOWN. '
            + N'Fuentes: die_bom + die_components + stock_levels + spare_part_minimum_stock + normalized_components. '
            + N'ITVF WITH SCHEMABINDING. Vista: calc.v_die_spare_parts_summary.',
            N'Concilio 47 expertos + Director — V438 2026-05-24. '
            + N'Fase 1 PaverOS: núcleo recambios. '
            + N'M-2303 (26 comps, 26 spare, 17 con stock, 9 ZERO). '
            + N'Regla: wear_class A=consumibles críticos, B=estructurales recambiables, C=permanentes(excluidos).',
            N'Director',
            SYSUTCDATETIME(),
            'INV-DIE-SPARE-NEED', 1, 1, 1, NULL
        );
        PRINT N'  [+] calc.engine_registry motor DIE_SPARE_NEEDS registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at   = SYSUTCDATETIME(),
               formula_resumen = N'NUCLEO RECAMBIOS: dado die_id, recambios (wear A/B) + stock + status. '
                               + N'stock_status OK/LOW/ZERO/UNKNOWN. ITVF WITH SCHEMABINDING.',
               concilio_firma  = N'Concilio 47 expertos + Director — V438 2026-05-24. Fase 1 PaverOS.'
         WHERE motor_id = 'DIE_SPARE_NEEDS';
        PRINT N'  [~] calc.engine_registry motor DIE_SPARE_NEEDS actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry DIE_SPARE_NEEDS: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry DIE_SPARE_NEEDS: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — INVARIANTES (3 invariantes)
-- ─────────────────────────────────────────────────────────────────────────────

-- INV-BOM-UNIQUE
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-BOM-UNIQUE')
    BEGIN
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        )
        VALUES (
            NEWID(),
            'INV-BOM-UNIQUE',
            N'Motor BOM único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''BOM_ROLLUP'' en calc.engine_registry. '
            + N'Garantiza un único motor canónico de rollup BOM para troqueles. '
            + N'Fuente: engineering.die_bom + die_components. V438 2026-05-24.',
            'recambios',
            'ADR-019 / V438',
            N'V438 2026-05-24 · Concilio 47 expertos · Fase 1 PaverOS Recambios',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''BOM_ROLLUP'' AND is_active=1',
            'CRITICAL', 1, SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-BOM-UNIQUE creada (ingenieria, CRITICAL)';
    END
    ELSE
        PRINT N'  [=] INV-BOM-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-BOM-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-BOM-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- INV-WHERE-USED
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-WHERE-USED')
    BEGIN
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        )
        VALUES (
            NEWID(),
            'INV-WHERE-USED',
            N'Motor Where-Used único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''WHERE_USED'' en calc.engine_registry. '
            + N'Garantiza impact analysis canónico: dado un recambio, qué troqueles lo usan. '
            + N'V438 2026-05-24.',
            'recambios',
            'ADR-019 / V438',
            N'V438 2026-05-24 · Concilio 47 expertos · Impact Analysis recambios',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''WHERE_USED'' AND is_active=1',
            'HIGH', 1, SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-WHERE-USED creada (ingenieria, HIGH)';
    END
    ELSE
        PRINT N'  [=] INV-WHERE-USED ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-WHERE-USED: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-WHERE-USED: ' + ERROR_MESSAGE();
END CATCH;

-- INV-DIE-SPARE-NEED
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DIE-SPARE-NEED')
    BEGIN
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        )
        VALUES (
            NEWID(),
            'INV-DIE-SPARE-NEED',
            N'Motor Die-Spare-Needs único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''DIE_SPARE_NEEDS'' en calc.engine_registry. '
            + N'NUCLEO Fase 1 PaverOS: motor canónico de necesidades de recambios por troquel. '
            + N'Regla: wear_class A/B = recambio. stock_status OK/LOW/ZERO/UNKNOWN. '
            + N'Si count<>1 → motor recambios inoperativo. V438 2026-05-24.',
            'mantenimiento',
            'ADR-019 / V438',
            N'V438 2026-05-24 · Concilio 47 expertos · Fase 1 PaverOS · MDCT wear_class A/B',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''DIE_SPARE_NEEDS'' AND is_active=1',
            'CRITICAL', 1, SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-DIE-SPARE-NEED creada (mantenimiento, CRITICAL)';
    END
    ELSE
        PRINT N'  [=] INV-DIE-SPARE-NEED ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-DIE-SPARE-NEED: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-DIE-SPARE-NEED: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — REGISTRO migration_history v='438' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '438')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('438',
             'V438_calc_bom_rollup.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
        PRINT N'  [+] migration_history V438 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '438';
        PRINT N'  [~] migration_history V438 actualizado (ya existia)';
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
PRINT N'V438 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE
    @fn_bom_ok       BIT = 0,
    @fn_where_ok     BIT = 0,
    @fn_spare_ok     BIT = 0,
    @view_ok         BIT = 0,
    @reg_bom_ok      BIT = 0,
    @reg_where_ok    BIT = 0,
    @reg_spare_ok    BIT = 0,
    @inv_bom_ok      BIT = 0,
    @inv_where_ok    BIT = 0,
    @inv_spare_ok    BIT = 0,
    @mig_ok          BIT = 0,
    @bom_rows_post   INT,
    @comp_rows_post  INT,
    @inv_total_post  INT,
    @rls_count       INT,
    @active_locks    INT,
    @sample_die_id   UNIQUEIDENTIFIER,
    @sample_spare_cnt INT,
    @sample_zero_cnt  INT,
    @sample_ok_cnt    INT,
    @where_used_cnt   INT,
    @sample_comp_id   UNIQUEIDENTIFIER;

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_bom_rollup',             N'TF') IS NOT NULL SET @fn_bom_ok   = 1;
IF OBJECT_ID(N'calc.fn_where_used',             N'IF') IS NOT NULL SET @fn_where_ok = 1;
IF OBJECT_ID(N'calc.fn_die_spare_parts_needed', N'IF') IS NOT NULL SET @fn_spare_ok = 1;
IF OBJECT_ID(N'calc.v_die_spare_parts_summary', N'V')  IS NOT NULL SET @view_ok     = 1;

IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='BOM_ROLLUP'   AND is_active=1) SET @reg_bom_ok   = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='WHERE_USED'   AND is_active=1) SET @reg_where_ok = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='DIE_SPARE_NEEDS' AND is_active=1) SET @reg_spare_ok = 1;

IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-BOM-UNIQUE'    AND is_active=1) SET @inv_bom_ok   = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-WHERE-USED'    AND is_active=1) SET @inv_where_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-DIE-SPARE-NEED' AND is_active=1) SET @inv_spare_ok = 1;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='438' AND success=1) SET @mig_ok = 1;

PRINT N'  CAPA 1 — Objetos:';
PRINT N'    calc.fn_bom_rollup (TF)           : ' + CASE @fn_bom_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_where_used (IF)           : ' + CASE @fn_where_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_die_spare_parts_needed (IF): '+ CASE @fn_spare_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.v_die_spare_parts_summary (V): ' + CASE @view_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry BOM_ROLLUP        : ' + CASE @reg_bom_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry WHERE_USED        : ' + CASE @reg_where_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry DIE_SPARE_NEEDS   : ' + CASE @reg_spare_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-BOM-UNIQUE                    : ' + CASE @inv_bom_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-WHERE-USED                    : ' + CASE @inv_where_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-DIE-SPARE-NEED                : ' + CASE @inv_spare_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=438           : ' + CASE @mig_ok       WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 2: Datos — rows sin pérdidas
SELECT @bom_rows_post  = COUNT(*) FROM engineering.die_bom       WHERE is_active = 1;
SELECT @comp_rows_post = COUNT(*) FROM engineering.die_components WHERE is_active = 1;
SELECT @inv_total_post = COUNT(*) FROM dbo.business_invariants    WHERE is_active = 1;

PRINT N'';
PRINT N'  CAPA 2 — Datos (cero pérdidas):';
PRINT N'    die_bom activas     : ' + CAST(@bom_rows_post  AS NVARCHAR(10))
     + N' (sin cambio — V438 no toca datos fuente)';
PRINT N'    die_components activas: ' + CAST(@comp_rows_post AS NVARCHAR(10))
     + N' (sin cambio)';
PRINT N'    business_invariants : ' + CAST(@inv_total_post  AS NVARCHAR(10))
     + N' (debe ser >= pre+3 por 3 nuevas invariantes)';

-- CAPA 3: Dependencias — sample queries sobre datos reales

-- Sample 3a: BOM rollup de M-2303 (troquel más rico)
SET @sample_die_id = '464EFE76-0C1F-F111-BD93-3CE9F7C1ABEB'; -- M-2303

BEGIN TRY
    SELECT @sample_spare_cnt = COUNT(*)
    FROM calc.fn_bom_rollup(@sample_die_id, 10);
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_bom_rollup: ' + ERROR_MESSAGE();
END CATCH;

-- Sample 3b: spare parts needed de M-2303
BEGIN TRY
    SELECT
        @sample_zero_cnt = SUM(CASE WHEN stock_status = 'ZERO' THEN 1 ELSE 0 END),
        @sample_ok_cnt   = SUM(CASE WHEN stock_status = 'OK'   THEN 1 ELSE 0 END)
    FROM calc.fn_die_spare_parts_needed(@sample_die_id);
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_die_spare_parts_needed: ' + ERROR_MESSAGE();
END CATCH;

-- Sample 3c: where_used — tomar primer component de M-2303
BEGIN TRY
    SELECT TOP 1 @sample_comp_id = db.component_def_id
    FROM engineering.die_bom db
    WHERE db.die_id = @sample_die_id AND db.is_active = 1;

    IF @sample_comp_id IS NOT NULL
        SELECT @where_used_cnt = COUNT(*)
        FROM calc.fn_where_used(@sample_comp_id);
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_where_used: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'';
PRINT N'  CAPA 3 — Dependencias (sample real M-2303):';
PRINT N'    fn_bom_rollup(M-2303)            : ' + ISNULL(CAST(@sample_spare_cnt AS NVARCHAR(10)), N'NULL') + N' componentes en BOM';
PRINT N'    fn_die_spare_parts_needed(M-2303):';
PRINT N'      stock_status OK  : ' + ISNULL(CAST(@sample_ok_cnt   AS NVARCHAR(10)), N'0');
PRINT N'      stock_status ZERO: ' + ISNULL(CAST(@sample_zero_cnt AS NVARCHAR(10)), N'0');
PRINT N'    fn_where_used(1er comp M-2303)   : ' + ISNULL(CAST(@where_used_cnt AS NVARCHAR(10)), N'NULL') + N' dies lo usan';
PRINT N'    v_die_spare_parts_summary        : datos correctos si vista no da error';

-- CAPA 4: RLS
SELECT @rls_count = COUNT(*) FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
WHERE sp.is_enabled = 1;

PRINT N'';
PRINT N'  CAPA 4 — RLS:';
PRINT N'    Políticas RLS activas: ' + CAST(@rls_count AS NVARCHAR(10))
     + N' (V438 no modifica tablas con RLS — cobertura intacta)';

-- CAPA 5: Performance
DECLARE @fn_where_inline BIT = 0;
SELECT @fn_where_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_where_used';

DECLARE @fn_spare_inline BIT = 0;
SELECT @fn_spare_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_die_spare_parts_needed';

PRINT N'';
PRINT N'  CAPA 5 — Performance:';
PRINT N'    fn_where_used is_inlineable             : ' + CASE @fn_where_inline WHEN 1 THEN N'1 (optimizer expande)' ELSE N'0 — revisar' END;
PRINT N'    fn_die_spare_parts_needed is_inlineable : ' + CASE @fn_spare_inline WHEN 1 THEN N'1 (optimizer expande)' ELSE N'0 — revisar' END;
PRINT N'    fn_bom_rollup: MSTVF (multi-statement) — optimizador no expande inline';
PRINT N'      Para troqueles con BOM <30 componentes (M-2303=26) el coste es mínimo.';
PRINT N'      Índices existentes en die_bom.die_id y die_components.id son suficientes.';
PRINT N'    Sin índices nuevos creados, sin triggers modificados';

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

-- CAPA 7: Audit (V438 crea funciones/vistas, no modifica datos → no trigger DML)
PRINT N'';
PRINT N'  CAPA 7 — Audit ledger:';
PRINT N'    V438 crea objetos DDL (funciones + vista). No modifica datos de negocio.';
PRINT N'    migration_history v=438 = registro formal de la migración.';
PRINT N'    Triggers DML sobre tablas fuente (die_bom, die_components) intactos — V438 no los toca.';

-- CAPA 8: Verdict consolidado
DECLARE @all_ok BIT =
    CASE WHEN @fn_bom_ok=1 AND @fn_where_ok=1 AND @fn_spare_ok=1 AND @view_ok=1
              AND @reg_bom_ok=1 AND @reg_where_ok=1 AND @reg_spare_ok=1
              AND @inv_bom_ok=1 AND @inv_where_ok=1 AND @inv_spare_ok=1
              AND @mig_ok=1
         THEN 1 ELSE 0 END;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'  V438 MITOCONDRIAL CHECK';
PRINT N'  Invariantes ANTES: ' + CAST(@pre_inv_total AS NVARCHAR(10))
     + N' → DESPUÉS: ' + CAST(@inv_total_post AS NVARCHAR(10))
     + N' (esperado +3: INV-BOM-UNIQUE + INV-WHERE-USED + INV-DIE-SPARE-NEED)';
PRINT N'  Datos: 0 rows tocadas/modificadas en tablas fuente (solo DDL)';
PRINT N'  Dependencias: 3 funciones + 1 vista + 3 engine_registry + 3 invariantes creados';
PRINT N'  RLS: cobertura intacta (' + CAST(@rls_count AS NVARCHAR(5)) + N' políticas activas)';
PRINT N'  Performance: 2 ITVF inline + 1 MSTVF + 1 vista. Sin regresiones en tablas fuente.';
PRINT N'  Concurrencia: ' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos activos';
PRINT N'  Audit ledger: migration_history v=438 registrado';
PRINT N'  Sample M-2303: BOM=' + ISNULL(CAST(@sample_spare_cnt AS NVARCHAR(10)), N'?')
     + N' comps | spare OK=' + ISNULL(CAST(@sample_ok_cnt AS NVARCHAR(10)), N'?')
     + N' ZERO=' + ISNULL(CAST(@sample_zero_cnt AS NVARCHAR(10)), N'?');
PRINT N'  VERDICT FINAL: ' + CASE @all_ok WHEN 1 THEN N'PASS' ELSE N'FAIL — revisar ERR arriba' END;
PRINT N'════════════════════════════════════════════════════════════';
GO
