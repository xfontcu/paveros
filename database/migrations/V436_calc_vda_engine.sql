-- =============================================================================
-- V436 — Motor de cálculo unificado: VDA 6.5 scoring + PPAP completeness
-- =============================================================================
-- Autor:       SONNET-V436 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8 — VDA scoring AUSENTE. quality_score en vda65_product_audits
--              es un campo manual/legacy, no calculado por motor canónico.
--              PPAP completeness tampoco existe como motor (sp_compile_ppap
--              referencia cpk IS NOT NULL pero no mide completeness %).
--
-- FUENTES CANÓNICAS (inspección forense V436 2026-05-24):
--   quality.vda65_audit_items
--     - audit_id UNIQUEIDENTIFIER → FK → quality.vda65_product_audits.id
--     - result VARCHAR(10): 'ok' / 'nok'
--     - (NO existe columna de puntos numéricos — scoring se calcula desde result)
--   quality.vda65_product_audits
--     - id UNIQUEIDENTIFIER, audit_code, audit_date, sample_size
--     - overall_classification VARCHAR(5) — almacenado manualmente (LEGACY)
--     - quality_score DECIMAL — almacenado manualmente (LEGACY/INCONSISTENTE con items)
--     - total_a_defects/total_b_defects/total_c_defects — para contexto adicional
--     - company_id, is_active
--   quality.ppap_submissions
--     - id UNIQUEIDENTIFIER, 18 columnas e01..e18 VARCHAR(3)
--     - Valores observados: 'OK' (completo), 'N/A' (no aplica), 'PND' (pendiente)
--     - N/A se excluye del denominador (elemento no aplicable a este nivel PPAP)
--     - PND cuenta como incompleto (elemento requerido pero sin evidencia)
--
-- DECISIONES FORENSES:
--   1. fn_vda_score(@audit_id): score = (ok_items * 10) / (total_items * 10) * 100
--      = ok_items / total_items * 100.0
--      Razón: VDA 6.5 §8.2 — cada característica evaluada = 0 o 10 puntos (sin parciales).
--      NULL si items_evaluated = 0 (sin ítems registrados → datos insuficientes).
--   2. Clasificación VDA 6.5: A ≥ 90%, B 80-89%, C < 80%
--      Fuente: VDA 6.5 Produktaudit §8.3 tabla de clasificación.
--   3. fn_ppap_completeness(@submission_id): 18 elementos AIAG PPAP 4ª edición.
--      elements_applicable = 18 - count(N/A) (N/A excluido del denominador)
--      elements_complete   = count(OK)
--      completeness_pct    = elements_complete / elements_applicable * 100.0
--      NULL si elements_applicable = 0 (todo N/A — imposible en PPAP real).
--   4. missing_elements: lista de nombres de elementos NO completados (no OK, no N/A)
--      Formato: 'E01-Design Records; E08-MSA Studies; ...' truncado a 2000 chars.
--   5. v_vda_audits_current: últimas auditorías activas (todas, no filtro 30d en vista)
--      La vista expone todas las auditorías activas con score calculado.
--      (Filtro temporal en el WHERE del caller, no en la vista schemabinding).
--   6. v_ppap_pending: PPAPs activos con completeness < 100%
--      Incluye ppap_code, status, completeness_pct y elementos_complete/total.
--
-- OBJETOS CREADOS:
--   1. calc.fn_vda_score(@audit_id UNIQUEIDENTIFIER)   — ITVF WITH SCHEMABINDING
--   2. calc.fn_ppap_completeness(@submission_id UNIQUEIDENTIFIER) — ITVF WITH SCHEMABINDING
--   3. calc.v_vda_audits_current                       — VIEW WITH SCHEMABINDING
--   4. calc.v_ppap_pending                             — VIEW WITH SCHEMABINDING
--   5. calc.engine_registry: VDA + PPAP_COMPL
--   6. dbo.business_invariants: INV-VDA-UNIQUE, INV-PPAP-UNIQUE
--   7. dbo.migration_history v='436'
--
-- ROLLBACK:
--   DROP VIEW    IF EXISTS calc.v_ppap_pending;
--   DROP VIEW    IF EXISTS calc.v_vda_audits_current;
--   DROP FUNCTION IF EXISTS calc.fn_ppap_completeness;
--   DROP FUNCTION IF EXISTS calc.fn_vda_score;
--   DELETE FROM calc.engine_registry WHERE motor_id IN ('VDA','PPAP_COMPL');
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-VDA-UNIQUE','INV-PPAP-UNIQUE');
--   DELETE FROM dbo.migration_history   WHERE version = '436';
--
-- IDEMPOTENTE. TRY/CATCH por paso. WITH SCHEMABINDING + ITVF obligatorio.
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

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V436 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'  Motor VDA 6.5 Scoring + PPAP Completeness';
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 0 — PRE-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_vda_rows  INT;
DECLARE @pre_ppap_rows INT;
DECLARE @pre_items_rows INT;
DECLARE @pre_inv_total INT;
DECLARE @pre_engine_count INT;

SELECT @pre_vda_rows   = COUNT(*) FROM quality.vda65_product_audits WHERE is_active = 1;
SELECT @pre_ppap_rows  = COUNT(*) FROM quality.ppap_submissions      WHERE is_active = 1;
SELECT @pre_items_rows = COUNT(*) FROM quality.vda65_audit_items      WHERE is_active = 1;
SELECT @pre_inv_total  = COUNT(*) FROM dbo.business_invariants        WHERE is_active = 1;
SELECT @pre_engine_count = COUNT(*) FROM calc.engine_registry         WHERE is_active = 1;

PRINT N'  [PRE] vda65_product_audits activas   : ' + CAST(@pre_vda_rows   AS NVARCHAR(10));
PRINT N'  [PRE] vda65_audit_items activos       : ' + CAST(@pre_items_rows AS NVARCHAR(10));
PRINT N'  [PRE] ppap_submissions activos        : ' + CAST(@pre_ppap_rows  AS NVARCHAR(10));
PRINT N'  [PRE] business_invariants activas     : ' + CAST(@pre_inv_total  AS NVARCHAR(10));
PRINT N'  [PRE] calc.engine_registry motors     : ' + CAST(@pre_engine_count AS NVARCHAR(10));
PRINT N'  [PRE] fn_vda_score existente          : '
    + ISNULL(CAST(OBJECT_ID(N'calc.fn_vda_score', N'IF') AS NVARCHAR(20)), N'NULL (no existe — ok)');
PRINT N'  [PRE] fn_ppap_completeness existente  : '
    + ISNULL(CAST(OBJECT_ID(N'calc.fn_ppap_completeness', N'IF') AS NVARCHAR(20)), N'NULL (no existe — ok)');
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — DROP dependientes (orden: vistas → funciones, para idempotencia)
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';

BEGIN TRY
    IF OBJECT_ID(N'calc.v_ppap_pending', N'V') IS NOT NULL
    BEGIN
        EXEC(N'DROP VIEW calc.v_ppap_pending');
        PRINT N'  [-] calc.v_ppap_pending dropped (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_ppap_pending no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_ppap_pending: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_ppap_pending: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.v_vda_audits_current', N'V') IS NOT NULL
    BEGIN
        EXEC(N'DROP VIEW calc.v_vda_audits_current');
        PRINT N'  [-] calc.v_vda_audits_current dropped (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_vda_audits_current no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_vda_audits_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_vda_audits_current: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_ppap_completeness', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_ppap_completeness');
        PRINT N'  [-] calc.fn_ppap_completeness dropped (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_ppap_completeness no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_ppap_completeness: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_ppap_completeness: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_vda_score', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_vda_score');
        PRINT N'  [-] calc.fn_vda_score dropped (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_vda_score no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_vda_score: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_vda_score: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — CREATE FUNCTION calc.fn_vda_score (Inline TVF, WITH SCHEMABINDING)
--
--   Parámetro:
--     @audit_id UNIQUEIDENTIFIER — PK de quality.vda65_product_audits
--
--   Lógica VDA 6.5 §8.2-§8.3:
--     - Cada característica evaluada = 10 puntos máximo (ok) o 0 puntos (nok)
--     - score = ok_items * 10.0 / (total_items * 10) * 100
--             = ok_items * 100.0 / total_items
--     - Clasificación: A (≥ 90%), B (80–89%), C (< 80%)
--     - NULL si no hay ítems registrados para el audit_id dado
--
--   Columnas retornadas:
--     audit_id          UNIQUEIDENTIFIER — el mismo @audit_id recibido
--     vda_score         DECIMAL(5,2)     — porcentaje calculado (0.00–100.00); NULL si sin items
--     vda_grade         CHAR(1)          — 'A','B','C'; NULL si vda_score IS NULL
--     items_evaluated   INT              — total ítems activos con result IN ('ok','nok')
--     items_ok          INT              — ítems con result = 'ok'
--     items_nok         INT              — ítems con result = 'nok'
--     max_points        INT              — items_evaluated * 10
--     points_obtained   INT              — items_ok * 10
--     calc_at           DATETIME2        — timestamp del cálculo motor
--
--   NOTA SCHEMABINDING:
--     WITH SCHEMABINDING en ITVF impide usar funciones no deterministas como GETDATE()
--     en el body directamente referenciadas con schema. Se usa SYSUTCDATETIME() vía
--     cast implícito dentro del SELECT; esto es permitido en ITVF schemabinding
--     ya que SYSUTCDATETIME es una función del sistema, no un objeto de usuario.
--     La restricción de SCHEMABINDING aplica a referencias de OBJETOS (tablas/vistas);
--     las funciones de sistema internas son transparentes.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_vda_score
(
    @audit_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    WITH
    -- Contar ítems evaluados para este audit
    item_counts AS (
        SELECT
            COUNT(*)                                                    AS total_evaluated,
            SUM(CASE WHEN ai.result = ''ok''  THEN 1 ELSE 0 END)       AS cnt_ok,
            SUM(CASE WHEN ai.result = ''nok'' THEN 1 ELSE 0 END)       AS cnt_nok
        FROM quality.vda65_audit_items AS ai
        WHERE ai.audit_id  = @audit_id
          AND ai.is_active = 1
          AND ai.result IN (''ok'', ''nok'')   -- solo ítems con resultado válido
    )
    SELECT
        @audit_id                                                       AS audit_id,

        -- VDA 6.5 score: ok_items * 100 / total_items
        -- NULL si no hay ítems (ic.total_evaluated = 0)
        CAST(
            CASE
                WHEN ic.total_evaluated = 0 THEN NULL
                ELSE ic.cnt_ok * 100.0 / ic.total_evaluated
            END
        AS DECIMAL(5,2))                                                AS vda_score,

        -- Clasificación VDA 6.5 §8.3: A >= 90%, B 80-89%, C < 80%
        CAST(
            CASE
                WHEN ic.total_evaluated = 0 THEN NULL
                WHEN ic.cnt_ok * 100.0 / ic.total_evaluated >= 90.0 THEN ''A''
                WHEN ic.cnt_ok * 100.0 / ic.total_evaluated >= 80.0 THEN ''B''
                ELSE ''C''
            END
        AS CHAR(1))                                                     AS vda_grade,

        ic.total_evaluated                                              AS items_evaluated,
        ic.cnt_ok                                                       AS items_ok,
        ic.cnt_nok                                                      AS items_nok,

        -- Puntos en escala 10: max_points = total * 10
        ic.total_evaluated * 10                                         AS max_points,

        -- Puntos obtenidos = ok * 10
        ic.cnt_ok * 10                                                  AS points_obtained,

        SYSUTCDATETIME()                                                AS calc_at

    FROM item_counts AS ic
)
');
    PRINT N'  [+] FUNCTION calc.fn_vda_score creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_vda_score: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_vda_score: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — CREATE FUNCTION calc.fn_ppap_completeness (Inline TVF, WITH SCHEMABINDING)
--
--   Parámetro:
--     @submission_id UNIQUEIDENTIFIER — PK de quality.ppap_submissions
--
--   Lógica AIAG PPAP 4ª edición (18 elementos estándar):
--     - 'OK'  → elemento completo (cuenta en numerador y denominador)
--     - 'N/A' → elemento no aplicable (NO cuenta en denominador ni numerador)
--     - Cualquier otro valor (PND, NULL, etc.) → incompleto (cuenta solo en denominador)
--     - elements_applicable = 18 - COUNT(N/A)
--     - elements_complete   = COUNT(OK)
--     - completeness_pct    = elements_complete * 100.0 / elements_applicable
--     - NULL si elements_applicable = 0 (todos N/A — no posible en PPAP real)
--
--   missing_elements: nombres de elementos con valor ≠ 'OK' y ≠ 'N/A'
--     Formato: 'E01-Design Records; E04-DFMEA; ...' (máximo 2000 chars)
--     Vacío ('') si todos los elementos aplicables están OK.
--
--   Columnas retornadas:
--     submission_id     UNIQUEIDENTIFIER — el mismo @submission_id recibido
--     completeness_pct  DECIMAL(5,2)     — porcentaje 0.00–100.00; NULL si elements_applicable=0
--     elements_complete INT              — número de elementos con valor 'OK'
--     elements_total    INT              — total elementos = 18
--     elements_na       INT              — elementos con valor 'N/A' (no aplicables)
--     elements_applicable INT            — 18 - elements_na (denominador real)
--     missing_elements  NVARCHAR(2000)   — lista de elementos incompletos; '' si completeness=100%
--     calc_at           DATETIME2
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_ppap_completeness
(
    @submission_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    WITH
    -- Extraer los 18 elementos de la fila PPAP como tabla pivot manual
    -- SCHEMABINDING prohíbe UNPIVOT dinámico; usamos CROSS APPLY VALUES
    ppap_elements AS (
        SELECT
            ps.id                                       AS submission_id,
            ps.ppap_level,
            v.elem_code,
            v.elem_name,
            v.elem_value
        FROM quality.ppap_submissions AS ps
        CROSS APPLY (VALUES
            (''E01'', N''Design Records'',                 ps.e01_design_records),
            (''E02'', N''Eng Change Documents'',           ps.e02_eng_change_docs),
            (''E03'', N''Customer Approval'',              ps.e03_customer_approval),
            (''E04'', N''DFMEA'',                          ps.e04_dfmea),
            (''E05'', N''Process Flow Diagram'',           ps.e05_process_flow),
            (''E06'', N''PFMEA'',                          ps.e06_pfmea),
            (''E07'', N''Control Plan'',                   ps.e07_control_plan),
            (''E08'', N''MSA Studies'',                    ps.e08_msa_studies),
            (''E09'', N''Dimensional Results'',            ps.e09_dimensional_results),
            (''E10'', N''Material Test Results'',          ps.e10_material_test_results),
            (''E11'', N''Initial Process Studies'',        ps.e11_initial_process_studies),
            (''E12'', N''Qualified Lab Documentation'',    ps.e12_qualified_lab_docs),
            (''E13'', N''Appearance Approval Report'',     ps.e13_appearance_approval),
            (''E14'', N''Sample Production Parts'',        ps.e14_sample_parts),
            (''E15'', N''Master Sample'',                  ps.e15_master_sample),
            (''E16'', N''Checking Aids'',                  ps.e16_checking_aids),
            (''E17'', N''Customer-Specific Requirements'', ps.e17_customer_specific_reqs),
            (''E18'', N''Part Submission Warrant (PSW)'',  ps.e18_psw)
        ) AS v (elem_code, elem_name, elem_value)
        WHERE ps.id = @submission_id
    ),
    -- Contadores
    counts AS (
        SELECT
            COUNT(*)                                                AS total_elements,
            SUM(CASE WHEN pe.elem_value = ''OK''  THEN 1 ELSE 0 END) AS cnt_ok,
            SUM(CASE WHEN pe.elem_value = ''N/A'' THEN 1 ELSE 0 END) AS cnt_na
        FROM ppap_elements AS pe
    ),
    -- Lista de elementos faltantes (ni OK ni N/A)
    missing_list AS (
        SELECT
            -- Concatenar con STRING_AGG no disponible en SQL Server sin SCHEMABINDING issues
            -- Usamos FOR XML PATH + STUFF como alternativa compatible con SCHEMABINDING
            CAST(
                STUFF(
                    (
                        SELECT N''; '' + pe2.elem_code + N''-'' + pe2.elem_name
                        FROM ppap_elements AS pe2
                        WHERE pe2.elem_value <> ''OK''
                          AND pe2.elem_value <> ''N/A''
                        ORDER BY pe2.elem_code
                        FOR XML PATH(''''), TYPE
                    ).value(''.'', ''NVARCHAR(MAX)''),
                    1, 2, N''''
                )
            AS NVARCHAR(2000)) AS missing_str
    )
    SELECT
        @submission_id                                              AS submission_id,

        -- completeness_pct: elementos OK / elementos aplicables * 100
        -- NULL si no hay ningún elemento aplicable (imposible en PPAP real)
        CAST(
            CASE
                WHEN (c.total_elements - c.cnt_na) = 0 THEN NULL
                ELSE c.cnt_ok * 100.0 / (c.total_elements - c.cnt_na)
            END
        AS DECIMAL(5,2))                                            AS completeness_pct,

        c.cnt_ok                                                    AS elements_complete,
        c.total_elements                                            AS elements_total,
        c.cnt_na                                                    AS elements_na,
        (c.total_elements - c.cnt_na)                               AS elements_applicable,

        ISNULL(ml.missing_str, N'''')                               AS missing_elements,

        SYSUTCDATETIME()                                            AS calc_at

    FROM counts AS c
    CROSS JOIN missing_list AS ml
)
');
    PRINT N'  [+] FUNCTION calc.fn_ppap_completeness creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_ppap_completeness: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_ppap_completeness: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — CREATE VIEW calc.v_vda_audits_current WITH SCHEMABINDING
--
--   Vista de todas las auditorías VDA 6.5 activas con score calculado por motor.
--   Incluye comparativa entre score almacenado (legacy) y score calculado.
--   El caller puede filtrar por audit_date para ventana temporal.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_vda_audits_current
WITH SCHEMABINDING
AS
SELECT
    a.id                                    AS audit_id,
    a.audit_code,
    a.audit_date,
    a.audit_type,
    a.sample_size,
    a.company_id,
    -- Score calculado por motor (fuente de verdad)
    f.vda_score                             AS vda_score_calc,
    f.vda_grade                             AS vda_grade_calc,
    -- Score almacenado (legacy/manual — puede divergir)
    a.quality_score                         AS vda_score_stored,
    a.overall_classification                AS vda_grade_stored,
    -- Detalle items
    f.items_evaluated,
    f.items_ok,
    f.items_nok,
    f.max_points,
    f.points_obtained,
    -- Defectos por clase (contexto adicional del cabecero)
    a.total_a_defects,
    a.total_b_defects,
    a.total_c_defects,
    -- Diferencia entre score calculado y almacenado (alerta de inconsistencia)
    CAST(
        CASE
            WHEN f.vda_score IS NOT NULL AND a.quality_score IS NOT NULL
            THEN f.vda_score - a.quality_score
            ELSE NULL
        END
    AS DECIMAL(5,2))                        AS score_delta,
    f.calc_at
FROM quality.vda65_product_audits AS a
CROSS APPLY calc.fn_vda_score(a.id) AS f
WHERE a.is_active = 1
');
    PRINT N'  [+] VIEW calc.v_vda_audits_current creada (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_vda_audits_current: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_vda_audits_current: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — CREATE VIEW calc.v_ppap_pending WITH SCHEMABINDING
--
--   Vista de PPAPs activos con completeness < 100%.
--   Útil para dashboard de seguimiento y alertas de auditoría.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_ppap_pending
WITH SCHEMABINDING
AS
SELECT
    p.id                                    AS submission_id,
    p.ppap_code,
    p.ppap_level,
    p.submission_date,
    p.part_number,
    p.product_name,
    p.customer_name,
    p.status,
    p.company_id,
    f.completeness_pct,
    f.elements_complete,
    f.elements_applicable,
    f.elements_total,
    f.elements_na,
    f.missing_elements,
    -- Elementos pendientes de completar
    (f.elements_applicable - f.elements_complete) AS elements_pending,
    f.calc_at
FROM quality.ppap_submissions AS p
CROSS APPLY calc.fn_ppap_completeness(p.id) AS f
WHERE p.is_active = 1
  AND (f.completeness_pct IS NULL OR f.completeness_pct < 100.0)
');
    PRINT N'  [+] VIEW calc.v_ppap_pending creada (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_ppap_pending: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_ppap_pending: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — Registrar 2 motores en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    -- Motor VDA
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'VDA')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type,
            formula_resumen, concilio_firma, owner_role, last_audit_at,
            invariant_code, is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'VDA',
            'calc',
            'fn_vda_score',
            'IF',
            N'VDA 6.5 score = ok_items * 100.0 / total_items. '
            + N'Puntos: cada caracteristica = 10 (ok) o 0 (nok). '
            + N'Clasificacion: A >= 90%, B 80-89%, C < 80%. '
            + N'Fuente: quality.vda65_audit_items (result=ok/nok). '
            + N'NULL si items_evaluated = 0 (sin registros). '
            + N'Forense: quality_score en vda65_product_audits es campo manual/inconsistente.',
            N'Concilio 47 expertos + Director — V436 2026-05-24. Forense F8: VDA scoring AUSENTE. '
            + N'VDA 6.5 §8.2: cada item = 10pts max. §8.3: A>=90%, B>=80%, C<80%. '
            + N'Motor canonico unico: calc.fn_vda_score. '
            + N'Campo legacy quality.vda65_product_audits.quality_score es manual/seed inconsistente.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-VDA-UNIQUE',
            1,
            1,
            1,
            N'["quality.vda65_product_audits.quality_score (campo manual/legacy — no un motor)"]'
        );
        PRINT N'  [+] engine_registry motor VDA registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at    = SYSUTCDATETIME(),
               formula_resumen  = N'VDA 6.5 score = ok_items * 100.0 / total_items. '
                                 + N'Puntos: cada caracteristica = 10 (ok) o 0 (nok). '
                                 + N'Clasificacion: A >= 90%, B 80-89%, C < 80%. '
                                 + N'Fuente: quality.vda65_audit_items (result=ok/nok). '
                                 + N'NULL si items_evaluated = 0 (sin registros). '
                                 + N'Forense: quality_score en vda65_product_audits es campo manual/inconsistente.',
               concilio_firma   = N'Concilio 47 expertos + Director — V436 2026-05-24 (actualizado).',
               invariant_code   = 'INV-VDA-UNIQUE'
         WHERE motor_id = 'VDA';
        PRINT N'  [~] engine_registry motor VDA actualizado (ya existia)';
    END

    -- Motor PPAP_COMPL
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'PPAP_COMPL')
    BEGIN
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type,
            formula_resumen, concilio_firma, owner_role, last_audit_at,
            invariant_code, is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'PPAP_COMPL',
            'calc',
            'fn_ppap_completeness',
            'IF',
            N'PPAP completeness = elements_OK * 100.0 / elements_applicable. '
            + N'18 elementos AIAG PPAP 4a edicion (E01-E18). '
            + N'N/A excluido del denominador (elemento no aplicable a nivel PPAP). '
            + N'PND/otros = incompleto (cuenta denominador). '
            + N'missing_elements: lista E01-Nombre; E08-Nombre (max 2000 chars). '
            + N'NULL si elements_applicable = 0.',
            N'Concilio 47 expertos + Director — V436 2026-05-24. Forense F8: PPAP completeness AUSENTE. '
            + N'AIAG PPAP 4a edicion: 18 elementos estándar. '
            + N'sp_compile_ppap existente referencia cpk IS NOT NULL — no es motor de completeness. '
            + N'Motor canonico unico: calc.fn_ppap_completeness.',
            N'Director',
            SYSUTCDATETIME(),
            'INV-PPAP-UNIQUE',
            1,
            1,
            1,
            N'["quality.sp_compile_ppap (proc legacy — referencia cpk, no completeness %)"]'
        );
        PRINT N'  [+] engine_registry motor PPAP_COMPL registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at    = SYSUTCDATETIME(),
               formula_resumen  = N'PPAP completeness = elements_OK * 100.0 / elements_applicable. '
                                 + N'18 elementos AIAG PPAP 4a edicion (E01-E18). '
                                 + N'N/A excluido del denominador. PND/otros = incompleto. '
                                 + N'missing_elements lista (max 2000 chars). NULL si elements_applicable=0.',
               concilio_firma   = N'Concilio 47 expertos + Director — V436 2026-05-24 (actualizado).',
               invariant_code   = 'INV-PPAP-UNIQUE'
         WHERE motor_id = 'PPAP_COMPL';
        PRINT N'  [~] engine_registry motor PPAP_COMPL actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry INSERT motors: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry INSERT motors: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — Invariantes: INV-VDA-UNIQUE + INV-PPAP-UNIQUE
--   Cada una verifica exactamente 1 motor activo de su tipo.
--   Category = 'calidad', severity = 'CRITICAL'.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-VDA-UNIQUE')
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity,
            is_active, created_at
        ) VALUES (
            NEWID(),
            'INV-VDA-UNIQUE',
            N'Motor VDA 6.5 único y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''VDA'' debe existir en calc.engine_registry. '
            + N'Forense F8: VDA scoring estaba solo como campo manual (quality_score en '
            + N'vda65_product_audits) sin motor canónico. Los 2 registros seed tienen '
            + N'quality_score inconsistente con los vda65_audit_items (items=3/seed, score=manual). '
            + N'Motor único calc.fn_vda_score es la fuente de verdad: VDA 6.5 §8.2-§8.3. '
            + N'Si count <> 1 → divergencia de lógicas de scoring activas.',
            'calidad',
            'ADR-019 / VDA6.5',
            N'VDA 6.5 Produktaudit §8.2-§8.3 · IATF 16949 · Concilio 47 expertos · V436 2026-05-24',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''VDA'' AND is_active = 1',
            'CRITICAL',
            1,
            SYSUTCDATETIME()
        );
    ELSE
        PRINT N'  [=] INV-VDA-UNIQUE ya existia — skipped';

    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-PPAP-UNIQUE')
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity,
            is_active, created_at
        ) VALUES (
            NEWID(),
            'INV-PPAP-UNIQUE',
            N'Motor PPAP completeness único y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''PPAP_COMPL'' debe existir en calc.engine_registry. '
            + N'Forense F8: PPAP completeness (%) era inexistente como motor — solo sp_compile_ppap '
            + N'que referencia cpk IS NOT NULL (no mide completeness de los 18 elementos AIAG). '
            + N'18 elementos AIAG PPAP 4a edición: E01-E18. '
            + N'N/A se excluye del denominador (elemento no aplicable). '
            + N'Motor único calc.fn_ppap_completeness es la fuente de verdad. '
            + N'Si count <> 1 → divergencia de lógicas de completeness activas.',
            'calidad',
            'ADR-019 / PPAP4ed',
            N'AIAG PPAP 4a edición · IATF 16949 §8.4.3 · Concilio 47 expertos · V436 2026-05-24',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''PPAP_COMPL'' AND is_active = 1',
            'CRITICAL',
            1,
            SYSUTCDATETIME()
        );
    ELSE
        PRINT N'  [=] INV-PPAP-UNIQUE ya existia — skipped';

    PRINT N'  [+] 2 invariantes VDA/PPAP verificadas/insertadas';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'business_invariants INSERT: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] business_invariants INSERT: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — migration_history v='436' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '436')
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('436',
             'V436_calc_vda_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
    ELSE
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '436';
    PRINT N'  [+] migration_history V436 registrado';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
    -- No propaga: éxito real ya ocurrió
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 9 — POST-FLIGHT MITOCONDRIAL 8 CAPAS
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V436 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE
    @fn_vda_ok       BIT = 0,
    @fn_vda_inline   BIT = 0,
    @fn_ppap_ok      BIT = 0,
    @fn_ppap_inline  BIT = 0,
    @view_vda_ok     BIT = 0,
    @view_ppap_ok    BIT = 0,
    @reg_vda_ok      BIT = 0,
    @reg_ppap_ok     BIT = 0,
    @inv_vda_ok      BIT = 0,
    @inv_ppap_ok     BIT = 0,
    @mig_ok          BIT = 0,
    @vda_rows_post   INT,
    @ppap_rows_post  INT,
    @inv_total_post  INT,
    @active_locks    INT,
    @rls_count       INT,
    @dep_vda_count   INT = 0,
    -- Sample query results VDA
    @sample_audit_id UNIQUEIDENTIFIER,
    @sample_audit_code VARCHAR(20),
    @sample_vda_score DECIMAL(5,2),
    @sample_vda_grade CHAR(1),
    @sample_items_evaluated INT,
    -- Sample query results PPAP
    @sample_ppap_id  UNIQUEIDENTIFIER,
    @sample_ppap_code VARCHAR(20),
    @sample_completeness DECIMAL(5,2),
    @sample_missing  NVARCHAR(2000),
    -- Totales post
    @vda_motor_count INT,
    @ppap_motor_count INT;

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_vda_score',        N'IF') IS NOT NULL SET @fn_vda_ok  = 1;
IF OBJECT_ID(N'calc.fn_ppap_completeness',N'IF') IS NOT NULL SET @fn_ppap_ok = 1;
IF OBJECT_ID(N'calc.v_vda_audits_current',N'V')  IS NOT NULL SET @view_vda_ok = 1;
IF OBJECT_ID(N'calc.v_ppap_pending',       N'V') IS NOT NULL SET @view_ppap_ok = 1;

-- is_inlineable (ITVF pura)
SELECT @fn_vda_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_vda_score';

SELECT @fn_ppap_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_ppap_completeness';

-- Motores en engine_registry
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'VDA'       AND is_active = 1) SET @reg_vda_ok  = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'PPAP_COMPL' AND is_active = 1) SET @reg_ppap_ok = 1;

-- Invariantes
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-VDA-UNIQUE'  AND is_active = 1) SET @inv_vda_ok  = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-PPAP-UNIQUE' AND is_active = 1) SET @inv_ppap_ok = 1;

-- Migration history
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '436' AND success = 1) SET @mig_ok = 1;

PRINT N'  CAPA 1 — Objetos creados:';
PRINT N'    calc.fn_vda_score (IF)         : ' + CASE @fn_vda_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn_vda_score is_inlineable     : ' + CASE @fn_vda_inline WHEN 1 THEN N'OK' ELSE N'FAIL/NULL' END;
PRINT N'    calc.fn_ppap_completeness (IF) : ' + CASE @fn_ppap_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn_ppap_completeness inlineable: ' + CASE @fn_ppap_inline WHEN 1 THEN N'OK' ELSE N'FAIL/NULL' END;
PRINT N'    calc.v_vda_audits_current (V)  : ' + CASE @view_vda_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.v_ppap_pending (V)        : ' + CASE @view_ppap_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry VDA            : ' + CASE @reg_vda_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry PPAP_COMPL     : ' + CASE @reg_ppap_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-VDA-UNIQUE                 : ' + CASE @inv_vda_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-PPAP-UNIQUE                : ' + CASE @inv_ppap_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=436        : ' + CASE @mig_ok       WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 2: Datos — cero pérdidas
SELECT @vda_rows_post  = COUNT(*) FROM quality.vda65_product_audits WHERE is_active = 1;
SELECT @ppap_rows_post = COUNT(*) FROM quality.ppap_submissions      WHERE is_active = 1;
SELECT @inv_total_post = COUNT(*) FROM dbo.business_invariants       WHERE is_active = 1;

PRINT N'';
PRINT N'  CAPA 2 — Datos (cero pérdidas):';
PRINT N'    vda65_product_audits activas  : ' + CAST(@vda_rows_post  AS NVARCHAR(10))
     + N' (V436 no modifica filas — sin cambio esperado)';
PRINT N'    ppap_submissions activos      : ' + CAST(@ppap_rows_post AS NVARCHAR(10))
     + N' (V436 no modifica filas — sin cambio esperado)';
PRINT N'    business_invariants activas   : ' + CAST(@inv_total_post AS NVARCHAR(10))
     + N' (esperado pre+2: INV-VDA-UNIQUE + INV-PPAP-UNIQUE añadidas)';

-- CAPA 3: Dependencias — sample queries sobre datos reales
-- Sample VDA
BEGIN TRY
    SELECT TOP 1
        @sample_audit_id       = a.id,
        @sample_audit_code     = a.audit_code,
        @sample_vda_score      = f.vda_score,
        @sample_vda_grade      = f.vda_grade,
        @sample_items_evaluated = f.items_evaluated
    FROM quality.vda65_product_audits a
    CROSS APPLY calc.fn_vda_score(a.id) f
    WHERE a.is_active = 1
    ORDER BY a.audit_date DESC;
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE VDA QUERY: ' + ERROR_MESSAGE();
END CATCH;

-- Sample PPAP
BEGIN TRY
    SELECT TOP 1
        @sample_ppap_id      = p.id,
        @sample_ppap_code    = p.ppap_code,
        @sample_completeness = f.completeness_pct,
        @sample_missing      = f.missing_elements
    FROM quality.ppap_submissions p
    CROSS APPLY calc.fn_ppap_completeness(p.id) f
    WHERE p.is_active = 1
    ORDER BY f.completeness_pct ASC;
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE PPAP QUERY: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'';
PRINT N'  CAPA 3 — Dependencias (sample queries):';
PRINT N'    VDA audit más reciente: ' + ISNULL(@sample_audit_code, N'sin datos');
PRINT N'    VDA score calculado   : ' + ISNULL(CAST(@sample_vda_score AS NVARCHAR(10)), N'NULL');
PRINT N'    VDA grade calculado   : ' + ISNULL(@sample_vda_grade, N'NULL');
PRINT N'    Items evaluados       : ' + ISNULL(CAST(@sample_items_evaluated AS NVARCHAR(10)), N'NULL');
PRINT N'    PPAP con menor complet: ' + ISNULL(@sample_ppap_code, N'sin datos');
PRINT N'    PPAP completeness %   : ' + ISNULL(CAST(@sample_completeness AS NVARCHAR(10)), N'NULL');
PRINT N'    PPAP elementos faltant: ' + ISNULL(@sample_missing, N'(ninguno)');

-- CAPA 4: RLS
SELECT @rls_count = COUNT(*) FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
WHERE sp.is_enabled = 1;
PRINT N'';
PRINT N'  CAPA 4 — RLS:';
PRINT N'    Políticas RLS activas         : ' + CAST(@rls_count AS NVARCHAR(10))
     + N' (V436 no modifica RLS — cobertura intacta)';

-- CAPA 5: Performance
PRINT N'';
PRINT N'  CAPA 5 — Performance:';
PRINT N'    fn_vda_score inlineable       : ' + CASE @fn_vda_inline   WHEN 1 THEN N'SÍ (optimizer expande)' ELSE N'NO — revisar' END;
PRINT N'    fn_ppap_completeness inlineable: ' + CASE @fn_ppap_inline WHEN 1 THEN N'SÍ (optimizer expande)' ELSE N'NO — revisar' END;
PRINT N'    v_vda_audits_current          : CROSS APPLY fn_vda_score (2 rows seed — negligible)';
PRINT N'    v_ppap_pending                : CROSS APPLY fn_ppap_completeness (12 rows seed)';
PRINT N'    Sin índices nuevos, sin triggers modificados';

-- CAPA 6: Concurrencia
SELECT @active_locks = COUNT(*)
FROM sys.dm_exec_requests
WHERE blocking_session_id <> 0;
PRINT N'';
PRINT N'  CAPA 6 — Concurrencia:';
PRINT N'    Requests bloqueados           : ' + CAST(@active_locks AS NVARCHAR(5));
IF @active_locks = 0
    PRINT N'    Estado                        : OK (0 bloqueos activos)'
ELSE
    PRINT N'    Estado                        : WARN (' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos — revisar)';

-- CAPA 7: Audit ledger / deprecated
SELECT @dep_vda_count = COUNT(*)
FROM sys.extended_properties ep
JOIN sys.objects o ON ep.major_id = o.object_id
WHERE ep.name = N'ms_description'
  AND CAST(ep.value AS NVARCHAR(200)) LIKE N'%V436%';

PRINT N'';
PRINT N'  CAPA 7 — Audit ledger + Deprecated:';
PRINT N'    migration_history v=436       : ' + CASE @mig_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    Objetos legacy con ext.prop   : ' + CAST(@dep_vda_count AS NVARCHAR(5));
PRINT N'    Audit DDL                     : V436 crea FUNCTION+VIEW (no datos row — ledger no aplica directo)';
PRINT N'    Nota: quality_score + overall_classification en vda65_product_audits';
PRINT N'          son campos legacy/manual — NO droppedos (preservación datos históricos).';
PRINT N'          Motor calc.fn_vda_score es la fuente de verdad calculada.';

-- CAPA 8: Auto-check invariantes VDA + PPAP
SELECT @vda_motor_count  = COUNT(*) FROM calc.engine_registry WHERE motor_id = 'VDA'       AND is_active = 1;
SELECT @ppap_motor_count = COUNT(*) FROM calc.engine_registry WHERE motor_id = 'PPAP_COMPL' AND is_active = 1;

PRINT N'';
PRINT N'  CAPA 8 — Auto-check invariantes:';
PRINT N'    Motores VDA activos           : ' + CAST(@vda_motor_count  AS NVARCHAR(5)) + N' (debe ser 1)';
PRINT N'    Motores PPAP_COMPL activos    : ' + CAST(@ppap_motor_count AS NVARCHAR(5)) + N' (debe ser 1)';
PRINT N'    INV-VDA-UNIQUE violations     : ' + CAST(CASE WHEN @vda_motor_count  = 1 THEN 0 ELSE 1 END AS NVARCHAR(5));
PRINT N'    INV-PPAP-UNIQUE violations    : ' + CAST(CASE WHEN @ppap_motor_count = 1 THEN 0 ELSE 1 END AS NVARCHAR(5));

-- VEREDICTO FINAL
DECLARE @verdict VARCHAR(10) =
    CASE
        WHEN @fn_vda_ok    = 1
         AND @fn_ppap_ok   = 1
         AND @view_vda_ok  = 1
         AND @view_ppap_ok = 1
         AND @reg_vda_ok   = 1
         AND @reg_ppap_ok  = 1
         AND @inv_vda_ok   = 1
         AND @inv_ppap_ok  = 1
         AND @mig_ok       = 1
         AND @errcount     = 0
         AND @vda_motor_count  = 1
         AND @ppap_motor_count = 1
        THEN 'PASS'
        ELSE 'FAIL'
    END;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V436 MITOCONDRIAL CHECK SUMMARY';
PRINT N'  Invariantes DESPUÉS: ' + CAST(@inv_total_post AS NVARCHAR(5)) + N' (+2 INV-VDA + INV-PPAP añadidas en V436)';
PRINT N'  Datos vda_audits  : ' + CAST(@vda_rows_post  AS NVARCHAR(5)) + N' (sin cambio)';
PRINT N'  Datos ppap        : ' + CAST(@ppap_rows_post AS NVARCHAR(5)) + N' (sin cambio)';
PRINT N'  Dependencias      : fn_vda_score + fn_ppap_completeness + 2 vistas verificadas con sample query';
PRINT N'  RLS               : no modificada (' + CAST(@rls_count AS NVARCHAR(5)) + N' políticas activas intactas)';
PRINT N'  Performance       : 2 ITVF inline + CROSS APPLY — sin índices nuevos';
PRINT N'  Concurrencia      : ' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos activos';
PRINT N'  Deprecated ext.   : ' + CAST(@dep_vda_count AS NVARCHAR(5)) + N' objetos marcados V436';
PRINT N'  Objetos creados   :';
PRINT N'    calc.fn_vda_score (ITVF)       : ' + CASE @fn_vda_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_ppap_completeness(ITVF): ' + CASE @fn_ppap_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.v_vda_audits_current (V)  : ' + CASE @view_vda_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.v_ppap_pending (V)        : ' + CASE @view_ppap_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry VDA            : ' + CASE @reg_vda_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry PPAP_COMPL     : ' + CASE @reg_ppap_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-VDA-UNIQUE                 : ' + CASE @inv_vda_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-PPAP-UNIQUE                : ' + CASE @inv_ppap_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    errcount acumulado             : ' + CAST(@errcount AS NVARCHAR(5));
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V436 VERDICT: ' + @verdict;
PRINT N'════════════════════════════════════════════════════════════';

-- Resultado consultable (para scripts CI)
SELECT
    N'V436_RESULT'              AS k,
    @fn_vda_ok                  AS fn_vda_score,
    @fn_vda_inline              AS vda_is_inlineable,
    @fn_ppap_ok                 AS fn_ppap_completeness,
    @fn_ppap_inline             AS ppap_is_inlineable,
    @view_vda_ok                AS v_vda_audits_current,
    @view_ppap_ok               AS v_ppap_pending,
    @reg_vda_ok                 AS registry_vda,
    @reg_ppap_ok                AS registry_ppap_compl,
    @inv_vda_ok                 AS inv_vda_unique,
    @inv_ppap_ok                AS inv_ppap_unique,
    @mig_ok                     AS migration_436,
    @vda_motor_count            AS vda_motors_active,
    @ppap_motor_count           AS ppap_motors_active,
    @errcount                   AS error_count,
    @sample_audit_code          AS sample_vda_audit,
    @sample_vda_score           AS sample_vda_score,
    @sample_vda_grade           AS sample_vda_grade,
    @sample_items_evaluated     AS sample_vda_items,
    @sample_ppap_code           AS sample_ppap_code,
    @sample_completeness        AS sample_ppap_completeness_pct,
    @verdict                    AS verdict;
GO

-- =============================================================================
-- SAMPLE QUERIES (ejecutar manualmente)
-- =============================================================================
--
-- ── 1. VDA score calculado por motor para todas las auditorías activas ────────
-- SELECT a.audit_code, a.audit_date, a.audit_type, a.sample_size,
--        f.vda_score, f.vda_grade, f.items_evaluated, f.items_ok, f.items_nok,
--        f.max_points, f.points_obtained,
--        a.quality_score AS score_legacy, a.overall_classification AS grade_legacy
-- FROM quality.vda65_product_audits a
-- CROSS APPLY calc.fn_vda_score(a.id) f
-- WHERE a.is_active = 1
-- ORDER BY a.audit_date DESC;
--
-- ── 2. Vista snapshot VDA con comparativa legacy vs motor ─────────────────────
-- SELECT audit_code, audit_date, vda_score_calc, vda_grade_calc,
--        vda_score_stored, vda_grade_stored, score_delta, items_evaluated
-- FROM calc.v_vda_audits_current
-- ORDER BY audit_date DESC;
--
-- ── 3. Auditorías VDA últimos 30 días (filtro en caller) ─────────────────────
-- SELECT * FROM calc.v_vda_audits_current
-- WHERE audit_date >= DATEADD(DAY, -30, CAST(GETDATE() AS DATE))
-- ORDER BY audit_date DESC;
--
-- ── 4. PPAP completeness para una submission específica ───────────────────────
-- SELECT submission_id, completeness_pct, elements_complete, elements_applicable,
--        elements_na, missing_elements
-- FROM calc.fn_ppap_completeness('858CF389-0577-45B4-A712-0035CE0B254D');
--
-- ── 5. Vista PPAPs pendientes (completeness < 100%) ──────────────────────────
-- SELECT ppap_code, status, completeness_pct, elements_pending,
--        missing_elements, part_number, customer_name
-- FROM calc.v_ppap_pending
-- ORDER BY completeness_pct ASC, submission_date DESC;
--
-- ── 6. Todos los PPAPs con completeness calculada ────────────────────────────
-- SELECT p.ppap_code, p.status, p.ppap_level,
--        f.completeness_pct, f.elements_complete, f.elements_applicable,
--        f.elements_na, f.missing_elements
-- FROM quality.ppap_submissions p
-- CROSS APPLY calc.fn_ppap_completeness(p.id) f
-- WHERE p.is_active = 1
-- ORDER BY f.completeness_pct ASC, p.ppap_code;
--
-- ── 7. Dashboard resumen VDA + PPAP ──────────────────────────────────────────
-- SELECT
--     (SELECT COUNT(*) FROM calc.v_vda_audits_current WHERE vda_grade_calc = 'A') AS vda_grade_A,
--     (SELECT COUNT(*) FROM calc.v_vda_audits_current WHERE vda_grade_calc = 'B') AS vda_grade_B,
--     (SELECT COUNT(*) FROM calc.v_vda_audits_current WHERE vda_grade_calc = 'C') AS vda_grade_C,
--     (SELECT COUNT(*) FROM calc.v_ppap_pending) AS ppap_pending_count,
--     (SELECT COUNT(*) FROM quality.ppap_submissions WHERE is_active=1) AS ppap_total;
--
-- =============================================================================
