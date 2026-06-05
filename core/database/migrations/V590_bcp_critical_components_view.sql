-- V590 — Vista BCP componentes críticos (NM4-2 ISO 22301)
-- Concilio Forense 2026-05-29: identifica componentes con riesgo de continuidad:
-- wear_class A (críticos uso) × min_stock_level bajo × supplier con lead_time > 30d.
-- Director Compras puede demostrar plan de continuidad ante auditor.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

IF OBJECT_ID('engineering.v_bcp_critical_components') IS NOT NULL
    DROP VIEW engineering.v_bcp_critical_components;
GO
CREATE VIEW engineering.v_bcp_critical_components AS
SELECT
    dc.id                       AS component_id,
    dc.die_id,
    d.die_number,
    dc.position_code,
    dc.component_category,
    dc.wear_class,
    dc.min_stock_level,
    dc.supplier_id,
    s.name                      AS supplier_name,
    s.lead_time_days,
    s.avg_lead_deviation_days,
    dc.company_id,
    dc.is_demo_data,
    -- Criticidad BCP: wear_class A (alto desgaste) + (sin proveedor O lead_time > 30d)
    CASE
        WHEN dc.wear_class = 'A' AND (s.lead_time_days IS NULL OR s.lead_time_days > 30) THEN 'CRITICAL'
        WHEN dc.wear_class = 'A' AND s.lead_time_days > 14 THEN 'HIGH'
        WHEN dc.wear_class IN ('A', 'B') AND s.lead_time_days IS NULL THEN 'HIGH'
        WHEN dc.wear_class = 'A' THEN 'MEDIUM'
        ELSE 'LOW'
    END                         AS bcp_risk_level,
    CASE
        WHEN s.id IS NULL THEN 'NO_SUPPLIER'
        WHEN s.lead_time_days IS NULL THEN 'NO_LEAD_TIME'
        WHEN s.lead_time_days > 30 THEN 'LONG_LEAD'
        WHEN s.lead_time_days > 14 THEN 'MEDIUM_LEAD'
        ELSE 'SHORT_LEAD'
    END                         AS bcp_continuity_status
FROM engineering.die_components dc
LEFT JOIN engineering.dies d ON d.id = dc.die_id
LEFT JOIN master.suppliers s ON s.id = dc.supplier_id AND s.is_active = 1
WHERE dc.is_active = 1
  AND dc.wear_class IN ('A', 'B');
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='590')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('590', 'V590_bcp_critical_components_view.sql', '__V590_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V590 — engineering.v_bcp_critical_components creada.';
GO
