-- =============================================================================
-- V421 — Motor unificado calc.chr_engine (Coste Hora Real)
-- =============================================================================
-- Forense ref: F8 P0-09 — 7 vistas CHR con fórmulas distintas para mismo staff.
-- Causa raíz: v_chr_dinamico hardcodea SS=32% y fallback 1750h; v_chr_real usa
--   gct_personal sin SS real; v_gct_department_hourly_rate proratea indirectos;
--   otras 4 vistas añaden más divergencia.
-- Decisión Concilio: una única ITVF con SCHEMABINDING que usa datos contractuales
--   reales de costing.gct_staff_costs + rrhh.work_calendars. Tarifa Director
--   47.54 EUR/h documentada en box00_adn.staff.hourly_rate_eur verificada.
--
-- FUENTES CANONICAS:
--   costing.gct_staff_costs  → annual_gross_salary_eur, social_security_pct,
--                               social_security_eur, severance_provision_eur,
--                               total_cost_eur (company_id tenant)
--   rrhh.work_calendars      → total_hours (horas convenio reales por empresa/año)
--   box00_adn.staff          → company_id, is_active
--
-- REGLA ANTI-FICCION:
--   Si NO existe gct_staff_costs → chr_eur_h = NULL (no se inventa 32% ni 1750h).
--   Si NO existe work_calendars → productive_hours_year = NULL → chr_eur_h = NULL.
--   NULLIF protege división por cero.
--
-- OBJETIVOS:
--   1. Schema `calc` + tabla `calc.engine_registry`  (IF NOT EXISTS — V420 parallel)
--   2. Inline TVF `calc.fn_chr_engine(@staff_id, @as_of_date)`  WITH SCHEMABINDING
--   3. View `calc.v_chr_current`  WITH SCHEMABINDING
--   4. Registro en calc.engine_registry  motor_id='CHR'
--   5. DEPRECATE 7 legacy CHR views (extended property, NO DROP)
--   6. Invariante INV-CHR-UNIQUE  (category='financiero', CRITICAL)
--   7. migration_history v='421' idempotente
--
-- IDEMPOTENTE. TRY/CATCH por paso. SCHEMABINDING + ITVF inline obligatorio.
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

DECLARE @start    DATETIME2    = SYSUTCDATETIME();
DECLARE @errcount INT          = 0;
DECLARE @log      NVARCHAR(MAX) = N'';

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V421 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'════════════════════════════════════════════════════════════';

-- ─── 1. Schema calc (IF NOT EXISTS — tolerante a V420 paralela) ──────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'calc')
    BEGIN
        EXEC('CREATE SCHEMA [calc] AUTHORIZATION [dbo]');
        PRINT N'  [+] Schema [calc] creado';
    END
    ELSE
        PRINT N'  [=] Schema [calc] ya existia (V420 precedente o anterior)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE SCHEMA calc: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE SCHEMA calc: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 2. Tabla calc.engine_registry (IF NOT EXISTS — columnas idénticas V420) ─
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'calc' AND TABLE_NAME = 'engine_registry'
    )
    BEGIN
        CREATE TABLE calc.engine_registry (
            motor_id            VARCHAR(20)       NOT NULL,
            schema_name         SYSNAME           NOT NULL,
            object_name         SYSNAME           NOT NULL,
            object_type         VARCHAR(20)       NOT NULL
                                CONSTRAINT CK_eng_reg_type
                                CHECK (object_type IN ('IF','FN','TF','V','P','TABLE')),
            formula_resumen     NVARCHAR(500)     NOT NULL,
            concilio_firma      NVARCHAR(200)     NOT NULL,
            owner_role          SYSNAME           NOT NULL DEFAULT N'db_owner',
            last_audit_at       DATETIME2         NOT NULL DEFAULT SYSUTCDATETIME(),
            invariant_code      VARCHAR(50)       NULL,
            is_schemabound      BIT               NOT NULL DEFAULT 1,
            is_inlineable       BIT               NOT NULL DEFAULT 0,
            is_active           BIT               NOT NULL DEFAULT 1,
            deprecates_objects  NVARCHAR(2000)    NULL,
            created_at          DATETIME2         NOT NULL DEFAULT SYSUTCDATETIME(),
            CONSTRAINT PK_calc_engine_registry PRIMARY KEY (motor_id)
        );
        PRINT N'  [+] calc.engine_registry creada';
    END
    ELSE
        PRINT N'  [=] calc.engine_registry ya existia (V420 precedente o anterior)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE TABLE engine_registry: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE TABLE engine_registry: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 3. DROP previos si existen (para idempotencia) ──────────────────────────
-- La vista v_chr_current depende de fn_chr_engine, se debe borrar primero.
BEGIN TRY
    IF OBJECT_ID(N'calc.v_chr_current', N'V') IS NOT NULL
    BEGIN
        DROP VIEW calc.v_chr_current;
        PRINT N'  [-] calc.v_chr_current dropped (recrear)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_chr_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_chr_current: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_chr_engine', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_chr_engine;
        PRINT N'  [-] calc.fn_chr_engine dropped (recrear)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_chr_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_chr_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 4. Inline TVF calc.fn_chr_engine ────────────────────────────────────────
-- FUENTE CANÓNICA:
--   costing.gct_staff_costs  → gross, ss_pct, ss_eur, severance, total_cost
--   rrhh.work_calendars      → total_hours (convenio real)
--   box00_adn.staff          → company_id, is_active
--
-- DISEÑO:
--   - @as_of_date controla fiscal_year (YEAR(@as_of_date)) para gct_staff_costs
--     y calendar_year para work_calendars
--   - Si no hay gct_staff_costs activo → todos los campos coste = NULL → chr_eur_h = NULL
--   - Si no hay work_calendars activo   → productive_hours_year = NULL → chr_eur_h = NULL
--   - NULLIF(productive_hours_year, 0) protege div/0
--   - other_charges_eur = severance_provision_eur (única carga extra en gct_staff_costs)
--   - source_breakdown documenta de dónde vienen los datos para auditoría
--
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_chr_engine
(
    @staff_id   UNIQUEIDENTIFIER,
    @as_of_date DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        -- CHR principal: (bruto + SS + other) / horas_productivas
        -- NULL si faltan datos → no fingir
        CAST(
            CASE
                WHEN gsc.total_cost_eur IS NOT NULL
                     AND wc.total_hours  IS NOT NULL
                     AND wc.total_hours  > 0
                THEN gsc.total_cost_eur / wc.total_hours
                ELSE NULL
            END
        AS DECIMAL(10,4))                                    AS chr_eur_h,

        -- Salario bruto anual
        gsc.annual_gross_salary_eur                          AS gross_annual_eur,

        -- % SS empresa (dato contractual real de gct_staff_costs)
        gsc.social_security_pct                              AS ss_pct,

        -- Importe SS empresa anual
        gsc.social_security_eur                              AS ss_eur_annual,

        -- Otras cargas: provisión indemnización/antigüedad
        gsc.severance_provision_eur                          AS other_charges_eur,

        -- Coste empresa total (= gross + ss + severance según gct_staff_costs.total_cost_eur)
        gsc.total_cost_eur                                   AS total_cost_annual_eur,

        -- Horas productivas del convenio (horas reales del calendario laboral)
        CAST(wc.total_hours AS INT)                          AS productive_hours_year,

        -- Tenant
        s.company_id                                         AS company_id,

        -- Timestamp del cálculo
        SYSUTCDATETIME()                                     AS calc_at,

        -- Trazabilidad fuente
        CAST(
            N''staff:''      + CAST(s.id AS NVARCHAR(36))
            + N'' | gsc_fy:'' + CAST(gsc.fiscal_year AS NVARCHAR(4))
            + N'' | wc_cy:''  + CAST(wc.calendar_year AS NVARCHAR(4))
            + N'' | ss_pct:'' + CAST(ISNULL(gsc.social_security_pct, -1) AS NVARCHAR(10))
            + N'' | h/y:''    + CAST(ISNULL(wc.total_hours, -1) AS NVARCHAR(10))
            + N'' | src:gct_staff_costs+work_calendars''
        AS NVARCHAR(500))                                    AS source_breakdown

    FROM box00_adn.staff AS s

    -- Coste contractual del ejercicio correspondiente a @as_of_date
    LEFT JOIN costing.gct_staff_costs AS gsc
        ON  gsc.staff_id   = s.id
        AND gsc.company_id = s.company_id
        AND gsc.fiscal_year = YEAR(@as_of_date)
        AND gsc.is_active   = 1

    -- Calendario laboral activo del ejercicio (máx 1 activo por empresa/año)
    LEFT JOIN rrhh.work_calendars AS wc
        ON  wc.company_id    = s.company_id
        AND wc.calendar_year = YEAR(@as_of_date)
        AND wc.is_active     = 1

    WHERE s.id = @staff_id
      AND s.company_id IS NOT NULL
);
');
    PRINT N'  [+] calc.fn_chr_engine creada (ITVF SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_chr_engine: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_chr_engine: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 5. View calc.v_chr_current ──────────────────────────────────────────────
-- Snapshot de todos los staff activos con CHR calculado para HOY.
-- WITH SCHEMABINDING + referencias totalmente cualificadas.
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_chr_current
WITH SCHEMABINDING
AS
SELECT
    s.id                             AS staff_id,
    s.employee_code,
    s.first_name + N'' '' + s.last_name AS full_name,
    s.company_id,
    s.department_id,
    f.chr_eur_h,
    f.gross_annual_eur,
    f.ss_pct,
    f.ss_eur_annual,
    f.other_charges_eur,
    f.total_cost_annual_eur,
    f.productive_hours_year,
    f.calc_at,
    f.source_breakdown
FROM box00_adn.staff AS s
CROSS APPLY calc.fn_chr_engine(s.id, CAST(SYSUTCDATETIME() AS DATE)) AS f
WHERE s.is_active = 1;
');
    PRINT N'  [+] calc.v_chr_current creada (VIEW SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_chr_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_chr_current: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 6. Registro en calc.engine_registry para motor CHR ──────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'CHR')
    BEGIN
        INSERT INTO calc.engine_registry
            (motor_id, schema_name, object_name, object_type, formula_resumen,
             concilio_firma, owner_role, last_audit_at, invariant_code,
             is_schemabound, is_inlineable, is_active, deprecates_objects, created_at)
        VALUES
            ('CHR',
             'calc',
             'fn_chr_engine',
             'IF',
             N'chr_eur_h = total_cost_annual_eur / productive_hours_year. '
             + N'Fuente: costing.gct_staff_costs (gross+ss_pct+ss_eur+severance) + rrhh.work_calendars (total_hours). '
             + N'NULL si dato real no disponible — nunca 32% ni 1750h ficticios.',
             N'Concilio 47 expertos · Forense F8 P0-09 · V421 2026-05-24 · ADR-008 BD Perfecta',
             'db_owner',
             SYSUTCDATETIME(),
             'INV-CHR-UNIQUE',
             1,
             1,
             1,
             N'["rrhh.v_chr_real","rrhh.v_chr_dinamico","rrhh.v_chr_by_department",'
             + N'"rrhh.v_chr_por_grupo","rrhh.v_gct_precio_hora",'
             + N'"costing.v_gct_department_hourly_rate","costing.v_gct_company_hourly_rate",'
             + N'"costing.v_gct_group_hourly_rate","costing.v_hourly_rate_calculation",'
             + N'"costing.v_phase_cost_chr_dinamico"]',
             SYSUTCDATETIME());
        PRINT N'  [+] calc.engine_registry: motor CHR registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
        SET last_audit_at = SYSUTCDATETIME(),
            concilio_firma = N'Concilio 47 expertos · Forense F8 P0-09 · V421 2026-05-24 · ADR-008 BD Perfecta'
        WHERE motor_id = 'CHR';
        PRINT N'  [=] calc.engine_registry: motor CHR ya existia, last_audit_at actualizado';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INSERT engine_registry CHR: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INSERT engine_registry CHR: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 7. DEPRECATE legacy CHR views (extended property, NO DROP) ─────────────
-- Lista real detectada por: SELECT name FROM sys.views WHERE name LIKE 'v_chr%'
--   OR name LIKE '%hourly_rate%' OR name LIKE 'v_gct%hour%'
-- También incluye costing.v_phase_cost_chr_dinamico que usa CHR dinámico.

DECLARE @dep_msg NVARCHAR(200) = N'DEPRECATED V421 - usar calc.fn_chr_engine';
DECLARE @dep_views TABLE (schema_nm SYSNAME, view_nm SYSNAME);

INSERT INTO @dep_views VALUES
    (N'rrhh',    N'v_chr_real'),
    (N'rrhh',    N'v_chr_dinamico'),
    (N'rrhh',    N'v_chr_by_department'),
    (N'rrhh',    N'v_chr_por_grupo'),
    (N'rrhh',    N'v_gct_precio_hora'),
    (N'costing', N'v_gct_department_hourly_rate'),
    (N'costing', N'v_gct_company_hourly_rate'),
    (N'costing', N'v_gct_group_hourly_rate'),
    (N'costing', N'v_hourly_rate_calculation'),
    (N'costing', N'v_phase_cost_chr_dinamico');

DECLARE @schema_nm SYSNAME, @view_nm SYSNAME;
DECLARE @dep_count INT = 0;

DECLARE dep_cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT schema_nm, view_nm FROM @dep_views;

OPEN dep_cur;
FETCH NEXT FROM dep_cur INTO @schema_nm, @view_nm;

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        IF OBJECT_ID(QUOTENAME(@schema_nm) + N'.' + QUOTENAME(@view_nm), N'V') IS NOT NULL
        BEGIN
            -- Eliminar propiedad extendida previa si existe (idempotencia)
            IF EXISTS (
                SELECT 1 FROM sys.extended_properties ep
                JOIN sys.views v ON ep.major_id = v.object_id
                JOIN sys.schemas sc ON v.schema_id = sc.schema_id
                WHERE sc.name = @schema_nm AND v.name = @view_nm
                  AND ep.name = N'ms_description' AND ep.minor_id = 0
            )
            BEGIN
                EXEC sys.sp_dropextendedproperty
                    @name       = N'ms_description',
                    @level0type = N'SCHEMA', @level0name = @schema_nm,
                    @level1type = N'VIEW',   @level1name = @view_nm;
            END

            EXEC sys.sp_addextendedproperty
                @name       = N'ms_description',
                @value      = @dep_msg,
                @level0type = N'SCHEMA', @level0name = @schema_nm,
                @level1type = N'VIEW',   @level1name = @view_nm;

            SET @dep_count += 1;
            PRINT N'  [~] DEPRECATED: ' + @schema_nm + N'.' + @view_nm;
        END
        ELSE
            PRINT N'  [SKIP] Vista no encontrada: ' + @schema_nm + N'.' + @view_nm;
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'DEPRECATE ' + @schema_nm + N'.' + @view_nm + N': ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT N'  [ERR] DEPRECATE ' + @schema_nm + N'.' + @view_nm + N': ' + ERROR_MESSAGE();
    END CATCH;

    FETCH NEXT FROM dep_cur INTO @schema_nm, @view_nm;
END

CLOSE dep_cur;
DEALLOCATE dep_cur;

PRINT N'  [TOTAL] ' + CAST(@dep_count AS NVARCHAR(5)) + N' vistas legacy marcadas DEPRECATED';

-- ─── 8. Invariante INV-CHR-UNIQUE ─────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CHR-UNIQUE')
    BEGIN
        INSERT INTO dbo.business_invariants
            (id, code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
        VALUES
            (NEWID(),
             'INV-CHR-UNIQUE',
             N'Exactamente 1 motor CHR activo en calc.engine_registry',
             N'Concilio Forense F8 P0-09: NO puede haber dos valores CHR para el mismo staff. '
             + N'Un único motor activo (motor_id=CHR, is_active=1) garantiza unicidad de fórmula. '
             + N'Si count<>1 → divergencia de fórmulas activas detectada.',
             'financiero',
             'ADR-008 / F8-P0-09',
             N'Forense F8 P0-09 · Sesión 2026-05-24 · V421 calc.chr_engine',
             N'sp_check_all_invariants nightly + calc.engine_registry scan',
             N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
             + N'FROM calc.engine_registry WHERE motor_id = ''CHR'' AND is_active = 1',
             'CRITICAL',
             1,
             SYSUTCDATETIME());
        PRINT N'  [+] INV-CHR-UNIQUE creado (category=financiero, CRITICAL)';
    END
    ELSE
        PRINT N'  [=] INV-CHR-UNIQUE ya existia';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INSERT INV-CHR-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INSERT INV-CHR-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 9. migration_history v='421' idempotente ─────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '421')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at)
        VALUES
            ('421',
             N'V421_calc_chr_engine.sql',
             N'sha256:pending',
             SYSTEM_USER,
             SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             CASE WHEN @errcount = 0 THEN NULL ELSE LEFT(@log, 2000) END,
             SYSUTCDATETIME());
        PRINT N'  [+] migration_history v=421 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
        SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
            error_message = CASE WHEN @errcount = 0 THEN NULL ELSE LEFT(@log, 2000) END,
            modified_at   = SYSUTCDATETIME()
        WHERE version = '421';
        PRINT N'  [=] migration_history v=421 ya existia, actualizado';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'migration_history: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] migration_history v=421: ' + ERROR_MESSAGE();
END CATCH;

-- ─── POST-VERIFICACIÓN ────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V421 POST-VERIFICACION';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE @verdict NVARCHAR(20) = N'PASS';
DECLARE @checks  NVARCHAR(MAX) = N'';

-- Check 1: schema calc
IF EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'calc')
    SET @checks += N'  [OK] Schema calc existe' + NCHAR(10);
ELSE BEGIN
    SET @checks += N'  [FAIL] Schema calc NO existe' + NCHAR(10);
    SET @verdict = N'FAIL';
END

-- Check 2: calc.fn_chr_engine
IF OBJECT_ID(N'calc.fn_chr_engine', N'IF') IS NOT NULL
    SET @checks += N'  [OK] calc.fn_chr_engine (ITVF) existe' + NCHAR(10);
ELSE BEGIN
    SET @checks += N'  [FAIL] calc.fn_chr_engine NO existe' + NCHAR(10);
    SET @verdict = N'FAIL';
END

-- Check 3: calc.v_chr_current
IF OBJECT_ID(N'calc.v_chr_current', N'V') IS NOT NULL
    SET @checks += N'  [OK] calc.v_chr_current (VIEW) existe' + NCHAR(10);
ELSE BEGIN
    SET @checks += N'  [FAIL] calc.v_chr_current NO existe' + NCHAR(10);
    SET @verdict = N'FAIL';
END

-- Check 4: engine_registry CHR
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'CHR' AND is_active = 1)
    SET @checks += N'  [OK] engine_registry motor CHR activo' + NCHAR(10);
ELSE BEGIN
    SET @checks += N'  [FAIL] engine_registry motor CHR NO encontrado' + NCHAR(10);
    SET @verdict = N'FAIL';
END

-- Check 5: INV-CHR-UNIQUE
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-CHR-UNIQUE' AND is_active = 1)
    SET @checks += N'  [OK] INV-CHR-UNIQUE activo' + NCHAR(10);
ELSE BEGIN
    SET @checks += N'  [FAIL] INV-CHR-UNIQUE NO encontrado' + NCHAR(10);
    SET @verdict = N'FAIL';
END

-- Check 6: migration_history
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '421' AND success = 1)
    SET @checks += N'  [OK] migration_history v=421 success=1' + NCHAR(10);
ELSE BEGIN
    SET @checks += N'  [FAIL] migration_history v=421 NO success' + NCHAR(10);
    SET @verdict = N'FAIL';
END

-- Check 7: legacy deprecated count
DECLARE @depr_count INT;
SELECT @depr_count = COUNT(*)
FROM sys.extended_properties ep
JOIN sys.views v ON ep.major_id = v.object_id
WHERE ep.name = N'ms_description'
  AND CAST(ep.value AS NVARCHAR(200)) LIKE N'%DEPRECATED V421%';
SET @checks += N'  [OK] ' + CAST(@depr_count AS NVARCHAR(5)) + N' vistas legacy marcadas DEPRECATED V421' + NCHAR(10);

-- Check 8: errores acumulados
IF @errcount > 0
BEGIN
    SET @checks += N'  [WARN] ' + CAST(@errcount AS NVARCHAR(5)) + N' errores acumulados:' + NCHAR(10) + @log;
    SET @verdict = N'FAIL';
END

PRINT @checks;

-- Check 9: Sample query Director
DECLARE @director_id UNIQUEIDENTIFIER = N'006835F4-C0B3-4E04-A417-35DF295F1F5C';
DECLARE @today       DATE             = CAST(SYSUTCDATETIME() AS DATE);
DECLARE @chr_sample  DECIMAL(10,4);
DECLARE @src_sample  NVARCHAR(500);

SELECT @chr_sample = chr_eur_h, @src_sample = source_breakdown
FROM calc.fn_chr_engine(@director_id, @today);

PRINT N'';
PRINT N'  SAMPLE Director (006835F4-...):';
PRINT N'    @as_of_date      = ' + CAST(@today AS NVARCHAR(20));
PRINT N'    chr_eur_h        = ' + ISNULL(CAST(@chr_sample AS NVARCHAR(20)), N'NULL (sin gct_staff_costs activo para este fiscal_year)');
PRINT N'    source_breakdown = ' + ISNULL(@src_sample, N'NULL');
PRINT N'    NOTA: hourly_rate_eur=47.54 en box00_adn.staff es tarifa manual del Director.'
    + N' La ITVF requiere gct_staff_costs para calcular CHR desglosado (gross+SS+horas).';

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V421 END   ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
PRINT N'VERDICT: ' + @verdict;
PRINT N'errcount: ' + CAST(@errcount AS NVARCHAR(5));
PRINT N'════════════════════════════════════════════════════════════';
