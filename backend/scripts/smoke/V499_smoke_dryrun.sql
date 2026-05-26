SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET XACT_ABORT ON; SET NOCOUNT ON;
USE PaverBD;

DECLARE @director UNIQUEIDENTIFIER = '006835F4-C0B3-4E04-A417-35DF295F1F5C';
DECLARE @paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
DECLARE @die UNIQUEIDENTIFIER = '11FDCD66-F516-48CB-A2EC-82AE7807CCD8';
DECLARE @job_id UNIQUEIDENTIFIER;

EXEC engineering.sp_visi_import_create_job
    @wkf_path='F:/Troquel/M-2395_drytest.wkf', @wkf_filename='M-2395_drytest.wkf',
    @wkf_sha256='dry_run_v499_2026_05_26', @started_by=@director, @company_id=@paver,
    @job_id=@job_id OUTPUT;

UPDATE engineering.visi_import_jobs
   SET die_id=@die, die_number_detected='M-2395', total_bodies_visi=1,
       total_with_posicion=1, total_proposed_import=1, total_accepted=1,
       extracted_at=SYSUTCDATETIME(), status='ready_for_review',
       modified_at=SYSUTCDATETIME(), modified_by=@director
 WHERE id=@job_id;

INSERT INTO engineering.visi_import_job_components
    (id, job_id, body_index, position_code, position_source, revision_code,
     visi_body_name, descripcion, component_category, tipo_componente,
     material, tratamiento, dureza_hrc, acabado,
     bbox_x_mm, bbox_y_mm, bbox_z_mm, cantidad, proveedor, medidas_brutas,
     accepted_by_director, is_spare_part_override, full_payload_json, company_id)
VALUES (NEWID(), @job_id, 1, '1014', 'Posicion_V499_smoke', '99',
        N'Muelle RNR 10x32', NULL, 'spring', 'muelle',
        N'Acero muelle DIN 17223', N'-', NULL, N'BALINIT C STAR',
        10.0, 10.0, 32.0, 4, N'Royme', N'12x12x35',
        1, 1, N'{"smoke":"v499"}', @paver);

EXEC engineering.sp_visi_import_confirm @job_id=@job_id, @confirmed_by=@director;

SELECT TOP 1 position_code, revision_code, supplier_ref,
       CASE WHEN supplier_id IS NOT NULL THEN 'OK_supplier' ELSE 'NO_SUPPLIER' END AS sup_fk,
       coating_text, CASE WHEN coating_id IS NOT NULL THEN 'OK_coating' ELSE 'NO_COATING' END AS coat_fk,
       smart_code_canonical, mdct_layer, mdct_subcategory
FROM engineering.die_components
WHERE die_id=@die AND position_code='1014' AND revision_code='99'
ORDER BY created_at DESC;
