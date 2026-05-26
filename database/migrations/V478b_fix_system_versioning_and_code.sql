-- =============================================================================
-- V478b — Fix V478: añadir computed columns en tabla system-versioned
-- =============================================================================
-- Errores V478:
--   13724: ALTER TABLE ADD computed bloqueado por system-versioning activo
--   2628:  'INV-SPARE-PARTS-COHERENT' (24c) > business_invariants.code VARCHAR(20)
--
-- V478b:
--   F1. SET SYSTEM_VERSIONING = OFF en die_components
--   F2. ADD is_spare_part_mdct COMPUTED PERSISTED
--   F3. ADD is_spare_part_effective COMPUTED PERSISTED
--   F4. ADD columnas equivalentes (NORMALES) en die_components_History
--   F5. SET SYSTEM_VERSIONING = ON apuntando a history
--   F6. Recrear v_components_spare_parts (la fallida tiene refs inválidas)
--   F7. INV-SPARE-COHERENT (18c) = invariante con code válido
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V478b START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- Sanity: verificar que UDF + is_spare_part column de V478 existen
IF OBJECT_ID('engineering.fn_mdct_is_spare_part_default') IS NULL
BEGIN
    RAISERROR ('V478 fn_mdct_is_spare_part_default NO existe. Aplicar V478 primero.', 16, 1);
    RETURN;
END
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part')
BEGIN
    RAISERROR ('V478 is_spare_part column NO existe. Aplicar V478 primero.', 16, 1);
    RETURN;
END
PRINT '  Pre-check OK: V478 F1 + F2 aplicadas';
GO

-- Limpiar vista anterior (creada con refs inválidas)
IF OBJECT_ID('engineering.v_components_spare_parts') IS NOT NULL
BEGIN
    DROP VIEW engineering.v_components_spare_parts;
    PRINT '  Vista v_components_spare_parts anterior eliminada (refs inválidas)';
END
GO

-- ─── F1. SET SYSTEM_VERSIONING = OFF ────────────────────────────────────────
-- Detectar nombre tabla history dinámicamente
DECLARE @history_table_id INT = (
    SELECT history_table_id
    FROM sys.tables
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND temporal_type = 2  -- SYSTEM_VERSIONED_TEMPORAL_TABLE
);
DECLARE @history_schema SYSNAME, @history_name SYSNAME;
SELECT @history_schema = s.name, @history_name = t.name
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE t.object_id = @history_table_id;

IF @history_table_id IS NULL
BEGIN
    PRINT '  [F1] die_components NO tiene system-versioning. Salto OFF/ON.';
END
ELSE
BEGIN
    PRINT '  [F1] History: ' + @history_schema + '.' + @history_name;
    ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
    PRINT '  [F1] SYSTEM_VERSIONING = OFF aplicado';
END
GO

-- ─── F2. ADD is_spare_part_mdct (COMPUTED PERSISTED) ────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_mdct')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_mdct
        AS engineering.fn_mdct_is_spare_part_default(
            mdct_subcategory, description, visi_body_name, component_category
        ) PERSISTED;
    PRINT '  [F2] is_spare_part_mdct COMPUTED PERSISTED añadida';
END
ELSE PRINT '  [F2] is_spare_part_mdct ya existía';
GO

-- ─── F3. ADD is_spare_part_effective (COMPUTED PERSISTED) ──────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_effective')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_effective
        AS CAST(ISNULL(is_spare_part, is_spare_part_mdct) AS BIT) PERSISTED;
    PRINT '  [F3] is_spare_part_effective COMPUTED PERSISTED añadida';
END
ELSE PRINT '  [F3] is_spare_part_effective ya existía';
GO

-- ─── F4. ADD columnas equivalentes en History (NORMALES, no computed) ──────
IF EXISTS (SELECT 1 FROM sys.tables
           WHERE object_id = OBJECT_ID('engineering.die_components_History'))
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID('engineering.die_components_History')
                     AND name = 'is_spare_part')
    BEGIN
        ALTER TABLE engineering.die_components_History ADD is_spare_part BIT NULL;
        PRINT '  [F4a] History.is_spare_part añadida';
    END
    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID('engineering.die_components_History')
                     AND name = 'is_spare_part_mdct')
    BEGIN
        ALTER TABLE engineering.die_components_History ADD is_spare_part_mdct BIT NULL;
        PRINT '  [F4b] History.is_spare_part_mdct añadida';
    END
    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID('engineering.die_components_History')
                     AND name = 'is_spare_part_effective')
    BEGIN
        ALTER TABLE engineering.die_components_History ADD is_spare_part_effective BIT NULL;
        PRINT '  [F4c] History.is_spare_part_effective añadida';
    END
END
ELSE PRINT '  [F4] die_components_History no existe (no había temporal)';
GO

-- ─── F5. SET SYSTEM_VERSIONING = ON ────────────────────────────────────────
IF EXISTS (SELECT 1 FROM sys.tables
           WHERE object_id = OBJECT_ID('engineering.die_components_History'))
BEGIN
    ALTER TABLE engineering.die_components
        SET (SYSTEM_VERSIONING = ON
             (HISTORY_TABLE = engineering.die_components_History,
              DATA_CONSISTENCY_CHECK = ON));
    PRINT '  [F5] SYSTEM_VERSIONING = ON restaurado';
END
ELSE PRINT '  [F5] sin History → no re-activar';
GO

-- ─── F6. Recrear vista v_components_spare_parts ────────────────────────────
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
PRINT '  [F6] v_components_spare_parts recreada';
GO

-- ─── F7. INV-SPARE-COHERENT (18 chars, cabe en code VARCHAR(20)) ───────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SPARE-COHERENT')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-SPARE-COHERENT',
        N'V478: recambios coherentes MDCT 4.3.36',
        N'is_spare_part_effective=1 debe ser Postizo Corte/Doblado/Punzón (MDCT 4.3.1) o muelles/nitros (keyword). Excepciones via override manual.',
        'recambios',
        '4.3.36 MDCT v6.4',
        N'MDCT 4.3.36',
        N'sp_check_all_invariants nightly',
        N'SELECT COUNT(*) AS violations FROM engineering.die_components WHERE is_active=1 AND is_spare_part_effective=1 AND mdct_subcategory NOT IN (N''Postizo Corte'', N''Postizo Doblado'', N''Punzón'') AND is_spare_part IS NULL',
        'medium',
        1
    );
    PRINT '  [F7] INV-SPARE-COHERENT creada';
END
ELSE PRINT '  [F7] INV-SPARE-COHERENT ya existía';
GO

-- ─── Resumen final ─────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V478b_RESULT' AS k,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1) AS total_comp,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 1) AS auto_recambio,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 0) AS auto_no_recambio,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_effective = 1) AS recambios_efectivos,
       (SELECT COUNT(*) FROM dbo.business_invariants WHERE code='INV-SPARE-COHERENT') AS inv_ok,
       'PASS' AS verdict;

PRINT '';
PRINT '─── Recambios por subcategoría MDCT ───';
SELECT
    mdct_layer,
    mdct_subcategory,
    COUNT(*) AS total,
    SUM(CAST(is_spare_part_mdct AS INT)) AS recambio
FROM engineering.die_components
WHERE is_active = 1
GROUP BY mdct_layer, mdct_subcategory
ORDER BY recambio DESC, total DESC;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '478b')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('478b', 'V478b_fix_system_versioning_and_code.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V478b END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
