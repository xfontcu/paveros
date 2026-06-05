-- V587 — Tonnage Gate Engine (Concilio Jefe Taller Prensas, Experto 17)
-- Cierra gap G-A1 con motor REAL (no fake): agregación strip_study_results × press_lines.
-- Hallazgo 2026-05-29: M-2049 asignada a press 40tn requiriendo 214tn (sobrecarga 535%).
-- Umbrales industria estampación firmados Experto 17:
--   margin ≥30%  GREEN     (producción continua segura)
--   margin 10-30% YELLOW   (vigilancia + autorización Director)
--   margin <10%  RED       (parada — daño troquel inminente)
--   margin <0%   CRITICAL  (sobrecarga — rotura prensa + troquel + riesgo operario)
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- ── 1. Function calc.fn_tonnage_gate_status ─────────────────────────────────
IF OBJECT_ID('calc.fn_tonnage_gate_status') IS NOT NULL DROP FUNCTION calc.fn_tonnage_gate_status;
GO
CREATE FUNCTION calc.fn_tonnage_gate_status(@die_id UNIQUEIDENTIFIER)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT TOP 1
        d.id                            AS die_id,
        d.die_number,
        d.press_line_id,
        pl.code                         AS press_code,
        pl.tonnage_tons                 AS press_capacity_tn,
        ssr.required_tonnage            AS required_tonnage_tn,
        ssr.cutting_perimeter_mm,
        ssr.total_force_kn,
        ssr.recommended_press_tn,
        CASE
            WHEN pl.tonnage_tons IS NULL OR ssr.required_tonnage IS NULL THEN NULL
            ELSE CAST((pl.tonnage_tons - ssr.required_tonnage) * 100.0 / pl.tonnage_tons AS DECIMAL(6,2))
        END                             AS margin_pct,
        CASE
            WHEN ssr.required_tonnage IS NULL THEN 'PENDING_STRIP_STUDY'
            WHEN pl.tonnage_tons IS NULL THEN 'NO_PRESS_ASSIGNED'
            WHEN ssr.required_tonnage > pl.tonnage_tons THEN 'CRITICAL_OVERLOAD'
            WHEN (pl.tonnage_tons - ssr.required_tonnage) * 100.0 / pl.tonnage_tons < 10 THEN 'RED'
            WHEN (pl.tonnage_tons - ssr.required_tonnage) * 100.0 / pl.tonnage_tons < 30 THEN 'YELLOW'
            ELSE 'GREEN'
        END                             AS verdict
    FROM engineering.dies d
    LEFT JOIN engineering.press_lines pl ON pl.id = d.press_line_id AND pl.is_active = 1
    OUTER APPLY (
        SELECT TOP 1 required_tonnage, cutting_perimeter_mm, total_force_kn, recommended_press_tn
        FROM engineering.strip_study_results r
        WHERE r.die_id = d.id
        ORDER BY r.created_at DESC
    ) ssr
    WHERE d.id = @die_id AND d.is_active = 1
);
GO

-- ── 2. View engineering.v_tonnage_gate (consolidado todos los dies) ─────────
IF OBJECT_ID('engineering.v_tonnage_gate') IS NOT NULL DROP VIEW engineering.v_tonnage_gate;
GO
CREATE VIEW engineering.v_tonnage_gate AS
SELECT
    d.id                            AS die_id,
    d.die_number,
    d.company_id,
    d.is_demo_data,
    d.press_line_id,
    pl.code                         AS press_code,
    pl.name                         AS press_name,
    pl.tonnage_tons                 AS press_capacity_tn,
    ssr.required_tonnage            AS required_tonnage_tn,
    ssr.cutting_perimeter_mm,
    ssr.total_force_kn,
    ssr.recommended_press_tn,
    CASE
        WHEN pl.tonnage_tons IS NULL OR ssr.required_tonnage IS NULL THEN NULL
        ELSE CAST((pl.tonnage_tons - ssr.required_tonnage) * 100.0 / pl.tonnage_tons AS DECIMAL(6,2))
    END                             AS margin_pct,
    CASE
        WHEN ssr.required_tonnage IS NULL THEN 'PENDING_STRIP_STUDY'
        WHEN pl.tonnage_tons IS NULL THEN 'NO_PRESS_ASSIGNED'
        WHEN ssr.required_tonnage > pl.tonnage_tons THEN 'CRITICAL_OVERLOAD'
        WHEN (pl.tonnage_tons - ssr.required_tonnage) * 100.0 / pl.tonnage_tons < 10 THEN 'RED'
        WHEN (pl.tonnage_tons - ssr.required_tonnage) * 100.0 / pl.tonnage_tons < 30 THEN 'YELLOW'
        ELSE 'GREEN'
    END                             AS verdict,
    ssr_latest.created_at           AS strip_study_date
FROM engineering.dies d
LEFT JOIN engineering.press_lines pl ON pl.id = d.press_line_id AND pl.is_active = 1
OUTER APPLY (
    SELECT TOP 1 required_tonnage, cutting_perimeter_mm, total_force_kn, recommended_press_tn
    FROM engineering.strip_study_results r
    WHERE r.die_id = d.id
    ORDER BY r.created_at DESC
) ssr
OUTER APPLY (
    SELECT TOP 1 created_at FROM engineering.strip_study_results r
    WHERE r.die_id = d.id ORDER BY r.created_at DESC
) ssr_latest
WHERE d.is_active = 1;
GO

-- ── 3. Trigger preventivo: BLOQUEAR asignación die→press undersized ─────────
-- Solo bloquea CRITICAL_OVERLOAD (sobrecarga > capacidad).
-- YELLOW/RED son advertencias visibles en dashboard, no bloqueo (Director decide).
IF OBJECT_ID('engineering.trg_block_die_press_overload') IS NOT NULL
    DROP TRIGGER engineering.trg_block_die_press_overload;
GO
CREATE TRIGGER engineering.trg_block_die_press_overload
ON engineering.dies
FOR INSERT, UPDATE
AS
BEGIN
    SET XACT_ABORT ON; SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted WHERE press_line_id IS NOT NULL)
        RETURN;

    DECLARE @overloads INT = 0;
    SELECT @overloads = COUNT(*)
    FROM inserted i
    INNER JOIN engineering.press_lines pl ON pl.id = i.press_line_id AND pl.is_active = 1
    INNER JOIN (
        SELECT die_id, MAX(required_tonnage) AS req_tn
        FROM engineering.strip_study_results
        GROUP BY die_id
    ) ssr ON ssr.die_id = i.id
    WHERE ssr.req_tn > pl.tonnage_tons;

    IF @overloads > 0
    BEGIN
        RAISERROR('Tonnage Gate BLOQUEO: %d die(s) sobrepasa capacidad prensa asignada (CRITICAL_OVERLOAD). Norma seguridad estampación Experto 17 Jefe Taller Prensas. Reasignar prensa con tonnage_tons >= required_tonnage.', 16, 1, @overloads);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END
GO

-- ── 4. Invariante: 0 dies con CRITICAL_OVERLOAD ─────────────────────────────
-- (No la inserto manualmente; el script de invariants la verá vía view)
-- INV-TONNAGE-GATE-NO-OVERLOAD: SELECT COUNT(*) FROM engineering.v_tonnage_gate WHERE verdict = 'CRITICAL_OVERLOAD'

-- ── 5. Historial de aplicación ───────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='587')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('587', 'V587_tonnage_gate_engine.sql', '__V587_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V587 — Tonnage Gate Engine aplicado.';
GO
