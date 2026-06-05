-- =============================================================================
-- V620 — MTBF / MTTR nominal + OEE contribution (TOP #9 parte 2)
-- =============================================================================
-- Concilio TOP #9 (parte 2): parámetros de fiabilidad y mantenibilidad en
-- las tablas de definición e instancia de componentes de troquel.
--
-- engineering.die_components ADD:
--   - mtbf_strokes_nominal       : MTBF en golpes de prensa (diseño)
--   - mttr_minutes_nominal       : MTTR en minutos (reparación estándar)
--   - reliability_score_target   : fiabilidad objetivo [0,1] (ej. 0.9999)
--   - last_mtbf_calculation      : última vez que el worker IA recalculó MTBF
--
-- engineering.component_instances ADD:
--   - oee_contribution_pct       : % de OEE pérdida atribuible a este componente
--
-- INV-COMP-MTBF-VS-REGRIND: advisory LOW — si strokes_at_failure
-- (en component_failures) < mtbf_strokes_nominal * 0.70 de forma consistente
-- sugiere revisar el nominal (o la calidad de fabricación).
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V620 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. die_components: mtbf_strokes_nominal ────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'mtbf_strokes_nominal'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD mtbf_strokes_nominal INT NULL
            CONSTRAINT CHK_die_components_mtbf
                CHECK (mtbf_strokes_nominal IS NULL OR mtbf_strokes_nominal > 0);
    PRINT '  [F1] engineering.die_components.mtbf_strokes_nominal añadida';
END
ELSE PRINT '  [F1] mtbf_strokes_nominal ya existía';
GO

-- ─── F2. die_components: mttr_minutes_nominal ────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'mttr_minutes_nominal'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD mttr_minutes_nominal INT NULL
            CONSTRAINT CHK_die_components_mttr
                CHECK (mttr_minutes_nominal IS NULL OR mttr_minutes_nominal > 0);
    PRINT '  [F2] engineering.die_components.mttr_minutes_nominal añadida';
END
ELSE PRINT '  [F2] mttr_minutes_nominal ya existía';
GO

-- ─── F3. die_components: reliability_score_target ────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'reliability_score_target'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD reliability_score_target DECIMAL(5,4) NULL
            CONSTRAINT CHK_die_components_reliability_target
                CHECK (reliability_score_target IS NULL OR reliability_score_target BETWEEN 0 AND 1);
    PRINT '  [F3] engineering.die_components.reliability_score_target añadida ([0,1])';
END
ELSE PRINT '  [F3] reliability_score_target ya existía';
GO

-- ─── F4. die_components: last_mtbf_calculation ───────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'last_mtbf_calculation'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD last_mtbf_calculation DATETIME2(3) NULL;
    PRINT '  [F4] engineering.die_components.last_mtbf_calculation añadida';
END
ELSE PRINT '  [F4] last_mtbf_calculation ya existía';
GO

-- ─── F5. component_instances: oee_contribution_pct ───────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_instances') AND name = 'oee_contribution_pct'
)
BEGIN
    ALTER TABLE engineering.component_instances
        ADD oee_contribution_pct DECIMAL(5,2) NULL
            CONSTRAINT CHK_component_instances_oee
                CHECK (oee_contribution_pct IS NULL OR oee_contribution_pct BETWEEN 0 AND 100);
    PRINT '  [F5] engineering.component_instances.oee_contribution_pct añadida (0-100%)';
END
ELSE PRINT '  [F5] oee_contribution_pct ya existía';
GO

-- ─── F6. Invariante advisory: MTBF real vs nominal ───────────────────────────
-- Advisory LOW: si los fallos reales ocurren consistentemente antes del 70%
-- del MTBF nominal, hay desviación de diseño que merece revisión.
-- La query cuenta componentes con >= 3 fallos donde media(strokes) < nominal*0.70
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-MTBF-VS-REGRIND')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category,
         ers_section, biblia_reference,
         enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-MTBF-VS-REGRIND',
        N'MTBF real < 70% nominal en ≥3 fallos consecutivos — revisar diseño o fabricación',
        N'Si un componente acumula 3 o más fallos con strokes_at_failure '
        + N'promedio inferior al 70% del mtbf_strokes_nominal declarado en diseño, '
        + N'el nominal probablemente está sobreestimado o hay un defecto recurrente. '
        + N'Advisory LOW: no bloquea producción, activa tarea de revisión ingeniería.',
        'mantenimiento',
        'ISO 55000 §3.2.9', N'V620 Director 2026-05-31 Concilio TOP#9 MTBF Advisory',
        N'Query mensual worker IA Tier-1 · Propuesta revisión MTBF nominal',
        N'SELECT COUNT(*) AS candidates_needing_review '
        + N'FROM ( '
        + N'  SELECT cf.die_component_id, dc.mtbf_strokes_nominal, '
        + N'         COUNT(*) AS fallo_count, '
        + N'         AVG(CAST(cf.strokes_at_failure AS DECIMAL(18,2))) AS avg_strokes '
        + N'  FROM engineering.component_failures cf '
        + N'  INNER JOIN engineering.die_components dc ON dc.id = cf.die_component_id '
        + N'  WHERE cf.strokes_at_failure IS NOT NULL '
        + N'    AND dc.mtbf_strokes_nominal IS NOT NULL '
        + N'    AND dc.mtbf_strokes_nominal > 0 '
        + N'  GROUP BY cf.die_component_id, dc.mtbf_strokes_nominal '
        + N'  HAVING COUNT(*) >= 3 '
        + N'     AND AVG(CAST(cf.strokes_at_failure AS DECIMAL(18,2))) '
        + N'         < dc.mtbf_strokes_nominal * 0.70 '
        + N') AS subq',
        'LOW', 1, SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-COMP-MTBF-VS-REGRIND registrado (advisory LOW)';
END
ELSE PRINT '  [F6] INV-COMP-MTBF-VS-REGRIND ya existía';
GO

-- ─── migration_history ────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '620')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES
        ('620', 'V620_mtbf_mttr_oee_contribution.sql', '__V620_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V620 DONE — MTBF/MTTR/reliability die_components + OEE component_instances + INV ════';
GO
