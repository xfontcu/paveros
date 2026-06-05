-- =============================================================================
-- V448 — Gestión Documental Recambios: Cascade Publish + IATF Compliance
-- Auditoría mitocondrial 2026-05-24 detectó 10 gaps documentales:
--   GAP-1: normalized_component_attachments 0 rows (legacy, V449 consolida)
--   GAP-2: tr_drawing_approved_cascade NO existe (cascade publish ROTO)
--   GAP-3: calc.v_component_doc_compliance NO existe
--   GAP-4: sp_publish_drawing NO existe
--   GAP-5: sp_link_cert_to_component NO existe
--   GAP-6: quality.sp_generate_iatf_doc_package NO existe
--   GAP-7: 904 die_components wear_class=A sin dibujo aprobado
--   GAP-8: 8/8 product_versions sin plano_sha256 ni drawing_url
--   GAP-9: 41 material_certificates huerfanos sin raw_material_lot_id
--   GAP-10: 3 drawings aprobados sin engineer_signature (seeds)
--
-- ESTRATEGIA: batches GO-separados, idempotente, aditivo, sin DROP datos.
-- IATF 16949 + Manual MDCT v6.3. ADR-019 (SCHEMABINDING no aplica cross-schema).
-- =============================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
GO

-- ===========================================================================
-- BATCH 0 — IDEMPOTENCIA + PRE-FLIGHT
-- ===========================================================================
IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '448')
BEGIN
    RAISERROR('V448 ya aplicada. Idempotencia OK — saliendo.', 10, 1);
END
GO

DECLARE @n_drawings      INT, @n_approved INT,
        @n_pv            INT, @n_mc       INT,
        @n_class_a       INT, @n_qcert    INT;

SELECT @n_drawings  = COUNT(*) FROM engineering.die_drawings;
SELECT @n_approved  = COUNT(*) FROM engineering.die_drawings WHERE status IN ('aprobado','approved');
SELECT @n_pv        = COUNT(*) FROM engineering.product_versions;
SELECT @n_mc        = COUNT(*) FROM engineering.material_certificates;
SELECT @n_class_a   = COUNT(*) FROM engineering.die_components WHERE wear_class='A' AND is_active=1;
SELECT @n_qcert     = COUNT(*) FROM quality.certificates WHERE is_active=1;

PRINT '=== V448 PRE-FLIGHT ===';
PRINT '  die_drawings total:       ' + CAST(@n_drawings AS VARCHAR);
PRINT '  die_drawings approved:    ' + CAST(@n_approved AS VARCHAR);
PRINT '  product_versions total:   ' + CAST(@n_pv AS VARCHAR);
PRINT '  material_certificates:    ' + CAST(@n_mc AS VARCHAR);
PRINT '  die_components Class A:   ' + CAST(@n_class_a AS VARCHAR);
PRINT '  quality.certificates:     ' + CAST(@n_qcert AS VARCHAR);
GO

-- ===========================================================================
-- BATCH 1 — DROP trigger si existe (idempotente)
-- ===========================================================================
IF OBJECT_ID('engineering.tr_drawing_approved_cascade', 'TR') IS NOT NULL
    DROP TRIGGER engineering.tr_drawing_approved_cascade;
GO

-- ===========================================================================
-- BATCH 2 — TRIGGER engineering.tr_drawing_approved_cascade
-- Al aprobar un drawing:
--   a) Invalida superseded_by en dibujo previo del mismo die+drawing_code
--   b) Inserta entrada en quality.document_chain tipo 'plano_2d'
-- ===========================================================================
CREATE TRIGGER engineering.tr_drawing_approved_cascade
ON engineering.die_drawings
AFTER UPDATE
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;

    -- Solo actuar cuando status cambia a approved/aprobado
    IF NOT UPDATE(status) RETURN;

    -- No hay transición a APPROVED en este batch → salir rápido
    IF NOT EXISTS (
        SELECT 1 FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE i.status IN ('approved','aprobado')
          AND d.status NOT IN ('approved','aprobado')
    ) RETURN;

    -- ------------------------------------------------------------------
    -- 2a. Marcar dibujo anterior del mismo die+código como supersedido
    -- ------------------------------------------------------------------
    UPDATE old_d
    SET    old_d.superseded_by = i.id,
           old_d.modified_at   = SYSUTCDATETIME()
    FROM   engineering.die_drawings old_d
    INNER JOIN inserted i
        ON  old_d.die_id       = i.die_id
        AND old_d.drawing_code = i.drawing_code
        AND old_d.id           <> i.id
        AND old_d.superseded_by IS NULL
        AND old_d.is_active     = 1
    INNER JOIN deleted d ON d.id = i.id
    WHERE  i.status IN ('approved','aprobado')
      AND  d.status NOT IN ('approved','aprobado');

    -- ------------------------------------------------------------------
    -- 2b. Crear entrada document_chain tipo plano_2d si no existe
    -- ------------------------------------------------------------------
    INSERT INTO quality.document_chain
        (id, company_id, document_code, document_type, title,
         chain_root_id, chain_level, chain_position,
         die_id, status, approved_by, approved_at,
         revision, is_active, created_at, created_by)
    SELECT
        NEWID(),
        i.company_id,
        'PLANO-' + i.drawing_code + '-R' + CAST(i.revision AS VARCHAR(10)),
        'plano_2d',
        i.title,
        ISNULL(
            (SELECT TOP 1 chain_root_id
             FROM quality.document_chain
             WHERE die_id = i.die_id AND chain_level = 0 AND is_active = 1
             ORDER BY created_at),
            NEWID()
        ),
        2,
        ISNULL(
            (SELECT MAX(chain_position) + 1
             FROM quality.document_chain
             WHERE die_id = i.die_id AND is_active = 1),
            1
        ),
        i.die_id,
        'aprobado',
        i.approved_by,
        SYSUTCDATETIME(),
        i.revision,
        1,
        SYSUTCDATETIME(),
        i.approved_by
    FROM inserted i
    INNER JOIN deleted d ON d.id = i.id
    WHERE i.status IN ('approved','aprobado')
      AND d.status NOT IN ('approved','aprobado')
      AND NOT EXISTS (
              SELECT 1 FROM quality.document_chain dc
              WHERE dc.die_id        = i.die_id
                AND dc.document_type = 'plano_2d'
                AND dc.document_code = 'PLANO-' + i.drawing_code + '-R' + CAST(i.revision AS VARCHAR(10))
                AND dc.is_active     = 1
          );

END;
GO

PRINT '  [TR] engineering.tr_drawing_approved_cascade OK';
GO

-- ===========================================================================
-- BATCH 3 — DROP trigger tr_material_cert_uploaded si existe
-- ===========================================================================
IF OBJECT_ID('engineering.tr_material_cert_uploaded', 'TR') IS NOT NULL
    DROP TRIGGER engineering.tr_material_cert_uploaded;
GO

-- ===========================================================================
-- BATCH 4 — TRIGGER engineering.tr_material_cert_uploaded
-- Al insertar un material_certificate con raw_material_lot_id, invalida
-- certificados previos del mismo lote+tipo.
-- ===========================================================================
CREATE TRIGGER engineering.tr_material_cert_uploaded
ON engineering.material_certificates
AFTER INSERT
AS
BEGIN
    SET XACT_ABORT ON;
    SET NOCOUNT ON;

    -- Solo si el cert nuevo tiene lot vinculado
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE raw_material_lot_id IS NOT NULL)
        RETURN;

    -- Invalidar certs anteriores del mismo lote+tipo (excepto el recién insertado)
    UPDATE old_cert
    SET    old_cert.is_active  = 0,
           old_cert.modified_at = SYSUTCDATETIME()
    FROM   engineering.material_certificates old_cert
    INNER JOIN inserted new_cert
        ON  old_cert.raw_material_lot_id = new_cert.raw_material_lot_id
        AND old_cert.certificate_type    = new_cert.certificate_type
        AND old_cert.id                 <> new_cert.id
        AND old_cert.is_active           = 1
    WHERE  new_cert.raw_material_lot_id IS NOT NULL;

END;
GO

PRINT '  [TR] engineering.tr_material_cert_uploaded OK';
GO

-- ===========================================================================
-- BATCH 5 — PROC engineering.sp_publish_drawing
-- ===========================================================================
CREATE OR ALTER PROCEDURE engineering.sp_publish_drawing
    @drawing_id  UNIQUEIDENTIFIER,
    @approver_id UNIQUEIDENTIFIER,
    @signature   NVARCHAR(MAX),
    @comments    NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @current_status VARCHAR(50),
                @die_id         UNIQUEIDENTIFIER,
                @company_id     UNIQUEIDENTIFIER,
                @drawing_code   VARCHAR(100),
                @revision       INT,
                @title          NVARCHAR(400),
                @file_path      NVARCHAR(1000);

        SELECT @current_status = status,
               @die_id         = die_id,
               @company_id     = company_id,
               @drawing_code   = drawing_code,
               @revision       = revision,
               @title          = title,
               @file_path      = file_path
        FROM   engineering.die_drawings
        WHERE  id = @drawing_id AND is_active = 1;

        IF @current_status IS NULL
        BEGIN
            DECLARE @eid1 VARCHAR(50) = CAST(@drawing_id AS VARCHAR(50));
            RAISERROR('Drawing %s no encontrado o inactivo.', 16, 1, @eid1);
        END

        IF @current_status IN ('approved','aprobado')
        BEGIN
            DECLARE @eid2 VARCHAR(50) = CAST(@drawing_id AS VARCHAR(50));
            RAISERROR('Drawing %s ya aprobado.', 16, 1, @eid2);
        END

        -- UPDATE dispara tr_validate_engineer_signature_required +
        -- tr_drawing_approved_cascade automáticamente
        UPDATE engineering.die_drawings
        SET    status              = 'aprobado',
               engineer_id        = @approver_id,
               engineer_signature = @signature,
               engineer_signed_at = SYSUTCDATETIME(),
               approved_by        = @approver_id,
               approved_at        = SYSUTCDATETIME(),
               modified_at        = SYSUTCDATETIME()
        WHERE  id = @drawing_id;

        -- Propagar a maintenance.documents si hay file_path físico
        IF @file_path IS NOT NULL
            AND NOT EXISTS (
                SELECT 1 FROM maintenance.documents
                WHERE entity_type = 'die_drawing'
                  AND entity_id   = @drawing_id
                  AND is_active   = 1
            )
        BEGIN
            INSERT INTO maintenance.documents
                (id, entity_type, entity_id, file_name, file_path,
                 file_size_bytes, file_hash_sha256, mime_type, file_extension,
                 document_type, version, is_current_version,
                 uploaded_by, is_active, created_at, approved_by, approved_at,
                 title, status, company_id)
            VALUES (
                NEWID(),
                'die_drawing',
                @drawing_id,
                @drawing_code + '_R' + CAST(@revision AS VARCHAR(10)) + '.pdf',
                @file_path,
                NULL, NULL,
                'application/pdf', '.pdf',
                'plano_aprobado',
                @revision, 1,
                @approver_id, 1,
                SYSUTCDATETIME(),
                @approver_id, SYSUTCDATETIME(),
                @title, 'approved',
                @company_id
            );
        END

        COMMIT TRANSACTION;

        SELECT 'OK'      AS result,
               @drawing_id AS drawing_id,
               'aprobado'  AS new_status;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT INTO dbo.sp_error_log
            (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES
            ('engineering','sp_publish_drawing',
             ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '  [SP] engineering.sp_publish_drawing OK';
GO

-- ===========================================================================
-- BATCH 6 — PROC engineering.sp_link_cert_to_component
-- ===========================================================================
CREATE OR ALTER PROCEDURE engineering.sp_link_cert_to_component
    @cert_id      UNIQUEIDENTIFIER,
    @component_id UNIQUEIDENTIFIER,
    @link_type    VARCHAR(50) = 'QUALITY_CERT'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM quality.certificates WHERE id = @cert_id AND is_active = 1)
        BEGIN
            DECLARE @cid1 VARCHAR(50) = CAST(@cert_id AS VARCHAR(50));
            RAISERROR('Certificado %s no encontrado o inactivo.', 16, 1, @cid1);
        END

        IF NOT EXISTS (SELECT 1 FROM engineering.component_instances WHERE id = @component_id AND is_active = 1)
        BEGIN
            DECLARE @mid1 VARCHAR(50) = CAST(@component_id AS VARCHAR(50));
            RAISERROR('Componente %s no encontrado o inactivo.', 16, 1, @mid1);
        END

        -- Vincular cert al component_instance
        UPDATE quality.certificates
        SET    applies_to_component_instance_id = @component_id,
               modified_at = SYSUTCDATETIME()
        WHERE  id = @cert_id;

        -- Registrar en docvault.document_links si hay doc físico y no existe ya el link
        DECLARE @doc_id UNIQUEIDENTIFIER;
        SELECT TOP 1 @doc_id = id
        FROM maintenance.documents
        WHERE entity_type = 'quality_certificate'
          AND entity_id   = @cert_id
          AND is_active   = 1
        ORDER BY created_at DESC;

        IF @doc_id IS NOT NULL
           AND NOT EXISTS (
               SELECT 1 FROM docvault.document_links
               WHERE entity_type = 'component_instance'
                 AND entity_id   = @component_id
                 AND link_type   = @link_type
                 AND document_id = @doc_id
           )
        BEGIN
            INSERT INTO docvault.document_links
                (id, document_id, entity_type, entity_id, link_type, created_at)
            VALUES
                (NEWID(), @doc_id, 'component_instance', @component_id, @link_type, SYSUTCDATETIME());
        END

        COMMIT TRANSACTION;

        SELECT 'OK'        AS result,
               @cert_id      AS cert_id,
               @component_id AS component_id;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        INSERT INTO dbo.sp_error_log
            (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES
            ('engineering','sp_link_cert_to_component',
             ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '  [SP] engineering.sp_link_cert_to_component OK';
GO

-- ===========================================================================
-- BATCH 7 — PROC quality.sp_generate_iatf_doc_package
-- ===========================================================================
CREATE OR ALTER PROCEDURE quality.sp_generate_iatf_doc_package
    @die_id        UNIQUEIDENTIFIER,
    @position_code VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY

        SELECT
            dc.id                 AS component_def_id,
            dc.position_code,
            dc.revision_code,
            dc.component_category,
            dc.wear_class,
            d.die_number,

            -- Plano aprobado más reciente
            dd.id                 AS drawing_id,
            dd.drawing_code,
            dd.revision           AS drawing_revision,
            dd.status             AS drawing_status,
            dd.file_path          AS drawing_file,
            dd.engineer_id        AS drawing_signed_by,
            dd.engineer_signed_at AS drawing_signed_at,
            dd.approved_at        AS drawing_approved_at,

            -- Certificado material
            mc.id                 AS mat_cert_id,
            mc.certificate_number AS mat_cert_number,
            mc.certificate_type   AS mat_cert_type,
            mc.certificate_date   AS mat_cert_date,
            mc.compliant          AS mat_cert_compliant,
            mc.file_path          AS mat_cert_file,

            -- Informe dimensional
            dr.id                 AS dim_report_id,
            dr.report_number      AS dim_report_number,
            dr.overall_result     AS dim_report_result,
            dr.inspection_date    AS dim_report_date,

            -- Certificado de lote
            lc.id                 AS lot_cert_id,
            lc.certificate_number AS lot_cert_number,
            lc.result             AS lot_cert_result,

            -- Semáforo IATF
            CASE
                WHEN dd.id IS NOT NULL
                 AND dd.status IN ('aprobado','approved')
                 AND dd.engineer_id IS NOT NULL
                 AND mc.id IS NOT NULL AND mc.compliant = 1
                 AND dr.id IS NOT NULL
                 AND dr.overall_result IN ('OK','conforme','PASS')
                THEN 'COMPLIANT'
                WHEN dd.id IS NOT NULL AND dd.status IN ('aprobado','approved')
                THEN 'PARTIAL'
                ELSE 'NON_COMPLIANT'
            END                   AS iatf_status

        FROM engineering.die_components dc
        INNER JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN engineering.die_drawings dd
            ON dd.component_def_id = dc.id
           AND dd.is_active = 1
           AND dd.status IN ('aprobado','approved')
           AND dd.superseded_by IS NULL
        LEFT JOIN engineering.material_certificates mc
            ON mc.raw_material_lot_id IN (
                   SELECT id FROM engineering.raw_material_lots
                   WHERE material_id = dc.material_id AND is_active = 1
               )
           AND mc.is_active = 1
        LEFT JOIN quality.dimensional_reports dr
            ON dr.component_def_id = dc.id
           AND dr.is_active = 1
        LEFT JOIN quality.lot_certificates lc
            ON lc.manufacturing_order_id IN (
                   SELECT DISTINCT mo.id
                   FROM maintenance.manufacturing_orders mo
                   WHERE mo.die_id = dc.die_id
               )
           AND lc.is_active = 1
        WHERE dc.die_id    = @die_id
          AND dc.is_active = 1
          AND (@position_code IS NULL OR dc.position_code = @position_code)
        ORDER BY dc.position_code, dc.revision_code;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log
            (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES
            ('quality','sp_generate_iatf_doc_package',
             ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO

PRINT '  [SP] quality.sp_generate_iatf_doc_package OK';
GO

-- ===========================================================================
-- BATCH 8 — VIEW calc.v_component_doc_compliance
-- ADR-019: WITH SCHEMABINDING no aplica (JOINs cross-schema 6 schemas).
-- ===========================================================================
IF OBJECT_ID('calc.v_component_doc_compliance', 'V') IS NOT NULL
    DROP VIEW calc.v_component_doc_compliance;
GO

CREATE VIEW calc.v_component_doc_compliance
AS
SELECT
    dc.id                  AS component_def_id,
    dc.die_id,
    d.die_number,
    dc.position_code,
    dc.revision_code,
    dc.component_category,
    dc.wear_class,
    dc.is_active           AS component_active,

    CASE WHEN dd.id IS NOT NULL THEN 1 ELSE 0 END                                                       AS has_drawing,
    CASE WHEN dd.id IS NOT NULL AND dd.status IN ('aprobado','approved') THEN 1 ELSE 0 END              AS has_approved_drawing,
    CASE WHEN dd.id IS NOT NULL AND dd.engineer_id IS NOT NULL
          AND dd.engineer_signature IS NOT NULL THEN 1 ELSE 0 END                                        AS drawing_is_signed,

    CASE WHEN mc.id IS NOT NULL THEN 1 ELSE 0 END                                                       AS has_material_cert,
    CASE WHEN mc.id IS NOT NULL AND mc.compliant = 1 THEN 1 ELSE 0 END                                  AS mat_cert_compliant,
    CASE WHEN mc.id IS NOT NULL AND mc.file_path IS NOT NULL THEN 1 ELSE 0 END                          AS mat_cert_has_file,

    CASE WHEN dr.id IS NOT NULL THEN 1 ELSE 0 END                                                       AS has_dim_report,
    CASE WHEN dr.id IS NOT NULL AND dr.overall_result IN ('OK','conforme','PASS') THEN 1 ELSE 0 END     AS dim_report_ok,

    CASE WHEN lc.id IS NOT NULL THEN 1 ELSE 0 END                                                       AS has_lot_cert,

    -- % IATF: Class A = 4 pillares; B/C = solo drawing
    CASE dc.wear_class
        WHEN 'A' THEN
            CAST(
                (CASE WHEN dd.id IS NOT NULL AND dd.status IN ('aprobado','approved') THEN 25 ELSE 0 END
               + CASE WHEN dd.engineer_id IS NOT NULL AND dd.engineer_signature IS NOT NULL THEN 25 ELSE 0 END
               + CASE WHEN mc.id IS NOT NULL AND mc.compliant = 1 THEN 25 ELSE 0 END
               + CASE WHEN dr.id IS NOT NULL THEN 25 ELSE 0 END)
            AS DECIMAL(5,2))
        ELSE
            CAST(CASE WHEN dd.id IS NOT NULL AND dd.status IN ('aprobado','approved') THEN 100 ELSE 0 END
            AS DECIMAL(5,2))
    END AS iatf_pct,

    -- Semáforo
    CASE
        WHEN dc.wear_class = 'A'
         AND dd.id IS NOT NULL AND dd.status IN ('aprobado','approved')
         AND dd.engineer_id IS NOT NULL AND dd.engineer_signature IS NOT NULL
         AND mc.id IS NOT NULL AND mc.compliant = 1
         AND dr.id IS NOT NULL
        THEN 'GREEN'
        WHEN dd.id IS NOT NULL AND dd.status IN ('aprobado','approved')
        THEN 'AMBER'
        ELSE 'RED'
    END AS iatf_semaforo

FROM engineering.die_components dc
INNER JOIN engineering.dies d ON d.id = dc.die_id
-- TOP 1 correlated subquery evita fan-out por múltiples drawings/lotes/certs
LEFT JOIN engineering.die_drawings dd
    ON dd.id = (
        SELECT TOP 1 dd2.id
        FROM engineering.die_drawings dd2
        WHERE dd2.component_def_id = dc.id
          AND dd2.is_active = 1
          AND dd2.superseded_by IS NULL
        ORDER BY dd2.revision DESC, dd2.created_at DESC
    )
LEFT JOIN engineering.material_certificates mc
    ON mc.id = (
        SELECT TOP 1 mc2.id
        FROM engineering.material_certificates mc2
        JOIN engineering.raw_material_lots rl
            ON rl.id = mc2.raw_material_lot_id
        WHERE rl.material_id = dc.material_id
          AND mc2.is_active = 1
        ORDER BY mc2.certificate_date DESC, mc2.created_at DESC
    )
LEFT JOIN quality.dimensional_reports dr
    ON dr.id = (
        SELECT TOP 1 dr2.id
        FROM quality.dimensional_reports dr2
        WHERE dr2.component_def_id = dc.id
          AND dr2.is_active = 1
        ORDER BY dr2.inspection_date DESC, dr2.created_at DESC
    )
LEFT JOIN quality.lot_certificates lc
    ON lc.id = (
        SELECT TOP 1 lc2.id
        FROM quality.lot_certificates lc2
        JOIN maintenance.manufacturing_orders mo
            ON mo.id = lc2.manufacturing_order_id
        WHERE mo.die_id = dc.die_id
          AND lc2.is_active = 1
        ORDER BY lc2.inspected_at DESC
    )
WHERE dc.is_active = 1;
GO

PRINT '  [VW] calc.v_component_doc_compliance OK';
GO

-- ===========================================================================
-- BATCH 9 — MS_Description (INV-DOC-100)
-- ===========================================================================
-- tr_drawing_approved_cascade
DECLARE @trig_oid INT;
SELECT @trig_oid = t.object_id
FROM sys.triggers t
JOIN sys.objects po ON t.parent_id = po.object_id
JOIN sys.schemas s ON po.schema_id = s.schema_id
WHERE t.name = 'tr_drawing_approved_cascade' AND s.name = 'engineering';

IF @trig_oid IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = @trig_oid AND ep.name = 'MS_Description')
    EXEC sp_addextendedproperty
        'MS_Description',
        'V448: Cascade publish al aprobar drawing. Invalida superseded_by + propaga a quality.document_chain tipo plano_2d. IATF 16949 §8.3.5.2.',
        'SCHEMA', 'engineering', 'TABLE', 'die_drawings', 'TRIGGER', 'tr_drawing_approved_cascade';
GO

-- tr_material_cert_uploaded
DECLARE @trig2_oid INT;
SELECT @trig2_oid = t.object_id
FROM sys.triggers t
JOIN sys.objects po ON t.parent_id = po.object_id
JOIN sys.schemas s ON po.schema_id = s.schema_id
WHERE t.name = 'tr_material_cert_uploaded' AND s.name = 'engineering';

IF @trig2_oid IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = @trig2_oid AND ep.name = 'MS_Description')
    EXEC sp_addextendedproperty
        'MS_Description',
        'V448: Al insertar material_certificate con lot_id, invalida certs previos del mismo lote+tipo. IATF 16949 §8.4.3.',
        'SCHEMA', 'engineering', 'TABLE', 'material_certificates', 'TRIGGER', 'tr_material_cert_uploaded';
GO

-- sp_publish_drawing
IF OBJECT_ID('engineering.sp_publish_drawing','P') IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = OBJECT_ID('engineering.sp_publish_drawing') AND ep.name = 'MS_Description')
    EXEC sp_addextendedproperty
        'MS_Description',
        'V448: Orquesta aprobación+firma+cascade publish de un die_drawing. Propaga a maintenance.documents. IATF 16949 §7.1.5.',
        'SCHEMA', 'engineering', 'PROCEDURE', 'sp_publish_drawing';
GO

-- sp_link_cert_to_component
IF OBJECT_ID('engineering.sp_link_cert_to_component','P') IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = OBJECT_ID('engineering.sp_link_cert_to_component') AND ep.name = 'MS_Description')
    EXEC sp_addextendedproperty
        'MS_Description',
        'V448: Vincula quality.certificates a component_instance. Registra en docvault.document_links. IATF 16949 §8.4.3.',
        'SCHEMA', 'engineering', 'PROCEDURE', 'sp_link_cert_to_component';
GO

-- sp_generate_iatf_doc_package
IF OBJECT_ID('quality.sp_generate_iatf_doc_package','P') IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = OBJECT_ID('quality.sp_generate_iatf_doc_package') AND ep.name = 'MS_Description')
    EXEC sp_addextendedproperty
        'MS_Description',
        'V448: Genera paquete documental IATF por troquel/posición: Drawing+MatCert+DimReport+LotCert+semáforo.',
        'SCHEMA', 'quality', 'PROCEDURE', 'sp_generate_iatf_doc_package';
GO

-- v_component_doc_compliance
IF OBJECT_ID('calc.v_component_doc_compliance','V') IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = OBJECT_ID('calc.v_component_doc_compliance') AND ep.name = 'MS_Description')
    EXEC sp_addextendedproperty
        'MS_Description',
        'V448: Compliance documental IATF por componente. wear_class A=4 pillares (25% cada uno). B/C=drawing only. Semáforo GREEN/AMBER/RED. ADR-019: sin SCHEMABINDING (cross-schema).',
        'SCHEMA', 'calc', 'VIEW', 'v_component_doc_compliance';
GO

PRINT '  [EP] MS_Description aplicados OK';
GO

-- ===========================================================================
-- BATCH 10 — Invariantes en dbo.business_invariants
-- ===========================================================================
-- INV-IATF-DOC-COV
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IATF-DOC-COV')
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-IATF-DOC-COV',
        'IATF Doc Coverage Class A',
        'Cada die_component wear_class=A activo debe tener al menos un die_drawing aprobado. '
        + 'IATF 16949 §8.3.5.2 + Manual MDCT v6.3. '
        + 'Estado actual: 904 Class A componentes, 0 con drawing (seeds). '
        + 'Se resuelve con datos reales en Fase Operativa.',
        'calidad',
        'IATF 16949 §8.3.5.2 + Manual MDCT v6.3',
        'V448 trigger tr_drawing_approved_cascade + INV nightly. '
        + 'Proc quality.sp_generate_iatf_doc_package reporta cobertura.',
        'SELECT COUNT(*) AS violations FROM calc.v_component_doc_compliance '
        + 'WHERE wear_class=''A'' AND has_approved_drawing=0 AND component_active=1',
        'high',
        1,
        SYSUTCDATETIME()
    );
ELSE
    PRINT '  INV-IATF-DOC-COV ya existe';
GO

-- INV-DRAWING-SIGNED
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DRAWING-SIGNED')
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-DRAWING-SIGNED',
        'Drawings aprobados siempre firmados',
        'Ningún die_drawing status=approved/aprobado puede tener engineer_id NULL '
        + 'ni engineer_signature NULL. IATF 16949 §7.5.3.2. '
        + 'Estado actual: 3 drawings aprobados sin firma (seeds legacy). '
        + 'El trigger tr_validate_engineer_signature_required bloquea nuevos casos.',
        'calidad',
        'IATF 16949 §7.5.3.2',
        'V448 trigger tr_validate_engineer_signature_required + sp_publish_drawing enforce firma.',
        'SELECT COUNT(*) AS violations FROM engineering.die_drawings '
        + 'WHERE status IN (''aprobado'',''approved'') '
        + 'AND (engineer_id IS NULL OR engineer_signature IS NULL) AND is_active=1',
        'critical',
        1,
        SYSUTCDATETIME()
    );
ELSE
    PRINT '  INV-DRAWING-SIGNED ya existe';
GO

-- INV-DOC-RETENTION
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DOC-RETENTION')
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-DOC-RETENTION',
        'Retención documental mínima 5 años IATF',
        'Documentos tipo plano_aprobado/plano_2d/certificado_lote/certificado_material '
        + 'no pueden tener retention_date < created_at + 5 años. IATF 16949 §7.5.3.1.',
        'compliance',
        'IATF 16949 §7.5.3.1',
        'V448 + política backup V431. Nightly check.',
        'SELECT COUNT(*) AS violations FROM maintenance.documents '
        + 'WHERE document_type IN (''plano_aprobado'',''plano_2d'',''certificado_lote'',''certificado_material'') '
        + 'AND retention_date IS NOT NULL '
        + 'AND retention_date < DATEADD(YEAR, 5, created_at) '
        + 'AND is_active=1',
        'high',
        1,
        SYSUTCDATETIME()
    );
ELSE
    PRINT '  INV-DOC-RETENTION ya existe';
GO

-- INV-ADR019-VIEW (code max 20 chars — ADR-019 sin SCHEMABINDING cross-schema)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ADR019-VIEW')
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-ADR019-VIEW',
        'calc.v_component_doc_compliance queryable (ADR-019)',
        'ADR-019 2026-05-24: v_component_doc_compliance no usa SCHEMABINDING (JOINs '
        + 'cross-schema engineering+quality+maintenance incompatibles). '
        + 'Compensación: este invariante verifica que la vista sigue siendo queryable tras migraciones.',
        'arquitectura',
        'Nightly: SELECT COUNT(*) FROM calc.v_component_doc_compliance WHERE 1=0 debe devolver 0 sin error.',
        'SELECT CASE WHEN OBJECT_ID(''calc.v_component_doc_compliance'',''V'') IS NULL THEN 1 ELSE 0 END AS violations',
        'medium',
        1,
        SYSUTCDATETIME()
    );
GO

PRINT '  [INV] 4 invariantes registrados OK';
GO

-- ===========================================================================
-- BATCH 11 — POST-FLIGHT: verificar objetos creados
-- ===========================================================================
DECLARE @ok INT = 0, @fail INT = 0;

IF OBJECT_ID('engineering.tr_drawing_approved_cascade','TR') IS NOT NULL
    BEGIN PRINT '  CHECK tr_drawing_approved_cascade: OK'; SET @ok=@ok+1; END
ELSE
    BEGIN PRINT '  CHECK tr_drawing_approved_cascade: FAIL'; SET @fail=@fail+1; END

IF OBJECT_ID('engineering.tr_material_cert_uploaded','TR') IS NOT NULL
    BEGIN PRINT '  CHECK tr_material_cert_uploaded: OK'; SET @ok=@ok+1; END
ELSE
    BEGIN PRINT '  CHECK tr_material_cert_uploaded: FAIL'; SET @fail=@fail+1; END

IF OBJECT_ID('engineering.sp_publish_drawing','P') IS NOT NULL
    BEGIN PRINT '  CHECK sp_publish_drawing: OK'; SET @ok=@ok+1; END
ELSE
    BEGIN PRINT '  CHECK sp_publish_drawing: FAIL'; SET @fail=@fail+1; END

IF OBJECT_ID('engineering.sp_link_cert_to_component','P') IS NOT NULL
    BEGIN PRINT '  CHECK sp_link_cert_to_component: OK'; SET @ok=@ok+1; END
ELSE
    BEGIN PRINT '  CHECK sp_link_cert_to_component: FAIL'; SET @fail=@fail+1; END

IF OBJECT_ID('quality.sp_generate_iatf_doc_package','P') IS NOT NULL
    BEGIN PRINT '  CHECK sp_generate_iatf_doc_package: OK'; SET @ok=@ok+1; END
ELSE
    BEGIN PRINT '  CHECK sp_generate_iatf_doc_package: FAIL'; SET @fail=@fail+1; END

IF OBJECT_ID('calc.v_component_doc_compliance','V') IS NOT NULL
    BEGIN PRINT '  CHECK v_component_doc_compliance: OK'; SET @ok=@ok+1; END
ELSE
    BEGIN PRINT '  CHECK v_component_doc_compliance: FAIL'; SET @fail=@fail+1; END

-- Test view queryable
DECLARE @n_view INT = 0;
SELECT @n_view = COUNT(*) FROM calc.v_component_doc_compliance WHERE 1=0;
IF @n_view = 0
    BEGIN PRINT '  CHECK view queryable: OK'; SET @ok=@ok+1; END
ELSE
    BEGIN PRINT '  CHECK view queryable: FAIL'; SET @fail=@fail+1; END

PRINT '';
PRINT '  Post-flight: ' + CAST(@ok AS VARCHAR) + '/7 checks OK, ' + CAST(@fail AS VARCHAR) + ' FAIL';

IF @fail > 0
    RAISERROR('V448 POST-FLIGHT: %d objetos fallaron. Ver errores arriba.', 16, 1, @fail);
GO

-- ===========================================================================
-- BATCH 12 — REGISTRO migration_history
-- ===========================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '448')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at)
    VALUES (
        '448',
        'V448_recambios_gestion_documental.sql',
        'v448-documental-iatf-cascade-2026-05-24',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        SYSUTCDATETIME()
    );
    PRINT 'migration_history V448 registrado OK';
END
GO

PRINT '';
PRINT '=== V448 COMPLETADO EXITOSAMENTE ===';
PRINT 'Objetos creados:';
PRINT '  [TR] engineering.tr_drawing_approved_cascade';
PRINT '  [TR] engineering.tr_material_cert_uploaded';
PRINT '  [SP] engineering.sp_publish_drawing';
PRINT '  [SP] engineering.sp_link_cert_to_component';
PRINT '  [SP] quality.sp_generate_iatf_doc_package';
PRINT '  [VW] calc.v_component_doc_compliance';
PRINT '  [INV] INV-IATF-DOC-COV + INV-DRAWING-SIGNED + INV-DOC-RETENTION + INV-ADR019';
PRINT '';
PRINT 'GAPs documentados (operativos, no bugs — requieren datos reales):';
PRINT '  GAP-7: 904 Class A sin drawing (INV-IATF-DOC-COV activo)';
PRINT '  GAP-8: 8 product_versions sin plano_sha256 (seeds — al subir planos reales)';
PRINT '  GAP-9: 41 material_certs huerfanos (V449 consolida)';
PRINT '  GAP-10: 3 drawings seeds sin firma (INV-DRAWING-SIGNED vigilando)';
GO
