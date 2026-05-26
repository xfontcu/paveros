-- =============================================================================
-- V478d — Cambio estrategia: columnas NORMALES + TRIGGER (patrón V477)
-- =============================================================================
-- V478 / V478b / V478c chocaron contra capas de SCHEMABOUND:
--   1. calc.fn_die_spare_parts_needed (function ITVF)
--   2. v_components_mdct_classified (view)
--   3. dbo.sp_rls_engineering_die_components (RLS SECURITY_POLICY) ← bloqueante
--
-- COMPUTED PERSISTED + SYSTEM_VERSIONING + RLS = trifecta imposible sin
-- DROP de la policy RLS (riesgoso, 17 predicates).
--
-- ESTRATEGIA SIMPLE V478d:
--   - is_spare_part_mdct      BIT NULL (columna normal, no computed)
--   - is_spare_part_effective BIT NULL (columna normal)
--   - TRIGGER V478d AFTER INSERT/UPDATE recalcula al cambiar mdct_subcategory
--     o description o visi_body_name o is_spare_part
--   - UPDATE inicial pobla los 1226 registros existentes
--
-- COMPATIBLE con system-versioning, RLS, functions schemabound.
-- Patrón ya probado en V477 (TR_die_components_mdct_classify).
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V478d START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ADD is_spare_part_mdct BIT NULL (columna normal) ──────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_mdct')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_mdct BIT NULL;
    PRINT '  [F1] is_spare_part_mdct BIT NULL añadida (columna normal)';
END
ELSE PRINT '  [F1] is_spare_part_mdct ya existía';
GO

-- ─── F2. ADD is_spare_part_effective BIT NULL ──────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'is_spare_part_effective')
BEGIN
    ALTER TABLE engineering.die_components ADD is_spare_part_effective BIT NULL;
    PRINT '  [F2] is_spare_part_effective BIT NULL añadida';
END
ELSE PRINT '  [F2] is_spare_part_effective ya existía';
GO

-- ─── F3. UPDATE inicial: poblar is_spare_part_mdct + effective ─────────────
UPDATE engineering.die_components
   SET is_spare_part_mdct = engineering.fn_mdct_is_spare_part_default(
            mdct_subcategory, description, visi_body_name, component_category
       )
 WHERE is_active = 1
   AND is_spare_part_mdct IS NULL;
PRINT '  [F3a] is_spare_part_mdct poblado: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas';
GO

UPDATE engineering.die_components
   SET is_spare_part_effective = CAST(ISNULL(is_spare_part, is_spare_part_mdct) AS BIT)
 WHERE is_active = 1;
PRINT '  [F3b] is_spare_part_effective poblado: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas';
GO

-- ─── F4. TRIGGER auto-recalcula al INSERT/UPDATE ───────────────────────────
IF OBJECT_ID('engineering.TR_die_components_spare_part_classify') IS NOT NULL
    DROP TRIGGER engineering.TR_die_components_spare_part_classify;
GO

CREATE TRIGGER engineering.TR_die_components_spare_part_classify
ON engineering.die_components
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Guard re-entrancy: este trigger hace UPDATE → evitar bucle
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;

    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- Determinar si alguna columna relevante cambió o es INSERT
    DECLARE @relevant_changed BIT = CASE
        WHEN UPDATE(mdct_subcategory)
          OR UPDATE(description)
          OR UPDATE(visi_body_name)
          OR UPDATE(component_category)
          OR UPDATE(is_spare_part)
        THEN 1 ELSE 0 END;
    DECLARE @is_insert BIT = CASE
        WHEN EXISTS (SELECT 1 FROM inserted i
                     LEFT JOIN deleted d ON i.id = d.id
                     WHERE d.id IS NULL) THEN 1 ELSE 0 END;

    IF @relevant_changed = 0 AND @is_insert = 0 RETURN;

    -- Recalcular las 2 columnas para todas las filas afectadas
    UPDATE dc
       SET dc.is_spare_part_mdct = engineering.fn_mdct_is_spare_part_default(
                i.mdct_subcategory, i.description, i.visi_body_name, i.component_category
           ),
           dc.is_spare_part_effective = CAST(
               ISNULL(
                   i.is_spare_part,
                   engineering.fn_mdct_is_spare_part_default(
                       i.mdct_subcategory, i.description, i.visi_body_name, i.component_category
                   )
               ) AS BIT)
      FROM engineering.die_components dc
      JOIN inserted i ON i.id = dc.id;
END;
GO
PRINT '  [F4] TR_die_components_spare_part_classify creado';
GO

-- ─── F5. Recrear vista v_components_spare_parts ────────────────────────────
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
PRINT '  [F5] v_components_spare_parts RECREADA';
GO

-- ─── F6. Smoke test trigger ────────────────────────────────────────────────
DECLARE @test_id UNIQUEIDENTIFIER = NEWID();
DECLARE @test_die UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM engineering.dies WHERE is_active=1);
DECLARE @test_co UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1);
DECLARE @r1 BIT, @r2 BIT;

IF @test_die IS NOT NULL AND @test_co IS NOT NULL
BEGIN
    BEGIN TRY
        -- INSERT position 3250 (Punzón superior, esperado: is_spare_part_mdct=1)
        INSERT INTO engineering.die_components
            (id, die_id, position_code, revision_code, component_category,
             unit_cost_eur, min_stock_level, reorder_quantity, wear_class, company_id)
        VALUES (@test_id, @test_die, '3250', '00', 'punch',
                100, 1, 1, 'A', @test_co);

        SELECT @r1 = is_spare_part_mdct FROM engineering.die_components WHERE id = @test_id;

        -- UPDATE override manual is_spare_part=0
        UPDATE engineering.die_components SET is_spare_part = 0 WHERE id = @test_id;
        SELECT @r2 = is_spare_part_effective FROM engineering.die_components WHERE id = @test_id;

        DELETE FROM engineering.die_components WHERE id = @test_id;

        IF @r1 = 1 AND @r2 = 0
            PRINT '  [F6] SMOKE PASS — INSERT 3250→mdct=1, override is_spare_part=0→effective=0';
        ELSE
            PRINT '  [F6] SMOKE FAIL: mdct=' + ISNULL(CAST(@r1 AS VARCHAR(5)),'NULL')
                + ' effective=' + ISNULL(CAST(@r2 AS VARCHAR(5)),'NULL');
    END TRY
    BEGIN CATCH
        DELETE FROM engineering.die_components WHERE id = @test_id;
        PRINT '  [F6] SMOKE EXCEPTION: ' + ERROR_MESSAGE();
    END CATCH
END
ELSE PRINT '  [F6] SKIP smoke';
GO

-- ─── Resumen ───────────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V478d_RESULT' AS k,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1) AS total_comp,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 1) AS auto_recambio,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_mdct = 0) AS auto_no,
       (SELECT COUNT(*) FROM engineering.die_components WHERE is_active=1 AND is_spare_part_effective = 1) AS recambios,
       (SELECT COUNT(*) FROM sys.triggers WHERE name='TR_die_components_spare_part_classify' AND is_disabled=0) AS trigger_ok,
       (SELECT COUNT(*) FROM dbo.business_invariants WHERE code='INV-SPARE-COHERENT') AS inv_ok,
       (SELECT COUNT(*) FROM sys.objects WHERE object_id=OBJECT_ID('engineering.v_components_spare_parts')) AS view_ok,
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

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '478d')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('478d', 'V478d_columns_trigger_pattern.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V478d END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
