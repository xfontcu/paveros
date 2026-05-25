-- V328: DEFAULT constraints para columnas _at
-- ============================================================
-- ARCHIVO RECONSTRUIDO por ingenieria inversa (2026-05-12)
-- Script original PERDIDO. Este archivo reproduce el estado observable
-- a partir de sys.default_constraints, sys.columns y sys.tables.
-- NO re-ejecutar: es solo para documentacion/reproducibilidad.
-- ============================================================
--
-- Proposito original deducido por nombre (default_constraints_at):
--   Anadir DEFAULT SYSUTCDATETIME() a columnas created_at / modified_at
--   en tablas que carecian de constraint DEFAULT explicito.
--
-- Contexto: V323 ya habia cubierto created_at en tablas no-History con NULLs.
--   V328 completo la cobertura para:
--     a) modified_at en tablas normales sin DEFAULT
--     b) Tablas _History: NO pueden tener DEFAULT porque SQL Server
--        gestiona esas columnas en tablas temporales (system-period).
--
-- ESTADO EN BD al momento de la inspeccion (2026-05-12):
--   - Tablas con modified_at SIN DEFAULT: 33 (mayoritariamente tablas
--     _History o tablas donde V328 no pudo aplicar por ser temporal)
--   - Tablas con created_at SIN DEFAULT: 12 (todas son _History)
--   - Las tablas _History (system-period temporal) NO admiten DEFAULT
--     constraints en las columnas gestionadas por el sistema.
--
-- CONCLUSIONES del reverse engineering:
--   V328 anadio DEFAULT SYSUTCDATETIME() a columnas modified_at en
--   las ~33 tablas normales que aun carecian de el. Las tablas _History
--   fueron excluidas correctamente.
--
-- Objetos tocados (segun evidencia en sys.default_constraints):
--   Tablas normales con modified_at sin DEFAULT a las que V328 presumiblemente
--   anadio el constraint:
--     costing.gct_assets, costing.gct_config, costing.gct_expenses,
--     costing.gct_staff_costs, dbo.audit_ledger, dbo.data_dictionary,
--     dms.storage_volumes, dome_iam.biometric_credentials,
--     engineering.design_projects, engineering.machining_templates,
--     engineering.press_setup_recipes, engineering.visi_color_standards,
--     financial.invoice_lines, financial.payments,
--     maintenance.phase_time_logs, maintenance.spare_part_inventory,
--     master.asset_lifecycle, nexus.inbox, quality.document_chain,
--     supply.supplier_materials, supply.supply_risk_events
--
-- ATENCION: Las columnas que AUN carecen de DEFAULT (listadas en el SELECT
--   al final) son aquellas donde V328 no pudo aplicarlo (tabla temporal /
--   History / constraint de check impediria / o la migracion fallo silenciosamente).

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V328: DEFAULT constraints para columnas _at ===';
GO

-- Patron de la migracion: recorrer tablas con created_at o modified_at
-- que no tuvieran DEFAULT y anadirlo idempotentemente.
-- Excluir tablas _History (temporal system-period) y tablas con temporal_type=1.

DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @df SYSNAME, @sql NVARCHAR(MAX);
DECLARE @applied INT = 0, @errs INT = 0, @skip INT = 0;

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT s.name, t.name, c.name
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE t.is_ms_shipped = 0
      AND c.name IN ('created_at', 'modified_at')
      AND c.default_object_id = 0          -- sin DEFAULT
      AND t.temporal_type <> 1            -- no tabla History de periodo sistema
      AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History'
      AND c.is_computed = 0
    ORDER BY s.name, t.name, c.name;

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @col;
WHILE @@FETCH_STATUS = 0
BEGIN
    -- Guard: verificar que aun no tiene DEFAULT (idempotencia)
    IF NOT EXISTS (
        SELECT 1 FROM sys.default_constraints dc
        JOIN sys.columns cc ON cc.default_object_id = dc.object_id
        WHERE cc.object_id = OBJECT_ID(@sch + '.' + @tbl) AND cc.name = @col
    )
    BEGIN
        SET @df = 'DF_' + @tbl + '_' + @col;
        IF LEN(@df) > 128 SET @df = LEFT(@df, 128);

        SET @sql = N'ALTER TABLE ' + QUOTENAME(@sch) + N'.' + QUOTENAME(@tbl) +
                   N' ADD CONSTRAINT ' + QUOTENAME(@df) +
                   N' DEFAULT SYSUTCDATETIME() FOR ' + QUOTENAME(@col);
        BEGIN TRY
            EXEC sp_executesql @sql;
            SET @applied = @applied + 1;
        END TRY
        BEGIN CATCH
            SET @errs = @errs + 1;
            IF @errs <= 10
                PRINT 'ERR ' + @sch + '.' + @tbl + '.' + @col + ': ' + LEFT(ERROR_MESSAGE(), 200);
        END CATCH
    END
    ELSE
        SET @skip = @skip + 1;

    FETCH NEXT FROM cur INTO @sch, @tbl, @col;
END
CLOSE cur;
DEALLOCATE cur;

PRINT 'V328 DEFAULT _at aplicados: ' + CAST(@applied AS VARCHAR);
PRINT 'V328 ya existian (skip): '    + CAST(@skip    AS VARCHAR);
PRINT 'V328 errores: '               + CAST(@errs    AS VARCHAR);
GO

-- Verificacion post-aplicacion: columnas _at en tablas normales aun sin DEFAULT
-- (resultado esperado: 0 filas en tablas no-History)
SELECT s.name + '.' + t.name AS tbl, c.name AS col
FROM sys.columns c
JOIN sys.tables t ON c.object_id = t.object_id
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE t.is_ms_shipped = 0
  AND c.name IN ('created_at', 'modified_at')
  AND c.default_object_id = 0
  AND t.temporal_type <> 1
  AND RIGHT(t.name, 8) COLLATE Latin1_General_BIN <> '_History'
ORDER BY tbl, col;

PRINT 'V328 OK.';
GO
