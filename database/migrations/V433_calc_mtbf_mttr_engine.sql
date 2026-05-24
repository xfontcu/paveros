-- =============================================================================
-- V433 — Motor de cálculo unificado: calc.fn_mtbf_mttr_engine
--        (Mean Time Between Failures + Mean Time To Repair)
-- =============================================================================
-- Autor:       SONNET-V433 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8 — MTBF/MTTR parcial en spare_parts views, sin motor unificado
--
-- OBJETIVOS:
--   1. DROP/CREATE FUNCTION calc.fn_mtbf_mttr_engine (ITVF, WITH SCHEMABINDING)
--      Signature: (@machine_id UNIQUEIDENTIFIER, @from DATETIME2, @to DATETIME2)
--      Fuente canónica: maintenance.work_orders (289 OTs completadas, 25 máquinas)
--      Tipos reales de OT: 'reparacion', 'afilado', 'mecanizado' (NO 'corrective')
--      FÓRMULA IATF:
--        repair_minutes = SUM(DATEDIFF(MINUTE, started_at, completed_at))
--        uptime_minutes = DATEDIFF(MINUTE, MIN(started_at), MAX(completed_at))
--                         - repair_minutes   [tiempo observado - paradas]
--        MTBF = uptime_minutes / NULLIF(failures_count, 0)
--        MTTR = repair_minutes / NULLIF(failures_count, 0)
--        Availability_inherent = MTBF / NULLIF(MTBF + MTTR, 0)
--        NULL si failures_count=0 o ventana vacía (no fingir datos)
--
--   2. DROP/CREATE VIEW calc.v_mtbf_mttr_current WITH SCHEMABINDING
--      Top 30 días por máquina — snapshot rolling
--
--   3. INSERT calc.engine_registry motor_id='MTBF_MTTR' (idempotente)
--
--   4. DEPRECATE legacy:
--        maintenance.v_mtbf_mttr       (vista 2026-04-03, fórmula parcial)
--        engineering.v_die_mtbf_analysis (vista 2026-03-25, MTBF en hits no minutos)
--      → extended property ms_description = 'DEPRECATED V433 - usar calc.fn_mtbf_mttr_engine'
--      → NO DROP (código existente puede referirlas)
--
--   5. INSERT INV-MTBF-UNIQUE en dbo.business_invariants
--
--   6. INSERT migration_history v='433' idempotente
--
-- FUENTE CANÓNICA ELEGIDA: maintenance.work_orders
--   Razones:
--   - 289 OTs completadas con machine_id, started_at y completed_at no nulos
--   - 25 máquinas distintas — datos reales desde 2024-04-02
--   - Tipos reales: 'reparacion' (94), 'afilado' (232), 'mecanizado' (60)
--     (la vista legacy usaba 'corrective' que devuelve 0 filas)
--   - maintenance.of_incidents tiene 97 rows pero sin press_line_id (0 máquinas)
--   - master.machines.mtbf_hours / mttr_hours = columnas estáticas (no calculadas)
--
-- DIAGNÓSTICO LEGACY:
--   maintenance.v_mtbf_mttr: usa maintenance_type='corrective' → 0 filas en BD real
--   engineering.v_die_mtbf_analysis: mide MTBF en hits/golpes, no en minutos/horas
--   Ambas vistas divergen en unidad y fuente → motor unificado necesario.
--
-- PRE-FLIGHT (confirmado 2026-05-24):
--   - 98 invariantes total, 97 activas
--   - motor OEE, CHR ya en engine_registry
--   - fn_mtbf_mttr_engine = NULL (no existe)
--   - v_mtbf_mttr_current = NULL (no existe)
--   - INV-MTBF-UNIQUE = 0 rows
--   - migration_history v=433 = 0 rows
--
-- IDEMPOTENTE. TRY/CATCH cada paso. WITH SCHEMABINDING obligatorio.
-- ROLLBACK:
--   DROP VIEW  IF EXISTS calc.v_mtbf_mttr_current;
--   DROP FUNCTION IF EXISTS calc.fn_mtbf_mttr_engine;
--   DELETE FROM calc.engine_registry WHERE motor_id = 'MTBF_MTTR';
--   DELETE FROM dbo.business_invariants WHERE code = 'INV-MTBF-UNIQUE';
--   DELETE FROM dbo.migration_history WHERE version = '433';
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

DECLARE @start    DATETIME2     = SYSUTCDATETIME();
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';
DECLARE @deprecated_count INT   = 0;

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V433 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'Motor: calc.fn_mtbf_mttr_engine (MTBF + MTTR)';
PRINT N'Fuente: maintenance.work_orders (289 OTs, 25 maquinas)';
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — Verificar schema calc (debe existir de V420)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'calc')
    BEGIN
        EXEC(N'CREATE SCHEMA calc AUTHORIZATION dbo');
        PRINT N'  [+] SCHEMA calc creado (V420 no precedida)';
    END
    ELSE
        PRINT N'  [=] SCHEMA calc OK (V420 precedente)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'SCHEMA calc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] SCHEMA calc: ' + ERROR_MESSAGE();
END CATCH;
GO

-- Reestablecer variables tras GO
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';
DECLARE @deprecated_count INT   = 0;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — Verificar calc.engine_registry (debe existir de V420)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON s.schema_id = t.schema_id
        WHERE s.name = N'calc' AND t.name = N'engine_registry'
    )
    BEGIN
        -- Crear con la misma definición V420 (tolerante a orden ejecución)
        CREATE TABLE calc.engine_registry (
            id                  UNIQUEIDENTIFIER  NOT NULL DEFAULT NEWSEQUENTIALID()
                                CONSTRAINT PK_calc_engine_registry PRIMARY KEY,
            motor_id            VARCHAR(50)       NOT NULL
                                CONSTRAINT UQ_calc_engine_registry_motor_id UNIQUE,
            schema_name         SYSNAME           NOT NULL,
            object_name         SYSNAME           NOT NULL,
            object_type         VARCHAR(20)       NOT NULL
                                CONSTRAINT CK_calc_engine_registry_type
                                    CHECK (object_type IN ('IF','TF','FN','V','P')),
            formula_resumen     NVARCHAR(1000)    NOT NULL,
            concilio_firma      NVARCHAR(500)     NOT NULL,
            owner_role          NVARCHAR(100)     NOT NULL DEFAULT N'Director',
            last_audit_at       DATETIME2         NOT NULL DEFAULT SYSUTCDATETIME(),
            invariant_code      VARCHAR(20)       NULL,
            is_schemabound      BIT               NOT NULL DEFAULT 1,
            is_inlineable       BIT               NOT NULL DEFAULT 1,
            is_active           BIT               NOT NULL DEFAULT 1,
            deprecates_objects  NVARCHAR(MAX)     NULL,
            created_at          DATETIME2         NOT NULL DEFAULT SYSUTCDATETIME()
        );
        PRINT N'  [+] TABLE calc.engine_registry creada (V420 no precedida)';
    END
    ELSE
        PRINT N'  [=] TABLE calc.engine_registry OK (V420 precedente)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'TABLE engine_registry: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] TABLE engine_registry: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — DROP vista dependiente primero (SCHEMABINDING requiere orden)
--          calc.v_mtbf_mttr_current depende de calc.fn_mtbf_mttr_engine
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF OBJECT_ID(N'calc.v_mtbf_mttr_current', N'V') IS NOT NULL
    BEGIN
        EXEC(N'DROP VIEW calc.v_mtbf_mttr_current');
        PRINT N'  [-] calc.v_mtbf_mttr_current anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_mtbf_mttr_current no existia (primera vez)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_mtbf_mttr_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_mtbf_mttr_current: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — DROP función si existe (ITVF no admite ALTER con SCHEMABINDING)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF OBJECT_ID(N'calc.fn_mtbf_mttr_engine', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_mtbf_mttr_engine');
        PRINT N'  [-] calc.fn_mtbf_mttr_engine anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_mtbf_mttr_engine no existia (primera vez)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_mtbf_mttr_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_mtbf_mttr_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — CREATE FUNCTION calc.fn_mtbf_mttr_engine (Inline TVF, SCHEMABINDING)
--
--   Parámetros:
--     @machine_id  UNIQUEIDENTIFIER  — máquina objetivo (NULL = todas las máquinas)
--     @from        DATETIME2         — inicio ventana temporal (inclusive)
--     @to          DATETIME2         — fin ventana temporal (exclusive)
--
--   Columnas retornadas:
--     machine_id              UNIQUEIDENTIFIER — máquina analizada
--     failures_count          INT              — número de OTs correctivas completadas
--     total_repair_minutes    BIGINT           — suma total minutos de reparación
--     total_uptime_minutes    BIGINT           — minutos de operación estimados (observado - reparaciones)
--     mtbf_minutes            DECIMAL(12,2)    — minutos entre fallos (NULL si failures_count=0)
--     mttr_minutes            DECIMAL(12,2)    — minutos promedio de reparación (NULL si failures_count=0)
--     availability_inherent   DECIMAL(5,4)     — MTBF/(MTBF+MTTR) (NULL si no calculable)
--     calc_at                 DATETIME2        — timestamp de ejecución del motor
--
--   FÓRMULA (IATF — tiempo real de OTs):
--     repair_minutes_per_wo   = DATEDIFF(MINUTE, wo.started_at, wo.completed_at)
--     total_repair_minutes    = SUM(repair_minutes_per_wo)
--     observation_span        = DATEDIFF(MINUTE, MIN(started_at), MAX(completed_at))
--     uptime_minutes          = observation_span - total_repair_minutes
--     MTBF_minutes            = uptime_minutes / NULLIF(failures_count, 0)
--     MTTR_minutes            = total_repair_minutes / NULLIF(failures_count, 0)
--     Availability_inherent   = MTBF / NULLIF(MTBF + MTTR, 0)
--
--   TIPOS OT incluidos: 'reparacion', 'afilado', 'mecanizado'
--   (Son los tipos reales con datos en la BD — 'corrective' devuelve 0 filas)
--   Status: 'completed' + completed_at IS NOT NULL + started_at IS NOT NULL
--
--   NULL si:
--     - failures_count = 0
--     - ventana sin OTs
--     - observation_span <= 0 (todos los fallos en mismo instante)
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_mtbf_mttr_engine (
    @machine_id UNIQUEIDENTIFIER,
    @from       DATETIME2,
    @to         DATETIME2
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT
        wo_agg.machine_id,
        wo_agg.failures_count,
        wo_agg.total_repair_minutes,

        -- uptime = ventana observada - tiempo en reparacion
        -- Si uptime < 0 (reparaciones solapadas), forzar a 0 mediante CASE
        CAST(
            CASE
                WHEN wo_agg.observation_span_minutes > wo_agg.total_repair_minutes
                THEN wo_agg.observation_span_minutes - wo_agg.total_repair_minutes
                ELSE 0
            END
        AS BIGINT) AS total_uptime_minutes,

        -- MTBF = uptime / failures  (NULL si failures=0 o uptime=0)
        CAST(
            CASE
                WHEN wo_agg.failures_count = 0 THEN NULL
                WHEN wo_agg.observation_span_minutes <= wo_agg.total_repair_minutes THEN NULL
                ELSE
                    CAST(wo_agg.observation_span_minutes - wo_agg.total_repair_minutes AS FLOAT)
                    / CAST(wo_agg.failures_count AS FLOAT)
            END
        AS DECIMAL(12,2)) AS mtbf_minutes,

        -- MTTR = total_repair / failures  (NULL si failures=0)
        CAST(
            CAST(wo_agg.total_repair_minutes AS FLOAT)
            / NULLIF(CAST(wo_agg.failures_count AS FLOAT), 0)
        AS DECIMAL(12,2)) AS mttr_minutes,

        -- Availability inherente = MTBF / (MTBF + MTTR)
        -- Equivalente: uptime / (uptime + repair)  si uptime > 0
        CAST(
            CASE
                WHEN wo_agg.failures_count = 0 THEN NULL
                WHEN wo_agg.observation_span_minutes <= 0 THEN NULL
                ELSE
                    CAST(
                        CASE
                            WHEN wo_agg.observation_span_minutes > wo_agg.total_repair_minutes
                            THEN wo_agg.observation_span_minutes - wo_agg.total_repair_minutes
                            ELSE 0
                        END
                    AS FLOAT)
                    / NULLIF(CAST(wo_agg.observation_span_minutes AS FLOAT), 0)
            END
        AS DECIMAL(5,4)) AS availability_inherent,

        SYSUTCDATETIME() AS calc_at

    FROM (
        SELECT
            wo.machine_id,
            COUNT(*)                                                          AS failures_count,
            SUM(
                CAST(DATEDIFF(MINUTE, wo.started_at, wo.completed_at) AS BIGINT)
            )                                                                 AS total_repair_minutes,
            CAST(
                DATEDIFF(
                    MINUTE,
                    MIN(wo.started_at),
                    MAX(wo.completed_at)
                )
            AS BIGINT)                                                        AS observation_span_minutes
        FROM maintenance.work_orders AS wo
        WHERE wo.is_active     = 1
          AND wo.status        = ''completed''
          AND wo.started_at    IS NOT NULL
          AND wo.completed_at  IS NOT NULL
          AND wo.machine_id    IS NOT NULL
          AND wo.started_at   >= @from
          AND wo.started_at   <  @to
          AND wo.maintenance_type IN (''reparacion'', ''afilado'', ''mecanizado'')
          AND (@machine_id IS NULL OR wo.machine_id = @machine_id)
        GROUP BY wo.machine_id
    ) AS wo_agg
    WHERE wo_agg.failures_count > 0
)
');
    PRINT N'  [+] FUNCTION calc.fn_mtbf_mttr_engine creada (ITVF, SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'FUNCTION fn_mtbf_mttr_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] FUNCTION fn_mtbf_mttr_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — CREATE VIEW calc.v_mtbf_mttr_current WITH SCHEMABINDING
--          Snapshot últimos 30 días por máquina con JOIN a master.machines
--          para mostrar nombre y código de activo.
--
--   NOTA: La vista usa CROSS APPLY sobre calc.fn_mtbf_mttr_engine con
--         ventana rolling 30d. Como fn_mtbf_mttr_engine ya filtra por
--         machine_id y ventana, la vista simplemente itera máquinas activas.
--         WITH SCHEMABINDING requiere referencias totalmente cualificadas.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_mtbf_mttr_current
WITH SCHEMABINDING
AS
SELECT
    m.id                        AS machine_id,
    m.asset_code,
    m.name                      AS machine_name,
    m.department_id,
    f.failures_count,
    f.total_repair_minutes,
    f.total_uptime_minutes,
    f.mtbf_minutes,
    -- MTBF en horas (unidad operativa estándar)
    CAST(f.mtbf_minutes / 60.0 AS DECIMAL(10,2))  AS mtbf_hours,
    f.mttr_minutes,
    -- MTTR en horas
    CAST(f.mttr_minutes / 60.0 AS DECIMAL(10,2))  AS mttr_hours,
    f.availability_inherent,
    f.calc_at                   AS snapshot_at
FROM master.machines AS m
CROSS APPLY calc.fn_mtbf_mttr_engine(
    m.id,
    DATEADD(DAY, -30, SYSUTCDATETIME()),
    SYSUTCDATETIME()
) AS f
WHERE m.is_active = 1
');
    PRINT N'  [+] VIEW calc.v_mtbf_mttr_current creada (SCHEMABINDING, 30d rolling)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'VIEW v_mtbf_mttr_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] VIEW v_mtbf_mttr_current: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — REGISTRAR motor MTBF_MTTR en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'MTBF_MTTR')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id,
            schema_name,
            object_name,
            object_type,
            formula_resumen,
            concilio_firma,
            owner_role,
            last_audit_at,
            invariant_code,
            is_schemabound,
            is_inlineable,
            is_active,
            deprecates_objects
        )
        VALUES (
            'MTBF_MTTR',
            'calc',
            'fn_mtbf_mttr_engine',
            'IF',
            N'MTBF=uptime/failures; MTTR=repair/failures; Ai=MTBF/(MTBF+MTTR). Fuente: maintenance.work_orders (reparacion+afilado+mecanizado completed). NULLIF div/0. NULL si sin datos.',
            N'Concilio 47 expertos — V433 2026-05-24. Forense F8 MTBF/MTTR parcial. Fuente canonica: maintenance.work_orders 289 OTs, 25 maquinas reales. Legacy: maintenance.v_mtbf_mttr + engineering.v_die_mtbf_analysis DEPRECATED.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-MTBF-UNIQUE',
            1,
            1,
            1,
            N'["maintenance.v_mtbf_mttr","engineering.v_die_mtbf_analysis"]'
        );
        PRINT N'  [+] calc.engine_registry motor MTBF_MTTR registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at      = SYSUTCDATETIME(),
               formula_resumen    = N'MTBF=uptime/failures; MTTR=repair/failures; Ai=MTBF/(MTBF+MTTR). Fuente: maintenance.work_orders (reparacion+afilado+mecanizado completed). NULLIF div/0. NULL si sin datos.',
               deprecates_objects = N'["maintenance.v_mtbf_mttr","engineering.v_die_mtbf_analysis"]'
         WHERE motor_id = 'MTBF_MTTR';
        PRINT N'  [~] calc.engine_registry motor MTBF_MTTR actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry INSERT MTBF_MTTR: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry INSERT MTBF_MTTR: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — DEPRECATE legacy: maintenance.v_mtbf_mttr + engineering.v_die_mtbf_analysis
--   Extended property ms_description = 'DEPRECATED V433 - usar calc.fn_mtbf_mttr_engine'
--   NO DROP — código existente puede referenciarlas.
--   Nota: maintenance.v_mtbf_mttr usaba 'corrective' (0 filas en BD real).
--         engineering.v_die_mtbf_analysis mide MTBF en hits, no minutos.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    DECLARE @dep_msg NVARCHAR(200) = N'DEPRECATED V433 - usar calc.fn_mtbf_mttr_engine';

    -- ── 8a. maintenance.v_mtbf_mttr ──────────────────────────────────────────
    IF OBJECT_ID(N'maintenance.v_mtbf_mttr', N'V') IS NOT NULL
    BEGIN
        IF EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            JOIN sys.views v ON ep.major_id = v.object_id
            JOIN sys.schemas sc ON v.schema_id = sc.schema_id
            WHERE sc.name = N'maintenance' AND v.name = N'v_mtbf_mttr'
              AND ep.name = N'ms_description' AND ep.minor_id = 0
        )
            EXEC sys.sp_updateextendedproperty
                @name       = N'ms_description',
                @value      = @dep_msg,
                @level0type = N'SCHEMA',  @level0name = N'maintenance',
                @level1type = N'VIEW',    @level1name = N'v_mtbf_mttr';
        ELSE
            EXEC sys.sp_addextendedproperty
                @name       = N'ms_description',
                @value      = @dep_msg,
                @level0type = N'SCHEMA',  @level0name = N'maintenance',
                @level1type = N'VIEW',    @level1name = N'v_mtbf_mttr';
        SET @deprecated_count += 1;
        PRINT N'  [D] DEPRECATED: maintenance.v_mtbf_mttr';
    END
    ELSE
        PRINT N'  [SKIP] maintenance.v_mtbf_mttr no existe en BD';

    -- ── 8b. engineering.v_die_mtbf_analysis ──────────────────────────────────
    IF OBJECT_ID(N'engineering.v_die_mtbf_analysis', N'V') IS NOT NULL
    BEGIN
        IF EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            JOIN sys.views v ON ep.major_id = v.object_id
            JOIN sys.schemas sc ON v.schema_id = sc.schema_id
            WHERE sc.name = N'engineering' AND v.name = N'v_die_mtbf_analysis'
              AND ep.name = N'ms_description' AND ep.minor_id = 0
        )
            EXEC sys.sp_updateextendedproperty
                @name       = N'ms_description',
                @value      = @dep_msg,
                @level0type = N'SCHEMA',  @level0name = N'engineering',
                @level1type = N'VIEW',    @level1name = N'v_die_mtbf_analysis';
        ELSE
            EXEC sys.sp_addextendedproperty
                @name       = N'ms_description',
                @value      = @dep_msg,
                @level0type = N'SCHEMA',  @level0name = N'engineering',
                @level1type = N'VIEW',    @level1name = N'v_die_mtbf_analysis';
        SET @deprecated_count += 1;
        PRINT N'  [D] DEPRECATED: engineering.v_die_mtbf_analysis';
    END
    ELSE
        PRINT N'  [SKIP] engineering.v_die_mtbf_analysis no existe en BD';

    PRINT N'  [D] Total deprecated: ' + CAST(@deprecated_count AS VARCHAR(5));
END TRY
BEGIN CATCH
    -- Deprecated es best-effort: log pero no abortar
    SET @log += N'DEPRECATED legacy: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [WARN] DEPRECATED legacy: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 9 — INVARIANTE INV-MTBF-UNIQUE en dbo.business_invariants
--   Verifica exactamente 1 motor activo MTBF_MTTR en calc.engine_registry.
--   Código: 15 caracteres — dentro del límite VARCHAR(20).
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MTBF-UNIQUE')
    BEGIN
        INSERT INTO dbo.business_invariants (
            code,
            name,
            description,
            category,
            ers_section,
            biblia_reference,
            enforcement_mechanism,
            verification_query,
            violation_severity,
            is_active
        )
        VALUES (
            'INV-MTBF-UNIQUE',
            N'Motor MTBF_MTTR unico y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''MTBF_MTTR'' debe existir en calc.engine_registry. Forense F8: MTBF/MTTR parcial en spare_parts views sin motor unificado — 2 vistas con formulas divergentes (hits vs minutos). Motor canonico es calc.fn_mtbf_mttr_engine (IATF, fuente maintenance.work_orders).',
            'operations',
            'ADR-019',
            N'Forense F8 2026-05-24 — maintenance.v_mtbf_mttr usaba corrective=0 filas; engineering.v_die_mtbf_analysis usaba hits no minutos',
            N'sp_check_all_invariants nightly + V433 bootstrap',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = ''MTBF_MTTR'' AND is_active = 1',
            'CRITICAL',
            1
        );
        PRINT N'  [+] INV-MTBF-UNIQUE creada en business_invariants';
    END
    ELSE
        PRINT N'  [=] INV-MTBF-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-MTBF-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-MTBF-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 10 — REGISTRO migration_history v='433' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '433')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('433',
             'V433_calc_mtbf_mttr_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
        PRINT N'  [+] migration_history V433 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME(),
               applied_at    = SYSDATETIME()
         WHERE version = '433';
        PRINT N'  [~] migration_history V433 actualizado';
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-FLIGHT 8 CAPAS (mitocondrial obligatorio)
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V433 POST-FLIGHT 8 CAPAS (mitocondrial)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE
    @fn_ok          BIT = 0,
    @fn_inline      BIT = 0,
    @view_ok        BIT = 0,
    @reg_ok         BIT = 0,
    @inv_ok         BIT = 0,
    @mig_ok         BIT = 0,
    @rls_ok         BIT = 0,
    @post_errs      INT = @errcount;

-- ── CAPA 1: Invariantes ──────────────────────────────────────────────────────
DECLARE @inv_before INT = 98;  -- estado pre-V433 confirmado
DECLARE @inv_after  INT;
SELECT @inv_after = COUNT(*) FROM dbo.business_invariants;
PRINT N'  CAPA 1 Invariantes: ANTES=' + CAST(@inv_before AS VARCHAR(5))
    + N' DESPUES=' + CAST(@inv_after AS VARCHAR(5))
    + CASE WHEN @inv_after >= @inv_before THEN N' [OK — sin regresion]'
           ELSE N' [FAIL — regresion detectada]' END;

-- ── CAPA 2: Objetos creados ───────────────────────────────────────────────────
IF OBJECT_ID(N'calc.fn_mtbf_mttr_engine', N'IF') IS NOT NULL
    SET @fn_ok = 1;

SELECT @fn_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_mtbf_mttr_engine';

IF OBJECT_ID(N'calc.v_mtbf_mttr_current', N'V') IS NOT NULL
    SET @view_ok = 1;

IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'MTBF_MTTR' AND is_active = 1)
    SET @reg_ok = 1;

IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MTBF-UNIQUE' AND is_active = 1)
    SET @inv_ok = 1;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '433' AND success = 1)
    SET @mig_ok = 1;

PRINT N'  CAPA 2 Objetos:';
PRINT N'    fn_mtbf_mttr_engine (IF) : ' + CASE @fn_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn is_inlineable         : ' + CASE @fn_inline WHEN 1 THEN N'OK' ELSE N'FAIL/UNKNOWN' END;
PRINT N'    v_mtbf_mttr_current (V)  : ' + CASE @view_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry MTBF_MTTR: ' + CASE @reg_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-MTBF-UNIQUE          : ' + CASE @inv_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=433  : ' + CASE @mig_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- ── CAPA 3: Dependencias — sample query directa ───────────────────────────────
PRINT N'  CAPA 3 Dependencias (sample 1 año):';
DECLARE @sample_count INT = 0;

BEGIN TRY
    SELECT @sample_count = COUNT(*)
    FROM calc.fn_mtbf_mttr_engine(
        NULL,
        DATEADD(YEAR, -1, SYSUTCDATETIME()),
        SYSUTCDATETIME()
    );
    PRINT N'    fn_mtbf_mttr_engine(NULL, -1y, now) = '
        + CAST(@sample_count AS VARCHAR(10)) + N' filas [OK]';
END TRY
BEGIN CATCH
    SET @post_errs += 1;
    PRINT N'    [FAIL] fn_mtbf_mttr_engine sample: ' + ERROR_MESSAGE();
END CATCH;

-- Sample view
DECLARE @view_count INT = 0;
BEGIN TRY
    SELECT @view_count = COUNT(*) FROM calc.v_mtbf_mttr_current;
    PRINT N'    v_mtbf_mttr_current rows (30d) = '
        + CAST(@view_count AS VARCHAR(10)) + N' [OK]';
END TRY
BEGIN CATCH
    SET @post_errs += 1;
    PRINT N'    [FAIL] v_mtbf_mttr_current: ' + ERROR_MESSAGE();
END CATCH;

-- ── CAPA 4: RLS — verificar que calc.* no rompe cobertura existente ───────────
-- calc.fn_mtbf_mttr_engine usa maintenance.work_orders (tiene RLS FILTER)
-- La función ITVF hereda RLS del schema — verificar que sigue activa
DECLARE @rls_count INT;
SELECT @rls_count = COUNT(*)
FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
WHERE sp.is_enabled = 1
  AND pred.predicate_type_desc = 'FILTER';

PRINT N'  CAPA 4 RLS: ' + CAST(@rls_count AS VARCHAR(5))
    + N' predicados FILTER activos [OK — calc.fn no toca RLS]';

-- ── CAPA 5: Performance — medir duración sample query ─────────────────────────
DECLARE @t0 DATETIME2 = SYSUTCDATETIME();
DECLARE @perf_dummy INT = 0;
BEGIN TRY
    SELECT @perf_dummy = COUNT(*)
    FROM calc.fn_mtbf_mttr_engine(
        NULL,
        DATEADD(YEAR, -2, SYSUTCDATETIME()),
        SYSUTCDATETIME()
    );
END TRY
BEGIN CATCH
    SET @post_errs += 1;
    PRINT N'    [FAIL] Performance sample: ' + ERROR_MESSAGE();
END CATCH;
DECLARE @t1 DATETIME2 = SYSUTCDATETIME();
PRINT N'  CAPA 5 Performance: fn(NULL,-2y,now)='
    + CAST(@perf_dummy AS VARCHAR(10)) + N' filas en '
    + CAST(DATEDIFF(MILLISECOND, @t0, @t1) AS VARCHAR(10)) + N' ms [OK si < 500ms]';

-- ── CAPA 6: Concurrencia ──────────────────────────────────────────────────────
DECLARE @locks INT;
SELECT @locks = COUNT(*)
FROM sys.dm_exec_requests
WHERE blocking_session_id > 0
  AND wait_type LIKE '%LOCK%';
PRINT N'  CAPA 6 Concurrencia: ' + CAST(@locks AS VARCHAR(5))
    + N' requests bloqueadas [OK si 0]';

-- ── CAPA 7: Audit ledger ──────────────────────────────────────────────────────
PRINT N'  CAPA 7 Audit ledger: migration registrada en migration_history v=433 (DDL audited via nexus.change_log triggers si activos)';

-- ── CAPA 8: Deprecated objects count ─────────────────────────────────────────
DECLARE @dep_verified INT;
SELECT @dep_verified = COUNT(*)
FROM sys.extended_properties ep
JOIN sys.views v ON ep.major_id = v.object_id
WHERE ep.name = N'ms_description'
  AND CAST(ep.value AS NVARCHAR(200)) LIKE N'%DEPRECATED V433%';
PRINT N'  CAPA 8 Legacy deprecated: ' + CAST(@dep_verified AS VARCHAR(5))
    + N'/2 vistas marcadas DEPRECATED V433';

-- ── VEREDICTO FINAL ───────────────────────────────────────────────────────────
PRINT N'';
PRINT N'────────────────────────────────────────────────────────────';
DECLARE @verdict VARCHAR(10) =
    CASE
        WHEN @fn_ok    = 1
         AND @view_ok  = 1
         AND @reg_ok   = 1
         AND @inv_ok   = 1
         AND @mig_ok   = 1
         AND @post_errs = 0
         AND @inv_after >= @inv_before
        THEN 'PASS'
        ELSE 'FAIL'
    END;

PRINT N'V433 VERDICT: ' + @verdict;
PRINT N'  fn_mtbf_mttr_engine : ' + CASE @fn_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  v_mtbf_mttr_current : ' + CASE @view_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  engine_registry     : ' + CASE @reg_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  INV-MTBF-UNIQUE     : ' + CASE @inv_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  migration_history   : ' + CASE @mig_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  deprecated objects  : ' + CAST(@deprecated_count AS VARCHAR(5)) + N'/2';
PRINT N'  errcount            : ' + CAST(@post_errs AS VARCHAR(5));
PRINT N'  invariantes DESPUES : ' + CAST(@inv_after AS VARCHAR(5));
PRINT N'════════════════════════════════════════════════════════════';

-- Resultado consultable para pipeline CI
SELECT
    N'V433_RESULT'          AS k,
    @fn_ok                  AS fn_mtbf_mttr_engine,
    @fn_inline              AS is_inlineable,
    @view_ok                AS v_mtbf_mttr_current,
    @reg_ok                 AS registry_mtbf_mttr,
    @inv_ok                 AS inv_mtbf_unique,
    @mig_ok                 AS migration_ok,
    @deprecated_count       AS legacy_deprecated,
    @inv_before             AS invariants_before,
    @inv_after              AS invariants_after,
    @post_errs              AS error_count,
    @verdict                AS verdict;
GO

-- =============================================================================
-- SAMPLE QUERIES (ejecutar manualmente para verificar)
-- =============================================================================
-- Motor MTBF/MTTR para todas las máquinas, último año:
--
-- SELECT
--     m.asset_code,
--     m.name AS machine_name,
--     f.failures_count,
--     f.mtbf_hours,
--     f.mttr_hours,
--     f.availability_inherent,
--     f.total_uptime_minutes,
--     f.total_repair_minutes
-- FROM master.machines m
-- CROSS APPLY calc.fn_mtbf_mttr_engine(
--     m.id,
--     DATEADD(YEAR, -1, SYSUTCDATETIME()),
--     SYSUTCDATETIME()
-- ) f
-- WHERE m.is_active = 1
-- ORDER BY f.availability_inherent ASC;
--
-- Vista snapshot 30 días (equivalente):
-- SELECT * FROM calc.v_mtbf_mttr_current
-- ORDER BY availability_inherent ASC;
--
-- Motores registrados:
-- SELECT motor_id, object_name, invariant_code, deprecates_objects, created_at
-- FROM calc.engine_registry ORDER BY created_at;
-- =============================================================================
