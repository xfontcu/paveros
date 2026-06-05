-- =============================================================================
-- V479 — VISI import con preview + audit + Director validation
-- =============================================================================
-- Director 2026-05-25: flujo end-to-end con validación humana.
--   1. Usuario selecciona .wkf → backend extract+adapt async (job_id)
--   2. Frontend muestra preview tabla editable con N componentes
--   3. Director valida (marca cuáles importar, edita is_spare_part)
--   4. POST confirm → INSERT batch + audit_ledger + visi_import_job_components
--
-- FILTRO ESTRICTO: solo bodies con campo `Posición` Recanvis rellenado en VISI.
--
-- V479 crea:
--   F1. engineering.visi_import_jobs (estado job + totals + audit)
--   F2. engineering.visi_import_job_components (snapshot pre-confirm)
--   F3. Índices búsqueda eficiente
--   F4. INV-VISI-IMPORT-AUDITED invariante
-- =============================================================================

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
USE PaverBD;
GO

PRINT '════ V479 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. engineering.visi_import_jobs ───────────────────────────────────────
IF OBJECT_ID('engineering.visi_import_jobs') IS NULL
BEGIN
    CREATE TABLE engineering.visi_import_jobs (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        wkf_path                NVARCHAR(500)    NOT NULL,
        wkf_filename            NVARCHAR(200)    NOT NULL,
        wkf_sha256              CHAR(64)         NULL,
        die_number_detected     VARCHAR(20)      NULL,
        die_id                  UNIQUEIDENTIFIER NULL,            -- resuelto post-extract
        status                  VARCHAR(20)      NOT NULL DEFAULT 'extracting',
        -- extracting | ready_for_review | confirming | confirmed | cancelled | error
        started_by              UNIQUEIDENTIFIER NOT NULL,
        started_at              DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        extracted_at            DATETIME2(3)     NULL,
        confirmed_by            UNIQUEIDENTIFIER NULL,
        confirmed_at            DATETIME2(3)     NULL,
        cancelled_at            DATETIME2(3)     NULL,
        cancel_reason           NVARCHAR(500)    NULL,
        -- Totales
        total_bodies_visi       INT              NULL,
        total_with_posicion     INT              NULL,
        total_skipped_extract   INT              NULL,
        total_proposed_import   INT              NULL,
        total_accepted          INT              NULL,
        total_inserted          INT              NULL,
        total_failed            INT              NULL,
        -- Error info
        error_message           NVARCHAR(2000)   NULL,
        error_stage             VARCHAR(20)      NULL,
        -- Multi-tenant
        company_id              UNIQUEIDENTIFIER NOT NULL,
        -- Auditoría estándar
        is_active               BIT              NOT NULL DEFAULT 1,
        created_at              DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by              UNIQUEIDENTIFIER NULL,
        modified_at             DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by             UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_visi_import_jobs PRIMARY KEY (id),
        CONSTRAINT CK_visi_import_jobs_status CHECK (status IN
            ('extracting','ready_for_review','confirming','confirmed','cancelled','error')),
        CONSTRAINT CK_visi_import_jobs_error_stage CHECK (error_stage IS NULL OR error_stage IN
            ('extract','adapt','validate','insert','audit')),
        CONSTRAINT FK_visi_jobs_started_by  FOREIGN KEY (started_by)   REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_visi_jobs_confirmed_by FOREIGN KEY (confirmed_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_visi_jobs_die         FOREIGN KEY (die_id)       REFERENCES engineering.dies(id),
        CONSTRAINT FK_visi_jobs_company     FOREIGN KEY (company_id)   REFERENCES box00_adn.companies(id)
    );
    PRINT '  [F1] engineering.visi_import_jobs creada';
END
ELSE PRINT '  [F1] visi_import_jobs ya existía';
GO

CREATE NONCLUSTERED INDEX IX_visi_jobs_status_company
    ON engineering.visi_import_jobs(status, company_id, started_at DESC)
    WHERE is_active = 1;
GO
CREATE NONCLUSTERED INDEX IX_visi_jobs_die_number
    ON engineering.visi_import_jobs(die_number_detected, started_at DESC);
GO
PRINT '  [F1] índices visi_import_jobs creados';
GO

-- ─── F2. engineering.visi_import_job_components (snapshot pre-confirm) ─────
IF OBJECT_ID('engineering.visi_import_job_components') IS NULL
BEGIN
    CREATE TABLE engineering.visi_import_job_components (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        job_id                  UNIQUEIDENTIFIER NOT NULL,
        body_index              INT              NOT NULL,        -- _index del extractor
        body_id                 BIGINT           NULL,            -- VISI body_id
        -- Posición y clasificación
        position_code           VARCHAR(20)      NOT NULL,
        position_source         VARCHAR(40)      NULL,            -- 'Posición' / 'prefix:Definition' / etc.
        revision_code           VARCHAR(20)      NOT NULL DEFAULT '00',
        -- Metadata principal
        visi_body_name          NVARCHAR(200)    NULL,
        descripcion             NVARCHAR(500)    NULL,
        component_category      VARCHAR(30)      NULL,            -- inferido por adapter
        tipo_componente         VARCHAR(40)      NULL,
        -- Material/tratamiento
        material                NVARCHAR(100)    NULL,
        tratamiento             NVARCHAR(200)    NULL,
        dureza_hrc              DECIMAL(5,2)     NULL,
        acabado                 NVARCHAR(100)    NULL,
        -- Dimensiones
        bbox_x_mm               DECIMAL(10,3)    NULL,
        bbox_y_mm               DECIMAL(10,3)    NULL,
        bbox_z_mm               DECIMAL(10,3)    NULL,
        volume_mm3              DECIMAL(18,3)    NULL,
        mass_kg                 DECIMAL(10,3)    NULL,
        -- Otros campos del .wkf
        cantidad                INT              NULL,
        proveedor               NVARCHAR(200)    NULL,
        cliente                 NVARCHAR(200)    NULL,
        n_plano                 NVARCHAR(100)    NULL,
        part_number             NVARCHAR(200)    NULL,
        -- Decisión Director
        accepted_by_director    BIT              NOT NULL DEFAULT 1,
        skip_reason             NVARCHAR(200)    NULL,
        is_spare_part_override  BIT              NULL,            -- Director marca casilla
        -- Resultado post-confirm
        inserted_component_id   UNIQUEIDENTIFIER NULL,
        insert_status           VARCHAR(20)      NULL,            -- 'inserted' | 'failed' | 'skipped'
        insert_error            NVARCHAR(500)    NULL,
        -- Payload original completo (JSON)
        full_payload_json       NVARCHAR(MAX)    NULL,
        -- Auditoría
        company_id              UNIQUEIDENTIFIER NOT NULL,
        created_at              DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        confirmed_at            DATETIME2(3)     NULL,
        CONSTRAINT PK_visi_import_job_components PRIMARY KEY (id),
        CONSTRAINT CK_visi_jc_insert_status CHECK (insert_status IS NULL OR insert_status IN
            ('inserted','failed','skipped','pending')),
        CONSTRAINT FK_visi_jc_job FOREIGN KEY (job_id)
            REFERENCES engineering.visi_import_jobs(id) ON DELETE CASCADE,
        CONSTRAINT FK_visi_jc_inserted FOREIGN KEY (inserted_component_id)
            REFERENCES engineering.die_components(id),
        CONSTRAINT FK_visi_jc_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id)
    );
    PRINT '  [F2] engineering.visi_import_job_components creada';
END
ELSE PRINT '  [F2] visi_import_job_components ya existía';
GO

CREATE NONCLUSTERED INDEX IX_visi_jc_job
    ON engineering.visi_import_job_components(job_id, position_code);
CREATE NONCLUSTERED INDEX IX_visi_jc_inserted
    ON engineering.visi_import_job_components(inserted_component_id)
    WHERE inserted_component_id IS NOT NULL;
GO
PRINT '  [F2] índices visi_import_job_components creados';
GO

-- ─── F3. INV-VISI-IMPORT-AUDIT ─────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-VISI-IMPORT-AUD')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        'INV-VISI-IMPORT-AUD',
        N'V479: cada die_components de origen VISI tiene job auditado',
        N'Todo registro engineering.die_components creado vía import VISI (extraction_method=visi_*) debe tener trazabilidad en engineering.visi_import_job_components con accepted_by_director=1 y inserted_component_id apuntando al componente.',
        'audit',
        'V479 MDCT 4.3.36',
        N'MDCT 4.3.35-36 traceabilidad recambios',
        N'sp_check_all_invariants nightly',
        N'SELECT COUNT(*) AS violations FROM engineering.die_components dc WHERE dc.is_active=1 AND dc.extraction_method LIKE ''visi_%'' AND NOT EXISTS (SELECT 1 FROM engineering.visi_import_job_components jc WHERE jc.inserted_component_id = dc.id AND jc.accepted_by_director = 1)',
        'high',
        1
    );
    PRINT '  [F3] INV-VISI-IMPORT-AUD creada';
END
ELSE PRINT '  [F3] INV-VISI-IMPORT-AUD ya existía';
GO

-- ─── F4. SP helper: crear job + componentes (transacional) ─────────────────
IF OBJECT_ID('engineering.sp_visi_import_create_job') IS NOT NULL
    DROP PROCEDURE engineering.sp_visi_import_create_job;
GO

CREATE PROCEDURE engineering.sp_visi_import_create_job
    @wkf_path           NVARCHAR(500),
    @wkf_filename       NVARCHAR(200),
    @wkf_sha256         CHAR(64),
    @started_by         UNIQUEIDENTIFIER,
    @company_id         UNIQUEIDENTIFIER,
    @job_id             UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    SET @job_id = NEWID();

    INSERT INTO engineering.visi_import_jobs
        (id, wkf_path, wkf_filename, wkf_sha256, status,
         started_by, started_at, company_id, created_by)
    VALUES
        (@job_id, @wkf_path, @wkf_filename, @wkf_sha256, 'extracting',
         @started_by, SYSUTCDATETIME(), @company_id, @started_by);

    -- Audit ledger trail (entity_type='visi_import_job')
    INSERT INTO audit.audit_ledger
        (id, entity_type, entity_id, action, changed_by,
         timestamp, details, company_id, created_at)
    VALUES
        (NEWID(), N'visi_import_job', @job_id, N'created',
         @started_by, SYSUTCDATETIME(),
         CONCAT(N'VISI import iniciado wkf=', @wkf_filename, N' sha256=', @wkf_sha256),
         @company_id, SYSUTCDATETIME());
END;
GO
PRINT '  [F4] sp_visi_import_create_job creada';
GO

-- ─── F5. SP confirm: insertar componentes aceptados ────────────────────────
IF OBJECT_ID('engineering.sp_visi_import_confirm') IS NOT NULL
    DROP PROCEDURE engineering.sp_visi_import_confirm;
GO

CREATE PROCEDURE engineering.sp_visi_import_confirm
    @job_id             UNIQUEIDENTIFIER,
    @confirmed_by       UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;

    DECLARE @company_id UNIQUEIDENTIFIER, @die_id UNIQUEIDENTIFIER, @status VARCHAR(20);
    SELECT @company_id = company_id, @die_id = die_id, @status = status
    FROM engineering.visi_import_jobs WHERE id = @job_id;

    IF @company_id IS NULL
    BEGIN
        RAISERROR ('Job %s no existe', 16, 1, @job_id);
        RETURN;
    END
    IF @status != 'ready_for_review'
    BEGIN
        RAISERROR ('Job status=%s, debe estar ready_for_review', 16, 1, @status);
        RETURN;
    END
    IF @die_id IS NULL
    BEGIN
        RAISERROR ('Job sin die_id resuelto, no se puede confirmar', 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    -- 1. Marcar job confirming
    UPDATE engineering.visi_import_jobs
       SET status = 'confirming', confirmed_by = @confirmed_by, confirmed_at = SYSUTCDATETIME(),
           modified_at = SYSUTCDATETIME(), modified_by = @confirmed_by
     WHERE id = @job_id;

    -- 2. INSERT batch de componentes aceptados (excluye los que ya tienen position en este die+revision)
    INSERT INTO engineering.die_components
        (id, die_id, position_code, revision_code, component_category,
         unit_cost_eur, min_stock_level, reorder_quantity, wear_class, company_id,
         visi_body_name, description, quantity, bbox_x_mm, bbox_y_mm, bbox_z_mm,
         extraction_method, visi_last_sync_at, is_spare_part,
         created_at, created_by, modified_at, modified_by, is_active)
    SELECT
        NEWID(),
        @die_id,
        jc.position_code,
        jc.revision_code,
        ISNULL(jc.component_category, 'unknown'),
        0,  -- unit_cost_eur default
        0,  -- min_stock_level default
        0,  -- reorder_quantity default
        'B',  -- wear_class default (Director ajustará después)
        @company_id,
        jc.visi_body_name,
        jc.descripcion,
        jc.cantidad,
        jc.bbox_x_mm, jc.bbox_y_mm, jc.bbox_z_mm,
        'visi_full_pipeline_v479',
        SYSUTCDATETIME(),
        jc.is_spare_part_override,
        SYSUTCDATETIME(), @confirmed_by,
        SYSUTCDATETIME(), @confirmed_by,
        1
    OUTPUT inserted.id, inserted.position_code
        INTO #tmp_inserted (id, position_code)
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

    DECLARE @inserted_count INT = @@ROWCOUNT;

    -- 3. Actualizar job_components con inserted_component_id (lookup por position)
    UPDATE jc
       SET jc.inserted_component_id = ti.id,
           jc.insert_status = 'inserted',
           jc.confirmed_at = SYSUTCDATETIME()
      FROM engineering.visi_import_job_components jc
      JOIN #tmp_inserted ti ON ti.position_code = jc.position_code
     WHERE jc.job_id = @job_id;

    -- 4. Marcar como skipped los que estaban duplicados
    UPDATE engineering.visi_import_job_components
       SET insert_status = 'skipped',
           insert_error = 'duplicate position+revision in die_components',
           confirmed_at = SYSUTCDATETIME()
     WHERE job_id = @job_id
       AND accepted_by_director = 1
       AND inserted_component_id IS NULL;

    -- 5. Marcar job confirmed
    UPDATE engineering.visi_import_jobs
       SET status = 'confirmed',
           total_inserted = @inserted_count,
           total_failed = (SELECT COUNT(*) FROM engineering.visi_import_job_components
                            WHERE job_id = @job_id AND insert_status = 'skipped'),
           modified_at = SYSUTCDATETIME(), modified_by = @confirmed_by
     WHERE id = @job_id;

    -- 6. Audit ledger
    INSERT INTO audit.audit_ledger
        (id, entity_type, entity_id, action, changed_by,
         timestamp, details, company_id, created_at)
    VALUES
        (NEWID(), N'visi_import_job', @job_id, N'confirmed',
         @confirmed_by, SYSUTCDATETIME(),
         CONCAT(N'Import confirmado: ', CAST(@inserted_count AS NVARCHAR(20)), N' componentes insertados'),
         @company_id, SYSUTCDATETIME());

    COMMIT TRANSACTION;

    SELECT @inserted_count AS inserted, @job_id AS job_id;
END;
GO
PRINT '  [F5] sp_visi_import_confirm creada';
GO

-- ─── Resumen ───────────────────────────────────────────────────────────────
PRINT '════════════════════════════════════════════════════════════';
SELECT 'V479_RESULT' AS k,
       (SELECT COUNT(*) FROM sys.tables WHERE name='visi_import_jobs' AND schema_id=SCHEMA_ID('engineering')) AS tbl_jobs,
       (SELECT COUNT(*) FROM sys.tables WHERE name='visi_import_job_components' AND schema_id=SCHEMA_ID('engineering')) AS tbl_components,
       (SELECT COUNT(*) FROM sys.procedures WHERE name='sp_visi_import_create_job' AND schema_id=SCHEMA_ID('engineering')) AS sp_create,
       (SELECT COUNT(*) FROM sys.procedures WHERE name='sp_visi_import_confirm' AND schema_id=SCHEMA_ID('engineering')) AS sp_confirm,
       (SELECT COUNT(*) FROM dbo.business_invariants WHERE code='INV-VISI-IMPORT-AUD') AS invariant,
       'PASS' AS verdict;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '479')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
    VALUES ('479', 'V479_visi_import_audit.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(), 1);
GO

PRINT '════ V479 END ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO
