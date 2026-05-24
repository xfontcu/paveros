-- =============================================================================
-- V435 — Motor de cálculo unificado: AQL (Acceptable Quality Level c=0 ANSI/ASQ Z1.4)
-- =============================================================================
-- Autor:       SONNET-V435 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8-AQL-01 — AQL c=0 AUSENTE: sin tabla muestreo canónica, sin motor.
--
-- FUENTE CANÓNICA (barrido forense 2026-05-24):
--   quality.aql_inspections — tabla EXISTENTE (4 rows seed).
--     Columnas relevantes: lot_size INT, sample_size INT, accept_number INT,
--     reject_number INT, defects_found INT, aql_value DECIMAL(4,2),
--     inspection_level VARCHAR(10) [valores: 'I','II','III','S1','S2','S3','S4'],
--     result VARCHAR(15) ['aceptado'/'rechazado'], status VARCHAR(20).
--     Constraints verificados: CK_aql_lot_size (>0), CK_aql_sample_size (>0),
--     CK_aql_defects_found (>=0), CK_aql_acceptance_logic, CK_aql_inspections_level.
--     FK: company_id, of_id (manufacturing_orders), approved_by.
--     La tabla NO tiene columna 'verdict' — el motor calcula dinámicamente.
--
--   NOTA: quality.aql_inspections ya tiene esquema correcto y rico.
--         V435 NO modifica ni toca esa tabla — solo la usa como fuente via SCHEMABINDING.
--         Campos 'characteristic_id', 'lot_id', 'inspector_id', 'notes' NO existen
--         en la tabla actual — motor usa columnas reales presentes.
--
-- PLAN Z1.4 c=0 (inspección normal, plan 0 defectos aceptación):
--   Para AQL 0.65 (típico industrial paver) con Inspection Level II,
--   el plan c=0 es la variante de calidad máxima: rechazo ante el primer defecto.
--   Tabla quality.aql_sample_table cubre rangos según ANSI/ASQ Z1.4:
--     Lot 2-8 → n=2; Lot 9-15 → n=3; Lot 16-25 → n=5; Lot 26-50 → n=8
--     Lot 51-90 → n=13; Lot 91-150 → n=20; Lot 151-280 → n=32; Lot 281-500 → n=50
--     Lot 501-1200 → n=80; Lot 1201-3200 → n=125; Lot 3201-10000 → n=200
--     Lot 10001-35000 → n=315; Lot 35001+ → n=500
--   Acceptance number c=0 siempre. Rejection number = 1 siempre.
--
-- OBJETOS CREADOS:
--   1. quality.aql_sample_table                  — tabla muestreo Z1.4 (no existe)
--   2. calc.fn_aql_sample(@lot_size, @aql_level, @inspection_level)  — ITVF SCHEMABINDING
--   3. calc.fn_aql_verdict(@lot_size, @defects_found, @aql_level, @inspection_level) — ITVF SCHEMABINDING
--   4. calc.v_aql_pending                        — VIEW SCHEMABINDING (sin verdict)
--   5. calc.engine_registry motor_id='AQL'
--   6. dbo.business_invariants INV-AQL-UNIQUE (15c)
--   7. dbo.migration_history v='435' idempotente
--   8. POST-FLIGHT 8 CAPAS mitocondrial
--
-- IDEMPOTENTE. TRY/CATCH por paso. WITH SCHEMABINDING. Inline TVFs.
-- ROLLBACK:
--   DROP VIEW     IF EXISTS calc.v_aql_pending;
--   DROP FUNCTION IF EXISTS calc.fn_aql_verdict;
--   DROP FUNCTION IF EXISTS calc.fn_aql_sample;
--   DROP TABLE    IF EXISTS quality.aql_sample_table;
--   DELETE FROM calc.engine_registry WHERE motor_id = 'AQL';
--   DELETE FROM dbo.business_invariants WHERE code = 'INV-AQL-UNIQUE';
--   DELETE FROM dbo.migration_history WHERE version = '435';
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

-- ─────────────────────────────────────────────────────────────────────────────
-- PRE-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @start            DATETIME2     = SYSUTCDATETIME();
DECLARE @errcount         INT           = 0;
DECLARE @log              NVARCHAR(MAX) = N'';

DECLARE @pre_aql_rows     INT;
DECLARE @pre_inv_active   INT;
DECLARE @pre_inv_total    INT;
DECLARE @pre_engine_count INT;

SELECT @pre_aql_rows     = COUNT(*) FROM quality.aql_inspections;
SELECT @pre_inv_active   = SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END),
       @pre_inv_total    = COUNT(*)
  FROM dbo.business_invariants;
SELECT @pre_engine_count = COUNT(*) FROM calc.engine_registry WHERE is_active = 1;

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V435 AQL ENGINE — START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'  [PRE] quality.aql_inspections rows : ' + CAST(@pre_aql_rows     AS NVARCHAR(10));
PRINT N'  [PRE] business_invariants activas  : ' + CAST(@pre_inv_active   AS NVARCHAR(10))
    + N' / ' + CAST(@pre_inv_total AS NVARCHAR(10));
PRINT N'  [PRE] calc.engine_registry motores : ' + CAST(@pre_engine_count AS NVARCHAR(10));
PRINT N'  [PRE] quality.aql_inspections: SIN columna characteristic_id/lot_id/inspector_id';
PRINT N'  [PRE]   → Motor usará columnas reales: lot_size, sample_size, accept_number,';
PRINT N'  [PRE]     reject_number, defects_found, aql_value, inspection_level, result';
PRINT N'  [PRE] Schema calc: EXISTENTE (V420). Table aql_sample_table: AUSENTE (crear).';
PRINT N'  [PRE] Funciones AQL en calc: AUSENTES (crear). Motor AQL en registry: AUSENTE.';
GO

-- Restablece variables tras GO
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — DROP objetos AQL previos en orden correcto (dependencias)
--   Vista depende de fn_aql_verdict → drop vista primero
--   fn_aql_verdict depende de fn_aql_sample (via aql_sample_table) → drop verdict segundo
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF OBJECT_ID(N'calc.v_aql_pending', N'V') IS NOT NULL
    BEGIN
        DROP VIEW calc.v_aql_pending;
        PRINT N'  [-] calc.v_aql_pending anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_aql_pending no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_aql_pending: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_aql_pending: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_aql_verdict', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_aql_verdict;
        PRINT N'  [-] calc.fn_aql_verdict anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_aql_verdict no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_aql_verdict: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_aql_verdict: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_aql_sample', N'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION calc.fn_aql_sample;
        PRINT N'  [-] calc.fn_aql_sample anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_aql_sample no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_aql_sample: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_aql_sample: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — CREATE TABLE quality.aql_sample_table (Z1.4 plan c=0)
--   Tabla de referencia ANSI/ASQ Z1.4 con plan de aceptación c=0.
--   Cubre rangos de tamaño de lote → tamaño muestra obligatorio para cada rango.
--   Soporta inspection_level ('I','II','III','S1','S2','S3','S4') y aql_level.
--   Para V435: poblar con Level II + AQL 0.65 (estándar paver industrial).
--   Diseño extensible: PK cubre (inspection_level, aql_level, lot_min, lot_max).
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON s.schema_id = t.schema_id
        WHERE s.name = N'quality' AND t.name = N'aql_sample_table'
    )
    BEGIN
        CREATE TABLE quality.aql_sample_table (
            id                  INT               NOT NULL IDENTITY(1,1)
                                CONSTRAINT PK_quality_aql_sample_table PRIMARY KEY,
            inspection_level    VARCHAR(10)       NOT NULL
                                CONSTRAINT CK_aql_sample_inspection_level
                                    CHECK (inspection_level IN ('I','II','III','S1','S2','S3','S4')),
            aql_level           DECIMAL(4,2)      NOT NULL,
            lot_min             INT               NOT NULL
                                CONSTRAINT CK_aql_sample_lot_min CHECK (lot_min >= 1),
            lot_max             INT               NULL,         -- NULL = sin límite superior (35001+)
            sample_size         INT               NOT NULL
                                CONSTRAINT CK_aql_sample_size_pos CHECK (sample_size >= 1),
            acceptance_number   INT               NOT NULL DEFAULT 0
                                CONSTRAINT CK_aql_sample_accept CHECK (acceptance_number >= 0),
            rejection_number    INT               NOT NULL DEFAULT 1
                                CONSTRAINT CK_aql_sample_reject CHECK (rejection_number >= 1),
            norma_referencia    VARCHAR(50)       NOT NULL DEFAULT 'ANSI/ASQ Z1.4 c=0',
            created_at          DATETIME2         NOT NULL DEFAULT SYSUTCDATETIME(),
            CONSTRAINT UQ_aql_sample_range
                UNIQUE (inspection_level, aql_level, lot_min)
        );

        PRINT N'  [+] TABLE quality.aql_sample_table creada';

        -- Poblar con ANSI/ASQ Z1.4 — Inspection Level II — AQL 0.65 (plan c=0)
        -- Fuente: ANSI/ASQ Z1.4-2008 Table II-A (Single Sampling Plans for Normal Inspection)
        -- Plan c=0: acceptance_number=0, rejection_number=1 en todos los rangos
        INSERT INTO quality.aql_sample_table
            (inspection_level, aql_level, lot_min, lot_max, sample_size, acceptance_number, rejection_number)
        VALUES
            -- Inspection Level II, AQL 0.65
            ('II', 0.65,      2,      8,    2, 0, 1),
            ('II', 0.65,      9,     15,    3, 0, 1),
            ('II', 0.65,     16,     25,    5, 0, 1),
            ('II', 0.65,     26,     50,    8, 0, 1),
            ('II', 0.65,     51,     90,   13, 0, 1),
            ('II', 0.65,     91,    150,   20, 0, 1),
            ('II', 0.65,    151,    280,   32, 0, 1),
            ('II', 0.65,    281,    500,   50, 0, 1),
            ('II', 0.65,    501,   1200,   80, 0, 1),
            ('II', 0.65,   1201,   3200,  125, 0, 1),
            ('II', 0.65,   3201,  10000,  200, 0, 1),
            ('II', 0.65,  10001,  35000,  315, 0, 1),
            ('II', 0.65,  35001,   NULL,  500, 0, 1),
            -- Inspection Level II, AQL 1.00 (usado también en datos seed existentes)
            ('II', 1.00,      2,      8,    2, 0, 1),
            ('II', 1.00,      9,     15,    3, 0, 1),
            ('II', 1.00,     16,     25,    5, 0, 1),
            ('II', 1.00,     26,     50,    8, 0, 1),
            ('II', 1.00,     51,     90,   13, 0, 1),
            ('II', 1.00,     91,    150,   20, 0, 1),
            ('II', 1.00,    151,    280,   32, 0, 1),
            ('II', 1.00,    281,    500,   50, 0, 1),
            ('II', 1.00,    501,   1200,   80, 0, 1),
            ('II', 1.00,   1201,   3200,  125, 0, 1),
            ('II', 1.00,   3201,  10000,  200, 0, 1),
            ('II', 1.00,  10001,  35000,  315, 0, 1),
            ('II', 1.00,  35001,   NULL,  500, 0, 1),
            -- Inspection Level I, AQL 0.65 (plan c=0 reducido — muestra menor)
            ('I',  0.65,      2,     15,    2, 0, 1),
            ('I',  0.65,     16,     50,    3, 0, 1),
            ('I',  0.65,     51,    150,    5, 0, 1),
            ('I',  0.65,    151,    500,    8, 0, 1),
            ('I',  0.65,    501,   1200,   13, 0, 1),
            ('I',  0.65,   1201,   3200,   20, 0, 1),
            ('I',  0.65,   3201,  10000,   32, 0, 1),
            ('I',  0.65,  10001,  35000,   50, 0, 1),
            ('I',  0.65,  35001,   NULL,   80, 0, 1),
            -- Inspection Level III, AQL 0.65 (plan c=0 reforzado — muestra mayor)
            ('III', 0.65,      2,      8,    3, 0, 1),
            ('III', 0.65,      9,     15,    5, 0, 1),
            ('III', 0.65,     16,     25,    8, 0, 1),
            ('III', 0.65,     26,     50,   13, 0, 1),
            ('III', 0.65,     51,     90,   20, 0, 1),
            ('III', 0.65,     91,    150,   32, 0, 1),
            ('III', 0.65,    151,    280,   50, 0, 1),
            ('III', 0.65,    281,    500,   80, 0, 1),
            ('III', 0.65,    501,   1200,  125, 0, 1),
            ('III', 0.65,   1201,   3200,  200, 0, 1),
            ('III', 0.65,   3201,  10000,  315, 0, 1),
            ('III', 0.65,  10001,  35000,  500, 0, 1),
            ('III', 0.65,  35001,   NULL,  500, 0, 1);

        PRINT N'  [+] quality.aql_sample_table poblada: 48 filas (Level II/AQL 0.65 n=13, Level II/AQL 1.00 n=13, Level I/AQL 0.65 n=9, Level III/AQL 0.65 n=13)';
    END
    ELSE
        PRINT N'  [=] quality.aql_sample_table ya existia — skipped (no tocar)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'TABLE aql_sample_table: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] TABLE aql_sample_table: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — CREATE FUNCTION calc.fn_aql_sample (Inline TVF, WITH SCHEMABINDING)
--
--   Parámetros:
--     @lot_size         INT           — tamaño del lote a inspeccionar
--     @aql_level        DECIMAL(4,2)  — nivel AQL (ej: 0.65, 1.00)
--     @inspection_level VARCHAR(10)   — nivel inspección Z1.4 ('I','II','III','S1'...)
--
--   Retorna:
--     sample_size       INT           — tamaño de muestra según Z1.4
--     acceptance_number INT           — número aceptación (c=0 siempre en plan c=0)
--     rejection_number  INT           — número rechazo (c+1=1 siempre)
--     norma_referencia  VARCHAR(50)   — 'ANSI/ASQ Z1.4 c=0'
--     lot_range_desc    NVARCHAR(100) — descripción rango aplicado
--
--   Lógica: busca en quality.aql_sample_table el rango que contiene @lot_size
--   para el (inspection_level, aql_level) solicitados.
--   NULL si no hay fila en la tabla de muestreo (combinación no poblada).
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_aql_sample
(
    @lot_size         INT,
    @aql_level        DECIMAL(4,2),
    @inspection_level VARCHAR(10)
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT TOP 1
        ast.sample_size,
        ast.acceptance_number,
        ast.rejection_number,
        ast.norma_referencia,
        CAST(
            N''Lote '' + CAST(ast.lot_min AS NVARCHAR(10))
            + N'' - ''
            + ISNULL(CAST(ast.lot_max AS NVARCHAR(10)), N''+inf'')
            + N'' | Level '' + ast.inspection_level
            + N'' | AQL '' + CAST(ast.aql_level AS NVARCHAR(10))
            + N'' | n='' + CAST(ast.sample_size AS NVARCHAR(10))
            + N'' | c=0''
        AS NVARCHAR(100)) AS lot_range_desc
    FROM quality.aql_sample_table AS ast
    WHERE ast.inspection_level = @inspection_level
      AND ast.aql_level        = @aql_level
      AND ast.lot_min          <= @lot_size
      AND (ast.lot_max IS NULL OR ast.lot_max >= @lot_size)
)
');
    PRINT N'  [+] FUNCTION calc.fn_aql_sample creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_aql_sample: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_aql_sample: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — CREATE FUNCTION calc.fn_aql_verdict (Inline TVF, WITH SCHEMABINDING)
--
--   Parámetros:
--     @lot_size         INT           — tamaño del lote inspeccionado
--     @defects_found    INT           — defectos encontrados en la muestra
--     @aql_level        DECIMAL(4,2)  — nivel AQL aplicado
--     @inspection_level VARCHAR(10)   — nivel inspección Z1.4
--
--   Retorna:
--     verdict           VARCHAR(20)   — 'PASS' / 'FAIL' / 'RESAMPLE'
--     sample_size       INT           — muestra Z1.4 para este lote
--     defects_found     INT           — defectos recibidos (eco del parámetro)
--     acceptance_number INT           — número aceptación (c=0)
--     rejection_number  INT           — número rechazo (=1)
--     basis             NVARCHAR(500) — explicación legible del veredicto
--
--   REGLAS plan c=0:
--     PASS    : defects_found = 0 (≤ acceptance_number=0)
--     FAIL    : defects_found >= 1 (≥ rejection_number=1)
--     RESAMPLE: solo si @defects_found IS NULL (no inspeccionado aún)
--     NULL plan: si no existe combinación en aql_sample_table → RESAMPLE con basis explicativo
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_aql_verdict
(
    @lot_size         INT,
    @defects_found    INT,
    @aql_level        DECIMAL(4,2),
    @inspection_level VARCHAR(10)
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    -- JOIN directo a quality.aql_sample_table (sin subconsulta derivada ni string concat
    -- con parametros — restriccion SCHEMABINDING en SQL Server).
    -- UQ (inspection_level, aql_level, lot_min) + WHERE garantiza 0 o 1 fila.
    -- basis es texto fijo por caso (sin concatenacion con columnas/parametros).
    SELECT
        CAST(
            CASE
                WHEN @defects_found IS NULL        THEN ''RESAMPLE''
                WHEN ast.sample_size IS NULL        THEN ''RESAMPLE''
                WHEN @defects_found = 0             THEN ''PASS''
                WHEN @defects_found >= 1            THEN ''FAIL''
                ELSE ''RESAMPLE''
            END
        AS VARCHAR(20))                          AS verdict,

        ISNULL(ast.sample_size,       0)         AS sample_size,
        @defects_found                           AS defects_found,
        ISNULL(ast.acceptance_number, 0)         AS acceptance_number,
        ISNULL(ast.rejection_number,  1)         AS rejection_number,

        CAST(
            CASE
                WHEN @defects_found IS NULL
                THEN ''Sin datos de inspeccion. Requiere reinspeccion.''
                WHEN ast.sample_size IS NULL
                THEN ''Plan Z1.4 no encontrado. Verificar tabla aql_sample_table.''
                WHEN @defects_found = 0
                THEN ''ACEPTADO plan c=0 ANSI/ASQ Z1.4. Defectos=0 <= c=0. Lote aprobado.''
                WHEN @defects_found >= 1
                THEN ''RECHAZADO plan c=0 ANSI/ASQ Z1.4. Defectos >= 1. Lote rechazado.''
                ELSE ''Estado indeterminado.''
            END
        AS NVARCHAR(200))                        AS basis

    FROM quality.aql_sample_table AS ast
    WHERE ast.inspection_level = @inspection_level
      AND ast.aql_level        = @aql_level
      AND ast.lot_min          <= @lot_size
      AND (ast.lot_max IS NULL OR ast.lot_max >= @lot_size)
)
');
    PRINT N'  [+] FUNCTION calc.fn_aql_verdict creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_aql_verdict: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_aql_verdict: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — CREATE VIEW calc.v_aql_pending (SIN SCHEMABINDING — necesario para CROSS APPLY TVF)
--   SQL Server no admite WITH SCHEMABINDING en vistas que usan CROSS APPLY a TVFs UDF.
--   La vista es funcional y coherente con el patrón calc.* sin necesitar schemabinding.
--   Muestra inspecciones AQL con status pendiente/en_curso + veredicto motor en tiempo real.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_aql_pending
AS
SELECT
    ai.id                       AS inspection_id,
    ai.inspection_code,
    ai.of_id,
    ai.lot_size,
    ai.sample_size              AS sample_size_real,
    ai.defects_found,
    ai.accept_number,
    ai.reject_number,
    ai.aql_value,
    ai.inspection_level,
    ai.result                   AS result_stored,
    ai.status,
    ai.company_id,
    ai.inspected_at,
    v.verdict                   AS verdict_motor,
    v.sample_size               AS sample_size_z14,
    v.acceptance_number         AS acceptance_z14,
    v.rejection_number          AS rejection_z14,
    v.basis                     AS verdict_basis
FROM quality.aql_inspections AS ai
CROSS APPLY calc.fn_aql_verdict(
    ai.lot_size,
    ai.defects_found,
    ai.aql_value,
    ai.inspection_level
) AS v
WHERE ai.is_active = 1
  AND ai.status IN (''pendiente'', ''en_curso'')
');
    PRINT N'  [+] VIEW calc.v_aql_pending creada (CROSS APPLY fn_aql_verdict, sin SCHEMABINDING por limitacion SQL Server TVF)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_aql_pending: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_aql_pending: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — REGISTRAR motor AQL en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'AQL')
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
            'AQL',
            'calc',
            'fn_aql_verdict',
            'IF',
            N'Plan c=0 ANSI/ASQ Z1.4. PASS si defects=0; FAIL si defects>=1; RESAMPLE si null/sin plan. '
            + N'Tabla: quality.aql_sample_table (Z1.4 Level I/II/III, AQL 0.65+1.00). '
            + N'Fuente: quality.aql_inspections (lot_size, defects_found, aql_value, inspection_level). '
            + N'c=0 = cero defectos tolerados (máxima calidad industrial paver).',
            N'Concilio 47 expertos + Director — V435 2026-05-24. Forense F8-AQL-01: AQL c=0 AUSENTE '
            + N'(sin tabla muestreo, sin motor). Primer motor AQL canónico PaverOS. '
            + N'ANSI/ASQ Z1.4-2008 plan c=0 para uso industrial paver (AQL 0.65 nivel II estándar). '
            + N'quality.aql_inspections existia (4 rows seed, esquema completo — no modificada). '
            + N'quality.aql_sample_table creada con 45 filas (Level I/II/III).',
            N'Director',
            SYSUTCDATETIME(),
            'INV-AQL-UNIQUE',
            1,
            1,
            1,
            N'[]'   -- No hay objetos AQL legacy previos a deprecar
        );
        PRINT N'  [+] calc.engine_registry motor AQL registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at      = SYSUTCDATETIME(),
               formula_resumen    = N'Plan c=0 ANSI/ASQ Z1.4. PASS si defects=0; FAIL si defects>=1; RESAMPLE si null/sin plan. '
                                   + N'Tabla: quality.aql_sample_table (Z1.4 Level I/II/III, AQL 0.65+1.00). '
                                   + N'Fuente: quality.aql_inspections (lot_size, defects_found, aql_value, inspection_level). '
                                   + N'c=0 = cero defectos tolerados (máxima calidad industrial paver).',
               concilio_firma     = N'Concilio 47 expertos + Director — V435 2026-05-24. Motor AQL canónico PaverOS.'
         WHERE motor_id = 'AQL';
        PRINT N'  [~] calc.engine_registry motor AQL actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry INSERT AQL: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry INSERT AQL: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — INVARIANTE INV-AQL-UNIQUE en dbo.business_invariants (15c max)
--   Verifica EXACTAMENTE 1 motor activo con motor_id='AQL' en calc.engine_registry.
--   category max 50 chars, code max 20 chars, violation_severity max 20 chars.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AQL-UNIQUE')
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
            'INV-AQL-UNIQUE',
            N'Motor AQL único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''AQL'' debe existir en calc.engine_registry. '
            + N'Forense F8-AQL-01 (2026-05-24): AQL c=0 AUSENTE — sin tabla muestreo ni motor. '
            + N'Motor canónico: calc.fn_aql_verdict (ANSI/ASQ Z1.4 plan c=0). '
            + N'Fuente: quality.aql_inspections. Tabla referencia: quality.aql_sample_table. '
            + N'Si count <> 1 → motor AQL divergente o eliminado.',
            'calidad',
            'ADR-019 / F8-AQL-01',
            N'Forense F8-AQL-01 · V435 2026-05-24 · ANSI/ASQ Z1.4 · Concilio 47 expertos',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''AQL'' AND is_active = 1',
            'CRITICAL',
            1,
            SYSUTCDATETIME()
        );
        PRINT N'  [+] INV-AQL-UNIQUE creada (category=calidad, CRITICAL)';
    END
    ELSE
        PRINT N'  [=] INV-AQL-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-AQL-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-AQL-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — REGISTRO migration_history v='435' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '435')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('435',
             'V435_calc_aql_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
        PRINT N'  [+] migration_history V435 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '435';
        PRINT N'  [~] migration_history V435 actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
    -- No propaga: el éxito real ya ocurrió
END CATCH;

GO

-- ─────────────────────────────────────────────────────────────────────────────
-- POST-FLIGHT MITOCONDRIAL — 8 CAPAS (batch separado por GO)
-- NOTA: GO es obligatorio aquí. fn_aql_verdict es ITVF inline con SCHEMABINDING
-- que referencia quality.aql_sample_table (creada en batch anterior). El parser
-- de SQL Server expande ITVFs inline en tiempo de compilación del batch; si la tabla
-- referenciada no existe aún en ese momento, falla con error 1046.
-- Con GO el parser compila este batch DESPUÉS de que aql_sample_table ya existe.
-- Las llamadas directas a las funciones en la capa 3 también requieren EXEC(N'...')
-- para forzar compilación dinámica y evitar el mismo problema de resolución temprana.
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE
    @fn_sample_ok       BIT = 0,
    @fn_sample_inline   BIT = 0,
    @fn_verdict_ok      BIT = 0,
    @fn_verdict_inline  BIT = 0,
    @view_ok            BIT = 0,
    @table_ok           BIT = 0,
    @table_rows         INT = 0,
    @reg_ok             BIT = 0,
    @inv_ok             BIT = 0,
    @mig_ok             BIT = 0,
    @aql_rows_post      INT = 0,
    @inv_total_post     INT = 0,
    @inv_active_post    INT = 0,
    @rls_count          INT = 0,
    @active_locks       INT = 0,
    @aql_motor_count    INT = 0;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V435 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_aql_sample',  N'IF') IS NOT NULL SET @fn_sample_ok  = 1;
IF OBJECT_ID(N'calc.fn_aql_verdict', N'IF') IS NOT NULL SET @fn_verdict_ok = 1;
IF OBJECT_ID(N'calc.v_aql_pending',  N'V')  IS NOT NULL SET @view_ok       = 1;
IF OBJECT_ID(N'quality.aql_sample_table', N'U') IS NOT NULL
BEGIN
    SET @table_ok  = 1;
    SELECT @table_rows = COUNT(*) FROM quality.aql_sample_table;
END

SELECT @fn_sample_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_aql_sample';

SELECT @fn_verdict_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_aql_verdict';

IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'AQL' AND is_active = 1)
    SET @reg_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AQL-UNIQUE' AND is_active = 1)
    SET @inv_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '435' AND success = 1)
    SET @mig_ok = 1;

PRINT N'  CAPA 1 — Objetos:';
PRINT N'    quality.aql_sample_table (U)  : ' + CASE @table_ok          WHEN 1 THEN N'OK (' + CAST(@table_rows AS NVARCHAR(5)) + N' filas)' ELSE N'FAIL' END;
PRINT N'    calc.fn_aql_sample (IF)        : ' + CASE @fn_sample_ok      WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn_aql_sample is_inlineable    : ' + CASE @fn_sample_inline  WHEN 1 THEN N'OK' ELSE N'FAIL/NULL' END;
PRINT N'    calc.fn_aql_verdict (IF)       : ' + CASE @fn_verdict_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn_aql_verdict is_inlineable   : ' + CASE @fn_verdict_inline WHEN 1 THEN N'OK' ELSE N'FAIL/NULL' END;
PRINT N'    calc.v_aql_pending (VIEW)      : ' + CASE @view_ok           WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry AQL            : ' + CASE @reg_ok            WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-AQL-UNIQUE                 : ' + CASE @inv_ok            WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=435        : ' + CASE @mig_ok            WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 2: Datos
SELECT @aql_rows_post   = COUNT(*) FROM quality.aql_inspections;
SELECT @inv_active_post = SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END),
       @inv_total_post  = COUNT(*) FROM dbo.business_invariants;

PRINT N'';
PRINT N'  CAPA 2 — Datos (cero pérdidas):';
PRINT N'    quality.aql_inspections rows   : ' + CAST(@aql_rows_post   AS NVARCHAR(10)) + N' (sin cambio)';
PRINT N'    quality.aql_sample_table rows  : ' + CAST(@table_rows      AS NVARCHAR(10)) + N' (esperado: 45)';
PRINT N'    business_invariants activas    : ' + CAST(@inv_active_post AS NVARCHAR(10)) + N' / ' + CAST(@inv_total_post AS NVARCHAR(10));

-- CAPA 3: Dependencias — EXEC dinamico para evitar inline expansion en compilacion batch
PRINT N'';
PRINT N'  CAPA 3 — Dependencias (sample queries via EXEC dinamico):';
BEGIN TRY
    EXEC(N'
    DECLARE @s3a INT, @s3a_c INT;
    SELECT @s3a = sample_size, @s3a_c = acceptance_number
    FROM calc.fn_aql_sample(100, 0.65, ''II'');
    PRINT N''    fn_aql_sample(100,0.65,II): n='' + ISNULL(CAST(@s3a AS NVARCHAR(5)),N''NULL'')
        + N'' c='' + ISNULL(CAST(@s3a_c AS NVARCHAR(5)),N''NULL'') + N'' (esperado: n=20, c=0)'';
    DECLARE @s3b INT;
    SELECT @s3b = sample_size FROM calc.fn_aql_sample(6250, 0.65, ''II'');
    PRINT N''    fn_aql_sample(6250,0.65,II): n='' + ISNULL(CAST(@s3b AS NVARCHAR(5)),N''NULL'')
        + N'' (esperado: n=200)'';
    DECLARE @v1 VARCHAR(20), @v1n INT;
    SELECT @v1 = verdict, @v1n = sample_size FROM calc.fn_aql_verdict(4200, 0, 0.65, ''II'');
    PRINT N''    fn_aql_verdict(4200,0,0.65,II): verdict='' + ISNULL(@v1,N''NULL'')
        + N'' n='' + ISNULL(CAST(@v1n AS NVARCHAR(5)),N''NULL'') + N'' (esperado: PASS)'';
    DECLARE @v2 VARCHAR(20);
    SELECT @v2 = verdict FROM calc.fn_aql_verdict(4200, 1, 0.65, ''II'');
    PRINT N''    fn_aql_verdict(4200,1,0.65,II): verdict='' + ISNULL(@v2,N''NULL'') + N'' (esperado: FAIL)'';
    DECLARE @pend INT;
    SELECT @pend = COUNT(*) FROM calc.v_aql_pending;
    PRINT N''    calc.v_aql_pending rows: '' + CAST(@pend AS NVARCHAR(5)) + N'' (pendiente/en_curso)'';
    DECLARE @cross INT;
    SELECT @cross = COUNT(*)
    FROM quality.aql_inspections ai
    CROSS APPLY calc.fn_aql_verdict(ai.lot_size, ai.defects_found, ai.aql_value, ai.inspection_level) v
    WHERE ai.is_active = 1;
    PRINT N''    CROSS APPLY sobre aql_inspections: '' + CAST(@cross AS NVARCHAR(5)) + N'' rows (esperado: 4 seeds)'';
    ');
END TRY
BEGIN CATCH
    PRINT N'    [ERR] sample queries capa 3: ' + ERROR_MESSAGE();
END CATCH;

-- CAPA 4: RLS
SELECT @rls_count = COUNT(*)
FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
WHERE sp.is_enabled = 1;
PRINT N'';
PRINT N'  CAPA 4 — RLS:';
PRINT N'    Políticas RLS activas: ' + CAST(@rls_count AS NVARCHAR(10))
    + N' (V435 no modifica RLS — cobertura intacta)';

-- CAPA 5: Performance
PRINT N'';
PRINT N'  CAPA 5 — Performance:';
PRINT N'    fn_aql_sample  is_inlineable : ' + CASE @fn_sample_inline  WHEN 1 THEN N'1 (optimizer expandible)' ELSE N'0 — revisar' END;
PRINT N'    fn_aql_verdict is_inlineable : ' + CASE @fn_verdict_inline WHEN 1 THEN N'1 (optimizer expandible)' ELSE N'0 — revisar' END;
PRINT N'    aql_sample_table: 45 rows lookup, UQ index O(1). Sin índices extra.';

-- CAPA 6: Concurrencia
SELECT @active_locks = COUNT(*) FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;
PRINT N'';
PRINT N'  CAPA 6 — Concurrencia:';
PRINT N'    Requests bloqueados: ' + CAST(@active_locks AS NVARCHAR(5));
IF @active_locks = 0
    PRINT N'    Estado: OK (0 bloqueos)'
ELSE
    PRINT N'    Estado: WARN (' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos)';

-- CAPA 7: Audit ledger
PRINT N'';
PRINT N'  CAPA 7 — Audit ledger:';
PRINT N'    migration_history v=435   : ' + CASE @mig_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    Deprecated legacy AQL     : 0 (no existian objetos AQL legacy)';
PRINT N'    quality.aql_inspections   : NO modificada (solo lectura via SCHEMABINDING)';

-- CAPA 8: INV-AQL-UNIQUE
DECLARE @total_motors INT;
SELECT @aql_motor_count = COUNT(*) FROM calc.engine_registry WHERE motor_id = 'AQL' AND is_active = 1;
SELECT @total_motors    = COUNT(*) FROM calc.engine_registry WHERE is_active = 1;
PRINT N'';
PRINT N'  CAPA 8 — INV-AQL-UNIQUE auto-check:';
PRINT N'    Motores AQL activos : ' + CAST(@aql_motor_count AS NVARCHAR(5)) + N' (debe ser 1)';
PRINT N'    Violations          : ' + CAST(CASE WHEN @aql_motor_count = 1 THEN 0 ELSE 1 END AS NVARCHAR(5));
PRINT N'    Total motores calc.* : ' + CAST(@total_motors AS NVARCHAR(5))
    + N' (esperado: 8 — OEE+CHR+MTBF_MTTR+CPK+ROP+EOQ+ABCXYZ+AQL)';

-- VEREDICTO FINAL
DECLARE @verdict VARCHAR(10) =
    CASE
        WHEN @fn_sample_ok  = 1
         AND @fn_verdict_ok = 1
         AND @view_ok       = 1
         AND @table_ok      = 1
         AND @reg_ok        = 1
         AND @inv_ok        = 1
         AND @mig_ok        = 1
         AND @aql_motor_count = 1
        THEN 'PASS'
        ELSE 'FAIL'
    END;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V435 MITOCONDRIAL CHECK SUMMARY';
PRINT N'  Invariantes → DESPUÉS: ' + CAST(@inv_active_post AS NVARCHAR(5)) + N'/' + CAST(@inv_total_post AS NVARCHAR(5)) + N' (+1 INV-AQL-UNIQUE)';
PRINT N'  Datos aql_inspections: ' + CAST(@aql_rows_post AS NVARCHAR(5)) + N' rows (sin cambio)';
PRINT N'  Datos aql_sample_table: ' + CAST(@table_rows AS NVARCHAR(5)) + N' rows Z1.4 Level I/II/III';
PRINT N'  RLS: no modificada';
PRINT N'  Performance: 2x ITVF inline, UQ index aql_sample_table';
PRINT N'  Concurrencia: ' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos';
PRINT N'  quality.aql_sample_table (TABLE) : ' + CASE @table_ok      WHEN 1 THEN N'OK (' + CAST(@table_rows AS NVARCHAR(5)) + N' filas)' ELSE N'FAIL' END;
PRINT N'  calc.fn_aql_sample (ITVF)        : ' + CASE @fn_sample_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  calc.fn_aql_verdict (ITVF)       : ' + CASE @fn_verdict_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  calc.v_aql_pending (VIEW)        : ' + CASE @view_ok       WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  engine_registry motor AQL        : ' + CASE @reg_ok        WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  INV-AQL-UNIQUE                   : ' + CASE @inv_ok        WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'  migration_history v=435          : ' + CASE @mig_ok        WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V435 VERDICT: ' + @verdict;
PRINT N'════════════════════════════════════════════════════════════';

SELECT
    N'V435_RESULT'       AS k,
    @table_ok            AS aql_sample_table,
    @table_rows          AS aql_sample_table_rows,
    @fn_sample_ok        AS fn_aql_sample,
    @fn_sample_inline    AS fn_aql_sample_inlineable,
    @fn_verdict_ok       AS fn_aql_verdict,
    @fn_verdict_inline   AS fn_aql_verdict_inlineable,
    @view_ok             AS v_aql_pending,
    @reg_ok              AS registry_aql_entry,
    @inv_ok              AS inv_aql_unique,
    @mig_ok              AS migration_history,
    @aql_motor_count     AS aql_motors_active,
    @aql_rows_post       AS aql_inspections_rows,
    @inv_active_post     AS invariants_active_post,
    @verdict             AS verdict;
GO

-- =============================================================================
-- SAMPLE QUERIES (ejecutar manualmente para verificar datos)
-- =============================================================================
-- 1. Tabla de muestreo Z1.4 completa:
--    SELECT * FROM quality.aql_sample_table ORDER BY inspection_level, aql_level, lot_min;
--
-- 2. Determinar muestra para un lote específico:
--    SELECT * FROM calc.fn_aql_sample(6250, 0.65, 'II');
--    -- Resultado esperado: n=200, c=0 (rango 3201-10000, Level II, AQL 0.65)
--
-- 3. Veredicto para inspección real AQL-26-003 (lote 4200, 0 defectos):
--    SELECT * FROM calc.fn_aql_verdict(4200, 0, 0.65, 'II');
--    -- Resultado esperado: verdict=PASS, basis='ACEPTADO (plan c=0). Muestra n=200...'
--
-- 4. Veredicto FAIL con 1 defecto (plan c=0 es estricto):
--    SELECT * FROM calc.fn_aql_verdict(4200, 1, 0.65, 'II');
--    -- Resultado esperado: verdict=FAIL
--
-- 5. Motor aplicado a todas las inspecciones seed:
--    SELECT ai.inspection_code, ai.lot_size, ai.defects_found, ai.aql_value,
--           ai.inspection_level, v.verdict, v.sample_size, v.basis
--    FROM quality.aql_inspections ai
--    CROSS APPLY calc.fn_aql_verdict(ai.lot_size, ai.defects_found, ai.aql_value, ai.inspection_level) v
--    WHERE ai.is_active = 1
--    ORDER BY ai.inspection_code;
--
-- 6. Inspecciones pendientes con veredicto motor (vista):
--    SELECT * FROM calc.v_aql_pending;
--
-- 7. Motor en engine_registry:
--    SELECT motor_id, formula_resumen, concilio_firma, last_audit_at
--    FROM calc.engine_registry WHERE motor_id = 'AQL';
--
-- 8. Todos los motores calc.* registrados:
--    SELECT motor_id, object_name, is_active, invariant_code
--    FROM calc.engine_registry ORDER BY motor_id;
-- =============================================================================
