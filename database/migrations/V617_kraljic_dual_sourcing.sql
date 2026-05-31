-- =============================================================================
-- V617 — Kraljic Strategy + Dual Sourcing en engineering.die_components
-- =============================================================================
-- Concilio TOP #5: clasificación estratégica de componentes según la
-- Matriz de Kraljic (1983) para gestión de riesgos de suministro.
-- Los componentes "estratégicos" con único proveedor activan alerta de riesgo.
-- Entradas:
--   - kraljic_position  : cuadrante de la matriz (impacto × riesgo suministro)
--   - is_dual_sourced   : ¿existe segundo proveedor homologado?
--   - secondary_supplier_id: FK a master.suppliers del segundo proveedor
--   - supply_risk_score : 0-100 riesgo de suministro (cuantitativo)
--   - profit_impact_score: 0-100 impacto en margen / coste fabricación
--   - single_source_risk_flag: flag manual/calculado si solo hay 1 proveedor
--   - last_kraljic_review_at: fecha última revisión (IATF §8.4.1 obligatorio)
-- INV: componentes estratégicos de único proveedor → severidad HIGH
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V617 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Columna kraljic_position ────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'kraljic_position'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD kraljic_position VARCHAR(20) NULL
            CONSTRAINT CHK_die_components_kraljic_position
                CHECK (kraljic_position IN ('apalancamiento','estrategico','cuello_botella','rutinario'));
    PRINT '  [F1] engineering.die_components.kraljic_position añadida';
END
ELSE PRINT '  [F1] kraljic_position ya existía';
GO

-- ─── F2. Columna is_dual_sourced ──────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'is_dual_sourced'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD is_dual_sourced BIT NOT NULL DEFAULT 0;
    PRINT '  [F2] engineering.die_components.is_dual_sourced añadida (DEFAULT 0)';
END
ELSE PRINT '  [F2] is_dual_sourced ya existía';
GO

-- ─── F3. Columna secondary_supplier_id + FK ───────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'secondary_supplier_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD secondary_supplier_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_die_components_secondary_supplier
                REFERENCES master.suppliers(id);
    PRINT '  [F3] engineering.die_components.secondary_supplier_id añadida (FK → master.suppliers)';
END
ELSE PRINT '  [F3] secondary_supplier_id ya existía';
GO

-- ─── F4. Columna supply_risk_score ────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'supply_risk_score'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD supply_risk_score TINYINT NULL
            CONSTRAINT CHK_die_components_supply_risk_score
                CHECK (supply_risk_score BETWEEN 0 AND 100);
    PRINT '  [F4] engineering.die_components.supply_risk_score añadida (0-100)';
END
ELSE PRINT '  [F4] supply_risk_score ya existía';
GO

-- ─── F5. Columna profit_impact_score ──────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'profit_impact_score'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD profit_impact_score TINYINT NULL
            CONSTRAINT CHK_die_components_profit_impact_score
                CHECK (profit_impact_score BETWEEN 0 AND 100);
    PRINT '  [F5] engineering.die_components.profit_impact_score añadida (0-100)';
END
ELSE PRINT '  [F5] profit_impact_score ya existía';
GO

-- ─── F6. Columna single_source_risk_flag ─────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'single_source_risk_flag'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD single_source_risk_flag BIT NOT NULL DEFAULT 0;
    PRINT '  [F6] engineering.die_components.single_source_risk_flag añadida (DEFAULT 0)';
END
ELSE PRINT '  [F6] single_source_risk_flag ya existía';
GO

-- ─── F7. Columna last_kraljic_review_at ──────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'last_kraljic_review_at'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD last_kraljic_review_at DATE NULL;
    PRINT '  [F7] engineering.die_components.last_kraljic_review_at añadida';
END
ELSE PRINT '  [F7] last_kraljic_review_at ya existía';
GO

-- ─── F8. Índice sobre kraljic_position para dashboards de riesgo ──────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_kraljic_position'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_kraljic_position
        ON engineering.die_components(kraljic_position, single_source_risk_flag)
        WHERE kraljic_position IS NOT NULL;
    PRINT '  [F8] IX_die_components_kraljic_position creado';
END
ELSE PRINT '  [F8] IX_die_components_kraljic_position ya existía';
GO

-- ─── F9. Invariante: estratégico + único proveedor = alerta ──────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-KRALJIC-DUAL-IF-STRATEGIC')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category,
         ers_section, biblia_reference,
         enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-KRALJIC-DUAL-IF-STRATEGIC',
        N'Componentes estratégicos Kraljic con único proveedor requieren dual-sourcing',
        N'Todo componente clasificado como estratégico (kraljic_position=''estrategico'') '
        + N'con single_source_risk_flag=1 e is_dual_sourced=0 constituye un riesgo de '
        + N'suministro crítico. IATF §8.4.1 exige plan de mitigación documentado.',
        'operations',
        'IATF §8.4.1', N'V617 Director 2026-05-31 Concilio TOP#5 Kraljic Risk',
        N'Query nightly · Dashboard Ingeniería · Alerta IA Tier-1 Compras',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components '
        + N'WHERE kraljic_position = ''estrategico'' '
        + N'  AND single_source_risk_flag = 1 '
        + N'  AND is_dual_sourced = 0 '
        + N'  AND is_active = 1',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F9] INV-COMP-KRALJIC-DUAL-IF-STRATEGIC registrado';
END
ELSE PRINT '  [F9] INV-COMP-KRALJIC-DUAL-IF-STRATEGIC ya existía';
GO

-- ─── migration_history ────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '617')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES
        ('617', 'V617_kraljic_dual_sourcing.sql', '__V617_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V617 DONE — Kraljic + dual-sourcing + INV-COMP-KRALJIC-DUAL-IF-STRATEGIC ════';
GO
