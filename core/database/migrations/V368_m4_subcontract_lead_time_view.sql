-- =============================================================================
-- V368: M4 — Vista maintenance.v_subcontract_lead_time
-- =============================================================================
-- Cierra GAP-M4 (Exp.29 Seguimiento Externo): fases subcontratadas no generan
-- phase_time_logs (correcto, no hay operario interno). Pero falta visibilidad
-- del lead-time real (sent → actual_return) cruzado con coste y resultado de
-- calidad. Esta vista lo expone como un equivalente a phase_time_logs para fases is_subcontracted=1.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'368')
BEGIN
    PRINT 'V368 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

CREATE OR ALTER VIEW maintenance.v_subcontract_lead_time
AS
SELECT
    st.id AS tracking_id,
    st.phase_id,
    ocp.of_component_id AS line_id,
    oc.of_id,
    st.supplier_id,
    pt.code AS phase_code,
    pt.name AS phase_name,
    st.sent_date,
    st.expected_return,
    st.actual_return,
    st.status AS tracking_status,
    -- Lead-time real en dias (entre sent y actual_return o hoy si no ha vuelto)
    CASE
        WHEN st.sent_date IS NULL THEN NULL
        WHEN st.actual_return IS NOT NULL
            THEN DATEDIFF(DAY, st.sent_date, st.actual_return)
        ELSE DATEDIFF(DAY, st.sent_date, CAST(SYSUTCDATETIME() AS DATE))
    END AS lead_days_actual,
    -- Lead-time esperado
    CASE WHEN st.sent_date IS NOT NULL AND st.expected_return IS NOT NULL
         THEN DATEDIFF(DAY, st.sent_date, st.expected_return)
         ELSE NULL
    END AS lead_days_expected,
    st.days_delay,
    CASE WHEN st.actual_return IS NULL AND st.expected_return IS NOT NULL
         THEN CASE WHEN CAST(SYSUTCDATETIME() AS DATE) > st.expected_return THEN 1 ELSE 0 END
         ELSE 0
    END AS is_overdue,
    st.quoted_cost_eur,
    st.actual_cost_eur,
    st.cost_variance_eur,
    st.quality_result,
    -- "Duration equivalente" expresado en minutos (lead_days * 24 * 60) para
    -- alinearse con duration_minutes de phase_time_logs si se quisiera agregar.
    CASE
        WHEN st.sent_date IS NULL THEN NULL
        WHEN st.actual_return IS NOT NULL
            THEN CAST(DATEDIFF(MINUTE, CAST(st.sent_date AS DATETIME2), CAST(st.actual_return AS DATETIME2)) AS DECIMAL(18,4))
        ELSE CAST(DATEDIFF(MINUTE, CAST(st.sent_date AS DATETIME2), SYSUTCDATETIME()) AS DECIMAL(18,4))
    END AS duration_minutes_equivalent,
    ocp.is_subcontracted,
    st.company_id,
    st.created_at,
    st.modified_at
FROM maintenance.subcontract_tracking st
JOIN maintenance.of_component_phases ocp ON ocp.id = st.phase_id
JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
WHERE ocp.is_active = 1;
GO

PRINT 'Vista maintenance.v_subcontract_lead_time creada.';
GO

-- INV-053
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-053')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-053', N'Lead-time subcontratacion visible',
            N'maintenance.v_subcontract_lead_time expone lead-time real (sent->actual_return) + cost variance + quality result + is_overdue de fases subcontratadas. Cierra GAP-M4 (Exp.29).',
            N'compliance', N'GAP-M4', N'Concilio 45 expertos', N'view',
            N'SELECT CASE WHEN OBJECT_ID(''maintenance.v_subcontract_lead_time'',''V'') IS NULL THEN 1 ELSE (5 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.v_subcontract_lead_time'') AND name IN (''lead_days_actual'',''lead_days_expected'',''is_overdue'',''cost_variance_eur'',''duration_minutes_equivalent''))) END',
            N'medium', 1);
GO

PRINT 'INV-053 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'368')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'368', N'V368_m4_subcontract_lead_time_view.sql', N'SHA256_V368_M4',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V368 OK: vista subcontract lead time + INV-053.';
END
GO

SET NOEXEC OFF;
GO
