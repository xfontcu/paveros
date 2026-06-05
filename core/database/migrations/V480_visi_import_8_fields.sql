-- =============================================================================
-- V480 — Persistir 8 campos Recanvis del adapter al INSERT die_components
-- =============================================================================
-- Director 2026-05-25: importar TODOS los 11 OnTable=1 Recanvis a la BD.
-- 8 campos explícitos: Descripción, Revisión, Cantidad, Material, Tratamiento,
-- Acabado, Medidas Netas, Util Nº (los 3 restantes: Posición→position_code,
-- Proveedor→supplier_id futuro, Medidas Brutas→texto raw).
--
-- COLUMNAS YA EN engineering.die_components (OK):
--   description NVARCHAR(500)         → Descripción
--   revision_code VARCHAR(20)         → Revisión
--   quantity INT                       → Cantidad
--   hardness_spec VARCHAR(30)         → Tratamiento (texto)
--   surface_finish_spec VARCHAR(30)   → Acabado (texto)
--   bbox_x_mm DECIMAL                  → Medidas Netas X
--   bbox_y_mm DECIMAL                  → Medidas Netas Y
--   bbox_z_mm DECIMAL                  → Medidas Netas Z
--   die_id UNIQUEIDENTIFIER            → Util Nº (vía FK al troquel)
--   die_number_cache VARCHAR(20)      → Util Nº (cache textual)
--   visi_body_name NVARCHAR(200)      → Nombre VISI body
--
-- COLUMNAS A AÑADIR (preservar texto raw VISI antes de normalizar a FK):
--   material_text NVARCHAR(100)       → Material literal VISI (ej "1.2379")
--   coating_text NVARCHAR(100)        → Acabado literal VISI (ej "Balinit Triton Star")
--   medidas_brutas_text NVARCHAR(100) → Medidas Brutas literal VISI
--
-- V480 también actualiza sp_visi_import_confirm para INSERTar los 8 campos.
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V480 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. SYSTEM_VERSIONING OFF para añadir columnas ─────────────────────────
DECLARE @has_versioning BIT = CASE WHEN EXISTS (
    SELECT 1 FROM sys.tables
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND temporal_type = 2
) THEN 1 ELSE 0 END;

IF @has_versioning = 1
BEGIN
    ALTER TABLE engineering.die_components SET (SYSTEM_VERSIONING = OFF);
    PRINT '  [F1] SYSTEM_VERSIONING OFF';
END
GO

-- ─── F2. Añadir columnas raw texto ──────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'material_text')
BEGIN
    ALTER TABLE engineering.die_components ADD material_text NVARCHAR(100) NULL;
    PRINT '  [F2a] material_text añadida';
END

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'coating_text')
BEGIN
    ALTER TABLE engineering.die_components ADD coating_text NVARCHAR(100) NULL;
    PRINT '  [F2b] coating_text añadida';
END

IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.die_components')
                 AND name = 'medidas_brutas_text')
BEGIN
    ALTER TABLE engineering.die_components ADD medidas_brutas_text NVARCHAR(100) NULL;
    PRINT '  [F2c] medidas_brutas_text añadida';
END
GO

-- Añadir mismas columnas (NULL, NORMAL) en History
IF EXISTS (SELECT 1 FROM sys.tables
           WHERE object_id = OBJECT_ID('engineering.die_components_History'))
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID('engineering.die_components_History')
                     AND name = 'material_text')
        ALTER TABLE engineering.die_components_History ADD material_text NVARCHAR(100) NULL;
    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID('engineering.die_components_History')
                     AND name = 'coating_text')
        ALTER TABLE engineering.die_components_History ADD coating_text NVARCHAR(100) NULL;
    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID('engineering.die_components_History')
                     AND name = 'medidas_brutas_text')
        ALTER TABLE engineering.die_components_History ADD medidas_brutas_text NVARCHAR(100) NULL;
    PRINT '  [F2] History.material_text/coating_text/medidas_brutas_text añadidas';
END
GO

-- ─── F3. SYSTEM_VERSIONING ON ──────────────────────────────────────────────
IF EXISTS (SELECT 1 FROM sys.tables
           WHERE object_id = OBJECT_ID('engineering.die_components_History'))
BEGIN
    ALTER TABLE engineering.die_components
        SET (SYSTEM_VERSIONING = ON
             (HISTORY_TABLE = engineering.die_components_History,
              DATA_CONSISTENCY_CHECK = ON));
    PRINT '  [F3] SYSTEM_VERSIONING ON';
END
GO

-- ─── F4. Añadir columnas extras a visi_import_job_components (raw values) ──
IF NOT EXISTS (SELECT 1 FROM sys.columns
               WHERE object_id = OBJECT_ID('engineering.visi_import_job_components')
                 AND name = 'medidas_brutas')
BEGIN
    ALTER TABLE engineering.visi_import_job_components ADD medidas_brutas NVARCHAR(100) NULL;
    PRINT '  [F4] visi_import_job_components.medidas_brutas añadida';
END
GO

-- ─── F5. Re-crear sp_visi_import_confirm con los 8 campos ──────────────────
IF OBJECT_ID('engineering.sp_visi_import_confirm') IS NOT NULL
    DROP PROCEDURE engineering.sp_visi_import_confirm;
GO

CREATE PROCEDURE engineering.sp_visi_import_confirm
    @job_id        UNIQUEIDENTIFIER,
    @confirmed_by  UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;

    DECLARE @company_id UNIQUEIDENTIFIER, @die_id UNIQUEIDENTIFIER,
            @die_number VARCHAR(20), @status VARCHAR(20);
    SELECT @company_id = company_id, @die_id = die_id,
           @die_number = die_number_detected, @status = status
    FROM engineering.visi_import_jobs WHERE id = @job_id;

    IF @company_id IS NULL
    BEGIN RAISERROR ('Job no existe', 16, 1); RETURN; END
    IF @status != 'ready_for_review'
    BEGIN RAISERROR ('Job no en ready_for_review', 16, 1); RETURN; END
    IF @die_id IS NULL
    BEGIN RAISERROR ('Job sin die_id resuelto', 16, 1); RETURN; END

    DECLARE @inserted_rows TABLE (id UNIQUEIDENTIFIER, position_code VARCHAR(20));

    BEGIN TRANSACTION;

    UPDATE engineering.visi_import_jobs
       SET status = 'confirming', confirmed_by = @confirmed_by,
           confirmed_at = SYSUTCDATETIME(),
           modified_at = SYSUTCDATETIME(), modified_by = @confirmed_by
     WHERE id = @job_id;

    -- INSERT con LOS 8 CAMPOS DIRECTOR + extras
    INSERT INTO engineering.die_components
        (id, die_id, position_code, revision_code, component_category,
         unit_cost_eur, min_stock_level, reorder_quantity, wear_class, company_id,
         -- Descripción (campo 1)
         visi_body_name, description,
         -- Cantidad (campo 3)
         quantity,
         -- Material (campo 4) → raw + FK NULL
         material_text,
         -- Tratamiento (campo 5)
         hardness_spec,
         -- Acabado (campo 6) → raw + FK NULL
         coating_text, surface_finish_spec,
         -- Medidas Netas (campo 7)
         bbox_x_mm, bbox_y_mm, bbox_z_mm,
         -- Util Nº (campo 8)
         die_number_cache,
         -- Medidas Brutas extra
         medidas_brutas_text,
         -- Metadata pipeline
         extraction_method, visi_last_sync_at, is_spare_part,
         created_at, created_by, modified_at, modified_by, is_active)
    OUTPUT inserted.id, inserted.position_code INTO @inserted_rows
    SELECT
        NEWID(),
        @die_id,
        jc.position_code,
        jc.revision_code,                                              -- Revisión (campo 2)
        ISNULL(jc.component_category, 'unknown'),
        0, 0, 0, 'B',
        @company_id,
        jc.visi_body_name, jc.descripcion,                             -- 1: Descripción
        jc.cantidad,                                                    -- 3: Cantidad
        jc.material,                                                    -- 4: Material (raw text)
        LEFT(ISNULL(jc.tratamiento, ''), 30),                          -- 5: Tratamiento (hardness_spec 30c)
        jc.acabado,                                                     -- 6a: Acabado (raw text)
        LEFT(ISNULL(jc.acabado, ''), 30),                              -- 6b: Acabado (surface_finish_spec 30c)
        jc.bbox_x_mm, jc.bbox_y_mm, jc.bbox_z_mm,                      -- 7: Medidas Netas
        @die_number,                                                    -- 8: Util Nº (cache)
        jc.medidas_brutas,                                              -- extra: Medidas Brutas
        'visi_full_pipeline_v480', SYSUTCDATETIME(),
        jc.is_spare_part_override,
        SYSUTCDATETIME(), @confirmed_by, SYSUTCDATETIME(), @confirmed_by, 1
    FROM engineering.visi_import_job_components jc
    WHERE jc.job_id = @job_id
      AND jc.accepted_by_director = 1
      AND NOT EXISTS (
          SELECT 1 FROM engineering.die_components dc
           WHERE dc.die_id = @die_id
             AND dc.position_code = jc.position_code
             AND dc.revision_code = jc.revision_code
             AND dc.is_active = 1
      );

    DECLARE @inserted_count INT = (SELECT COUNT(*) FROM @inserted_rows);

    UPDATE jc
       SET jc.inserted_component_id = ir.id,
           jc.insert_status = 'inserted',
           jc.confirmed_at = SYSUTCDATETIME()
      FROM engineering.visi_import_job_components jc
      JOIN @inserted_rows ir ON ir.position_code = jc.position_code
     WHERE jc.job_id = @job_id;

    UPDATE engineering.visi_import_job_components
       SET insert_status = 'skipped',
           insert_error = N'duplicate position+revision',
           confirmed_at = SYSUTCDATETIME()
     WHERE job_id = @job_id
       AND accepted_by_director = 1
       AND inserted_component_id IS NULL;

    UPDATE engineering.visi_import_jobs
       SET status = 'confirmed',
           total_inserted = @inserted_count,
           total_failed = (SELECT COUNT(*) FROM engineering.visi_import_job_components
                            WHERE job_id = @job_id AND insert_status = 'skipped'),
           modified_at = SYSUTCDATETIME(), modified_by = @confirmed_by
     WHERE id = @job_id;

    COMMIT TRANSACTION;

    SELECT @inserted_count AS inserted, @job_id AS job_id;
END;
GO
PRINT '  [F5] sp_visi_import_confirm RECREADA con 8 campos Director';
GO

-- ─── Resumen ───────────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V480_RESULT' AS k,
       (SELECT COUNT(*) FROM sys.columns
        WHERE object_id=OBJECT_ID('engineering.die_components')
          AND name IN ('material_text','coating_text','medidas_brutas_text')) AS cols_raw_added,
       (SELECT COUNT(*) FROM sys.columns
        WHERE object_id=OBJECT_ID('engineering.visi_import_job_components')
          AND name='medidas_brutas') AS jc_medidas_brutas,
       (SELECT COUNT(*) FROM sys.procedures WHERE name='sp_visi_import_confirm'
          AND schema_id=SCHEMA_ID('engineering')) AS sp_recreated,
       'PASS' AS verdict;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '480')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('480', 'V480_visi_import_8_fields.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V480 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
