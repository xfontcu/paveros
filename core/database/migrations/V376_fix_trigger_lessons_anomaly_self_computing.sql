-- =============================================================================
-- V376: REGRESION-FIX V366 — trigger lessons_anomaly autocalc duration
-- =============================================================================
-- Smoke E2E (2026-05-12 21:51) detectó que trg_ptl_lessons_on_anomaly creaba
-- 0 lessons cuando duration_minutes era NULL en `inserted`.
--
-- Causa raíz: trg_ptl_autocalc_cost_on_close (V354) y trg_ptl_lessons_on_anomaly
-- (V366) son ambos AFTER UPDATE. Si lessons se dispara ANTES que autocalc,
-- ve duration_minutes=NULL y la condición `i.duration_minutes > estimated*2`
-- siempre falla. El segundo UPDATE de autocalc NO re-dispara triggers
-- (anti-recursión por defecto).
--
-- Fix: trigger lessons_anomaly autosuficiente — calcula duration desde
-- DATEDIFF(SECOND, started_at, ended_at) / 60.0 directamente del inserted.
-- Independencia total del orden de triggers.
--
-- CERO PARCHES: CREATE OR ALTER del trigger con el cálculo embebido.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'376')
BEGIN
    PRINT 'V376 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE OR ALTER TRIGGER maintenance.trg_ptl_lessons_on_anomaly
ON maintenance.phase_time_logs
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(ended_at) RETURN;

    DECLARE @sentinel_id UNIQUEIDENTIFIER = '00000000-0000-0000-0000-A1A1A1A1A1A1';

    -- Calculamos duration directamente en CTE para no depender del valor
    -- de la columna duration_minutes (que podria estar NULL si otro trigger
    -- AFTER UPDATE aun no lo calculo).
    ;WITH closing AS (
        SELECT
            i.id, i.of_component_phase_id, i.operator_id, i.company_id,
            i.checkout_reason, i.is_training_session,
            i.started_at, i.ended_at,
            CAST(DATEDIFF(SECOND, i.started_at, i.ended_at) / 60.0 AS DECIMAL(10,4)) AS duration_calc
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        WHERE d.ended_at IS NULL
          AND i.ended_at IS NOT NULL
          AND ISNULL(i.is_training_session, 0) = 0
    )
    INSERT INTO rdi.lessons_learned (
        lesson_code, research_project_id, title,
        what_happened, recommendation,
        lesson_type, impact_level, dissemination_status,
        category, source_type, source_ref_id,
        status, company_id
    )
    SELECT
        N'AUTO-PTL-' + FORMAT(SYSUTCDATETIME(), 'yyyyMMddHHmmssfff') + N'-' + LEFT(REPLACE(CAST(c.id AS NVARCHAR(36)),'-',''), 8),
        @sentinel_id,
        N'Anomalia: duracion ' + CAST(CAST(100.0 * c.duration_calc / NULLIF(ocp.estimated_minutes,0) AS DECIMAL(7,1)) AS NVARCHAR(20))
          + N'% del estimado en fase ' + CAST(c.of_component_phase_id AS NVARCHAR(36)),
        N'Sesion ' + CAST(c.id AS NVARCHAR(36))
          + N' duro ' + CAST(c.duration_calc AS NVARCHAR(20)) + N' min'
          + N' (estimado: ' + CAST(ocp.estimated_minutes AS NVARCHAR(20)) + N' min). '
          + N'Operario: ' + CAST(c.operator_id AS NVARCHAR(36))
          + N'. checkout_reason: ' + ISNULL(c.checkout_reason, N'NULL') + N'.',
        N'Revisar el estimated_minutes del tipo de fase o investigar la causa de la desviacion (operario, maquina, material, instruccion de trabajo).',
        N'process', N'medium', N'pending',
        N'AUTO_ANOMALY', N'PHASE_TIME_LOG', c.id,
        N'draft', c.company_id
    FROM closing c
    INNER JOIN maintenance.of_component_phases ocp ON ocp.id = c.of_component_phase_id
    WHERE ocp.estimated_minutes IS NOT NULL
      AND ocp.estimated_minutes > 0
      AND c.duration_calc > ocp.estimated_minutes * 2;
END;
GO

PRINT 'Trigger maintenance.trg_ptl_lessons_on_anomaly recreado (autosuficiente).';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'376')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'376', N'V376_fix_trigger_lessons_anomaly_self_computing.sql', N'SHA256_V376_FIX_LESSONS',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V376 OK: trigger lessons_anomaly autosuficiente. Independiente del orden de triggers.';
END
GO

SET NOEXEC OFF;
GO
