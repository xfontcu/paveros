-- =============================================================================
-- V367: M2 — Vista SPC sobre phase_time_logs.duration_minutes
-- =============================================================================
-- Cierra GAP-M2 (Exp.24 Calidad Automotriz - SPC sobre tiempos de fase).
-- Las vistas SPC existentes (quality.v_spc_*) operan sobre medidas de pieza,
-- no sobre tiempos de proceso. Esta vista complementa el control estadistico
-- aplicandolo a la variable "duration_minutes" para cada tipo de fase.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'367')
BEGIN
    PRINT 'V367 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

CREATE OR ALTER VIEW maintenance.v_spc_phase_durations
AS
WITH stats AS (
    SELECT
        ocp.phase_type_id,
        COUNT_BIG(*)                                AS sample_n,
        AVG(CAST(ptl.duration_minutes AS DECIMAL(18,4))) AS xbarra,
        STDEV(CAST(ptl.duration_minutes AS DECIMAL(18,4))) AS sigma,
        MIN(ptl.duration_minutes)                   AS x_min,
        MAX(ptl.duration_minutes)                   AS x_max
    FROM maintenance.phase_time_logs ptl
    JOIN maintenance.of_component_phases ocp ON ptl.of_component_phase_id = ocp.id
    WHERE ptl.is_active = 1
      AND ptl.ended_at IS NOT NULL
      AND ptl.duration_minutes IS NOT NULL
      AND ISNULL(ptl.is_training_session, 0) = 0
      AND ISNULL(ptl.data_quality_flag, 0) IN (0, 1)  -- excluye INVALID y ADOPTION
    GROUP BY ocp.phase_type_id
)
SELECT
    pt.id AS phase_type_id,
    pt.code AS phase_code,
    pt.name AS phase_name,
    s.sample_n,
    CAST(s.xbarra AS DECIMAL(18,4)) AS xbarra,
    CAST(s.sigma  AS DECIMAL(18,4)) AS sigma,
    -- Limites de control ±3σ (Shewhart)
    CAST(s.xbarra + 3 * ISNULL(s.sigma, 0) AS DECIMAL(18,4)) AS ucl,
    CAST(s.xbarra - 3 * ISNULL(s.sigma, 0) AS DECIMAL(18,4)) AS lcl,
    CAST(s.xbarra + 2 * ISNULL(s.sigma, 0) AS DECIMAL(18,4)) AS warn_upper,
    CAST(s.xbarra - 2 * ISNULL(s.sigma, 0) AS DECIMAL(18,4)) AS warn_lower,
    CAST(s.x_min AS DECIMAL(18,4)) AS x_min,
    CAST(s.x_max AS DECIMAL(18,4)) AS x_max,
    -- Coeficiente de variacion (medida adimensional de dispersion)
    CASE WHEN s.xbarra > 0
         THEN CAST(100.0 * ISNULL(s.sigma, 0) / s.xbarra AS DECIMAL(9,2))
         ELSE NULL
    END AS cv_pct,
    -- Estado del proceso
    CASE
        WHEN s.sample_n < 25 THEN 'INSUFFICIENT_DATA'
        WHEN s.sigma IS NULL OR s.sigma = 0 THEN 'NO_VARIATION'
        WHEN s.sigma / NULLIF(s.xbarra, 0) < 0.10 THEN 'STABLE'
        WHEN s.sigma / NULLIF(s.xbarra, 0) < 0.25 THEN 'CONTROL'
        ELSE 'OUT_OF_CONTROL'
    END AS process_state,
    SYSUTCDATETIME() AS snapshot_at
FROM stats s
JOIN master.manufacturing_phase_types pt ON s.phase_type_id = pt.id;
GO

PRINT 'Vista maintenance.v_spc_phase_durations creada.';
GO

-- INV-052
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-052')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-052', N'SPC vista sobre duration_minutes',
            N'maintenance.v_spc_phase_durations debe existir con columnas xbarra, sigma, ucl, lcl, process_state. Permite control estadistico de tiempos de fase (no solo medidas de pieza). Cierra GAP-M2 (Exp.24).',
            N'compliance', N'GAP-M2', N'Concilio 45 expertos / Shewhart / IATF 16949', N'view',
            N'SELECT CASE WHEN OBJECT_ID(''maintenance.v_spc_phase_durations'',''V'') IS NULL THEN 1 ELSE (6 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(''maintenance.v_spc_phase_durations'') AND name IN (''xbarra'',''sigma'',''ucl'',''lcl'',''process_state'',''cv_pct''))) END',
            N'medium', 1);
GO

PRINT 'INV-052 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'367')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'367', N'V367_m2_spc_phase_durations_view.sql', N'SHA256_V367_M2_SPC',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V367 OK: vista SPC phase_durations + INV-052.';
END
GO

SET NOEXEC OFF;
GO
