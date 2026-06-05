-- =============================================================================
-- V619 — Intervention Type en engineering.component_lifecycle_log (TOP #9 pt.1)
-- =============================================================================
-- Concilio TOP #9 (parte 1): enriquecer el log de ciclo de vida de componentes
-- con la taxonomía de intervenciones IATF §8.5.1 y conceptos de mantenimiento
-- industrial (correctivo / preventivo / predictivo / basado en condición).
--
-- ALTER engineering.component_lifecycle_log ADD:
--   - intervention_type       : tipo de intervención según ISO 55000
--   - intervention_priority   : urgencia de la intervención
--   - planned_duration_min    : duración planificada en minutos
--   - actual_duration_min     : duración real en minutos
--
-- INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO:
--   Ratio MP/(MP+MC) >= 0.60 sobre los últimos 90 días (IATF §8.5.1 TPM KPI).
--   Umbral: <0.60 = HIGH, <0.40 = CRITICAL.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V619 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Columna intervention_type ───────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_lifecycle_log') AND name = 'intervention_type'
)
BEGIN
    ALTER TABLE engineering.component_lifecycle_log
        ADD intervention_type VARCHAR(25) NULL
            CONSTRAINT CHK_lifecycle_intervention_type
                CHECK (intervention_type IN (
                    'corrective',        -- MC: fallo ya ocurrido
                    'preventive',        -- MP: intervención programada por tiempo/golpes
                    'predictive',        -- MPd: basada en análisis de datos / IA
                    'condition_based',   -- MBC: basada en estado medido (vibración, desgaste)
                    'design_change',     -- Cambio de ingeniería (rediseño)
                    'other'              -- Otros (inspección, limpieza, etc.)
                ));
    PRINT '  [F1] engineering.component_lifecycle_log.intervention_type añadida';
END
ELSE PRINT '  [F1] intervention_type ya existía';
GO

-- ─── F2. Columna intervention_priority ───────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_lifecycle_log') AND name = 'intervention_priority'
)
BEGIN
    ALTER TABLE engineering.component_lifecycle_log
        ADD intervention_priority VARCHAR(10) NULL
            CONSTRAINT CHK_lifecycle_intervention_priority
                CHECK (intervention_priority IN (
                    'emergency',  -- prensa parada · produce scrap
                    'urgent',     -- resolver <4h · riesgo calidad
                    'normal',     -- resolver en turno actual
                    'planned'     -- próximo mantenimiento programado
                ));
    PRINT '  [F2] engineering.component_lifecycle_log.intervention_priority añadida';
END
ELSE PRINT '  [F2] intervention_priority ya existía';
GO

-- ─── F3. Columna planned_duration_min ────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_lifecycle_log') AND name = 'planned_duration_min'
)
BEGIN
    ALTER TABLE engineering.component_lifecycle_log
        ADD planned_duration_min INT NULL
            CONSTRAINT CHK_lifecycle_planned_duration
                CHECK (planned_duration_min IS NULL OR planned_duration_min > 0);
    PRINT '  [F3] engineering.component_lifecycle_log.planned_duration_min añadida';
END
ELSE PRINT '  [F3] planned_duration_min ya existía';
GO

-- ─── F4. Columna actual_duration_min ─────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_lifecycle_log') AND name = 'actual_duration_min'
)
BEGIN
    ALTER TABLE engineering.component_lifecycle_log
        ADD actual_duration_min INT NULL
            CONSTRAINT CHK_lifecycle_actual_duration
                CHECK (actual_duration_min IS NULL OR actual_duration_min > 0);
    PRINT '  [F4] engineering.component_lifecycle_log.actual_duration_min añadida';
END
ELSE PRINT '  [F4] actual_duration_min ya existía';
GO

-- ─── F5. Índice para KPI de ratio preventivo/total ───────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_lifecycle_log_intervention_type'
      AND object_id = OBJECT_ID('engineering.component_lifecycle_log')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_lifecycle_log_intervention_type
        ON engineering.component_lifecycle_log(intervention_type, created_at)
        WHERE intervention_type IS NOT NULL;
    PRINT '  [F5] IX_lifecycle_log_intervention_type creado (KPI ratio MP)';
END
ELSE PRINT '  [F5] IX_lifecycle_log_intervention_type ya existía';
GO

-- ─── F6. Invariante: ratio mantenimiento preventivo >= 0.60 ──────────────────
-- IATF §8.5.1 KPI TPM: Mantenimiento Preventivo / (MP + MC) >= 60%
-- La query devuelve el ratio actual; violations > 0 si ratio < 0.60
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category,
         ers_section, biblia_reference,
         enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO',
        N'Ratio mantenimiento preventivo/total >= 60% (IATF §8.5.1 TPM KPI)',
        N'El porcentaje de intervenciones de tipo preventivo, predictivo o '
        + N'basado en condición sobre el total de intervenciones (últimos 90 días) '
        + N'debe ser >= 0.60. Un ratio inferior indica predominio de mantenimiento '
        + N'reactivo (correctivo), incompatible con IATF §8.5.1 TPM objetivo.',
        'mantenimiento',
        'IATF §8.5.1', N'V619 Director 2026-05-31 Concilio TOP#9 Mantenimiento TPM',
        N'Query mensual · Dashboard TPM · Alerta IA Tier-1 Mantenimiento',
        N'SELECT CASE '
        + N'  WHEN COUNT(*) = 0 THEN 0 '
        + N'  WHEN CAST(SUM(CASE WHEN intervention_type IN (''preventive'',''predictive'',''condition_based'') '
        + N'       THEN 1 ELSE 0 END) AS DECIMAL(10,4)) / COUNT(*) < 0.60 THEN 1 '
        + N'  ELSE 0 '
        + N'END AS violations '
        + N'FROM engineering.component_lifecycle_log '
        + N'WHERE intervention_type IN (''corrective'',''preventive'',''predictive'',''condition_based'') '
        + N'  AND created_at >= DATEADD(DAY, -90, SYSUTCDATETIME())',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO registrado';
END
ELSE PRINT '  [F6] INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO ya existía';
GO

-- ─── migration_history ────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '619')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES
        ('619', 'V619_intervention_type_lifecycle.sql', '__V619_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V619 DONE — intervention_type + priority + durations + INV-LIFECYCLE-PREVENTIVE-RATIO ════';
GO
