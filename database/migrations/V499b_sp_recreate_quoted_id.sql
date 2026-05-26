USE PaverBD;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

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

    IF @company_id IS NULL BEGIN RAISERROR ('Job no existe', 16, 1); RETURN; END
    IF @status != 'ready_for_review' BEGIN RAISERROR ('Job no en ready_for_review', 16, 1); RETURN; END
    IF @die_id IS NULL BEGIN RAISERROR ('Job sin die_id resuelto', 16, 1); RETURN; END

    DECLARE @inserted_rows TABLE (id UNIQUEIDENTIFIER, position_code VARCHAR(20));

    BEGIN TRANSACTION;

    UPDATE engineering.visi_import_jobs
       SET status = 'confirming', confirmed_by = @confirmed_by,
           confirmed_at = SYSUTCDATETIME(),
           modified_at = SYSUTCDATETIME(), modified_by = @confirmed_by
     WHERE id = @job_id;

    INSERT INTO engineering.die_components
        (id, die_id, position_code, revision_code, component_category,
         unit_cost_eur, min_stock_level, reorder_quantity, wear_class, company_id,
         visi_body_name, description, quantity, material_text, hardness_spec,
         coating_text, coating_id, surface_finish_spec,
         supplier_ref, supplier_id,
         bbox_x_mm, bbox_y_mm, bbox_z_mm,
         die_number_cache, medidas_brutas_text,
         extraction_method, visi_last_sync_at, is_spare_part,
         created_at, created_by, modified_at, modified_by, is_active)
    OUTPUT inserted.id, inserted.position_code INTO @inserted_rows
    SELECT
        NEWID(), @die_id, jc.position_code, jc.revision_code,
        ISNULL(jc.component_category, 'other'),
        0, 0, 0, 'B', @company_id,
        jc.visi_body_name, jc.descripcion, jc.cantidad, jc.material,
        LEFT(ISNULL(jc.tratamiento, ''), 30),
        jc.acabado, engineering.fn_resolve_coating_id(jc.acabado),
        LEFT(ISNULL(jc.acabado, ''), 30),
        LEFT(ISNULL(jc.proveedor, ''), 50), engineering.fn_resolve_supplier_id(jc.proveedor),
        jc.bbox_x_mm, jc.bbox_y_mm, jc.bbox_z_mm,
        @die_number, jc.medidas_brutas,
        'visi_full_pipeline_v499', SYSUTCDATETIME(), jc.is_spare_part_override,
        SYSUTCDATETIME(), @confirmed_by, SYSUTCDATETIME(), @confirmed_by, 1
    FROM engineering.visi_import_job_components jc
    WHERE jc.job_id = @job_id AND jc.accepted_by_director = 1
      AND NOT EXISTS (
          SELECT 1 FROM engineering.die_components dc
           WHERE dc.die_id = @die_id AND dc.position_code = jc.position_code
             AND dc.revision_code = jc.revision_code AND dc.is_active = 1);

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
     WHERE job_id = @job_id AND accepted_by_director = 1
       AND inserted_component_id IS NULL;

    UPDATE engineering.visi_import_jobs
       SET status = 'confirmed', total_inserted = @inserted_count,
           total_failed = (SELECT COUNT(*) FROM engineering.visi_import_job_components
                            WHERE job_id = @job_id AND insert_status = 'skipped'),
           modified_at = SYSUTCDATETIME(), modified_by = @confirmed_by
     WHERE id = @job_id;

    COMMIT TRANSACTION;
    SELECT @inserted_count AS inserted, @job_id AS job_id;
END;
GO

SELECT uses_quoted_identifier, uses_ansi_nulls FROM sys.sql_modules WHERE object_id=OBJECT_ID('engineering.sp_visi_import_confirm');
