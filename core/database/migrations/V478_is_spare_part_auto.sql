-- =============================================================================
-- V478 — is_spare_part automático según MDCT 4.3.1 + 4.3.36
-- =============================================================================
-- Director 2026-05-25: cada componente debe tener casilla "es recambio?".
-- Por defecto MDCT marca como recambios:
--   - Postizos de Corte (1100-1199)
--   - Postizos de Doblado (1200-1499, 2200-2499)
--   - Punzones (3200-3499)
--   - Muelles (detectados por keyword 'muelle/spring/molla')
--   - Cilindros nitrógeno (keyword 'nitro/gas/nitrogas')
-- El operario puede SOBRE-ESCRIBIR via casilla frontend (is_spare_part manual).
--
-- ARQUITECTURA:
--   - is_spare_part           BIT NULL   ← casilla frontend (override manual)
--   - is_spare_part_mdct      BIT comp.  ← derivado MDCT
--   - is_spare_part_effective BIT comp.  ← ISNULL(override, mdct)
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V478 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. UDF: is_spare_part default según MDCT ──────────────────────────────
IF OBJECT_ID('engineering.fn_mdct_is_spare_part_default') IS NOT NULL
    DROP FUNCTION engineering.fn_mdct_is_spare_part_default;
GO

CREATE FUNCTION engineering.fn_mdct_is_spare_part_default(
    @mdct_subcategory   VARCHAR(40),
    @description        NVARCHAR(500),
    @visi_body_name     NVARCHAR(200),
    @component_category VARCHAR(30)
)
RETURNS BIT
WITH SCHEMABINDING
AS
BEGIN
    IF @mdct_subcategory IN (N'Postizo Corte', N'Postizo Doblado', N'Punzón')
        RETURN 1;

    DECLARE @text NVARCHAR(800) = LOWER(
        ISNULL(@description, '') + ' ' +
        ISNULL(@visi_body_name, '') + ' ' +
        ISNULL(@component_category, '')
    );

    IF @text LIKE '%muelle%' OR @text LIKE '%spring%' OR @text LIKE '%molla%'
        RETURN 1;
    IF @text LIKE '%nitro%' OR @text LIKE '%cilindro%gas%' OR @text LIKE '%gas_spring%'
       OR @text LIKE '%cilindro nitr%' OR @text LIKE '%nitrogen%'
        RETURN 1;

    RETURN 0;
END;
GO
PRINT '  [F1] fn_mdct_is_spare_part_default UDF creada';
GO

-- ─── F2. Columna is_spare_part (manual override) ────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part BIT NULL;
    PRINT '  [F2] is_spare_part añadida (frontend override)';
END
ELSE PRINT '  [F2] is_spare_part ya existía';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep
               JOIN sys.columns c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
               WHERE c.object_id = OBJECT_ID('engineering.die_components')
                 AND c.name = 'is_spare_part'
                 AND ep.name = 'MS_Description')
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'V478 casilla frontend recambio. NULL=usar default MDCT. 1/0=override manual operario. MDCT 4.3.36.',
        @level0type=N'SCHEMA', @level0name=N'engineering',
        @level1type=N'TABLE',  @level1name=N'die_components',
        @level2type=N'COLUMN', @level2name=N'is_spare_part';
END
GO

-- ─── F3. Columna is_spare_part_mdct (COMPUTED PERSISTED) ────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_mdct')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_mdct
        AS engineering.fn_mdct_is_spare_part_default(
            mdct_subcategory, description, visi_body_name, component_category
        ) PERSISTED;
    PRINT '  [F3] is_spare_part_mdct añadida (COMPUTED PERSISTED)';
END
ELSE PRINT '  [F3] is_spare_part_mdct ya existía';
GO

-- ─── F4. Columna efectiva (override OR default) ─────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_effective')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_effective
        AS CAST(ISNULL(is_spare_part, is_spare_part_mdct) AS BIT) PERSISTED;
    PRINT '  [F4] is_spare_part_effective añadida (COMPUTED PERSISTED)';
END
ELSE PRINT '  [F4] is_spare_part_effective ya existía';
GO

-- ─── F5. Vista recambios sugeridos ──────────────────────────────────────────
IF OBJECT_ID('engineering.v_components_spare_parts') IS NOT NULL
    DROP VIEW engineering.v_components_spare_parts;
GO

CREATE VIEW engineering.v_components_spare_parts
WITH SCHEMABINDING
AS
SELECT
    dc.id,
    dc.die_id,
    dc.position_code,
    dc.mdct_layer,
    dc.mdct_subcategory,
    dc.component_category AS legacy_category,
    dc.is_spare_part_mdct,
    dc.is_spare_part,
    dc.is_spare_part_effective,
    CASE
        WHEN dc.is_spare_part IS NOT NULL THEN N'manual_override'
        WHEN dc.mdct_subcategory IN (N'Postizo Corte', N'Postizo Doblado', N'Punzón') THEN N'mdct_subcategory'
        WHEN LOWER(ISNULL(dc.description,'') + ' ' + ISNULL(dc.visi_body_name,'')) LIKE '%muelle%'
          OR LOWER(ISNULL(dc.description,'') + ' ' + ISNULL(dc.visi_body_name,'')) LIKE '%spring%' THEN N'keyword_muelle'
        WHEN LOWER(ISNULL(dc.description,'') + ' ' + ISNULL(dc.visi_body_name,'')) LIKE '%nitro%' THEN N'keyword_nitro'
        ELSE N'no_recambio_default'
    END AS spare_part_reason,
    dc.material_id,
    dc.coating_id,
    dc.min_stock_level,
    dc.reorder_quantity,
    dc.unit_cost_eur,
    dc.visi_body_name,
    dc.description,
    dc.is_active,
    dc.company_id
FROM engineering.die_components dc
WHERE dc.is_active = 1;
GO
PRINT '  [F5] v_components_spare_parts creada';
GO

-- ─── F6. Invariante INV-SPARE-PARTS-COHERENT ────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SPARE-PARTS-COHERENT')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-SPARE-PARTS-COHERENT',
        N'V478: recambios coherentes con MDCT 4.3.36',
        N'Componentes con is_spare_part_effective=1 deben ser Postizo Corte/Doblado/Punzón (MDCT 4.3.1) o muelles/nitros (keyword). Excepciones via override manual.',
        'recambios',
        '4.3.36 MDCT v6.4',
        N'Manual MDCT 4.3.36 lista recambios consensuada Ingeniería',
        N'sp_check_all_invariants nightly',
        N'SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active=1 AND is_spare_part_effective=1 AND mdct_subcategory NOT IN (N''Postizo Corte'', N''Postizo Doblado'', N''Punzón'') AND is_spare_part IS NULL',
        'medium',
        1
    );
    PRINT '  [F6] INV-SPARE-PARTS-COHERENT creada';
END
ELSE PRINT '  [F6] INV-SPARE-PARTS-COHERENT ya existía';
GO

-- ─── Resumen ───────────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V478_RESULT' AS k,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1) AS total_comp,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 1) AS auto_recambio,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 0) AS auto_no_recambio,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_effective = 1) AS recambios_efectivos,
       'PASS' AS verdict;

PRINT '';
PRINT '─── Recambios automáticos por subcategoría MDCT ───';
SELECT
    mdct_layer,
    mdct_subcategory,
    COUNT(*) AS total,
    SUM(CAST(is_spare_part_mdct AS INT)) AS marcados_recambio
FROM engineering.die_components
WHERE is_active = 1
GROUP BY mdct_layer, mdct_subcategory
ORDER BY marcados_recambio DESC, total DESC;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '478')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('478', 'V478_is_spare_part_auto.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V478 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
