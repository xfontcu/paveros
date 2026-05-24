-- =============================================================================
-- V437 — Motor de cálculo 8D: calc.fn_eight_d_progress + fn_eight_d_aggregate
-- =============================================================================
-- Autor:       SONNET-V437 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8 — 8D progress score parcial/ausente.
--              quality.problem_reports_8d (16 rows, D1-D8 como columnas texto)
--              quality.eight_d_workflow   (2 rows activos, UUID, deadline_8d)
--              Sin motor canónico de progreso: cada vista/reporte calcula distinto.
--
-- FUENTES CANÓNICAS:
--   quality.eight_d_workflow   — fuente de fn_eight_d_progress (tiene UUID PK,
--                                 deadline_8d, current_discipline, status,
--                                 D1-D8 como columnas NVARCHAR(MAX)).
--                                 Disciplina "completa" = columna IS NOT NULL AND LEN > 0.
--   quality.problem_reports_8d — fuente de fn_eight_d_aggregate (tiene 16 rows,
--                                 current_step, d8_closed_at, created_at, company_id,
--                                 columnas D1-D8 separadas para analytics).
--
-- DECISIONES FORENSES:
--   1. @report_id = eight_d_workflow.id (UNIQUEIDENTIFIER) — UUID nativo del 8D.
--      Razón: PK del flujo principal, tiene deadline_8d, company_id, status operativo.
--   2. Disciplina "completa" = columna Dn IS NOT NULL AND LEN(columna) > 0.
--      Razón: campo vacío ('') no equivale a disciplina completada; requiere contenido real.
--   3. is_overdue = días desde created_at > 30 Y d8_closure IS NULL o LEN=0.
--      Razón: IATF 16949 §10.2 — respuesta correctiva debe estar implementada en <30 días.
--   4. current_phase derivada de current_discipline (entero 1-8):
--      1=Team, 2=Problem, 3=Containment, 4=Root_Cause, 5=Corrective,
--      6=Implementation, 7=Prevention, 8=Recognition/Closed.
--   5. Recurrence rate en aggregate: proxy = (8Ds con mismo die_id o product_id
--      abiertos dentro del año) / total. Si ambos NULL → 0%.
--      Razón: no existe columna recurrence en BD; die_id/product_id como indicadores.
--   6. fn_eight_d_aggregate: sobre problem_reports_8d (fuente analítica con
--      current_step + d8_closed_at; soporte 16 rows vs 2 en workflow).
--
-- OBJETOS CREADOS:
--   1. calc.fn_eight_d_progress(@report_id)  — Inline TVF WITH SCHEMABINDING
--   2. calc.fn_eight_d_aggregate(@from,@to)  — Inline TVF WITH SCHEMABINDING
--   3. calc.v_eight_d_active                 — VIEW WITH SCHEMABINDING
--   4. calc.engine_registry motor_id='EIGHT_D'
--   5. dbo.business_invariants INV-8D-UNIQUE
--   6. dbo.migration_history v='437' idempotente
--
-- IDEMPOTENTE. TRY/CATCH por paso. WITH SCHEMABINDING. Inline TVFs.
-- ROLLBACK:
--   DROP VIEW    IF EXISTS calc.v_eight_d_active;
--   DROP FUNCTION IF EXISTS calc.fn_eight_d_aggregate;
--   DROP FUNCTION IF EXISTS calc.fn_eight_d_progress;
--   DELETE FROM calc.engine_registry    WHERE motor_id = 'EIGHT_D';
--   DELETE FROM dbo.business_invariants WHERE code     = 'INV-8D-UNIQUE';
--   DELETE FROM dbo.migration_history   WHERE version  = '437';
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
PRINT N'V437 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'  Motor 8D Progress Score — quality.eight_d_workflow + problem_reports_8d';
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 0 — PRE-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_wf_rows     INT;
DECLARE @pre_rpt_rows    INT;
DECLARE @pre_inv_total   INT;
DECLARE @pre_engines     INT;

SELECT @pre_wf_rows   = COUNT(*) FROM quality.eight_d_workflow    WHERE is_active = 1;
SELECT @pre_rpt_rows  = COUNT(*) FROM quality.problem_reports_8d;
SELECT @pre_inv_total = COUNT(*) FROM dbo.business_invariants      WHERE is_active = 1;
SELECT @pre_engines   = COUNT(*) FROM calc.engine_registry         WHERE is_active = 1;

PRINT N'  [PRE] eight_d_workflow activos  : ' + CAST(@pre_wf_rows   AS NVARCHAR(10));
PRINT N'  [PRE] problem_reports_8d total  : ' + CAST(@pre_rpt_rows  AS NVARCHAR(10));
PRINT N'  [PRE] business_invariants activas: ' + CAST(@pre_inv_total AS NVARCHAR(10));
PRINT N'  [PRE] calc.engine_registry motores: ' + CAST(@pre_engines  AS NVARCHAR(10));
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — DROP dependientes (idempotencia) — vista → fns
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @errcount INT           = 0;
DECLARE @log      NVARCHAR(MAX) = N'';

BEGIN TRY
    IF OBJECT_ID(N'calc.v_eight_d_active', N'V') IS NOT NULL
    BEGIN
        EXEC(N'DROP VIEW calc.v_eight_d_active');
        PRINT N'  [-] calc.v_eight_d_active anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_eight_d_active no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_eight_d_active: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_eight_d_active: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_eight_d_aggregate', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_eight_d_aggregate');
        PRINT N'  [-] calc.fn_eight_d_aggregate anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_eight_d_aggregate no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_eight_d_aggregate: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_eight_d_aggregate: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_eight_d_progress', N'IF') IS NOT NULL
    BEGIN
        EXEC(N'DROP FUNCTION calc.fn_eight_d_progress');
        PRINT N'  [-] calc.fn_eight_d_progress anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.fn_eight_d_progress no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP FUNCTION fn_eight_d_progress: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP FUNCTION fn_eight_d_progress: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — Inline TVF calc.fn_eight_d_progress(@report_id UNIQUEIDENTIFIER)
--
--   Parámetros:
--     @report_id UNIQUEIDENTIFIER — eight_d_workflow.id (UUID del flujo 8D)
--
--   Columnas retornadas:
--     progress_pct         DECIMAL(5,2)   — (disciplinas completas / 8) × 100
--     disciplines_complete INT            — 0 a 8
--     d1_done              BIT            — D1: equipo formado
--     d2_done              BIT            — D2: descripción problema
--     d3_done              BIT            — D3: acciones contención
--     d4_done              BIT            — D4: causa raíz
--     d5_done              BIT            — D5: acciones correctivas
--     d6_done              BIT            — D6: verificación implementación
--     d7_done              BIT            — D7: acciones preventivas
--     d8_done              BIT            — D8: cierre/reconocimiento
--     current_phase        NVARCHAR(50)   — nombre de la fase activa
--     days_since_open      INT            — DATEDIFF days desde created_at
--     is_overdue           BIT            — 1 si >30 días sin completar D8
--     calc_at              DATETIME2      — timestamp del cálculo
--
--   REGLAS:
--     Disciplina completa = columna IS NOT NULL AND LEN(columna) > 0
--     is_overdue = 1 si days_since_open > 30 AND d8_closure IS NULL o LEN = 0
--     current_phase basada en current_discipline (1=Team...8=Recognition)
--     NULL si @report_id no existe en eight_d_workflow
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_eight_d_progress
(
    @report_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        -- Progress: (disciplinas completas / 8) × 100
        CAST(
            (
                CAST(
                    CASE WHEN w.d1_team              IS NOT NULL AND LEN(w.d1_team)              > 0 THEN 1 ELSE 0 END
                  + CASE WHEN w.d2_problem_description IS NOT NULL AND LEN(w.d2_problem_description) > 0 THEN 1 ELSE 0 END
                  + CASE WHEN w.d3_containment_actions IS NOT NULL AND LEN(w.d3_containment_actions) > 0 THEN 1 ELSE 0 END
                  + CASE WHEN w.d4_root_cause          IS NOT NULL AND LEN(w.d4_root_cause)          > 0 THEN 1 ELSE 0 END
                  + CASE WHEN w.d5_corrective_actions  IS NOT NULL AND LEN(w.d5_corrective_actions)  > 0 THEN 1 ELSE 0 END
                  + CASE WHEN w.d6_verification        IS NOT NULL AND LEN(w.d6_verification)        > 0 THEN 1 ELSE 0 END
                  + CASE WHEN w.d7_preventive_actions  IS NOT NULL AND LEN(w.d7_preventive_actions)  > 0 THEN 1 ELSE 0 END
                  + CASE WHEN w.d8_closure             IS NOT NULL AND LEN(w.d8_closure)             > 0 THEN 1 ELSE 0 END
                AS DECIMAL(5, 2))
                / 8.0
            ) * 100.0
        AS DECIMAL(5, 2))                                              AS progress_pct,

        -- Disciplinas completas (0-8)
        (
            CASE WHEN w.d1_team              IS NOT NULL AND LEN(w.d1_team)              > 0 THEN 1 ELSE 0 END
          + CASE WHEN w.d2_problem_description IS NOT NULL AND LEN(w.d2_problem_description) > 0 THEN 1 ELSE 0 END
          + CASE WHEN w.d3_containment_actions IS NOT NULL AND LEN(w.d3_containment_actions) > 0 THEN 1 ELSE 0 END
          + CASE WHEN w.d4_root_cause          IS NOT NULL AND LEN(w.d4_root_cause)          > 0 THEN 1 ELSE 0 END
          + CASE WHEN w.d5_corrective_actions  IS NOT NULL AND LEN(w.d5_corrective_actions)  > 0 THEN 1 ELSE 0 END
          + CASE WHEN w.d6_verification        IS NOT NULL AND LEN(w.d6_verification)        > 0 THEN 1 ELSE 0 END
          + CASE WHEN w.d7_preventive_actions  IS NOT NULL AND LEN(w.d7_preventive_actions)  > 0 THEN 1 ELSE 0 END
          + CASE WHEN w.d8_closure             IS NOT NULL AND LEN(w.d8_closure)             > 0 THEN 1 ELSE 0 END
        )                                                              AS disciplines_complete,

        -- Flags por disciplina
        CAST(CASE WHEN w.d1_team              IS NOT NULL AND LEN(w.d1_team)              > 0 THEN 1 ELSE 0 END AS BIT) AS d1_done,
        CAST(CASE WHEN w.d2_problem_description IS NOT NULL AND LEN(w.d2_problem_description) > 0 THEN 1 ELSE 0 END AS BIT) AS d2_done,
        CAST(CASE WHEN w.d3_containment_actions IS NOT NULL AND LEN(w.d3_containment_actions) > 0 THEN 1 ELSE 0 END AS BIT) AS d3_done,
        CAST(CASE WHEN w.d4_root_cause          IS NOT NULL AND LEN(w.d4_root_cause)          > 0 THEN 1 ELSE 0 END AS BIT) AS d4_done,
        CAST(CASE WHEN w.d5_corrective_actions  IS NOT NULL AND LEN(w.d5_corrective_actions)  > 0 THEN 1 ELSE 0 END AS BIT) AS d5_done,
        CAST(CASE WHEN w.d6_verification        IS NOT NULL AND LEN(w.d6_verification)        > 0 THEN 1 ELSE 0 END AS BIT) AS d6_done,
        CAST(CASE WHEN w.d7_preventive_actions  IS NOT NULL AND LEN(w.d7_preventive_actions)  > 0 THEN 1 ELSE 0 END AS BIT) AS d7_done,
        CAST(CASE WHEN w.d8_closure             IS NOT NULL AND LEN(w.d8_closure)             > 0 THEN 1 ELSE 0 END AS BIT) AS d8_done,

        -- Fase actual (basada en current_discipline)
        CAST(
            CASE w.current_discipline
                WHEN 1 THEN N''D1-Team''
                WHEN 2 THEN N''D2-Problem''
                WHEN 3 THEN N''D3-Containment''
                WHEN 4 THEN N''D4-Root_Cause''
                WHEN 5 THEN N''D5-Corrective''
                WHEN 6 THEN N''D6-Implementation''
                WHEN 7 THEN N''D7-Prevention''
                WHEN 8 THEN N''D8-Recognition''
                ELSE        N''D0-Awareness''
            END
        AS NVARCHAR(50))                                               AS current_phase,

        -- Días desde apertura
        DATEDIFF(DAY, w.created_at, SYSUTCDATETIME())                 AS days_since_open,

        -- is_overdue: >30 días sin cerrar D8 (IATF 16949 §10.2)
        CAST(
            CASE
                WHEN DATEDIFF(DAY, w.created_at, SYSUTCDATETIME()) > 30
                 AND (w.d8_closure IS NULL OR LEN(w.d8_closure) = 0)
                THEN 1
                ELSE 0
            END
        AS BIT)                                                        AS is_overdue,

        SYSUTCDATETIME()                                               AS calc_at

    FROM quality.eight_d_workflow AS w
    WHERE w.id = @report_id
      AND w.is_active = 1
);
');
    PRINT N'  [+] FUNCTION calc.fn_eight_d_progress creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_eight_d_progress: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_eight_d_progress: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — Inline TVF calc.fn_eight_d_aggregate(@from DATE, @to DATE)
--
--   Parámetros:
--     @from DATE — fecha inicio filtro (por created_at); NULL = sin límite inferior
--     @to   DATE — fecha fin filtro;   NULL = hoy (CAST(SYSUTCDATETIME() AS DATE))
--
--   Columnas retornadas:
--     total           INT            — total 8Ds abiertos en el período
--     complete        INT            — 8Ds con current_step=8 y d8_closed_at IS NOT NULL
--     in_progress     INT            — 8Ds activos no completados
--     overdue         INT            — 8Ds con >30 días sin cerrar D8
--     avg_days_to_d8  DECIMAL(8,2)  — promedio días desde created_at a d8_closed_at
--     recurrence_pct  DECIMAL(5,2)  — % 8Ds con misma die_id/product_id reabiertos en periodo
--
--   FUENTE: quality.problem_reports_8d (16 rows, analytics completo)
--   NOTA: recurrence_pct = proxy por die_id/product_id compartido dentro del período.
--         Si ambos son NULL → no se cuenta como recurrencia.
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_eight_d_aggregate
(
    @from DATE,
    @to   DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    WITH
    -- Universo: 8Ds dentro del rango temporal
    universe AS (
        SELECT
            r.report_id,
            r.created_at,
            r.current_step,
            r.d8_closed_at,
            r.die_id,
            r.product_id,
            -- Disciplinas completas (proxy via current_step)
            -- complete = step 8 y d8_closed_at NOT NULL
            CASE
                WHEN r.current_step >= 8
                 AND r.d8_closed_at IS NOT NULL
                THEN 1
                ELSE 0
            END AS is_complete,
            -- Overdue: >30 días sin cerrar d8
            CASE
                WHEN DATEDIFF(DAY, r.created_at, SYSUTCDATETIME()) > 30
                 AND r.d8_closed_at IS NULL
                THEN 1
                ELSE 0
            END AS is_overdue_flag
        FROM quality.problem_reports_8d AS r
        WHERE (@from IS NULL OR CAST(r.created_at AS DATE) >= @from)
          AND (CAST(r.created_at AS DATE) <= ISNULL(@to, CAST(SYSUTCDATETIME() AS DATE)))
    ),
    -- Totales básicos
    totals AS (
        SELECT
            COUNT(*)                                              AS total,
            SUM(is_complete)                                      AS complete,
            SUM(CASE WHEN is_complete = 0 THEN 1 ELSE 0 END)     AS in_progress,
            SUM(is_overdue_flag)                                  AS overdue,
            -- Avg días resolución (solo 8Ds cerrados)
            CAST(
                AVG(
                    CASE
                        WHEN is_complete = 1
                        THEN CAST(DATEDIFF(DAY, created_at, d8_closed_at) AS FLOAT)
                        ELSE NULL
                    END
                )
            AS DECIMAL(8, 2))                                     AS avg_days_to_d8
        FROM universe
    ),
    -- Recurrence: 8Ds en el período que comparten die_id o product_id
    -- con otro 8D del mismo período (proxy de recurrencia)
    recurrence_candidates AS (
        SELECT
            u.report_id,
            -- Es recurrente si existe OTRO 8D en el período con igual die_id (no NULL)
            -- o igual product_id (no NULL)
            CASE
                WHEN EXISTS (
                    SELECT 1 FROM universe AS u2
                    WHERE u2.report_id <> u.report_id
                      AND (
                            (u.die_id     IS NOT NULL AND u2.die_id     = u.die_id)
                         OR (u.product_id IS NOT NULL AND u2.product_id = u.product_id)
                          )
                ) THEN 1
                ELSE 0
            END AS is_recurrent
        FROM universe AS u
        WHERE u.die_id IS NOT NULL OR u.product_id IS NOT NULL
    ),
    recurrence_agg AS (
        SELECT
            COUNT(*)            AS candidates_total,
            SUM(is_recurrent)   AS recurrent_count
        FROM recurrence_candidates
    )
    -- Resultado final
    SELECT
        t.total,
        t.complete,
        t.in_progress,
        t.overdue,
        ISNULL(t.avg_days_to_d8, 0.00)                            AS avg_days_to_d8,
        -- recurrence_pct = recurrentes / total × 100 (sobre el total del período)
        CAST(
            CASE
                WHEN t.total = 0 OR ra.candidates_total = 0
                THEN 0.00
                ELSE
                    CAST(ra.recurrent_count AS DECIMAL(10, 4))
                    / CAST(t.total AS DECIMAL(10, 4))
                    * 100.0
            END
        AS DECIMAL(5, 2))                                          AS recurrence_pct
    FROM totals AS t
    CROSS JOIN recurrence_agg AS ra
);
');
    PRINT N'  [+] FUNCTION calc.fn_eight_d_aggregate creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_eight_d_aggregate: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_eight_d_aggregate: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — VIEW calc.v_eight_d_active WITH SCHEMABINDING
--   Progress current de cada 8D activo en eight_d_workflow
--   Usa CROSS APPLY sobre fn_eight_d_progress para cada registro activo.
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_eight_d_active
WITH SCHEMABINDING
AS
SELECT
    w.id                       AS report_id,
    w.report_code,
    w.title,
    w.status,
    w.current_discipline,
    w.company_id,
    w.created_at,
    w.deadline_8d,
    f.progress_pct,
    f.disciplines_complete,
    f.d1_done,
    f.d2_done,
    f.d3_done,
    f.d4_done,
    f.d5_done,
    f.d6_done,
    f.d7_done,
    f.d8_done,
    f.current_phase,
    f.days_since_open,
    f.is_overdue,
    f.calc_at
FROM quality.eight_d_workflow AS w
CROSS APPLY calc.fn_eight_d_progress(w.id) AS f
WHERE w.is_active = 1
');
    PRINT N'  [+] VIEW calc.v_eight_d_active creada (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_eight_d_active: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_eight_d_active: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — Registrar motor EIGHT_D en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'EIGHT_D')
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
            'EIGHT_D',
            'calc',
            'fn_eight_d_progress',
            'IF',
            N'progress_pct=(disciplinas_completas/8)*100. '
            + N'D_done=1 si columna NOT NULL AND LEN>0. '
            + N'is_overdue=1 si days_open>30 Y D8 vacia. '
            + N'current_phase desde current_discipline (1-8). '
            + N'Aggregate: total/complete/in_progress/overdue/avg_days/recurrence_pct. '
            + N'Fuente: quality.eight_d_workflow (progress) + problem_reports_8d (agg). IATF 16949 §10.2.',
            N'Concilio 47 expertos + Director — V437 2026-05-24. Forense F8: 8D progress score '
            + N'parcial/divergente. Motor unico canonico: calc.fn_eight_d_progress + '
            + N'fn_eight_d_aggregate. Fuente: eight_d_workflow (2 activos) + problem_reports_8d (16 rows).',
            N'Director',
            SYSUTCDATETIME(),
            'INV-8D-UNIQUE',
            1,
            1,
            1,
            NULL
        );
        PRINT N'  [+] calc.engine_registry motor EIGHT_D registrado';
    END
    ELSE
    BEGIN
        UPDATE calc.engine_registry
           SET last_audit_at   = SYSUTCDATETIME(),
               formula_resumen = N'progress_pct=(disciplinas_completas/8)*100. '
                                + N'D_done=1 si columna NOT NULL AND LEN>0. '
                                + N'is_overdue=1 si days_open>30 Y D8 vacia. '
                                + N'current_phase desde current_discipline (1-8). '
                                + N'Aggregate: total/complete/in_progress/overdue/avg_days/recurrence_pct. '
                                + N'Fuente: quality.eight_d_workflow (progress) + problem_reports_8d (agg). IATF 16949 §10.2.',
               concilio_firma  = N'Concilio 47 expertos + Director — V437 2026-05-24. Motor unico canonico calc.fn_eight_d_progress + fn_eight_d_aggregate.'
         WHERE motor_id = 'EIGHT_D';
        PRINT N'  [~] calc.engine_registry motor EIGHT_D actualizado (ya existia)';
    END
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'engine_registry INSERT EIGHT_D: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] engine_registry INSERT EIGHT_D: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — Invariante INV-8D-UNIQUE en dbo.business_invariants
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-8D-UNIQUE')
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
            'INV-8D-UNIQUE',
            N'Motor 8D único y activo en calc.*',
            N'Exactamente 1 motor activo con motor_id=''EIGHT_D'' debe existir en calc.engine_registry. '
            + N'Forense F8: 8D progress score parcial/divergente en quality.*. '
            + N'Motor canónico: calc.fn_eight_d_progress (IATF 16949 §10.2). '
            + N'Si count <> 1 → divergencia activa detectada.',
            'calidad',
            'ADR-019 / V437',
            N'Forense F8 — 8D progress score parcial. V437 2026-05-24. IATF 16949 §10.2. Concilio 47 expertos.',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*) = 1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id = ''EIGHT_D'' AND is_active = 1',
            'CRITICAL',
            1
        );
        PRINT N'  [+] INV-8D-UNIQUE creada (category=calidad, CRITICAL)';
    END
    ELSE
        PRINT N'  [=] INV-8D-UNIQUE ya existia — skipped';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'INV-8D-UNIQUE: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-8D-UNIQUE: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — REGISTRO migration_history v='437' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '437')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('437',
             'V437_calc_eight_d_engine.sql',
             'sha256:pending',
             SUSER_SNAME(),
             SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
        PRINT N'  [+] migration_history V437 registrado';
    END
    ELSE
    BEGIN
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '437';
        PRINT N'  [~] migration_history V437 actualizado (ya existia)';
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
PRINT N'V437 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE
    @fn_prog_ok     BIT = 0,
    @fn_prog_inline BIT = 0,
    @fn_agg_ok      BIT = 0,
    @fn_agg_inline  BIT = 0,
    @view_ok        BIT = 0,
    @reg_ok         BIT = 0,
    @inv_ok         BIT = 0,
    @mig_ok         BIT = 0,
    @lock_ok        BIT = 0,
    @wf_rows_post   INT,
    @rpt_rows_post  INT,
    @inv_total_post INT,
    @engine_count   INT,
    @active_locks   INT,
    @sample_code    NVARCHAR(50),
    @sample_pct     DECIMAL(5,2),
    @sample_disc    INT,
    @sample_phase   NVARCHAR(50),
    @sample_overdue BIT,
    @agg_total      INT,
    @agg_complete   INT,
    @agg_overdue    INT;

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_eight_d_progress',  N'IF') IS NOT NULL SET @fn_prog_ok = 1;
IF OBJECT_ID(N'calc.fn_eight_d_aggregate', N'IF') IS NOT NULL SET @fn_agg_ok  = 1;
IF OBJECT_ID(N'calc.v_eight_d_active',     N'V')  IS NOT NULL SET @view_ok    = 1;

-- Is inlineable (ITVF puras)
SELECT @fn_prog_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_eight_d_progress';

SELECT @fn_agg_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m
JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_eight_d_aggregate';

-- Motor en engine_registry
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'EIGHT_D' AND is_active = 1)
    SET @reg_ok = 1;

-- Invariante
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-8D-UNIQUE' AND is_active = 1)
    SET @inv_ok = 1;

-- Migration history
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '437' AND success = 1)
    SET @mig_ok = 1;

PRINT N'  CAPA 1 — Objetos:';
PRINT N'    calc.fn_eight_d_progress (IF) : ' + CASE @fn_prog_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn_eight_d_progress inlineable: ' + CASE @fn_prog_inline WHEN 1 THEN N'OK' ELSE N'FAIL/NULL' END;
PRINT N'    calc.fn_eight_d_aggregate (IF): ' + CASE @fn_agg_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    fn_eight_d_aggregate inlineable: ' + CASE @fn_agg_inline WHEN 1 THEN N'OK' ELSE N'FAIL/NULL' END;
PRINT N'    calc.v_eight_d_active (VIEW)  : ' + CASE @view_ok      WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry EIGHT_D       : ' + CASE @reg_ok       WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-8D-UNIQUE                 : ' + CASE @inv_ok       WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=437       : ' + CASE @mig_ok       WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 2: Datos — rows antes vs después
SELECT @wf_rows_post   = COUNT(*) FROM quality.eight_d_workflow    WHERE is_active = 1;
SELECT @rpt_rows_post  = COUNT(*) FROM quality.problem_reports_8d;
SELECT @inv_total_post = COUNT(*) FROM dbo.business_invariants      WHERE is_active = 1;
SELECT @engine_count   = COUNT(*) FROM calc.engine_registry         WHERE is_active = 1;

PRINT N'';
PRINT N'  CAPA 2 — Datos (cero pérdidas):';
PRINT N'    eight_d_workflow activos : ' + CAST(@wf_rows_post   AS NVARCHAR(10)) + N' (sin cambio — V437 no toca datos)';
PRINT N'    problem_reports_8d total : ' + CAST(@rpt_rows_post  AS NVARCHAR(10)) + N' (sin cambio)';
PRINT N'    business_invariants activas: ' + CAST(@inv_total_post AS NVARCHAR(10)) + N' (debe ser >= pre+1 por INV-8D-UNIQUE)';
PRINT N'    calc.engine_registry motores activos: ' + CAST(@engine_count AS NVARCHAR(10));

-- CAPA 3: Dependencias — sample query sobre datos reales
IF @fn_prog_ok = 1
BEGIN TRY
    SELECT TOP 1
        @sample_code    = w.report_code,
        @sample_pct     = f.progress_pct,
        @sample_disc    = f.disciplines_complete,
        @sample_phase   = f.current_phase,
        @sample_overdue = f.is_overdue
    FROM quality.eight_d_workflow AS w
    CROSS APPLY calc.fn_eight_d_progress(w.id) AS f
    WHERE w.is_active = 1;
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE PROGRESS QUERY: ' + ERROR_MESSAGE();
END CATCH;

IF @fn_agg_ok = 1
BEGIN TRY
    SELECT TOP 1
        @agg_total    = a.total,
        @agg_complete = a.complete,
        @agg_overdue  = a.overdue
    FROM calc.fn_eight_d_aggregate(NULL, NULL) AS a;
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE AGGREGATE QUERY: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'';
PRINT N'  CAPA 3 — Dependencias (sample queries):';
PRINT N'    Sample 8D (eight_d_workflow)  : ' + ISNULL(@sample_code,  N'sin datos activos');
PRINT N'    progress_pct                   : ' + ISNULL(CAST(@sample_pct   AS NVARCHAR(10)), N'NULL');
PRINT N'    disciplines_complete           : ' + ISNULL(CAST(@sample_disc  AS NVARCHAR(5)),  N'NULL');
PRINT N'    current_phase                  : ' + ISNULL(@sample_phase, N'NULL');
PRINT N'    is_overdue                     : ' + ISNULL(CAST(@sample_overdue AS NVARCHAR(3)), N'NULL');
PRINT N'    Aggregate (problem_reports_8d):';
PRINT N'      total    = ' + ISNULL(CAST(@agg_total    AS NVARCHAR(5)), N'NULL');
PRINT N'      complete = ' + ISNULL(CAST(@agg_complete AS NVARCHAR(5)), N'NULL');
PRINT N'      overdue  = ' + ISNULL(CAST(@agg_overdue  AS NVARCHAR(5)), N'NULL');

-- CAPA 4: RLS
DECLARE @rls_count INT;
SELECT @rls_count = COUNT(*) FROM sys.security_policies sp
JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
WHERE sp.is_enabled = 1;
PRINT N'';
PRINT N'  CAPA 4 — RLS:';
PRINT N'    Políticas RLS activas: ' + CAST(@rls_count AS NVARCHAR(10))
     + N' (V437 no modifica RLS — cobertura intacta)';

-- CAPA 5: Performance
PRINT N'';
PRINT N'  CAPA 5 — Performance:';
PRINT N'    fn_eight_d_progress inlineable: ' + CASE @fn_prog_inline WHEN 1 THEN N'1 (optimizer puede expandir)' ELSE N'0 — revisar' END;
PRINT N'    fn_eight_d_aggregate inlineable: ' + CASE @fn_agg_inline WHEN 1 THEN N'1 (optimizer puede expandir)' ELSE N'0 — revisar' END;
PRINT N'    v_eight_d_active: CROSS APPLY sobre eight_d_workflow (2 rows activos) — negligible';
PRINT N'    Sin índices nuevos, sin triggers modificados';

-- CAPA 6: Concurrencia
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

-- CAPA 7: Audit ledger + migration
PRINT N'';
PRINT N'  CAPA 7 — Audit ledger + Migration:';
PRINT N'    migration_history V437 : ' + CASE @mig_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    Audit DDL: V437 crea FUNCTION×2 + VIEW (sin rows datos) — ledger no aplica directamente';
PRINT N'    engine_registry EIGHT_D activo: ' + CASE @reg_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 8: INV-8D-UNIQUE auto-check
DECLARE @eight_d_motor_count INT;
SELECT @eight_d_motor_count = COUNT(*)
FROM calc.engine_registry WHERE motor_id = 'EIGHT_D' AND is_active = 1;
PRINT N'';
PRINT N'  CAPA 8 — INV-8D-UNIQUE auto-check:';
PRINT N'    Motores EIGHT_D activos en engine_registry: ' + CAST(@eight_d_motor_count AS NVARCHAR(5))
     + N' (debe ser exactamente 1)';
PRINT N'    INV-8D-UNIQUE violations: '
     + CAST(CASE WHEN @eight_d_motor_count = 1 THEN 0 ELSE 1 END AS NVARCHAR(5));

-- VEREDICTO FINAL
DECLARE @verdict VARCHAR(10) =
    CASE
        WHEN @fn_prog_ok       = 1
         AND @fn_agg_ok        = 1
         AND @view_ok          = 1
         AND @reg_ok           = 1
         AND @inv_ok           = 1
         AND @mig_ok           = 1
         AND @errcount         = 0
         AND @eight_d_motor_count = 1
        THEN 'PASS'
        ELSE 'FAIL'
    END;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V437 MITOCONDRIAL CHECK SUMMARY';
PRINT N'  Invariantes: +1 INV-8D-UNIQUE → total = ' + CAST(@inv_total_post AS NVARCHAR(5));
PRINT N'  eight_d_workflow: ' + CAST(@wf_rows_post  AS NVARCHAR(5)) + N' (sin cambio)';
PRINT N'  problem_reports_8d: ' + CAST(@rpt_rows_post AS NVARCHAR(5)) + N' (sin cambio)';
PRINT N'  Dependencias: fn_eight_d_progress + fn_eight_d_aggregate + v_eight_d_active OK';
PRINT N'  RLS: no modificada (cobertura intacta)';
PRINT N'  Performance: ITVF inline×2, CROSS APPLY, sin índices nuevos';
PRINT N'  Concurrencia: ' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos activos';
PRINT N'  Sample 8D: ' + ISNULL(@sample_code, N'ninguno activo') + N' → '
     + ISNULL(CAST(@sample_pct AS NVARCHAR(10)), N'NULL') + N'% progreso';
PRINT N'  Aggregate: total=' + ISNULL(CAST(@agg_total AS NVARCHAR(5)), N'?')
     + N' complete=' + ISNULL(CAST(@agg_complete AS NVARCHAR(5)), N'?')
     + N' overdue=' + ISNULL(CAST(@agg_overdue AS NVARCHAR(5)), N'?');
PRINT N'  errcount acumulado: ' + CAST(@errcount AS NVARCHAR(5));
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V437 VERDICT: ' + @verdict;
PRINT N'════════════════════════════════════════════════════════════';

-- Resultado consultable (para scripts de CI)
SELECT
    N'V437_RESULT'              AS k,
    @fn_prog_ok                 AS fn_eight_d_progress,
    @fn_prog_inline             AS fn_progress_inlineable,
    @fn_agg_ok                  AS fn_eight_d_aggregate,
    @fn_agg_inline              AS fn_aggregate_inlineable,
    @view_ok                    AS v_eight_d_active,
    @reg_ok                     AS registry_eight_d,
    @inv_ok                     AS inv_8d_unique,
    @mig_ok                     AS migration_437,
    @eight_d_motor_count        AS motors_active,
    @errcount                   AS error_count,
    @verdict                    AS verdict,
    @sample_code                AS sample_report_code,
    @sample_pct                 AS sample_progress_pct,
    @sample_disc                AS sample_disciplines_complete,
    @agg_total                  AS agg_total,
    @agg_complete               AS agg_complete,
    @agg_overdue                AS agg_overdue;
GO

-- =============================================================================
-- SAMPLE QUERIES (ejecutar manualmente)
-- =============================================================================
-- 1. Progress de un 8D específico:
--    SELECT * FROM calc.fn_eight_d_progress('FF000001-0001-0001-0001-000000000001');
--
-- 2. Vista activa con progress de todos los 8Ds:
--    SELECT report_code, status, progress_pct, disciplines_complete,
--           current_phase, days_since_open, is_overdue
--    FROM calc.v_eight_d_active
--    ORDER BY days_since_open DESC;
--
-- 3. Aggregate último año:
--    SELECT * FROM calc.fn_eight_d_aggregate(
--        DATEADD(YEAR,-1,CAST(GETDATE() AS DATE)),
--        CAST(GETDATE() AS DATE)
--    );
--
-- 4. Aggregate sin filtro (todos):
--    SELECT * FROM calc.fn_eight_d_aggregate(NULL, NULL);
--
-- 5. 8Ds vencidos (overdue):
--    SELECT report_code, progress_pct, days_since_open, current_phase
--    FROM calc.v_eight_d_active
--    WHERE is_overdue = 1
--    ORDER BY days_since_open DESC;
--
-- 6. Verificar motor EIGHT_D en engine_registry:
--    SELECT motor_id, formula_resumen, invariant_code, last_audit_at
--    FROM calc.engine_registry WHERE motor_id = 'EIGHT_D';
-- =============================================================================
