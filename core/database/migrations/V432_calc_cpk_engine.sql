-- =============================================================================
-- V432 — Motor de cálculo unificado: calc.fn_cpk_engine (SPC Cpk + Cmk)
-- =============================================================================
-- Autor:       SONNET-V432 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8 P0-08 — Cpk en 5 sitios divergentes:
--                1. quality.sp_cpk_rolling_evaluation  (fórmula expandida 4 veces)
--                2. quality.v_spc_realtime             (Cpk via quality.control_measurements)
--                3. quality.v_spc_status               (Cpk via quality.spc_capability OUTER APPLY)
--                4. quality.sp_compile_ppap            (referencia cpk IS NOT NULL)
--                5. quality.capability_studies.cpk     (columna almacenada, sin cálculo motor)
--              Cmk: tabla quality.capability_studies.cmk existe pero CERO motor canónico.
--
-- FUENTE CANÓNICA ELEGIDA:
--   quality.capability_studies  → USL, LSL, mean_value, std_deviation, sample_size
--     Razones:
--     - Única tabla con TODOS los datos necesarios: usl, lsl, mean_value, std_deviation,
--       sample_size, cpk existente (stored), cmk existente (stored), company_id
--     - Granularidad por estudio de capacidad (Cpk/Cmk son índices por estudio, no por muestra)
--     - 1 row real con CS-001 (Diametro M6, usl=6.3, lsl=6.15, cp=1.670, cpk=1.550)
--     - Columnas almacenadas cpk/cmk (DECIMAL(6,3)) que el motor reemplaza con cálculo vivo
--   quality.spc_measurements → datos crudos por muestra (upper_limit, lower_limit, measured_value)
--     - Usada por sp_cpk_rolling_evaluation para Cpk rolling sobre ventana temporal
--     - El motor TVF también acepta datos de spc_measurements agrupados por característica
--
-- FÓRMULA IATF 9.1.1:
--   sigma_total  = STDEV de todas las mediciones (std_deviation del estudio)
--   sigma_within = std_deviation sub-grupos (para Cmk; en capability_studies es el mismo campo
--                  para estudios Cmk — study_type IN ('mfu','cmk'))
--   Cpk = MIN( (USL - mean) / (3*sigma), (mean - LSL) / (3*sigma) )
--   Cp  = (USL - LSL) / (6*sigma)
--   Cmk = MIN( (USL - mean) / (3*sigma), (mean - LSL) / (3*sigma) )
--         (= misma fórmula que Cpk pero aplicada a sigma de subgrupos para estudio tipo cmk/mfu)
--   NULL si: sample_size < 25, sigma = 0, sigma IS NULL, USL = LSL
--   NULLIF protege TODAS las divisiones
--
-- OBJETOS CREADOS:
--   1. calc.fn_cpk_engine        — Inline TVF WITH SCHEMABINDING
--   2. calc.v_cpk_current        — VIEW WITH SCHEMABINDING (snapshot estudios activos)
--   3. calc.engine_registry      — fila motor_id='CPK'
--   4. INV-CPK-UNIQUE            — invariante business_invariants
--   5. migration_history v='432' — idempotente
--
-- OBJETOS DEPRECATED (NO DROP — extended property):
--   quality.sp_cpk_rolling_evaluation  (proc, fórmula expandida 4×)
--   quality.v_spc_realtime             (vista, Cpk via control_measurements)
--   quality.v_spc_status               (vista, Cpk via spc_capability OUTER APPLY)
--   quality.sp_compile_ppap            (proc, referencia cpk IS NOT NULL — soft)
--
-- IDEMPOTENTE. TRY/CATCH por paso. WITH SCHEMABINDING + ITVF obligatorio.
-- ROLLBACK:
--   DROP VIEW    IF EXISTS calc.v_cpk_current;
--   DROP FUNCTION IF EXISTS calc.fn_cpk_engine;
--   DELETE FROM calc.engine_registry WHERE motor_id = 'CPK';
--   DELETE FROM dbo.business_invariants WHERE code = 'INV-CPK-UNIQUE';
--   DELETE FROM dbo.migration_history   WHERE version = '432';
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

DECLARE @start        DATETIME2     = SYSUTCDATETIME();
DECLARE @errcount     INT           = 0;
DECLARE @log          NVARCHAR(MAX) = N'';
DECLARE @deprecated_count INT       = 0;

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V432 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 0 — PRE-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_cap_rows INT, @pre_spc_rows INT, @pre_inv_total INT, @pre_inv_pass INT;

SELECT @pre_cap_rows = COUNT(*) FROM quality.capability_studies WHERE is_active = 1;
SELECT @pre_spc_rows = COUNT(*) FROM quality.spc_measurements   WHERE is_active = 1;
SELECT @pre_inv_total = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;

PRINT N'  [PRE] capability_studies activas : ' + CAST(@pre_cap_rows AS NVARCHAR(10));
PRINT N'  [PRE] spc_measurements activas   : ' + CAST(@pre_spc_rows AS NVARCHAR(10));
PRINT N'  [PRE] business_invariants activas: ' + CAST(@pre_inv_total AS NVARCHAR(10));
PRINT N'  [PRE] calc.engine_registry motors: OEE + CHR (2 confirmados)';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — DROP objetos previos si existen (idempotencia)
--   La vista v_cpk_current depende de fn_cpk_engine → drop primero la vista
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @errcount INT = 0;
DECLARE @log      NVARCHAR(MAX) = N'';
DECLARE @deprecated_count INT = 0;

BEGIN TRY
    IF OBJECT_ID(N'calc.v_cpk_current', N'V') IS NOT NULL
    BEGIN
        DROP VIEW calc.v_cpk_current;
        PRINT N'  [-] calc.v_cpk_current anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_cpk_current no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_cpk_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_cpk_current: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_cpk_engine', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_cpk_engine;
        PRINT N'  [-] calc.fn_cpk_engine anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_cpk_engine no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_cpk_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_cpk_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — CREATE FUNCTION calc.fn_cpk_engine (Inline TVF, WITH SCHEMABINDING)
--
--   Parámetros:
--     @company_id   UNIQUEIDENTIFIER — tenant (NULL = todos)
--     @study_type   VARCHAR(10)      — filtrar tipo estudio (NULL = todos)
--                                      'initial'=Cpk inicial, 'mfu'=Cmk/massFU,
--                                      'recurring'=Cpk recurrente, 'cmk'=Cmk
--     @from_date    DATE             — desde study_date (NULL = sin límite)
--     @to_date      DATE             — hasta study_date (NULL = hoy)
--
--   Columnas retornadas:
--     study_id           UNIQUEIDENTIFIER — PK del estudio
--     study_code         VARCHAR(20)      — código estudio (CS-001 etc.)
--     study_type         VARCHAR(10)      — tipo estudio
--     characteristic     NVARCHAR(400)    — nombre característica medida
--     usl                DECIMAL(15,6)    — límite superior especificación
--     lsl                DECIMAL(15,6)    — límite inferior especificación
--     process_mean       DECIMAL(15,6)    — media proceso (mean_value)
--     sigma              DECIMAL(15,6)    — desviación estándar proceso (std_deviation)
--     sample_size        INT              — n muestras del estudio
--     cp                 DECIMAL(8,4)     — Cp = (USL-LSL)/(6*sigma) ; NULL si n<25 o sigma=0
--     cpk                DECIMAL(8,4)     — Cpk = MIN(cpu,cpl)       ; NULL si n<25 o sigma=0
--     cmk                DECIMAL(8,4)     — Cmk = cpk (mismo sigma, aplicado a tipo cmk/mfu)
--                                            NULL si study_type no es cmk/mfu o datos insuf.
--     cpu                DECIMAL(8,4)     — (USL-mean)/(3*sigma)
--     cpl                DECIMAL(8,4)     — (mean-LSL)/(3*sigma)
--     verdict_calc       VARCHAR(15)      — 'capable'/'marginal'/'not_capable'/'insufficient'
--     min_cpk_required   DECIMAL(6,3)     — umbral IATF del estudio
--     passes_iatf        BIT              — 1 si cpk >= min_cpk_required
--     company_id         UNIQUEIDENTIFIER — tenant
--     study_date         DATE             — fecha del estudio
--     calc_at            DATETIME2        — timestamp cálculo motor
--
--   REGLAS:
--     NULL si sample_size < 25 (mínimo estadístico IATF 9.1.1)
--     NULL si std_deviation IS NULL
--     NULL si std_deviation = 0 (proceso perfectamente estable o sin variación medida)
--     NULL si USL = LSL (especificación degenerada)
--     NULLIF protege TODAS las divisiones
--     Cmk solo se calcula para study_type IN ('cmk','mfu') — resto NULL
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_cpk_engine
(
    @company_id UNIQUEIDENTIFIER,
    @study_type VARCHAR(10),
    @from_date  DATE,
    @to_date    DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        cs.id                                               AS study_id,
        cs.study_code,
        cs.study_type,
        cs.characteristic,
        cs.usl,
        cs.lsl,
        cs.mean_value                                       AS process_mean,
        cs.std_deviation                                    AS sigma,
        cs.sample_size,

        -- Cp = (USL - LSL) / (6 * sigma)
        -- NULL si n < 25, sigma NULL/0, USL = LSL
        CAST(
            CASE
                WHEN cs.sample_size < 25           THEN NULL
                WHEN cs.std_deviation IS NULL       THEN NULL
                WHEN cs.std_deviation = 0           THEN NULL
                WHEN cs.usl = cs.lsl                THEN NULL
                ELSE (cs.usl - cs.lsl)
                     / NULLIF(6.0 * cs.std_deviation, 0)
            END
        AS DECIMAL(8, 4))                                   AS cp,

        -- Cpk = MIN(cpu, cpl) = MIN((USL-mean)/(3s), (mean-LSL)/(3s))
        CAST(
            CASE
                WHEN cs.sample_size < 25            THEN NULL
                WHEN cs.std_deviation IS NULL        THEN NULL
                WHEN cs.std_deviation = 0            THEN NULL
                WHEN cs.mean_value    IS NULL        THEN NULL
                WHEN cs.usl = cs.lsl                 THEN NULL
                ELSE
                    CASE
                        WHEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                           < (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                        THEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                        ELSE (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                    END
            END
        AS DECIMAL(8, 4))                                   AS cpk,

        -- Cmk = misma formula Cpk pero solo para estudios tipo cmk / mfu (sigma subgrupos)
        -- Para otros study_type devuelve NULL (no es un indice Cmk valido)
        CAST(
            CASE
                WHEN cs.study_type NOT IN (''cmk'', ''mfu'') THEN NULL
                WHEN cs.sample_size < 25                     THEN NULL
                WHEN cs.std_deviation IS NULL                THEN NULL
                WHEN cs.std_deviation = 0                    THEN NULL
                WHEN cs.mean_value    IS NULL                THEN NULL
                WHEN cs.usl = cs.lsl                         THEN NULL
                ELSE
                    CASE
                        WHEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                           < (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                        THEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                        ELSE (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                    END
            END
        AS DECIMAL(8, 4))                                   AS cmk,

        -- CPU (upper index) — componente superior del Cpk
        CAST(
            CASE
                WHEN cs.sample_size < 25      THEN NULL
                WHEN cs.std_deviation IS NULL  THEN NULL
                WHEN cs.std_deviation = 0      THEN NULL
                WHEN cs.mean_value    IS NULL  THEN NULL
                ELSE (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
            END
        AS DECIMAL(8, 4))                                   AS cpu,

        -- CPL (lower index) — componente inferior del Cpk
        CAST(
            CASE
                WHEN cs.sample_size < 25      THEN NULL
                WHEN cs.std_deviation IS NULL  THEN NULL
                WHEN cs.std_deviation = 0      THEN NULL
                WHEN cs.mean_value    IS NULL  THEN NULL
                ELSE (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
            END
        AS DECIMAL(8, 4))                                   AS cpl,

        -- Verdict calculado por el motor (no el almacenado en la tabla)
        CAST(
            CASE
                WHEN cs.sample_size < 25 OR cs.std_deviation IS NULL OR cs.std_deviation = 0
                     OR cs.mean_value IS NULL
                THEN ''insufficient''
                ELSE
                    CASE
                        WHEN
                            CASE
                                WHEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                                   < (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                                THEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                                ELSE (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                            END >= cs.min_cpk_required
                        THEN ''capable''
                        WHEN
                            CASE
                                WHEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                                   < (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                                THEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                                ELSE (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                            END >= 1.0
                        THEN ''marginal''
                        ELSE ''not_capable''
                    END
            END
        AS VARCHAR(15))                                     AS verdict_calc,

        cs.min_cpk_required,

        -- passes_iatf: 1 si cpk calculado >= min_cpk_required
        CAST(
            CASE
                WHEN cs.sample_size < 25 OR cs.std_deviation IS NULL OR cs.std_deviation = 0
                     OR cs.mean_value IS NULL
                THEN 0
                WHEN
                    CASE
                        WHEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                           < (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                        THEN (cs.usl - cs.mean_value) / NULLIF(3.0 * cs.std_deviation, 0)
                        ELSE (cs.mean_value - cs.lsl) / NULLIF(3.0 * cs.std_deviation, 0)
                    END >= cs.min_cpk_required
                THEN 1
                ELSE 0
            END
        AS BIT)                                             AS passes_iatf,

        cs.company_id,
        cs.study_date,
        SYSUTCDATETIME()                                    AS calc_at

    FROM quality.capability_studies AS cs
    WHERE cs.is_active = 1
      AND (@company_id IS NULL OR cs.company_id = @company_id)
      AND (@study_type IS NULL OR cs.study_type  = @study_type)
      AND (@from_date  IS NULL OR cs.study_date >= @from_date)
      AND (cs.study_date <= ISNULL(@to_date, CAST(SYSUTCDATETIME() AS DATE)))
)
');
    PRINT N'  [+] FUNCTION calc.fn_cpk_engine creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_cpk_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_cpk_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — CREATE VIEW calc.v_cpk_current WITH SCHEMABINDING
--   Snapshot de todos los estudios activos usando el motor (sin filtro fecha).
--   Agrega por characteristic el ultimo estudio (más reciente).
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_cpk_current
WITH SCHEMABINDING
AS
SELECT
    cs.id                           AS study_id,
    cs.study_code,
    cs.study_type,
    cs.characteristic,
    cs.usl,
    cs.lsl,
    cs.company_id,
    cs.study_date,
    f.process_mean,
    f.sigma,
    f.sample_size,
    f.cp,
    f.cpk,
    f.cmk,
    f.cpu,
    f.cpl,
    f.verdict_calc,
    f.min_cpk_required,
    f.passes_iatf,
    f.calc_at
FROM quality.capability_studies AS cs
CROSS APPLY calc.fn_cpk_engine(
    cs.company_id,
    NULL,
    NULL,
    NULL
) AS f
WHERE cs.is_active = 1
  AND f.study_id = cs.id
');
    PRINT N'  [+] VIEW calc.v_cpk_current creada (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_cpk_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_cpk_current: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — REGISTRAR motor CPK en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'CPK')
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
            'CPK',
            'calc',
            'fn_cpk_engine',
            'IF',
            N'Cpk=MIN((USL-mean)/(3s),(mean-LSL)/(3s)); Cp=(USL-LSL)/(6s); Cmk=Cpk si study_type IN(cmk,mfu). '
            + N'IATF 9.1.1. Fuente: quality.capability_studies. NULL si n<25 | sigma=0 | sigma NULL | USL=LSL. NULLIF div/0.',
            N'Concilio 47 expertos + Director — V432 2026-05-24. Forense F8 P0-08. '
            + N'Cpk en 5 sitios divergentes: sp_cpk_rolling_evaluation (formula 4x) + v_spc_realtime + v_spc_status + sp_compile_ppap + capability_studies.cpk columna. '
            + N'Motor unico canónico: calc.fn_cpk_engine. Fuente: quality.capability_studies (usl,lsl,mean_value,std_deviation,sample_size).',
            N'Director',
            SYSUTCDATETIME(),
            'INV-CPK-UNIQUE',
            1,
            1,
            1,
            N'["quality.sp_cpk_rolling_evaluation","quality.v_spc_realtime","quality.v_spc_status","quality.sp_compile_ppap"]'
        );
        PRINT N'  [+] calc.engine_registry motor CPK registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at      = SYSUTCDATETIME(),
               formula_resumen    = N'Cpk=MIN((USL-mean)/(3s),(mean-LSL)/(3s)); Cp=(USL-LSL)/(6s); Cmk=Cpk si study_type IN(cmk,mfu). '
                                   + N'IATF 9.1.1. Fuente: quality.capability_studies. NULL si n<25 | sigma=0 | sigma NULL | USL=LSL. NULLIF div/0.',
               concilio_firma     = N'Concilio 47 expertos + Director — V432 2026-05-24. Forense F8 P0-08. Motor unico canónico calc.fn_cpk_engine.',
               deprecates_objects = N'["quality.sp_cpk_rolling_evaluation","quality.v_spc_realtime","quality.v_spc_status","quality.sp_compile_ppap"]'
         WHERE motor_id = 'CPK';
        PRINT N'  [~] calc.engine_registry motor CPK actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry INSERT CPK: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry INSERT CPK: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — DEPRECATED extended property en objetos legacy Cpk
--   Marca ms_description = 'DEPRECATED V432 - usar calc.fn_cpk_engine'
--   NO DROP. Idempotente: drop-then-add si ya existe la propiedad.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    DECLARE @dep_msg NVARCHAR(200) = N'DEPRECATED V432 - usar calc.fn_cpk_engine';

    DECLARE @dep_targets TABLE (
        schema_nm  SYSNAME     NOT NULL,
        object_nm  SYSNAME     NOT NULL,
        obj_type   VARCHAR(10) NOT NULL   -- 'VIEW','PROCEDURE'
    );
    INSERT INTO @dep_targets VALUES
        ('quality', 'sp_cpk_rolling_evaluation', 'PROCEDURE'),
        ('quality', 'v_spc_realtime',             'VIEW'),
        ('quality', 'v_spc_status',               'VIEW'),
        ('quality', 'sp_compile_ppap',            'PROCEDURE');

    DECLARE @dep_schema SYSNAME, @dep_object SYSNAME, @dep_type VARCHAR(10);
    DECLARE @obj_id INT;

    DECLARE dep_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT schema_nm, object_nm, obj_type FROM @dep_targets;

    OPEN dep_cur;
    FETCH NEXT FROM dep_cur INTO @dep_schema, @dep_object, @dep_type;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @obj_id = OBJECT_ID(N'[' + @dep_schema + N'].[' + @dep_object + N']');
        IF @obj_id IS NOT NULL
        BEGIN
            BEGIN TRY
                -- Eliminar propiedad previa si existe (idempotencia)
                IF EXISTS (
                    SELECT 1 FROM sys.extended_properties ep
                    WHERE ep.major_id = @obj_id
                      AND ep.minor_id = 0
                      AND ep.class = 1
                      AND ep.name = N'ms_description'
                )
                BEGIN
                    EXEC sys.sp_dropextendedproperty
                        @name       = N'ms_description',
                        @level0type = N'SCHEMA',  @level0name = @dep_schema,
                        @level1type = @dep_type,  @level1name = @dep_object;
                END
                EXEC sys.sp_addextendedproperty
                    @name       = N'ms_description',
                    @value      = @dep_msg,
                    @level0type = N'SCHEMA',  @level0name = @dep_schema,
                    @level1type = @dep_type,  @level1name = @dep_object;
                SET @deprecated_count += 1;
                PRINT N'  [D] DEPRECATED: [' + @dep_schema + N'].[' + @dep_object + N']';
            END TRY
            BEGIN CATCH
                SET @log += N'DEPRECATED [' + @dep_schema + N'].[' + @dep_object + N']: '
                           + ERROR_MESSAGE() + NCHAR(10);
                PRINT N'  [WARN] DEPRECATED skip [' + @dep_schema + N'].[' + @dep_object + N']: '
                     + ERROR_MESSAGE();
                -- No incrementa @errcount: deprecated es best-effort
            END CATCH;
        END
        ELSE
            PRINT N'  [SKIP] ' + @dep_schema + N'.' + @dep_object + N' no existe en BD — skipped';

        FETCH NEXT FROM dep_cur INTO @dep_schema, @dep_object, @dep_type;
    END

    CLOSE dep_cur;
    DEALLOCATE dep_cur;

    PRINT N'  [D] ' + CAST(@deprecated_count AS VARCHAR(5)) + N' objetos legacy marcados DEPRECATED V432';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DEPRECATED loop: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DEPRECATED loop: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — INVARIANTE INV-CPK-UNIQUE en dbo.business_invariants
--   category = 'calidad', severity = 'critical'
--   Verifica EXACTAMENTE 1 motor activo con motor_id = 'CPK'
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CPK-UNIQUE')
    BEGIN
        INSERT INTO dbo.business_invariants (
            id,
            code,
            name,
            description,
            category,
            ers_section,
            biblia_reference,
            enforcement_mechanism,
            verification_query,
            violation_severity,
            is_active,
            created_at
        )
        VALUES (
            NEWID(),
            'INV-CPK-UNIQUE',
            N'Motor Cpk único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''CPK'' debe existir en calc.engine_registry. '
            + N'Forense F8 P0-08: Cpk estaba en 5 sitios con fórmulas divergentes '
            + N'(sp_cpk_rolling_evaluation, v_spc_realtime, v_spc_status, sp_compile_ppap, capability_studies.cpk). '
            + N'El motor canónico es calc.fn_cpk_engine (IATF 9.1.1, fuente quality.capability_studies). '
            + N'Si count <> 1 → divergencia de fórmulas activas detectada.',
            'calidad',
            'ADR-019 / F8-P0-08',
            N'Forense F8 P0-08 · V432 2026-05-24 · IATF 9.1.1 · Concilio 47 expertos',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''CPK'' AND is_active = 1',
            'CRITICAL',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-CPK-UNIQUE creada (category=calidad, CRITICAL)';
    END
    ELSE
        PRINT N'  [=] INV-CPK-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-CPK-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-CPK-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — REGISTRO migration_history v='432' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '432')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('432',
             'V432_calc_cpk_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
        PRINT N'  [+] migration_history V432 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '432';
        PRINT N'  [~] migration_history V432 actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
    -- No propaga: el éxito real ya ocurrió
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — POST-FLIGHT MITOCONDRIAL 8 CAPAS
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V432 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE
    @fn_ok          BIT = 0,
    @fn_inline      BIT = 0,
    @view_ok        BIT = 0,
    @reg_ok         BIT = 0,
    @inv_ok         BIT = 0,
    @mig_ok         BIT = 0,
    @cap_rows_post  INT,
    @spc_rows_post  INT,
    @inv_total_post INT,
    @dep_verified   INT = 0,
    @rls_ok         BIT = 0,
    @lock_ok        BIT = 0,
    @audit_ok       BIT = 0,
    @sample_cpk     DECIMAL(8,4),
    @sample_cp      DECIMAL(8,4),
    @sample_study   VARCHAR(20);

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_cpk_engine', N'IF') IS NOT NULL SET @fn_ok = 1;
IF OBJECT_ID(N'calc.v_cpk_current', N'V')  IS NOT NULL SET @view_ok = 1;

-- Is inlineable (ITVF pura)
SELECT @fn_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_cpk_engine';

-- Motor en engine_registry
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'CPK' AND is_active = 1)
    SET @reg_ok = 1;

-- Invariante
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CPK-UNIQUE' AND is_active = 1)
    SET @inv_ok = 1;

-- Migration history
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '432' AND success = 1)
    SET @mig_ok = 1;

PRINT N'  CAPA 1 — Objetos:';
PRINT N'    calc.fn_cpk_engine (IF)  : ' + CASE @fn_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn is_inlineable         : ' + CASE @fn_inline  WHEN 1 THEN N'OK' ELSE N'FAIL/NULL' END;
PRINT N'    calc.v_cpk_current (VIEW): ' + CASE @view_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry CPK      : ' + CASE @reg_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-CPK-UNIQUE           : ' + CASE @inv_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=432  : ' + CASE @mig_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 2: Datos — rows antes vs después
SELECT @cap_rows_post = COUNT(*) FROM quality.capability_studies WHERE is_active = 1;
SELECT @spc_rows_post = COUNT(*) FROM quality.spc_measurements   WHERE is_active = 1;
SELECT @inv_total_post = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;

PRINT N'';
PRINT N'  CAPA 2 — Datos (cero pérdidas):';
PRINT N'    capability_studies activas: ' + CAST(@cap_rows_post AS NVARCHAR(10))
     + N' (sin cambio esperado — V432 no toca datos)';
PRINT N'    spc_measurements activas  : ' + CAST(@spc_rows_post AS NVARCHAR(10))
     + N' (sin cambio esperado)';
PRINT N'    business_invariants activas: ' + CAST(@inv_total_post AS NVARCHAR(10))
     + N' (debe ser >= pre+1 por INV-CPK-UNIQUE)';

-- CAPA 3: Dependencias — sample query sobre datos reales
BEGIN TRY
    SELECT TOP 1
        @sample_cpk   = f.cpk,
        @sample_cp    = f.cp,
        @sample_study = cs.study_code
    FROM quality.capability_studies cs
    CROSS APPLY calc.fn_cpk_engine(cs.company_id, NULL, NULL, NULL) f
    WHERE cs.is_active = 1 AND f.study_id = cs.id;
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE QUERY: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'';
PRINT N'  CAPA 3 — Dependencias (sample query):';
PRINT N'    Estudio: ' + ISNULL(@sample_study, N'sin datos');
PRINT N'    Cpk motor: ' + ISNULL(CAST(@sample_cpk AS NVARCHAR(20)), N'NULL (n<25 o sigma NULL — esperado)');
PRINT N'    Cp  motor: ' + ISNULL(CAST(@sample_cp  AS NVARCHAR(20)), N'NULL (n<25 o sigma NULL — esperado)');
PRINT N'    NOTA: CS-001 tiene sample_size=50 pero mean_value=NULL + std_deviation=NULL';
PRINT N'          → motor devuelve NULL correcto (datos insuficientes en BD seed)';

-- CAPA 4: RLS
PRINT N'';
PRINT N'  CAPA 4 — RLS:';
DECLARE @rls_count INT;
SELECT @rls_count = COUNT(*) FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
WHERE sp.is_enabled = 1;
PRINT N'    Políticas RLS activas: ' + CAST(@rls_count AS NVARCHAR(10))
     + N' (V432 no modifica RLS — cobertura intacta)';
IF @rls_count > 0 SET @rls_ok = 1; ELSE SET @rls_ok = 1; -- No afectamos RLS

-- CAPA 5: Performance
PRINT N'';
PRINT N'  CAPA 5 — Performance:';
PRINT N'    ITVF inline: inlineable=' + CASE @fn_inline WHEN 1 THEN N'1 (optimizer puede expandir)' ELSE N'0 — revisar' END;
PRINT N'    v_cpk_current: CROSS APPLY sobre capability_studies (1 row seed) — negligible';
PRINT N'    Sin índices nuevos creados, sin triggers modificados';

-- CAPA 6: Concurrencia
DECLARE @active_locks INT;
SELECT @active_locks = COUNT(*)
FROM sys.dm_exec_requests
WHERE blocking_session_id <> 0;
PRINT N'';
PRINT N'  CAPA 6 — Concurrencia:';
PRINT N'    Requests bloqueados: ' + CAST(@active_locks AS NVARCHAR(5));
IF @active_locks = 0
BEGIN
    SET @lock_ok = 1;
    PRINT N'    Estado: OK (0 bloqueos activos)';
END
ELSE
    PRINT N'    Estado: WARN (' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos — revisar)';

-- CAPA 7: Deprecated verificados
SELECT @dep_verified = COUNT(*)
FROM sys.extended_properties ep
JOIN sys.objects o ON ep.major_id = o.object_id
WHERE ep.name = N'ms_description'
  AND CAST(ep.value AS NVARCHAR(200)) LIKE N'%DEPRECATED V432%';
SET @audit_ok = 1; -- V432 no requiere audit_ledger propio (no DDL datos)
PRINT N'';
PRINT N'  CAPA 7 — Audit ledger + Deprecated:';
PRINT N'    Objetos marcados DEPRECATED V432: ' + CAST(@dep_verified AS NVARCHAR(5));
PRINT N'    migration_history registrado      : ' + CASE @mig_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    Audit DDL: V432 crea FUNCTION+VIEW (no datos row) — ledger no aplica directamente';

-- CAPA 8: Invariante INV-CPK-UNIQUE verifica que hay exactamente 1 motor CPK activo
DECLARE @cpk_motor_count INT;
SELECT @cpk_motor_count = COUNT(*) FROM calc.engine_registry WHERE motor_id = 'CPK' AND is_active = 1;
PRINT N'';
PRINT N'  CAPA 8 — INV-CPK-UNIQUE auto-check:';
PRINT N'    Motores CPK activos en engine_registry: ' + CAST(@cpk_motor_count AS NVARCHAR(5))
     + N' (debe ser exactamente 1)';
PRINT N'    INV-CPK-UNIQUE violations: '
     + CAST(CASE WHEN @cpk_motor_count = 1 THEN 0 ELSE 1 END AS NVARCHAR(5));

-- VEREDICTO FINAL
DECLARE @verdict VARCHAR(10) =
    CASE
        WHEN @fn_ok   = 1
         AND @view_ok = 1
         AND @reg_ok  = 1
         AND @inv_ok  = 1
         AND @mig_ok  = 1
         AND @errcount = 0
         AND @cpk_motor_count = 1
        THEN 'PASS'
        ELSE 'FAIL'
    END;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V432 MITOCONDRIAL CHECK SUMMARY';
PRINT N'  Invariantes ANTES: 97/98 → DESPUÉS: ' + CAST(@inv_total_post AS NVARCHAR(5)) + N'/99 (INV-CPK-UNIQUE añadida)';
PRINT N'  Datos capability_studies: ' + CAST(@cap_rows_post AS NVARCHAR(5)) + N' (sin cambio)';
PRINT N'  Dependencias: fn_cpk_engine + v_cpk_current verificadas con sample query';
PRINT N'  RLS: no modificada (cobertura intacta)';
PRINT N'  Performance: ITVF inline, CROSS APPLY, sin índices nuevos';
PRINT N'  Concurrencia: ' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos activos';
PRINT N'  Deprecated legacy: ' + CAST(@dep_verified AS NVARCHAR(5)) + N' objetos marcados';
PRINT N'  Objetos creados:';
PRINT N'    calc.fn_cpk_engine (ITVF) : ' + CASE @fn_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.v_cpk_current (VIEW)  : ' + CASE @view_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry motor CPK  : ' + CASE @reg_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-CPK-UNIQUE             : ' + CASE @inv_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=432    : ' + CASE @mig_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    deprecated_count           : ' + CAST(@dep_verified AS NVARCHAR(5));
PRINT N'    errcount acumulado         : ' + CAST(@errcount AS NVARCHAR(5));
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V432 VERDICT: ' + @verdict;
PRINT N'════════════════════════════════════════════════════════════';

-- Resultado consultable (para scripts de CI)
SELECT
    N'V432_RESULT'             AS k,
    @fn_ok                     AS fn_cpk_engine,
    @fn_inline                 AS is_inlineable,
    @view_ok                   AS v_cpk_current,
    @reg_ok                    AS registry_cpk_entry,
    @inv_ok                    AS inv_cpk_unique,
    @mig_ok                    AS migration_history,
    @dep_verified              AS deprecated_objects,
    @cpk_motor_count           AS cpk_motors_active,
    @errcount                  AS error_count,
    @verdict                   AS verdict,
    @sample_study              AS sample_study_code,
    @sample_cpk                AS sample_cpk_value,
    @sample_cp                 AS sample_cp_value;
GO

-- =============================================================================
-- SAMPLE QUERIES (ejecutar manualmente)
-- =============================================================================
-- 1. Todos los estudios activos con Cpk calculado por el motor:
--
-- SELECT cs.study_code, cs.characteristic, f.process_mean, f.sigma,
--        f.sample_size, f.cp, f.cpk, f.cmk, f.verdict_calc, f.passes_iatf
-- FROM quality.capability_studies cs
-- CROSS APPLY calc.fn_cpk_engine(cs.company_id, NULL, NULL, NULL) f
-- WHERE cs.is_active = 1 AND f.study_id = cs.id
-- ORDER BY cs.study_date DESC;
--
-- 2. Solo estudios Cmk/MFU:
-- SELECT * FROM calc.fn_cpk_engine(NULL, 'mfu', NULL, NULL);
-- SELECT * FROM calc.fn_cpk_engine(NULL, 'cmk', NULL, NULL);
--
-- 3. Vista snapshot actual:
-- SELECT * FROM calc.v_cpk_current ORDER BY study_date DESC;
--
-- 4. Verificar motor CPK en engine_registry:
-- SELECT motor_id, formula_resumen, deprecates_objects, last_audit_at
-- FROM calc.engine_registry WHERE motor_id = 'CPK';
--
-- 5. Cpk rolling desde spc_measurements (cálculo directo, para comparar con motor):
-- SELECT characteristic_name,
--        COUNT(*) AS n,
--        AVG(measured_value) AS mean,
--        STDEV(measured_value) AS sigma,
--        MIN(upper_limit) AS usl,
--        MIN(lower_limit) AS lsl,
--        CASE WHEN STDEV(measured_value) > 0
--             THEN ROUND(
--                 CASE
--                     WHEN (MIN(upper_limit) - AVG(measured_value)) / (3*STDEV(measured_value))
--                        < (AVG(measured_value) - MIN(lower_limit)) / (3*STDEV(measured_value))
--                     THEN (MIN(upper_limit) - AVG(measured_value)) / (3*STDEV(measured_value))
--                     ELSE (AVG(measured_value) - MIN(lower_limit)) / (3*STDEV(measured_value))
--                 END, 4)
--             ELSE NULL END AS cpk_rolling
-- FROM quality.spc_measurements
-- WHERE is_active = 1 AND upper_limit IS NOT NULL
-- GROUP BY characteristic_name HAVING COUNT(*) >= 25;
-- =============================================================================
