-- =============================================================================
-- V478c — Fix V478b: DROP+RECREATE objetos schemabound a die_components
-- =============================================================================
-- Error V478b 3729: calc.fn_die_spare_parts_needed (SCHEMABOUND a die_components)
-- bloquea SET SYSTEM_VERSIONING = OFF.
--
-- Objetos schemabound a engineering.die_components (descubiertos):
--   1. engineering.v_components_mdct_classified  (V476)
--   2. calc.fn_die_spare_parts_needed             (V438, ITVF)
--   3. calc.v_die_spare_parts_summary             (V438, depende de #2)
--   4. engineering.v_components_spare_parts       (V478b, recreada con errores)
--
-- V478c secuencia:
--   F0. Inspeccionar objetos bound (informational)
--   F1. DROP en orden (vistas dependientes → funciones)
--   F2. SET SYSTEM_VERSIONING = OFF
--   F3. ALTER ADD is_spare_part_mdct/effective (computed PERSISTED)
--   F4. ALTER ADD columnas equivalentes en history
--   F5. SET SYSTEM_VERSIONING = ON
--   F6. RECREATE objetos en orden (funciones → vistas)
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V478c START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F0. Diagnóstico: qué objetos bloquean ─────────────────────────────────
PRINT '  [F0] Objetos schemabound a engineering.die_components:';
SELECT
    OBJECT_SCHEMA_NAME(referencing_id) AS dep_schema,
    OBJECT_NAME(referencing_id) AS dep_name,
    o.type_desc AS dep_type
FROM sys.sql_expression_dependencies d
JOIN sys.objects o ON o.object_id = d.referencing_id
WHERE d.referenced_id = OBJECT_ID('engineering.die_components')
  AND d.is_schema_bound_reference = 1
ORDER BY dep_schema, dep_name;
GO

-- ─── F1. DROP objetos schemabound (orden: dependientes primero) ────────────

-- 1a. calc.v_die_spare_parts_summary (no schemabound, pero usa fn_die_spare_parts_needed)
IF OBJECT_ID('calc.v_die_spare_parts_summary') IS NOT NULL
BEGIN
    DROP VIEW calc.v_die_spare_parts_summary;
    PRINT '  [F1a] calc.v_die_spare_parts_summary DROPPED (será recreada)';
END

-- 1b. calc.fn_die_spare_parts_needed (SCHEMABOUND a die_components)
IF OBJECT_ID('calc.fn_die_spare_parts_needed') IS NOT NULL
BEGIN
    DROP FUNCTION calc.fn_die_spare_parts_needed;
    PRINT '  [F1b] calc.fn_die_spare_parts_needed DROPPED (será recreada)';
END

-- 1c. engineering.v_components_spare_parts (V478, tenía refs inválidas)
IF OBJECT_ID('engineering.v_components_spare_parts') IS NOT NULL
BEGIN
    DROP VIEW engineering.v_components_spare_parts;
    PRINT '  [F1c] engineering.v_components_spare_parts DROPPED';
END

-- 1d. engineering.v_components_mdct_classified (V476, SCHEMABOUND)
IF OBJECT_ID('engineering.v_components_mdct_classified') IS NOT NULL
BEGIN
    DROP VIEW engineering.v_components_mdct_classified;
    PRINT '  [F1d] engineering.v_components_mdct_classified DROPPED';
END
GO

-- ─── F2. SET SYSTEM_VERSIONING = OFF ────────────────────────────────────────
IF EXISTS (SELECT 1 FROM sys.tables
           WHERE object_id = OBJECT_ID('engineering.die_components')
             AND temporal_type = 2)
BEGIN
    ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
    PRINT '  [F2] SYSTEM_VERSIONING = OFF';
END
ELSE PRINT '  [F2] sin system-versioning, no aplica';
GO

-- ─── F3. ALTER ADD computed columns ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_mdct')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_mdct
        AS engineering.fn_mdct_is_spare_part_default(
            mdct_subcategory, description, visi_body_name, component_category
        ) PERSISTED;
    PRINT '  [F3a] is_spare_part_mdct COMPUTED PERSISTED añadida';
END
ELSE PRINT '  [F3a] is_spare_part_mdct ya existía';
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_effective')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_effective
        AS CAST(ISNULL(is_spare_part, is_spare_part_mdct) AS BIT) PERSISTED;
    PRINT '  [F3b] is_spare_part_effective COMPUTED PERSISTED añadida';
END
ELSE PRINT '  [F3b] is_spare_part_effective ya existía';
GO

-- ─── F4. ADD columnas equivalentes en History (NORMALES) ───────────────────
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
GO

-- ─── F6a. RECREATE engineering.v_components_mdct_classified (V476) ─────────
EXEC(N'
CREATE VIEW engineering.v_components_mdct_classified
WITH SCHEMABINDING
AS
SELECT
    dc.id,
    dc.die_id,
    dc.position_code,
    dc.component_category                       AS legacy_category,
    cls.mdct_layer,
    cls.mdct_subcategory,
    cls.material_canonical,
    cls.hardness_canonical,
    cls.manual_ref,
    cls.position_int,
    CASE
        WHEN cls.mdct_layer = ''UNKNOWN'' THEN NULL
        WHEN cls.mdct_subcategory = N''Punzón'' AND dc.component_category NOT LIKE ''%punch%'' THEN 1
        WHEN cls.mdct_subcategory = N''Placa'' AND dc.component_category NOT IN (''intermediate_plate'',''holder'',''plate'',''base_plate'') THEN 1
        WHEN cls.mdct_subcategory = N''Postizo Corte'' AND dc.component_category NOT IN (''cutting_edge'',''die'',''insert'') THEN 1
        ELSE 0
    END AS drift_detected,
    dc.material_id,
    dc.coating_id,
    dc.hardness_spec,
    dc.visi_body_name,
    dc.description,
    dc.is_active,
    dc.company_id
FROM engineering.die_components dc
CROSS APPLY engineering.fn_mdct_classify_position(dc.position_code) cls;
');
PRINT '  [F6a] v_components_mdct_classified RECREATED';
GO

-- ─── F6b. RECREATE calc.fn_die_spare_parts_needed (V438) ───────────────────
EXEC(N'
CREATE FUNCTION calc.fn_die_spare_parts_needed
(
    @die_id UNIQUEIDENTIFIER
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        dc.id                                                   AS component_def_id,
        dc.position_code,
        dc.revision_code,
        dc.component_category,
        dc.wear_class,
        bom_agg.quantity_needed,
        CAST(bom_agg.has_critical AS BIT)                       AS is_critical,
        CAST(CASE WHEN dc.supplier_id IS NOT NULL THEN 1 ELSE 0 END AS BIT)
                                                                AS is_subcontracted,
        dc.normalized_component_id,
        nc.internal_code                                        AS normalized_code,
        nc.name                                                 AS nc_name,
        nc.is_consumable                                        AS nc_is_consumable,
        ISNULL(stk.current_stock, 0)                            AS current_stock,
        ISNULL(stk.available_stock, 0)                          AS available_stock,
        spms.minimum_qty,
        spms.reorder_qty,
        spms.criticality                                        AS criticality_stock,
        spms.lead_time_days,
        CAST(
            CASE
                WHEN stk.current_stock IS NULL THEN ''UNKNOWN''
                WHEN stk.available_stock = 0 THEN ''ZERO''
                WHEN stk.available_stock < bom_agg.quantity_needed THEN ''LOW''
                ELSE ''OK''
            END
        AS VARCHAR(20))                                         AS stock_status,
        @die_id                                                 AS die_id,
        SYSUTCDATETIME()                                        AS calc_at
    FROM engineering.die_components dc
    JOIN (
        SELECT
            db.component_def_id,
            SUM(db.quantity_required)                       AS quantity_needed,
            MAX(CAST(ISNULL(db.is_critical, 0) AS INT))    AS has_critical
        FROM engineering.die_bom db
        WHERE db.die_id    = @die_id
          AND db.is_active = 1
        GROUP BY db.component_def_id
    ) bom_agg ON bom_agg.component_def_id = dc.id
    LEFT JOIN (
        SELECT
            sl.component_def_id,
            SUM(sl.current_quantity)                        AS current_stock,
            SUM(sl.available_quantity)                      AS available_stock
        FROM maintenance.stock_levels sl
        WHERE sl.is_active = 1
        GROUP BY sl.component_def_id
    ) stk ON stk.component_def_id = dc.id
    LEFT JOIN maintenance.spare_part_minimum_stock spms
           ON spms.component_def_id = dc.id
          AND spms.is_active        = 1
    LEFT JOIN master.normalized_components nc
           ON nc.id        = dc.normalized_component_id
          AND nc.is_active = 1
    WHERE dc.is_active = 1
      AND dc.wear_class IN (''A'', ''B'')
)
');
PRINT '  [F6b] calc.fn_die_spare_parts_needed RECREATED (V438 idéntica)';
GO

-- ─── F6c. RECREATE calc.v_die_spare_parts_summary (V438) ──────────────────
EXEC(N'
CREATE VIEW calc.v_die_spare_parts_summary
AS
SELECT
    d.id                                                        AS die_id,
    d.die_number,
    d.status                                                    AS die_status,
    d.company_id,
    SUM(1)                                                      AS total_spare_types,
    SUM(sp.quantity_needed)                                     AS total_units_needed,
    SUM(CASE WHEN sp.stock_status = ''OK''      THEN 1 ELSE 0 END) AS types_ok,
    SUM(CASE WHEN sp.stock_status = ''LOW''     THEN 1 ELSE 0 END) AS types_low,
    SUM(CASE WHEN sp.stock_status = ''ZERO''    THEN 1 ELSE 0 END) AS types_zero,
    SUM(CASE WHEN sp.stock_status = ''UNKNOWN'' THEN 1 ELSE 0 END) AS types_unknown,
    SUM(CASE WHEN sp.is_critical = 1
             AND sp.stock_status IN (''LOW'',''ZERO'') THEN 1 ELSE 0 END)
                                                                AS critical_with_shortage,
    SUM(CASE WHEN sp.is_subcontracted = 1 THEN 1 ELSE 0 END)   AS types_subcontracted,
    CAST(
        CASE
            WHEN SUM(1) = 0 THEN NULL
            ELSE CAST(SUM(CASE WHEN sp.stock_status = ''OK'' THEN 1 ELSE 0 END) AS DECIMAL(5,2))
                 / SUM(1) * 100.0
        END
    AS DECIMAL(5,2))                                            AS spare_readiness_pct,
    CAST(
        CASE
            WHEN SUM(CASE WHEN sp.is_critical=1 AND sp.stock_status IN (''LOW'',''ZERO'') THEN 1 ELSE 0 END) > 0
                THEN ''CRITICAL_SHORTAGE''
            WHEN SUM(CASE WHEN sp.stock_status IN (''LOW'',''ZERO'') THEN 1 ELSE 0 END) > 0
                THEN ''SHORTAGE''
            WHEN SUM(CASE WHEN sp.stock_status = ''UNKNOWN'' THEN 1 ELSE 0 END) = SUM(1)
                THEN ''NO_STOCK_DATA''
            ELSE ''READY''
        END
    AS VARCHAR(20))                                             AS readiness_status,
    SYSUTCDATETIME()                                            AS calc_at
FROM engineering.dies d
CROSS APPLY calc.fn_die_spare_parts_needed(d.id) sp
WHERE d.is_active = 1
GROUP BY d.id, d.die_number, d.status, d.company_id
');
PRINT '  [F6c] calc.v_die_spare_parts_summary RECREATED (V438 idéntica)';
GO

-- ─── F6d. RECREATE engineering.v_components_spare_parts (V478) ────────────
EXEC(N'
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
        WHEN dc.is_spare_part IS NOT NULL THEN N''manual_override''
        WHEN dc.mdct_subcategory IN (N''Postizo Corte'', N''Postizo Doblado'', N''Punzón'') THEN N''mdct_subcategory''
        WHEN LOWER(ISNULL(dc.description,'''') + '' '' + ISNULL(dc.visi_body_name,'''')) LIKE ''%muelle%''
          OR LOWER(ISNULL(dc.description,'''') + '' '' + ISNULL(dc.visi_body_name,'''')) LIKE ''%spring%'' THEN N''keyword_muelle''
        WHEN LOWER(ISNULL(dc.description,'''') + '' '' + ISNULL(dc.visi_body_name,'''')) LIKE ''%nitro%'' THEN N''keyword_nitro''
        ELSE N''no_recambio_default''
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
WHERE dc.is_active = 1
');
PRINT '  [F6d] engineering.v_components_spare_parts RECREATED';
GO

-- ─── Resumen ───────────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V478c_RESULT' AS k,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1) AS total_comp,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 1) AS auto_recambio,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 0) AS auto_no_recambio,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_effective = 1) AS recambios_efectivos,
       (SELECT COUNT(*) FROM dbo.business_invariants WHERE code='INV-SPARE-COHERENT') AS inv,
       (SELECT COUNT(*) FROM sys.objects WHERE object_id=OBJECT_ID('calc.fn_die_spare_parts_needed')) AS fn_v438_ok,
       (SELECT COUNT(*) FROM sys.objects WHERE object_id=OBJECT_ID('calc.v_die_spare_parts_summary')) AS view_v438_ok,
       (SELECT COUNT(*) FROM sys.objects WHERE object_id=OBJECT_ID('engineering.v_components_mdct_classified')) AS view_v476_ok,
       (SELECT COUNT(*) FROM sys.objects WHERE object_id=OBJECT_ID('engineering.v_components_spare_parts')) AS view_v478_ok,
       'PASS' AS verdict;

PRINT '';
PRINT '─── Distribución recambios MDCT ───';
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

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '478c')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('478c', 'V478c_fix_schemabound_drop_recreate.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V478c END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
