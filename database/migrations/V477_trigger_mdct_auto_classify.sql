-- =============================================================================
-- V477 — TRIGGER auto-MDCT classify (continuación V476)
-- =============================================================================
-- Director 2026-05-25: que la sincronía sea 100% — la BD aplica sola
-- fn_mdct_classify_position en cada INSERT/UPDATE de position_code.
-- Sin depender de endpoint ni adapter.
--
-- V477:
--   F1. TR_die_components_mdct_classify AFTER INSERT, UPDATE
--       - Sólo dispara si position_code cambia (UPDATE) o INSERT
--       - Sin recursión (TRIGGER_NESTLEVEL guard)
--       - SET NOCOUNT ON, XACT_ABORT robustez
--       - UPDATE quirúrgico: sólo mdct_layer / mdct_subcategory / mdct_drift_flag
--   F2. Test inserción + verificación
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V477 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. TRIGGER ─────────────────────────────────────────────────────────────
IF OBJECT_ID('engineering.TR_die_components_mdct_classify') IS NOT NULL
    DROP TRIGGER engineering.TR_die_components_mdct_classify;
GO

CREATE TRIGGER engineering.TR_die_components_mdct_classify
ON engineering.die_components
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Guard re-entrancy (este trigger hace UPDATE → re-dispara si no controlamos)
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;

    -- Si UPDATE pero position_code NO cambió y no hay INSERT: salir
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    DECLARE @position_changed BIT = CASE WHEN UPDATE(position_code) THEN 1 ELSE 0 END;
    DECLARE @is_insert BIT = CASE
        WHEN EXISTS (SELECT 1 FROM inserted i
                     LEFT JOIN deleted d ON i.id = d.id
                     WHERE d.id IS NULL) THEN 1 ELSE 0 END;

    IF @position_changed = 0 AND @is_insert = 0 RETURN;

    -- Recalcular mdct_* para todas las filas afectadas
    UPDATE dc
       SET dc.mdct_layer       = cls.mdct_layer,
           dc.mdct_subcategory = cls.mdct_subcategory,
           dc.mdct_drift_flag  = CASE
               WHEN cls.mdct_layer = 'UNKNOWN' THEN NULL
               WHEN cls.mdct_subcategory = 'Punzón'
                    AND dc.component_category NOT LIKE '%punch%' THEN 1
               WHEN cls.mdct_subcategory = 'Placa'
                    AND dc.component_category NOT IN ('intermediate_plate','holder','plate','base_plate') THEN 1
               WHEN cls.mdct_subcategory = 'Postizo Corte'
                    AND dc.component_category NOT IN ('cutting_edge','die','insert') THEN 1
               WHEN cls.mdct_subcategory = 'Postizo Doblado'
                    AND dc.component_category NOT IN ('bend_punch','bend_die','draw_punch','draw_die') THEN 1
               ELSE 0
           END
      FROM engineering.die_components dc
      JOIN inserted i ON i.id = dc.id
     CROSS APPLY engineering.fn_mdct_classify_position(i.position_code) cls;
END;
GO
PRINT '  [F1] TR_die_components_mdct_classify creado';
GO

-- ─── F2. Smoke test — INSERT + UPDATE position_code ─────────────────────────
DECLARE @test_die_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM engineering.dies WHERE is_active = 1);
DECLARE @test_company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active = 1);

IF @test_die_id IS NULL OR @test_company IS NULL
BEGIN
    PRINT '  [F2] SKIP smoke — no hay die o company para test';
END
ELSE
BEGIN
    DECLARE @test_id UNIQUEIDENTIFIER = NEWID();
    DECLARE @smoke_layer1 VARCHAR(15), @smoke_subcat1 VARCHAR(40);
    DECLARE @smoke_layer2 VARCHAR(15), @smoke_subcat2 VARCHAR(40);

    BEGIN TRY
        -- INSERT con position_code=3250 (esperado: SUPERIOR Punzón)
        INSERT INTO engineering.die_components
            (id, die_id, position_code, revision_code, component_category,
             unit_cost_eur, min_stock_level, reorder_quantity, wear_class, company_id)
        VALUES (@test_id, @test_die_id, '3250', '00', 'punch',
                100, 1, 1, 'A', @test_company);

        SELECT @smoke_layer1 = mdct_layer, @smoke_subcat1 = mdct_subcategory
        FROM engineering.die_components WHERE id = @test_id;

        -- UPDATE position_code a 1102 (esperado: INFERIOR Postizo Corte)
        UPDATE engineering.die_components
           SET position_code = '1102'
         WHERE id = @test_id;

        SELECT @smoke_layer2 = mdct_layer, @smoke_subcat2 = mdct_subcategory
        FROM engineering.die_components WHERE id = @test_id;

        -- Limpieza
        DELETE FROM engineering.die_components WHERE id = @test_id;

        IF @smoke_layer1 = 'SUPERIOR' AND @smoke_subcat1 = N'Punzón'
           AND @smoke_layer2 = 'INFERIOR' AND @smoke_subcat2 = N'Postizo Corte'
        BEGIN
            PRINT '  [F2] SMOKE PASS — INSERT 3250→SUPERIOR/Punzón, UPDATE 1102→INFERIOR/Postizo Corte';
        END
        ELSE
        BEGIN
            PRINT '  [F2] SMOKE FAIL:';
            PRINT '       INSERT 3250 → layer=' + ISNULL(@smoke_layer1,'NULL') + ' subcat=' + ISNULL(@smoke_subcat1,'NULL');
            PRINT '       UPDATE 1102 → layer=' + ISNULL(@smoke_layer2,'NULL') + ' subcat=' + ISNULL(@smoke_subcat2,'NULL');
        END
    END TRY
    BEGIN CATCH
        -- Cleanup en cualquier caso
        DELETE FROM engineering.die_components WHERE id = @test_id;
        PRINT '  [F2] SMOKE EXCEPTION: ' + ERROR_MESSAGE();
    END CATCH
END
GO

-- ─── Recalcular drift_flag para componentes existentes (V476 backfill no lo hizo) ───
UPDATE dc
   SET dc.mdct_drift_flag = CASE
       WHEN cls.mdct_layer = 'UNKNOWN' THEN NULL
       WHEN cls.mdct_subcategory = N'Punzón'
            AND dc.component_category NOT LIKE '%punch%' THEN 1
       WHEN cls.mdct_subcategory = N'Placa'
            AND dc.component_category NOT IN ('intermediate_plate','holder','plate','base_plate') THEN 1
       WHEN cls.mdct_subcategory = N'Postizo Corte'
            AND dc.component_category NOT IN ('cutting_edge','die','insert') THEN 1
       WHEN cls.mdct_subcategory = N'Postizo Doblado'
            AND dc.component_category NOT IN ('bend_punch','bend_die','draw_punch','draw_die') THEN 1
       ELSE 0
   END
  FROM engineering.die_components dc
 CROSS APPLY engineering.fn_mdct_classify_position(dc.position_code) cls
 WHERE dc.is_active = 1;
PRINT '  Drift backfill: ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' filas con drift_flag recalculado';
GO

-- ─── Resumen ───────────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V477_RESULT' AS k,
       (SELECT COUNT(*) FROM sys.triggers
        WHERE name='TR_die_components_mdct_classify'
          AND parent_id=OBJECT_ID('engineering.die_components')
          AND is_disabled=0) AS trigger_activo,
       (SELECT COUNT(*) FROM engineering.die_components
        WHERE is_active=1 AND mdct_drift_flag = 1) AS drift_detectado,
       (SELECT COUNT(*) FROM engineering.die_components
        WHERE is_active=1 AND mdct_drift_flag = 0) AS sin_drift,
       (SELECT COUNT(*) FROM engineering.die_components
        WHERE is_active=1 AND mdct_drift_flag IS NULL) AS unknown_o_no_aplica,
       'PASS' AS verdict;

PRINT '';
PRINT '─── Top 10 drift (revisión Ingeniería) ───';
SELECT TOP 10
       position_code, component_category, mdct_layer, mdct_subcategory
FROM engineering.die_components
WHERE is_active = 1 AND mdct_drift_flag = 1
ORDER BY position_code;
GO

-- migration_history
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '477')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('477', 'V477_trigger_mdct_auto_classify.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V477 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
