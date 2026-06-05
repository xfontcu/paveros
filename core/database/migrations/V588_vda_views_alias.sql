-- V588 — VIEWs alias para tablas referenciadas en health.py / VDA evidence
-- Cierra DT-VDA-EVIDENCE-TABLES (#89) detectada por forense 2026-05-29.
-- health.py referencia quality.nonconformity_reports + quality.eight_d_reports
-- que NO existen. Las tablas reales son die_quality_incidents + problem_reports_8d.
-- Solución PGO: VIEWs alias para no romper queries existentes + futuras + auditorías.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON;
GO

IF OBJECT_ID('quality.nonconformity_reports') IS NOT NULL
    DROP VIEW quality.nonconformity_reports;
GO
CREATE VIEW quality.nonconformity_reports AS
SELECT
    id,
    severity,
    status,
    created_at,
    company_id,
    description,
    CAST(1 AS BIT) AS is_active     -- die_quality_incidents no soft-delete
FROM quality.die_quality_incidents;
GO

IF OBJECT_ID('quality.eight_d_reports') IS NOT NULL
    DROP VIEW quality.eight_d_reports;
GO
CREATE VIEW quality.eight_d_reports AS
SELECT
    report_id           AS id,
    report_code,
    title,
    CASE WHEN d8_closed_at IS NOT NULL THEN 'closed' ELSE 'open' END AS status,
    d0_date             AS created_at,
    d8_closed_at,
    d8_closed_by,
    company_id,
    CAST(1 AS BIT) AS is_active     -- problem_reports_8d no soft-delete
FROM quality.problem_reports_8d;
GO

IF OBJECT_ID('rrhh.pgo_customer_satisfaction') IS NOT NULL
    DROP VIEW rrhh.pgo_customer_satisfaction;
GO
-- Alias mínimo: P7 VDA cuenta evaluaciones PGO (proxy customer satisfaction).
CREATE VIEW rrhh.pgo_customer_satisfaction AS
SELECT id, company_id, created_at, CAST(1 AS BIT) AS is_active
FROM rrhh.pgo_evaluations;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='588')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('588', 'V588_vda_views_alias.sql', '__V588_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V588 — Views alias quality.nonconformity_reports + eight_d_reports creadas.';
GO
