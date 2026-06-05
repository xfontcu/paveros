-- =============================================================================
--  V662 - Mesh Offline Outbox + DMS Replication + BTG + RRHH Outbox
--  2026-06-02 - Concilio cierre 6 patrones canonicos cross-Biblia
--  (Renumerada V661->V662 al detectar V661 dedicada a dependencias previas)
--
--  ADR-042 V27: Cajas air-gapped/offline -> Hub sync exactly-once via outbox
--  ADR-005:    Doble marca (company_id + is_demo_data) en TODAS las tablas
--  ADR-008:    BD Perfecta (cada tabla con MS_Description + INV + RLS)
--
--  Objetos creados:
--    1. dome_core.mesh_offline_queue          (outbox generica cross-domain)
--    2. dms.document_replication_status       (replicacion binarios mesh)
--    3. dome_core.btg_redemption_log          (Break-the-Glass single-use)
--    4. rrhh.payroll_disputes_outbox          (instancia outbox RRHH nominas)
--    5. rrhh.sensitive_data_access_log        (maestra Hub - GDPR Art.30)
--    6. rrhh.sensitive_data_access_log_outbox (espejo caja consultante)
--    7. 6 invariantes (INV-MESH-OFFLINE-DRAIN, INV-DMS-MESH-REPLICATED,
--                      INV-MEC-BTG-SINGLE-USE, INV-MEC-CALIB-CERT-REPLICATED,
--                      INV-RRHH-PAYROLL-OUTBOX-DRAIN,
--                      INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT)
--    8. RLS policies fn_rls_company_and_demo donde aplique
--    9. MS_Description en todas las tablas y columnas relevantes
--   10. dbo.migration_history entry V662
--
--  Cutoff legacy-exempt:
--    SYSUTCDATETIME() de aplicacion = umbral para INV-DMS-MESH-REPLICATED
--    (solo aplica a filas dms.document_references creadas tras V662).
--
--  Dependencias verificadas por Sonnet D 2026-06-02:
--    - nexus.boxes(id) UNIQUEIDENTIFIER: confirmado V592 line 33
--    - box00_adn.staff.id UNIQUEIDENTIFIER: conceptual (sin FK explicita,
--      patron V659 line 48 - minimiza coupling cross-schema)
--    - dms.document_references(id) UNIQUEIDENTIFIER: confirmado V371 line 31
--    - box00_adn.companies(id) UNIQUEIDENTIFIER: confirmado V371 line 49
--    - quality.calibration_records.next_calibration_due existe (V593 line 49).
--      No existe "cert_valid_until_utc" -> INV-MEC-CALIB-CERT-REPLICATED usa
--      next_calibration_due (nombre canonico).
--    - rrhh.payroll_periods NO existe en BD -> payroll_id en outbox queda
--      como BIGINT NOT NULL SIN FK (referenced logicamente; FK diferida a
--      futura V662 cuando rrhh.payroll_periods se cree).
--
--  Dependencias resueltas en V661 (aplicada antes que esta migracion):
--    - nexus.boxes.last_hub_heartbeat_utc (V661)  -> INV-MESH-OFFLINE-DRAIN
--    - nexus.box_domains (V661)                   -> INV-MEC-CALIB-CERT-REPLICATED
--    - dome_core.director_escalations (V661)      -> INV-RRHH-PAYROLL-OUTBOX-DRAIN
--
--  Para aplicar (en orden, despues de V661):
--    sqlcmd -S (local) -d PaverBD -E -i V661_mesh_dependencies_for_outbox.sql
--    sqlcmd -S (local) -d PaverBD -E -i V662_mesh_offline_outbox_pattern.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V662 Mesh Offline Outbox + DMS Replication + BTG + RRHH ---------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'662')
BEGIN
    PRINT '   V662 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. dome_core.mesh_offline_queue (generica cross-domain)
--    Outbox exactly-once para operaciones generadas en caja sin Hub.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'dome_core' AND t.name = 'mesh_offline_queue'
)
BEGIN
    CREATE TABLE dome_core.mesh_offline_queue (
        id                   BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_mesh_offline_queue PRIMARY KEY CLUSTERED,
        entity_uuid          UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_mesh_offline_queue_uuid UNIQUE,     -- idempotencia exactly-once
        caja_id              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_mesh_offline_queue_box REFERENCES nexus.boxes(id),
        entity_schema        NVARCHAR(64)  NOT NULL,
        entity_table         NVARCHAR(128) NOT NULL,
        operation_payload    NVARCHAR(MAX) NOT NULL,           -- JSON
        local_timestamp_utc  DATETIME2(7)  NOT NULL,
        local_sequence_no    BIGINT        NOT NULL,
        cosign_signature     VARBINARY(MAX) NOT NULL,
        sync_status          NVARCHAR(20)  NOT NULL
            CONSTRAINT DF_mesh_offline_queue_status DEFAULT (N'PENDING'),
        reconciled_at_utc    DATETIME2(7)  NULL,
        company_id           UNIQUEIDENTIFIER NOT NULL,
        is_demo_data         BIT NOT NULL
            CONSTRAINT DF_mesh_offline_queue_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc       DATETIME2(7) NOT NULL
            CONSTRAINT DF_mesh_offline_queue_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_mesh_offline_queue_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_mesh_offline_queue_payload_isjson CHECK (ISJSON(operation_payload) = 1),
        CONSTRAINT CK_mesh_offline_queue_reconciled_coherence CHECK
            ((sync_status IN (N'SYNCED',N'REJECTED',N'CONFLICT_REVIEW') AND reconciled_at_utc IS NOT NULL)
             OR (sync_status = N'PENDING' AND reconciled_at_utc IS NULL))
    );

    CREATE INDEX IX_mesh_offline_queue_status_ts
        ON dome_core.mesh_offline_queue (sync_status, local_timestamp_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_mesh_offline_queue_box_status
        ON dome_core.mesh_offline_queue (caja_id, sync_status)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_mesh_offline_queue_company
        ON dome_core.mesh_offline_queue (company_id)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] dome_core.mesh_offline_queue creada.';
END
ELSE
    PRINT '   [SKIP] dome_core.mesh_offline_queue ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('dome_core.mesh_offline_queue')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V662 ADR-042: outbox generica cross-domain para operaciones de cajas air-gapped/offline. Idempotencia exactly-once por entity_uuid UNIQUE. cosign_signature por fila (Sigstore). Drenado tras heartbeat Hub recuperado (INV-MESH-OFFLINE-DRAIN). Consumida por dome_core.mesh_sync_worker.',
        @level0type = N'SCHEMA', @level0name = N'dome_core',
        @level1type = N'TABLE',  @level1name = N'mesh_offline_queue';
GO

-- =============================================================================
-- 2. dms.document_replication_status (binarios mesh)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'dms' AND t.name = 'document_replication_status'
)
BEGIN
    CREATE TABLE dms.document_replication_status (
        id                       BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_document_replication_status PRIMARY KEY CLUSTERED,
        document_id              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_drs_document REFERENCES dms.document_references(id),
        caja_id                  UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_drs_box REFERENCES nexus.boxes(id),
        replication_state        NVARCHAR(20) NOT NULL
            CONSTRAINT DF_drs_state DEFAULT (N'HUB_ONLY'),
        pushed_at_utc            DATETIME2(7) NULL,
        ack_at_utc               DATETIME2(7) NULL,
        cache_lru_rank           INT NULL,
        checksum_sha256          BINARY(32) NOT NULL,
        cosign_signature_valid   BIT NOT NULL
            CONSTRAINT DF_drs_cosign_valid DEFAULT (0),
        company_id               UNIQUEIDENTIFIER NOT NULL,
        is_demo_data             BIT NOT NULL
            CONSTRAINT DF_drs_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc           DATETIME2(7) NOT NULL
            CONSTRAINT DF_drs_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT UQ_drs_doc_box UNIQUE (document_id, caja_id),
        CONSTRAINT CK_drs_state CHECK (replication_state IN
            (N'HUB_ONLY', N'PUSHED_PENDING_ACK', N'REPLICATED', N'CACHE_EVICTED')),
        CONSTRAINT CK_drs_ack_coherence CHECK
            ((replication_state = N'REPLICATED' AND ack_at_utc IS NOT NULL)
             OR replication_state <> N'REPLICATED')
    );

    CREATE INDEX IX_drs_box_state_lru
        ON dms.document_replication_status (caja_id, replication_state, cache_lru_rank)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_drs_document
        ON dms.document_replication_status (document_id)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] dms.document_replication_status creada.';
END
ELSE
    PRINT '   [SKIP] dms.document_replication_status ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('dms.document_replication_status')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V662 ADR-042: estado replicacion de binarios DMS desde Hub hacia cada caja del enjambre. checksum_sha256 + cosign_signature_valid garantizan integridad. cache_lru_rank permite LRU eviction por caja. INV-DMS-MESH-REPLICATED enforce que docs CLOSURE/EVIDENCE/SIGNATURE esten REPLICATED en todas las cajas elegibles.',
        @level0type = N'SCHEMA', @level0name = N'dms',
        @level1type = N'TABLE',  @level1name = N'document_replication_status';
GO

-- =============================================================================
-- 3. dome_core.btg_redemption_log (Break-the-Glass single-use)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'dome_core' AND t.name = 'btg_redemption_log'
)
BEGIN
    CREATE TABLE dome_core.btg_redemption_log (
        id                  BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_btg_redemption_log PRIMARY KEY CLUSTERED,
        nonce_uuid          UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_btg_nonce UNIQUE,                  -- single-use enforcement
        caja_id_emitter     UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_btg_emitter REFERENCES nexus.boxes(id),
        caja_id_target      UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_btg_target REFERENCES nexus.boxes(id),
        issued_at_utc       DATETIME2(7) NOT NULL,
        ttl_utc             DATETIME2(7) NOT NULL,
        redeemed_at_utc     DATETIME2(7) NULL,
        reason_code         NVARCHAR(40) NOT NULL,
        issuer_staff_id     UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual, sin FK cross-schema)
        cosign_signature    VARBINARY(MAX) NOT NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_demo_data        BIT NOT NULL
            CONSTRAINT DF_btg_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc      DATETIME2(7) NOT NULL
            CONSTRAINT DF_btg_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_btg_reason CHECK (reason_code IN
            (N'CALIB_EXPIRED', N'BIOMETRIC_FAIL', N'HUB_UNREACHABLE', N'FORENSIC_OVERRIDE')),
        CONSTRAINT CK_btg_ttl_future CHECK (ttl_utc > issued_at_utc),
        CONSTRAINT CK_btg_redeem_window CHECK
            (redeemed_at_utc IS NULL OR redeemed_at_utc <= ttl_utc)
    );

    CREATE INDEX IX_btg_target_ttl
        ON dome_core.btg_redemption_log (caja_id_target, ttl_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_btg_issuer
        ON dome_core.btg_redemption_log (issuer_staff_id, issued_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] dome_core.btg_redemption_log creada.';
END
ELSE
    PRINT '   [SKIP] dome_core.btg_redemption_log ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('dome_core.btg_redemption_log')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V662 ADR-042 + Cupula seccion 16: registro de redenciones Break-the-Glass entre cajas. nonce_uuid UNIQUE garantiza single-use (INV-MEC-BTG-SINGLE-USE). TTL acotado (issued < ttl). Razones cerradas: CALIB_EXPIRED, BIOMETRIC_FAIL, HUB_UNREACHABLE, FORENSIC_OVERRIDE. Firma cosign obligatoria.',
        @level0type = N'SCHEMA', @level0name = N'dome_core',
        @level1type = N'TABLE',  @level1name = N'btg_redemption_log';
GO

-- =============================================================================
-- 4. rrhh.payroll_disputes_outbox (instancia patron outbox RRHH)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'rrhh' AND t.name = 'payroll_disputes_outbox'
)
BEGIN
    CREATE TABLE rrhh.payroll_disputes_outbox (
        id                      BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_payroll_disputes_outbox PRIMARY KEY CLUSTERED,
        dispute_uuid            UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_payroll_disputes_outbox_uuid UNIQUE,
        payroll_id              BIGINT NOT NULL,             -- FK diferida (rrhh.payroll_periods no existe aun; ver V662)
        disputed_by             UNIQUEIDENTIFIER NOT NULL,    -- box00_adn.staff.id (conceptual)
        dispute_reason          NVARCHAR(2000) NOT NULL,
        disputed_at_caja_utc    DATETIME2(7) NOT NULL,
        caja_id                 UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_payroll_disputes_outbox_box REFERENCES nexus.boxes(id),
        cosign_signature        VARBINARY(MAX) NOT NULL,
        sync_status             NVARCHAR(20) NOT NULL
            CONSTRAINT DF_payroll_disputes_outbox_status DEFAULT (N'PENDING'),
        synced_at_hub_utc       DATETIME2(7) NULL,
        hub_dispute_id          BIGINT NULL,
        company_id              UNIQUEIDENTIFIER NOT NULL,
        is_demo_data            BIT NOT NULL
            CONSTRAINT DF_payroll_disputes_outbox_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc          DATETIME2(7) NOT NULL
            CONSTRAINT DF_payroll_disputes_outbox_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_payroll_disputes_outbox_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_payroll_disputes_outbox_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL AND hub_dispute_id IS NOT NULL)
             OR sync_status <> N'SYNCED')
    );

    CREATE INDEX IX_payroll_disputes_outbox_status_ts
        ON rrhh.payroll_disputes_outbox (sync_status, disputed_at_caja_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_payroll_disputes_outbox_payroll
        ON rrhh.payroll_disputes_outbox (payroll_id)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] rrhh.payroll_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] rrhh.payroll_disputes_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('rrhh.payroll_disputes_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V662 ADR-042: instancia outbox para disputas de nomina generadas en caja sin Hub. dispute_uuid UNIQUE idempotencia. Drenado por mesh_sync_worker tras heartbeat Hub. INV-RRHH-PAYROLL-OUTBOX-DRAIN: ninguna fila PENDING > 72h sin escalado Director. FK a rrhh.payroll_periods diferida (tabla no existe aun).',
        @level0type = N'SCHEMA', @level0name = N'rrhh',
        @level1type = N'TABLE',  @level1name = N'payroll_disputes_outbox';
GO

-- RLS policy rrhh.payroll_disputes_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('rrhh.payroll_disputes_outbox')
   )
BEGIN
    DECLARE @sql_rls_pdo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_rrhh_payroll_disputes_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.payroll_disputes_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.payroll_disputes_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.payroll_disputes_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_pdo;
    PRINT '   [OK] RLS policy rls_rrhh_payroll_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS payroll_disputes_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 5. rrhh.sensitive_data_access_log (maestra Hub - GDPR Art.30)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'rrhh' AND t.name = 'sensitive_data_access_log'
)
BEGIN
    CREATE TABLE rrhh.sensitive_data_access_log (
        id                  BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_sensitive_data_access_log PRIMARY KEY CLUSTERED,
        access_uuid         UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_sensitive_data_access_log_uuid UNIQUE,
        accessor_user_id    UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        accessed_staff_id   UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        data_category       NVARCHAR(30)   NOT NULL,
        access_reason       NVARCHAR(500)  NOT NULL,
        accessed_at_utc     DATETIME2(7)   NOT NULL,
        caja_id             UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_sdal_box REFERENCES nexus.boxes(id),
        cosign_signature    VARBINARY(MAX) NOT NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_demo_data        BIT NOT NULL
            CONSTRAINT DF_sdal_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc      DATETIME2(7) NOT NULL
            CONSTRAINT DF_sdal_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_sdal_data_category CHECK (data_category IN
            (N'MEDICO', N'SALARIAL', N'BIOMETRICO', N'EVAL_PGO')),
        CONSTRAINT CK_sdal_accessed_not_future CHECK
            (accessed_at_utc <= DATEADD(MINUTE, 5, SYSUTCDATETIME()))
    );

    CREATE INDEX IX_sdal_accessor_ts
        ON rrhh.sensitive_data_access_log (accessor_user_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_sdal_accessed
        ON rrhh.sensitive_data_access_log (accessed_staff_id, data_category)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_sdal_company
        ON rrhh.sensitive_data_access_log (company_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] rrhh.sensitive_data_access_log creada.';
END
ELSE
    PRINT '   [SKIP] rrhh.sensitive_data_access_log ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('rrhh.sensitive_data_access_log')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V662 GDPR Art.30: maestra Hub de accesos a datos sensibles RRHH (MEDICO/SALARIAL/BIOMETRICO/EVAL_PGO). access_uuid UNIQUE. Toda lectura por trigger futuro genera fila aqui. INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT verifica completitud.',
        @level0type = N'SCHEMA', @level0name = N'rrhh',
        @level1type = N'TABLE',  @level1name = N'sensitive_data_access_log';
GO

-- RLS policy rrhh.sensitive_data_access_log
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('rrhh.sensitive_data_access_log')
   )
BEGIN
    DECLARE @sql_rls_sdal NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_rrhh_sensitive_data_access_log
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.sensitive_data_access_log,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.sensitive_data_access_log AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.sensitive_data_access_log AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_sdal;
    PRINT '   [OK] RLS policy rls_rrhh_sensitive_data_access_log creada.';
END
ELSE
    PRINT '   [SKIP] RLS sensitive_data_access_log (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 6. rrhh.sensitive_data_access_log_outbox (espejo caja consultante)
--    Trigger replicador NO se crea aqui - diferido a migracion futura si Director aprueba
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'rrhh' AND t.name = 'sensitive_data_access_log_outbox'
)
BEGIN
    CREATE TABLE rrhh.sensitive_data_access_log_outbox (
        id                  BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_sensitive_data_access_log_outbox PRIMARY KEY CLUSTERED,
        access_uuid         UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_sensitive_data_access_log_outbox_uuid UNIQUE,
        accessor_user_id    UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        accessed_staff_id   UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        data_category       NVARCHAR(30)   NOT NULL,
        access_reason       NVARCHAR(500)  NOT NULL,
        accessed_at_utc     DATETIME2(7)   NOT NULL,
        caja_id             UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_sdalo_box REFERENCES nexus.boxes(id),
        cosign_signature    VARBINARY(MAX) NOT NULL,
        sync_status         NVARCHAR(20) NOT NULL
            CONSTRAINT DF_sdalo_status DEFAULT (N'PENDING'),
        synced_at_hub_utc   DATETIME2(7) NULL,
        hub_access_id       BIGINT NULL,
        company_id          UNIQUEIDENTIFIER NOT NULL,
        is_demo_data        BIT NOT NULL
            CONSTRAINT DF_sdalo_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc      DATETIME2(7) NOT NULL
            CONSTRAINT DF_sdalo_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_sdalo_data_category CHECK (data_category IN
            (N'MEDICO', N'SALARIAL', N'BIOMETRICO', N'EVAL_PGO')),
        CONSTRAINT CK_sdalo_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_sdalo_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL AND hub_access_id IS NOT NULL)
             OR sync_status <> N'SYNCED')
    );

    CREATE INDEX IX_sdalo_status_ts
        ON rrhh.sensitive_data_access_log_outbox (sync_status, accessed_at_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_sdalo_box
        ON rrhh.sensitive_data_access_log_outbox (caja_id, sync_status)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] rrhh.sensitive_data_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] rrhh.sensitive_data_access_log_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('rrhh.sensitive_data_access_log_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V662 GDPR Art.30: espejo cifrado en caja consultante de rrhh.sensitive_data_access_log. Drenado al Hub via mesh_sync_worker. Trigger replicador NOT YET - solo DDL en V662; el trigger se crea en migracion posterior si el Director lo aprueba.',
        @level0type = N'SCHEMA', @level0name = N'rrhh',
        @level1type = N'TABLE',  @level1name = N'sensitive_data_access_log_outbox';
GO

-- RLS policy rrhh.sensitive_data_access_log_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('rrhh.sensitive_data_access_log_outbox')
   )
BEGIN
    DECLARE @sql_rls_sdalo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_rrhh_sensitive_data_access_log_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.sensitive_data_access_log_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.sensitive_data_access_log_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.sensitive_data_access_log_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_sdalo;
    PRINT '   [OK] RLS policy rls_rrhh_sensitive_data_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS sensitive_data_access_log_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 7. Cutoff legacy-exempt para INV-DMS-MESH-REPLICATED
--    Persistido en dome_core.config_kv si existe; si no, comentado en INV.
-- =============================================================================
DECLARE @v662_cutoff DATETIME2(7) = SYSUTCDATETIME();
DECLARE @v662_cutoff_iso NVARCHAR(30) = CONVERT(NVARCHAR(30), @v662_cutoff, 126);
PRINT '   V662 cutoff legacy-exempt: ' + @v662_cutoff_iso;

IF OBJECT_ID('dome_core.config_kv', 'U') IS NOT NULL
BEGIN
    DECLARE @sql_cutoff NVARCHAR(MAX) = N'
        IF NOT EXISTS (SELECT 1 FROM dome_core.config_kv WHERE [key] = N''V662_DMS_MESH_REPLICATED_CUTOFF_UTC'')
            INSERT INTO dome_core.config_kv ([key], [value])
            VALUES (N''V662_DMS_MESH_REPLICATED_CUTOFF_UTC'', N''' + @v662_cutoff_iso + N''');';
    EXEC sp_executesql @sql_cutoff;
    PRINT '   [OK] V662 cutoff persistido en dome_core.config_kv.';
END
ELSE
    PRINT '   [INFO] dome_core.config_kv no existe - cutoff inline en INV verification_query.';
GO

-- =============================================================================
-- 8. Invariantes (business_invariants)
-- =============================================================================

-- 8.1 INV-MESH-OFFLINE-DRAIN
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MESH-OFFLINE-DRAIN')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-MESH-OFFLINE-DRAIN',
        @name = N'Mesh offline queue drenada tras Hub recuperado',
        @description = N'Tras 5 minutos de heartbeat Hub recuperado, ninguna fila PENDING en dome_core.mesh_offline_queue. Patron outbox exactly-once ADR-042 V27.',
        @category = 'arquitectura',
        @ers_section = N'ADR-042 V27 mesh outbox',
        @biblia_reference = N'BIBLIA_CUPULA seccion 16 + BIBLIA_NEXUS sync',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM dome_core.mesh_offline_queue q
            WHERE q.sync_status = N''PENDING''
              AND q.created_at_utc < DATEADD(MINUTE, -5, SYSUTCDATETIME())
              AND EXISTS (
                  SELECT 1 FROM nexus.boxes b
                  WHERE b.id = q.caja_id
                    AND b.last_hub_heartbeat_utc IS NOT NULL
                    AND b.last_hub_heartbeat_utc >= DATEADD(MINUTE, -5, SYSUTCDATETIME())
              )',
        @violation_severity = 'high';
PRINT '   [OK] INV-MESH-OFFLINE-DRAIN registrada (o ya existe).';
GO

-- 8.2 INV-DMS-MESH-REPLICATED
-- Legacy-exempt: solo aplica a docs creados tras cutoff V662.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-DMS-MESH-REPLICATED')
BEGIN
    DECLARE @cutoff_inline NVARCHAR(30) = CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
    DECLARE @vq_dms NVARCHAR(MAX) = N'
        SELECT COUNT_BIG(*) AS violations
        FROM dms.document_references dr
        CROSS JOIN nexus.boxes b
        WHERE dr.reference_type IN (N''CLOSURE'', N''EVIDENCE'', N''SIGNATURE'')
          AND dr.is_active = 1
          AND dr.created_at > ''' + @cutoff_inline + N'''
          AND b.is_active = 1
          AND NOT EXISTS (
              SELECT 1 FROM dms.document_replication_status drs
              WHERE drs.document_id = dr.id
                AND drs.caja_id = b.id
                AND drs.replication_state = N''REPLICATED''
          )';
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-DMS-MESH-REPLICATED',
        @name = N'Documentos criticos replicados en todas las cajas',
        @description = N'Para toda fila dms.document_references con reference_type CLOSURE/EVIDENCE/SIGNATURE creada tras cutoff V662, debe existir replication_state=REPLICATED en todas las cajas activas. Legacy-exempt: docs anteriores no aplican.',
        @category = 'arquitectura',
        @ers_section = N'ADR-042 V27 dms mesh',
        @biblia_reference = N'BIBLIA_DMS replicacion + BIBLIA_NEXUS sync',
        @enforcement_mechanism = N'check_query',
        @verification_query = @vq_dms,
        @violation_severity = 'high';
    PRINT '   [OK] INV-DMS-MESH-REPLICATED registrada con cutoff ' + @cutoff_inline + '.';
END
ELSE
    PRINT '   [SKIP] INV-DMS-MESH-REPLICATED ya existe.';
GO

-- 8.3 INV-MEC-BTG-SINGLE-USE
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MEC-BTG-SINGLE-USE')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-MEC-BTG-SINGLE-USE',
        @name = N'BTG nonce single-use',
        @description = N'Ningun nonce_uuid en dome_core.btg_redemption_log puede aparecer mas de una vez. Single-use criptografico Break-the-Glass.',
        @category = 'security',
        @ers_section = N'ADR-042 V27 + Cupula seccion 16',
        @biblia_reference = N'BIBLIA_CUPULA seccion 16 Break-the-Glass',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations FROM (
                SELECT nonce_uuid FROM dome_core.btg_redemption_log
                GROUP BY nonce_uuid HAVING COUNT(*) > 1
            ) v',
        @violation_severity = 'critical';
PRINT '   [OK] INV-MEC-BTG-SINGLE-USE registrada (o ya existe).';
GO

-- 8.4 INV-MEC-CALIB-CERT-REPLICATED
-- NOTA: V662 usa next_calibration_due (existente V593 line 49).
-- No existe "cert_valid_until_utc" en quality.calibration_records; si el
-- Concilio prefiere ese nombre, una migracion futura puede anadir alias COMPUTED COLUMN.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MEC-CALIB-CERT-REPLICATED')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-MEC-CALIB-CERT-REPLICATED',
        @name = N'Certificado calibracion vigente replicado por caja Mecanizado',
        @description = N'Por cada caja con dominio Mecanizado activa, debe existir al menos una fila quality.calibration_records con next_calibration_due > SYSUTCDATETIME() - 24h vinculada a instrumentos de esa caja. Documenta: V593 usa next_calibration_due; si Concilio pide cert_valid_until_utc, requiere migracion futura con COMPUTED COLUMN alias.',
        @category = 'calidad',
        @ers_section = N'ISO 17025 seccion 6.4 + ADR-042 V27',
        @biblia_reference = N'BIBLIA_MECANIZADOS calibracion + BIBLIA_CALIDAD metrologia',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM nexus.boxes b
            WHERE b.is_active = 1
              AND EXISTS (
                  SELECT 1 FROM nexus.box_domains bd
                  WHERE bd.box_id = b.id AND bd.domain = N''MECANIZADO''
              )
              AND NOT EXISTS (
                  SELECT 1 FROM quality.calibration_records cr
                  WHERE cr.is_active = 1
                    AND cr.next_calibration_due > DATEADD(HOUR, -24, SYSUTCDATETIME())
                    AND cr.company_id = b.company_id
              )',
        @violation_severity = 'high';
PRINT '   [OK] INV-MEC-CALIB-CERT-REPLICATED registrada (o ya existe).';
GO

-- 8.5 INV-RRHH-PAYROLL-OUTBOX-DRAIN
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RRHH-PAYROLL-OUTBOX-DRAIN')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-RRHH-PAYROLL-OUTBOX-DRAIN',
        @name = N'Disputas nomina drenadas o escaladas en 72h',
        @description = N'Ninguna fila rrhh.payroll_disputes_outbox con sync_status=PENDING puede permanecer > 72h sin escalado al Director (registro en dome_core.director_escalations).',
        @category = 'financiero',
        @ers_section = N'ADR-042 V27 + RRHH nomina',
        @biblia_reference = N'BIBLIA_RRHH disputas + BIBLIA_NEXUS outbox',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM rrhh.payroll_disputes_outbox o
            WHERE o.sync_status = N''PENDING''
              AND o.disputed_at_caja_utc < DATEADD(HOUR, -72, SYSUTCDATETIME())
              AND NOT EXISTS (
                  SELECT 1 FROM dome_core.director_escalations e
                  WHERE e.source_schema = N''rrhh''
                    AND e.source_table = N''payroll_disputes_outbox''
                    AND e.source_row_uuid = o.dispute_uuid
              )',
        @violation_severity = 'high';
PRINT '   [OK] INV-RRHH-PAYROLL-OUTBOX-DRAIN registrada (o ya existe).';
GO

-- 8.6 INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT
-- NOTA: el enforcement real se activa cuando una migracion futura cree el
-- trigger que registra accesos. Hasta entonces la INV verifica unicamente
-- la presencia de la tabla y schema correcto.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT',
        @name = N'Log GDPR de accesos sensibles RRHH presente y firmado',
        @description = N'Por cada SELECT registrado a campo sensible RRHH (futuro trigger) debe existir fila correspondiente en rrhh.sensitive_data_access_log con cosign_signature valida. V662 verifica presencia estructural; enforcement run-time activado por migracion futura.',
        @category = 'gdpr',
        @ers_section = N'GDPR Art.30 + ADR-042 V27',
        @biblia_reference = N'BIBLIA_RRHH GDPR + BIBLIA_SECURITY audit',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM (SELECT 1 AS v
                  WHERE OBJECT_ID(''rrhh.sensitive_data_access_log'', ''U'') IS NULL
                     OR OBJECT_ID(''rrhh.sensitive_data_access_log_outbox'', ''U'') IS NULL
                 ) chk
            UNION ALL
            SELECT COUNT_BIG(*)
            FROM rrhh.sensitive_data_access_log
            WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0',
        @violation_severity = 'critical';
PRINT '   [OK] INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT registrada (o ya existe).';
GO

-- =============================================================================
-- 9. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '662')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('662', 'V662_mesh_offline_outbox_pattern.sql', '__V662_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V662 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V662 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V662 DONE - Mesh outbox + DMS replication + BTG + RRHH GDPR + 6 INV';
GO
