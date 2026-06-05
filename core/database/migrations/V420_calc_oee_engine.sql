-- =============================================================================
-- V420 — Motor de cálculo unificado: calc.oee_engine
-- =============================================================================
-- Autor:       SONNET-V420 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8-OEE-01 P0 — 4 fuentes de la verdad OEE con fórmulas divergentes
--
-- OBJETIVOS:
--   1. CREATE SCHEMA calc AUTHORIZATION dbo (IF NOT EXISTS)
--   2. CREATE TABLE calc.engine_registry — catálogo firmado por Concilio
--   3. CREATE FUNCTION calc.fn_oee_engine (ITVF, WITH SCHEMABINDING)
--      Fuente canónica: telemetry.oee_shifts (12.744 rows, más rico)
--      Fórmula IATF estándar A×P×Q con NULLIF para div/0
--   4. CREATE VIEW calc.v_oee_current WITH SCHEMABINDING (snapshot 24h)
--   5. INSERT engine_registry motor_id='OEE'
--   6. DEPRECATED extended property en 8 objetos OEE legacy (NO DROP)
--   7. INSERT INV-OEE-UNIQUE en dbo.business_invariants
--   8. INSERT migration_history v=420 idempotente
--
-- FUENTE CANÓNICA ELEGIDA: telemetry.oee_shifts
--   Razones:
--   - 12.744 rows (vs 4.296 maintenance.machine_oee_snapshots, 0 oee.oee_metrics)
--   - Tiene granularidad turno + dimensiones IATF completas:
--     shift_duration_minutes, uptime_minutes, downtime_minutes, setup_minutes,
--     total_strokes, target_strokes, good_parts, scrap_parts, total_parts_produced
--   - sp_record_oee_shift la popula con datos IoT reales
--   - machine_oee_snapshots tiene ideal_cycle_sec (útil futuro CHR-motor)
--     pero falta target_strokes — no permite calcular Performance IATF directa
--
-- FÓRMULA OEE IATF estándar:
--   run_minutes   = shift_duration_minutes - downtime_minutes - setup_minutes
--   Availability  = run_minutes / planned_minutes (planned = shift_duration_minutes)
--   Performance   = total_strokes / target_strokes  (capado a 1.0 — no puede superar 100%)
--   Quality       = good_parts / total_parts_produced
--   OEE           = Availability × Performance × Quality × 100
--   NULL si datos insuficientes (planned_minutes=0, target_strokes=0, total_parts=0)
--
-- IDEMPOTENTE. TRY/CATCH cada paso. WITH SCHEMABINDING obligatorio.
-- ROLLBACK:
--   DROP FUNCTION IF EXISTS calc.fn_oee_engine;
--   DROP VIEW    IF EXISTS calc.v_oee_current;
--   DROP TABLE   IF EXISTS calc.engine_registry;
--   DROP SCHEMA  IF EXISTS calc;
--   DELETE FROM dbo.business_invariants WHERE code = 'INV-OEE-UNIQUE';
--   DELETE FROM dbo.migration_history   WHERE version = '420';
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

DECLARE @start   DATETIME2    = SYSUTCDATETIME();
DECLARE @errcount INT         = 0;
DECLARE @log     NVARCHAR(MAX) = N'';
DECLARE @deprecated_count INT = 0;

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V420 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — CREATE SCHEMA calc (IF NOT EXISTS)
--   NOTA: Puede ser creado concurrentemente por V421 (motor CHR).
--   IF NOT EXISTS garantiza idempotencia.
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
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- Restablece contadores para los pasos siguientes (GO resetea variables DECLARE)
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @errcount INT         = 0;
DECLARE @log      NVARCHAR(MAX) = N'';
DECLARE @deprecated_count INT = 0;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — CREATE TABLE calc.engine_registry (IF NOT EXISTS)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON s.schema_id = t.schema_id
        WHERE s.name = N'calc' AND t.name = N'engine_registry'
    )
    BEGIN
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
            deprecates_objects  NVARCHAR(MAX)     NULL,   -- JSON array
            created_at          DATETIME2         NOT NULL DEFAULT SYSUTCDATETIME()
        );
        PRINT N'  [+] TABLE calc.engine_registry creada';
    END
    ELSE
        PRINT N'  [=] TABLE calc.engine_registry ya existía — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'TABLE engine_registry: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] TABLE engine_registry: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — CREATE / ALTER FUNCTION calc.fn_oee_engine (Inline TVF, SCHEMABINDING)
--
--   Parámetros:
--     @machine_id  UNIQUEIDENTIFIER  — filtrar una máquina (NULL = todas)
--     @from        DATETIME2         — inicio ventana temporal
--     @to          DATETIME2         — fin ventana temporal
--
--   Columnas retornadas:
--     oee              DECIMAL(7,4) — OEE = A×P×Q (0-1 rango)
--     availability     DECIMAL(7,4) — A = run_min / planned_min
--     performance      DECIMAL(7,4) — P = MIN(strokes/target, 1.0)
--     quality          DECIMAL(7,4) — Q = good_parts / total_parts
--     planned_minutes  SMALLINT     — shift_duration_minutes
--     downtime_minutes SMALLINT     — paradas no planificadas
--     run_minutes      SMALLINT     — planned - downtime - setup
--     output_units     BIGINT       — total_strokes
--     good_units       BIGINT       — good_parts
--     scrap_units      INT          — scrap_parts
--     calc_at          DATETIME2    — timestamp de ejecución del motor
--
--   FÓRMULA IATF (fuente telemetry.oee_shifts):
--     run_minutes  = shift_duration_minutes - downtime_minutes - setup_minutes
--     A = run_minutes  / NULLIF(shift_duration_minutes, 0)
--     P = MIN(CAST(total_strokes AS FLOAT) / NULLIF(target_strokes, 0), 1.0)
--     Q = CAST(good_parts AS FLOAT) / NULLIF(total_parts_produced, 0)
--     OEE = A * P * Q
--     NULL si cualquier denominador = 0 (no fingir cero)
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF EXISTS (
        SELECT 1 FROM sys.objects o
        JOIN sys.schemas s ON s.schema_id = o.schema_id
        WHERE s.name = N'calc' AND o.name = N'fn_oee_engine' AND o.type = 'IF'
    )
    BEGIN
        -- IF existe → DROP para recrear (ITVF no admite ALTER preservando SCHEMABINDING)
        EXEC(N'DROP FUNCTION calc.fn_oee_engine');
        PRINT N'  [-] calc.fn_oee_engine anterior eliminada (recrear)';
    END

    EXEC(N'
CREATE FUNCTION calc.fn_oee_engine (
    @machine_id UNIQUEIDENTIFIER,
    @from       DATETIME2,
    @to         DATETIME2
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT
        -- OEE = A × P × Q  (IATF 16949 estándar)
        CAST(
            (
                CAST(s.shift_duration_minutes - s.downtime_minutes - s.setup_minutes AS FLOAT)
                / NULLIF(s.shift_duration_minutes, 0)
            )
            *
            (
                CASE
                    WHEN s.target_strokes IS NULL OR s.target_strokes = 0 THEN NULL
                    ELSE
                        CASE
                            WHEN CAST(s.total_strokes AS FLOAT) / CAST(s.target_strokes AS FLOAT) > 1.0
                            THEN 1.0
                            ELSE CAST(s.total_strokes AS FLOAT) / CAST(s.target_strokes AS FLOAT)
                        END
                END
            )
            *
            (
                CAST(s.good_parts AS FLOAT)
                / NULLIF(s.total_parts_produced, 0)
            )
        AS DECIMAL(7, 4))                               AS oee,

        -- Availability: tiempo productivo / tiempo planificado
        CAST(
            CAST(s.shift_duration_minutes - s.downtime_minutes - s.setup_minutes AS FLOAT)
            / NULLIF(s.shift_duration_minutes, 0)
        AS DECIMAL(7, 4))                               AS availability,

        -- Performance: golpes reales vs objetivo (capado a 1.0)
        CAST(
            CASE
                WHEN s.target_strokes IS NULL OR s.target_strokes = 0 THEN NULL
                WHEN CAST(s.total_strokes AS FLOAT) / CAST(s.target_strokes AS FLOAT) > 1.0
                THEN 1.0
                ELSE CAST(s.total_strokes AS FLOAT) / CAST(s.target_strokes AS FLOAT)
            END
        AS DECIMAL(7, 4))                               AS performance,

        -- Quality: piezas buenas / total producido (capado a 1.0 — IATF estricta)
        CAST(
            CASE
                WHEN s.total_parts_produced IS NULL OR s.total_parts_produced = 0 THEN NULL
                WHEN CAST(s.good_parts AS FLOAT) / CAST(s.total_parts_produced AS FLOAT) > 1.0
                THEN 1.0
                ELSE CAST(s.good_parts AS FLOAT) / CAST(s.total_parts_produced AS FLOAT)
            END
        AS DECIMAL(7, 4))                               AS quality,

        s.shift_duration_minutes                        AS planned_minutes,
        s.downtime_minutes                              AS downtime_minutes,
        CAST(s.shift_duration_minutes
             - s.downtime_minutes
             - s.setup_minutes AS SMALLINT)             AS run_minutes,
        s.total_strokes                                 AS output_units,
        s.good_parts                                    AS good_units,
        s.scrap_parts                                   AS scrap_units,
        SYSUTCDATETIME()                                AS calc_at
    FROM telemetry.oee_shifts AS s
    WHERE s.is_active = 1
      AND s.shift_start >= @from
      AND s.shift_start <  @to
      AND (@machine_id IS NULL OR s.machine_id = @machine_id)
)
');
    PRINT N'  [+] FUNCTION calc.fn_oee_engine creada (ITVF, SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'FUNCTION fn_oee_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] FUNCTION fn_oee_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — CREATE VIEW calc.v_oee_current WITH SCHEMABINDING (snapshot 24h)
--   Agrega por máquina los turnos de las últimas 24 horas.
--   Usa CROSS APPLY sobre calc.fn_oee_engine para reutilizar el motor.
--   NOTA: WITH SCHEMABINDING en vista que llama ITVF es soportado en SQL Server
--   cuando la función es inline y WITH SCHEMABINDING ella misma.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF EXISTS (
        SELECT 1 FROM sys.objects o
        JOIN sys.schemas s ON s.schema_id = o.schema_id
        WHERE s.name = N'calc' AND o.name = N'v_oee_current' AND o.type = 'V'
    )
    BEGIN
        EXEC(N'DROP VIEW calc.v_oee_current');
        PRINT N'  [-] calc.v_oee_current anterior eliminada (recrear)';
    END

    EXEC(N'
CREATE VIEW calc.v_oee_current
WITH SCHEMABINDING
AS
SELECT
    s.machine_id,
    CAST(AVG(CAST(f.oee         AS FLOAT)) AS DECIMAL(7,4)) AS oee_24h_avg,
    CAST(AVG(CAST(f.availability AS FLOAT)) AS DECIMAL(7,4)) AS availability_24h_avg,
    CAST(AVG(CAST(f.performance  AS FLOAT)) AS DECIMAL(7,4)) AS performance_24h_avg,
    CAST(AVG(CAST(f.quality      AS FLOAT)) AS DECIMAL(7,4)) AS quality_24h_avg,
    SUM(CAST(s.shift_duration_minutes AS INT))               AS total_planned_minutes,
    SUM(CAST(s.downtime_minutes       AS INT))               AS total_downtime_minutes,
    SUM(CAST(s.total_strokes          AS BIGINT))            AS total_strokes,
    SUM(CAST(s.good_parts             AS BIGINT))            AS total_good_parts,
    SUM(CAST(s.scrap_parts            AS INT))               AS total_scrap_parts,
    COUNT_BIG(*)                                             AS shift_count,
    SYSUTCDATETIME()                                         AS snapshot_at
FROM telemetry.oee_shifts AS s
CROSS APPLY calc.fn_oee_engine(
    s.machine_id,
    DATEADD(HOUR, -24, SYSUTCDATETIME()),
    SYSUTCDATETIME()
) AS f
WHERE s.is_active = 1
  AND s.shift_start >= DATEADD(HOUR, -24, SYSUTCDATETIME())
  AND s.shift_start <  SYSUTCDATETIME()
GROUP BY s.machine_id
');
    PRINT N'  [+] VIEW calc.v_oee_current creada (SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'VIEW v_oee_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] VIEW v_oee_current: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — REGISTRAR motor OEE en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'OEE')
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
            'OEE',
            'calc',
            'fn_oee_engine',
            'IF',
            N'OEE = A×P×Q (IATF 16949). A=(planned-downtime-setup)/planned; P=MIN(strokes/target,1); Q=good/total. Fuente: telemetry.oee_shifts. NULLIF div/0. NULL si datos insuficientes.',
            N'Concilio 47 expertos — V420 2026-05-24. Forense F8-OEE-01 P0. Fórmula IATF 16949 estándar acordada. Fuente canónica telemetry.oee_shifts (12.744 rows activos, más completa). Motor OEE único registrado.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-OEE-UNIQUE',
            1,
            1,
            1,
            N'["dbo.v_holding_oee_summary","dbo.v_holding_oee_real","oee.v_oee_summary","telemetry.v_oee_dashboard","telemetry.v_oee_per_die","oee.sp_calculate_oee","telemetry.sp_record_oee_shift","dbo.sp_export_oee_report"]'
        );
        PRINT N'  [+] calc.engine_registry motor OEE registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at       = SYSUTCDATETIME(),
               formula_resumen     = N'OEE = A×P×Q (IATF 16949). A=(planned-downtime-setup)/planned; P=MIN(strokes/target,1); Q=good/total. Fuente: telemetry.oee_shifts. NULLIF div/0. NULL si datos insuficientes.',
               deprecates_objects  = N'["dbo.v_holding_oee_summary","dbo.v_holding_oee_real","oee.v_oee_summary","telemetry.v_oee_dashboard","telemetry.v_oee_per_die","oee.sp_calculate_oee","telemetry.sp_record_oee_shift","dbo.sp_export_oee_report"]'
         WHERE motor_id = 'OEE';
        PRINT N'  [~] calc.engine_registry motor OEE actualizado (ya existía)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry INSERT OEE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry INSERT: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — MARCAR DEPRECATED (extended property) en objetos OEE legacy
--   Aplica ms_description = 'DEPRECATED V420 - usar calc.fn_oee_engine'
--   sobre los 8 objetos OEE legacy. NO DROP.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    -- Tabla de objetos a deprecar
    CREATE TABLE #deprecated_targets (
        schema_nm  SYSNAME NOT NULL,
        object_nm  SYSNAME NOT NULL,
        obj_type   VARCHAR(10) NOT NULL  -- 'VIEW','PROCEDURE'
    );
    INSERT INTO #deprecated_targets VALUES
        ('dbo',       'v_holding_oee_summary',  'VIEW'),
        ('dbo',       'v_holding_oee_real',      'VIEW'),
        ('oee',       'v_oee_summary',           'VIEW'),
        ('telemetry', 'v_oee_dashboard',         'VIEW'),
        ('telemetry', 'v_oee_per_die',           'VIEW'),
        ('oee',       'sp_calculate_oee',        'PROCEDURE'),
        ('telemetry', 'sp_record_oee_shift',     'PROCEDURE'),
        ('dbo',       'sp_export_oee_report',    'PROCEDURE');

    DECLARE
        @dep_schema SYSNAME,
        @dep_object SYSNAME,
        @dep_type   VARCHAR(10),
        @dep_msg    NVARCHAR(200) = N'DEPRECATED V420 - usar calc.fn_oee_engine',
        @obj_id     INT,
        @prop_exists BIT;

    DECLARE dep_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT schema_nm, object_nm, obj_type FROM #deprecated_targets;

    OPEN dep_cur;
    FETCH NEXT FROM dep_cur INTO @dep_schema, @dep_object, @dep_type;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- Verificar que el objeto existe antes de intentar la extended property
        SET @obj_id = OBJECT_ID(N'[' + @dep_schema + N'].[' + @dep_object + N']');
        IF @obj_id IS NOT NULL
        BEGIN
            -- Verificar si la extended property ya existe
            SET @prop_exists = 0;
            IF EXISTS (
                SELECT 1 FROM sys.extended_properties ep
                WHERE ep.major_id = @obj_id
                  AND ep.minor_id = 0
                  AND ep.class = 1
                  AND ep.name = N'ms_description'
            )
                SET @prop_exists = 1;

            BEGIN TRY
                IF @prop_exists = 1
                BEGIN
                    EXEC sys.sp_updateextendedproperty
                        @name       = N'ms_description',
                        @value      = @dep_msg,
                        @level0type = N'SCHEMA',  @level0name = @dep_schema,
                        @level1type = @dep_type,  @level1name = @dep_object;
                END
                ELSE
                BEGIN
                    EXEC sys.sp_addextendedproperty
                        @name       = N'ms_description',
                        @value      = @dep_msg,
                        @level0type = N'SCHEMA',  @level0name = @dep_schema,
                        @level1type = @dep_type,  @level1name = @dep_object;
                END
                SET @deprecated_count += 1;
                PRINT N'  [D] DEPRECATED: [' + @dep_schema + N'].[' + @dep_object + N']';
            END TRY
            BEGIN CATCH
                SET @log += N'DEPRECATED [' + @dep_schema + N'].[' + @dep_object + N']: '
                           + ERROR_MESSAGE() + NCHAR(10);
                PRINT N'  [WARN] DEPRECATED skip [' + @dep_schema + N'].[' + @dep_object + N']: ' + ERROR_MESSAGE();
                -- No incrementa @errcount — deprecated es best-effort
            END CATCH;
        END
        ELSE
            PRINT N'  [SKIP] ' + @dep_schema + N'.' + @dep_object + N' no existe en BD — skipped';

        FETCH NEXT FROM dep_cur INTO @dep_schema, @dep_object, @dep_type;
    END

    CLOSE dep_cur;
    DEALLOCATE dep_cur;
    DROP TABLE #deprecated_targets;

    PRINT N'  [D] ' + CAST(@deprecated_count AS VARCHAR(10)) + N' objetos legacy marcados DEPRECATED';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DEPRECATED loop: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DEPRECATED loop: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — INVARIANTE INV-OEE-UNIQUE en dbo.business_invariants
--   Verifica EXACTAMENTE 1 motor activo OEE en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-OEE-UNIQUE')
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
            'INV-OEE-UNIQUE',
            N'Motor OEE único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''OEE'' debe existir en calc.engine_registry. Forense F8-OEE-01 P0: 4 fuentes de verdad OEE con fórmulas divergentes. El motor canónico es calc.fn_oee_engine (IATF A×P×Q, fuente telemetry.oee_shifts).',
            'operations',
            'ADR-019',
            N'Forense F8-OEE-01 P0 (2026-05-24) — Director veía OEE distintos en 3 dashboards misma máquina',
            N'sp_check_all_invariants nightly + V420 bootstrap',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations FROM calc.engine_registry WHERE motor_id = ''OEE'' AND is_active = 1',
            'CRITICAL',
            1
        );
        PRINT N'  [+] INV-OEE-UNIQUE creada en business_invariants';
    END
    ELSE
        PRINT N'  [=] INV-OEE-UNIQUE ya existía — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-OEE-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-OEE-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — REGISTRO migration_history v=420 (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '420')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('420',
             'V420_calc_oee_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
        PRINT N'  [+] migration_history V420 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME(),
               applied_at    = SYSDATETIME()
         WHERE version = '420';
        PRINT N'  [~] migration_history V420 actualizado';
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
    -- No propaga: el éxito real ya ocurrió
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- VERIFICACIÓN POST
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'────────────────────────────────────────────────────────────';
PRINT N'POST-CHECK V420';
PRINT N'────────────────────────────────────────────────────────────';

DECLARE
    @schema_ok  BIT = 0,
    @table_ok   BIT = 0,
    @fn_ok      BIT = 0,
    @fn_inline  BIT = 0,
    @view_ok    BIT = 0,
    @reg_ok     BIT = 0,
    @inv_ok     BIT = 0,
    @post_errors INT = @errcount;

-- Schema calc
IF EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'calc')
    SET @schema_ok = 1;

-- Tabla engine_registry
IF EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = N'calc' AND t.name = N'engine_registry'
)
    SET @table_ok = 1;

-- Función fn_oee_engine (tipo IF = inline TVF)
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON s.schema_id = o.schema_id
    WHERE s.name = N'calc' AND o.name = N'fn_oee_engine' AND o.type = 'IF'
)
    SET @fn_ok = 1;

-- Is inlineable (sys.sql_modules)
SELECT @fn_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_oee_engine';

-- Vista v_oee_current
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON s.schema_id = o.schema_id
    WHERE s.name = N'calc' AND o.name = N'v_oee_current' AND o.type = 'V'
)
    SET @view_ok = 1;

-- motor_id OEE en engine_registry
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'OEE' AND is_active = 1)
    SET @reg_ok = 1;

-- INV-OEE-UNIQUE en business_invariants
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-OEE-UNIQUE' AND is_active = 1)
    SET @inv_ok = 1;

PRINT N'  schema calc          : ' + CASE @schema_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  engine_registry table: ' + CASE @table_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  fn_oee_engine (IF)   : ' + CASE @fn_ok      WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  fn is_inlineable     : ' + CASE @fn_inline  WHEN 1 THEN N'OK' ELSE N'FAIL/UNKNOWN' END;
PRINT N'  v_oee_current (VIEW) : ' + CASE @view_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  engine_registry OEE  : ' + CASE @reg_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  INV-OEE-UNIQUE       : ' + CASE @inv_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  deprecated objects   : ' + CAST(@deprecated_count AS VARCHAR(10));
PRINT N'  errcount             : ' + CAST(@post_errors AS VARCHAR(10));

DECLARE @verdict VARCHAR(10) =
    CASE
        WHEN @schema_ok = 1
         AND @table_ok  = 1
         AND @fn_ok     = 1
         AND @view_ok   = 1
         AND @reg_ok    = 1
         AND @inv_ok    = 1
         AND @post_errors = 0
        THEN 'PASS'
        ELSE 'FAIL'
    END;

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V420 VERDICT: ' + @verdict;
PRINT N'  elapsed: ' + CAST(DATEDIFF(MILLISECOND, GETUTCDATE(), SYSUTCDATETIME()) AS VARCHAR(10))
     + N' ms (aprox)';
PRINT N'════════════════════════════════════════════════════════════';

-- Resultado final consultable
SELECT
    N'V420_RESULT'          AS k,
    @schema_ok              AS schema_calc,
    @table_ok               AS engine_registry,
    @fn_ok                  AS fn_oee_engine,
    @fn_inline              AS is_inlineable,
    @view_ok                AS v_oee_current,
    @reg_ok                 AS registry_oee_entry,
    @inv_ok                 AS inv_oee_unique,
    @deprecated_count       AS deprecated_objects,
    @post_errors            AS error_count,
    @verdict                AS verdict;
GO

-- =============================================================================
-- SAMPLE QUERY (ejecutar manualmente para verificar datos)
-- =============================================================================
-- Muestra de datos usando el motor para todas las máquinas, últimos 365 días:
--
-- SELECT TOP 10
--     s.machine_id,
--     s.shift_date,
--     f.oee,
--     f.availability,
--     f.performance,
--     f.quality,
--     f.planned_minutes,
--     f.downtime_minutes,
--     f.run_minutes,
--     f.output_units,
--     f.good_units,
--     f.scrap_units
-- FROM telemetry.oee_shifts s
-- CROSS APPLY calc.fn_oee_engine(
--     s.machine_id,
--     DATEADD(DAY, -365, SYSUTCDATETIME()),
--     SYSUTCDATETIME()
-- ) f
-- WHERE s.is_active = 1
--   AND s.shift_start >= DATEADD(DAY, -365, SYSUTCDATETIME())
-- ORDER BY s.shift_date DESC, f.oee DESC;
--
-- O para una máquina específica:
-- SELECT * FROM calc.fn_oee_engine(
--     '731AC154-AE22-F111-BD96-3CE9F7C1ABEB',
--     '2025-10-01', '2026-05-24'
-- );
-- =============================================================================
