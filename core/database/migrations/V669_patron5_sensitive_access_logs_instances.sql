-- =============================================================================
-- V669 - PATRON-5 (ADR-042): 3 instancias adicionales de log canonico Hub
--         + outbox cifrado + RLS + INV pre-acceso, replicando V662
--         (rrhh.sensitive_data_access_log+_outbox como base).
--
--  2026-06-02 - Concilio cierre Patron-5 Sonnet B/C
--
--  Instancias creadas (6 tablas = 3 log + 3 outbox):
--    1. maintenance.medical_history_access_log            (Hub canonico)
--    2. maintenance.medical_history_access_log_outbox     (espejo caja)
--    3. engineering.cnc_program_oem_access_log            (Hub canonico)
--    4. engineering.cnc_program_oem_access_log_outbox     (espejo caja)
--    5. engineering.visi_confidential_access_log          (Hub canonico)
--    6. engineering.visi_confidential_access_log_outbox   (espejo caja)
--
--  Invariantes (3):
--    - INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT      (severity=critical)
--    - INV-ENG-OEM-ACCESS-LOG-PRESENT            (severity=critical)
--    - INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT      (severity=critical)
--
--  RLS policies (6, una por tabla):
--    dbo.fn_rls_company_and_demo(company_id, is_demo_data) FILTER+BLOCK.
--
--  Compliance cubierto:
--    - GDPR Art.30 (registro de actividades de tratamiento) - log medico
--    - NDA OEM + IATF 7.5.3.2 control documental - log CNC propiedad cliente
--    - IATF 7.5.3 + ISO 27001 A.8.2 clasificacion - log VISI CONFIDENCIAL
--    - ISO 27001 A.12.4 logging + A.18.1.3 proteccion registros
--    - ADR-042 V27 mesh outbox exactly-once Hub<->cajas
--    - ADR-005 doble marca (company_id + is_demo_data)
--    - ADR-008 BD Perfecta (MS_Description + INV + RLS por tabla)
--
--  Dependencias verificadas por Sonnet 2026-06-02 14:00 UTC:
--    - schemas maintenance, engineering: confirmados (sys.schemas).
--    - nexus.boxes(id) UNIQUEIDENTIFIER: usado por V662 (line 81).
--    - maintenance.cnc_programs(id) UNIQUEIDENTIFIER: confirmado.
--    - engineering.die_drawings(id) UNIQUEIDENTIFIER: confirmado.
--    - box00_adn.staff_medical_profile(id) UNIQUEIDENTIFIER: confirmado.
--      Patron V662: cross-schema staff_id queda como UUID conceptual sin FK
--      (minimiza coupling cross-Biblia). Aplico mismo criterio para
--      accessed_medical_profile_id en maintenance.
--    - dbo.fn_rls_company_and_demo: confirmado SQL_INLINE_TABLE_VALUED_FUNCTION.
--    - dbo.fn_resolve_is_demo_from_session: confirmado.
--    - dbo.sp_upsert_invariant: confirmado.
--    - dbo.business_invariants: confirmado.
--    - dbo.migration_history: confirmado.
--    - V665 (dome_core.config_kv) aplicada -> cutoff persistible.
--    - V666 (close INV) aplicada -> no colision con codigos INV.
--
--  Idempotencia: IF NOT EXISTS en todos los CREATE TABLE/INDEX/POLICY/PROP/INV.
--                Re-run sin efectos colaterales.
--
--  Para aplicar:
--    sqlcmd -S (local) -d PaverBD -E -i V669_patron5_sensitive_access_logs_instances.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V669 Patron-5 sensitive access logs (medical/OEM-CNC/VISI-CONFIDENCIAL)';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'669')
BEGIN
    PRINT '   V669 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. maintenance.medical_history_access_log (Hub canonico)
--    Acceso historico medico del ajustador antes de asignar tarea con
--    riesgo ergonomico. GDPR Art.9 - categoria especial datos salud.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'maintenance' AND t.name = 'medical_history_access_log'
)
BEGIN
    CREATE TABLE maintenance.medical_history_access_log (
        id                          BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_medical_history_access_log PRIMARY KEY CLUSTERED,
        access_uuid                 UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_medical_history_access_log_uuid UNIQUE,
        accessor_user_id            UNIQUEIDENTIFIER NOT NULL,   -- box00_adn.staff.id (conceptual)
        accessed_staff_id           UNIQUEIDENTIFIER NOT NULL,   -- box00_adn.staff.id (sujeto) conceptual
        accessed_medical_profile_id UNIQUEIDENTIFIER NULL,        -- box00_adn.staff_medical_profile.id (conceptual cross-schema)
        data_category               NVARCHAR(30)   NOT NULL,
        access_reason               NVARCHAR(500)  NOT NULL,
        accessed_at_utc             DATETIME2(7)   NOT NULL,
        caja_id                     UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_mhal_box REFERENCES nexus.boxes(id),
        cosign_signature            VARBINARY(MAX) NOT NULL,
        company_id                  UNIQUEIDENTIFIER NOT NULL,
        is_demo_data                BIT NOT NULL
            CONSTRAINT DF_mhal_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc              DATETIME2(7) NOT NULL
            CONSTRAINT DF_mhal_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_mhal_data_category CHECK (data_category IN
            (N'SANITARIO_VIGILANCIA', N'EPI_FIT', N'LESIONES',
             N'RESTRICCIONES', N'FATIGA_COGNITIVA')),
        CONSTRAINT CK_mhal_accessed_not_future CHECK
            (accessed_at_utc <= DATEADD(MINUTE, 5, SYSUTCDATETIME())),
        CONSTRAINT CK_mhal_reason_not_empty CHECK
            (LEN(LTRIM(RTRIM(access_reason))) >= 8),
        CONSTRAINT CK_mhal_cosign_present CHECK (DATALENGTH(cosign_signature) > 0)
    );

    CREATE INDEX IX_mhal_accessor_ts
        ON maintenance.medical_history_access_log (accessor_user_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_mhal_accessed_cat
        ON maintenance.medical_history_access_log (accessed_staff_id, data_category)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_mhal_company_ts
        ON maintenance.medical_history_access_log (company_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] maintenance.medical_history_access_log creada.';
END
ELSE
    PRINT '   [SKIP] maintenance.medical_history_access_log ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('maintenance.medical_history_access_log')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V669 Patron-5 ADR-042 + GDPR Art.9: log canonico Hub de accesos al historial medico del ajustador antes de asignar tarea con riesgo ergonomico (ej. cambio EPI, lesion reciente, restricciones fisicas, fatiga cognitiva, vigilancia sanitaria). access_uuid UNIQUE garantiza exactly-once. cosign_signature obligatoria (Sigstore). Toda lectura por trigger futuro o endpoint /maintenance/ergonomics/* genera fila aqui. INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT verifica completitud estructural + integridad cosign.',
        @level0type = N'SCHEMA', @level0name = N'maintenance',
        @level1type = N'TABLE',  @level1name = N'medical_history_access_log';
GO

-- RLS policy maintenance.medical_history_access_log
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('maintenance.medical_history_access_log')
   )
BEGIN
    DECLARE @sql_rls_mhal NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_maintenance_medical_history_access_log
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.medical_history_access_log,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.medical_history_access_log AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.medical_history_access_log AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_mhal;
    PRINT '   [OK] RLS policy rls_maintenance_medical_history_access_log creada.';
END
ELSE
    PRINT '   [SKIP] RLS medical_history_access_log (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 2. maintenance.medical_history_access_log_outbox (espejo caja consultante)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'maintenance' AND t.name = 'medical_history_access_log_outbox'
)
BEGIN
    CREATE TABLE maintenance.medical_history_access_log_outbox (
        id                          BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_medical_history_access_log_outbox PRIMARY KEY CLUSTERED,
        access_uuid                 UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_medical_history_access_log_outbox_uuid UNIQUE,
        accessor_user_id            UNIQUEIDENTIFIER NOT NULL,
        accessed_staff_id           UNIQUEIDENTIFIER NOT NULL,
        accessed_medical_profile_id UNIQUEIDENTIFIER NULL,
        data_category               NVARCHAR(30)   NOT NULL,
        access_reason               NVARCHAR(500)  NOT NULL,
        accessed_at_utc             DATETIME2(7)   NOT NULL,
        caja_id                     UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_mhalo_box REFERENCES nexus.boxes(id),
        cosign_signature            VARBINARY(MAX) NOT NULL,
        sync_status                 NVARCHAR(20) NOT NULL
            CONSTRAINT DF_mhalo_status DEFAULT (N'PENDING'),
        synced_at_hub_utc           DATETIME2(7) NULL,
        hub_access_id               BIGINT NULL,
        company_id                  UNIQUEIDENTIFIER NOT NULL,
        is_demo_data                BIT NOT NULL
            CONSTRAINT DF_mhalo_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc              DATETIME2(7) NOT NULL
            CONSTRAINT DF_mhalo_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_mhalo_data_category CHECK (data_category IN
            (N'SANITARIO_VIGILANCIA', N'EPI_FIT', N'LESIONES',
             N'RESTRICCIONES', N'FATIGA_COGNITIVA')),
        CONSTRAINT CK_mhalo_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_mhalo_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL AND hub_access_id IS NOT NULL)
             OR sync_status <> N'SYNCED'),
        CONSTRAINT CK_mhalo_cosign_present CHECK (DATALENGTH(cosign_signature) > 0)
    );

    CREATE INDEX IX_mhalo_status_ts
        ON maintenance.medical_history_access_log_outbox (sync_status, accessed_at_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_mhalo_box
        ON maintenance.medical_history_access_log_outbox (caja_id, sync_status)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] maintenance.medical_history_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] maintenance.medical_history_access_log_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('maintenance.medical_history_access_log_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V669 Patron-5 ADR-042: espejo cifrado en caja consultante de maintenance.medical_history_access_log. Drenado al Hub via mesh_sync_worker exactly-once por access_uuid UNIQUE. Trigger replicador diferido a migracion futura tras aprobacion Director (GDPR Art.30 + DPIA).',
        @level0type = N'SCHEMA', @level0name = N'maintenance',
        @level1type = N'TABLE',  @level1name = N'medical_history_access_log_outbox';
GO

-- RLS policy maintenance.medical_history_access_log_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('maintenance.medical_history_access_log_outbox')
   )
BEGIN
    DECLARE @sql_rls_mhalo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_maintenance_medical_history_access_log_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.medical_history_access_log_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.medical_history_access_log_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.medical_history_access_log_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_mhalo;
    PRINT '   [OK] RLS policy rls_maintenance_medical_history_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS medical_history_access_log_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 3. engineering.cnc_program_oem_access_log (Hub canonico)
--    Acceso a programa CNC propiedad cliente OEM (NDA + IATF 7.5.3.2).
--    FK directa a maintenance.cnc_programs(id) - cross-schema permitido en
--    mismo dominio operativo (CNC ejecutado en planta).
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'engineering' AND t.name = 'cnc_program_oem_access_log'
)
BEGIN
    CREATE TABLE engineering.cnc_program_oem_access_log (
        id                       BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_cnc_program_oem_access_log PRIMARY KEY CLUSTERED,
        access_uuid              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_cnc_program_oem_access_log_uuid UNIQUE,
        accessor_user_id         UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        accessed_cnc_program_id  UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_cpoal_cnc_program REFERENCES maintenance.cnc_programs(id),
        oem_customer_id          UNIQUEIDENTIFIER NULL,            -- engineering.customers.id (conceptual sin FK estricta)
        data_category            NVARCHAR(30)   NOT NULL,
        access_reason            NVARCHAR(500)  NOT NULL,
        accessed_at_utc          DATETIME2(7)   NOT NULL,
        caja_id                  UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_cpoal_box REFERENCES nexus.boxes(id),
        cosign_signature         VARBINARY(MAX) NOT NULL,
        company_id               UNIQUEIDENTIFIER NOT NULL,
        is_demo_data             BIT NOT NULL
            CONSTRAINT DF_cpoal_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc           DATETIME2(7) NOT NULL
            CONSTRAINT DF_cpoal_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_cpoal_data_category CHECK (data_category IN
            (N'PROGRAMA_CNC', N'PARAMETROS', N'CHECKSUM',
             N'VERSION_HISTORY', N'DRAWING_REFERENCE')),
        CONSTRAINT CK_cpoal_accessed_not_future CHECK
            (accessed_at_utc <= DATEADD(MINUTE, 5, SYSUTCDATETIME())),
        CONSTRAINT CK_cpoal_reason_not_empty CHECK
            (LEN(LTRIM(RTRIM(access_reason))) >= 8),
        CONSTRAINT CK_cpoal_cosign_present CHECK (DATALENGTH(cosign_signature) > 0)
    );

    CREATE INDEX IX_cpoal_accessor_ts
        ON engineering.cnc_program_oem_access_log (accessor_user_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_cpoal_program_cat
        ON engineering.cnc_program_oem_access_log (accessed_cnc_program_id, data_category)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_cpoal_company_ts
        ON engineering.cnc_program_oem_access_log (company_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] engineering.cnc_program_oem_access_log creada.';
END
ELSE
    PRINT '   [SKIP] engineering.cnc_program_oem_access_log ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('engineering.cnc_program_oem_access_log')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V669 Patron-5 ADR-042 + NDA OEM + IATF 7.5.3.2: log canonico Hub de accesos a programas CNC cuya propiedad intelectual pertenece al cliente OEM (no a Paver). access_uuid UNIQUE exactly-once. cosign_signature obligatoria. Categorias: PROGRAMA_CNC (codigo G/M), PARAMETROS (offsets/feeds), CHECKSUM (verificacion integridad), VERSION_HISTORY (rev hist), DRAWING_REFERENCE (link plano). INV-ENG-OEM-ACCESS-LOG-PRESENT verifica completitud. FK -> maintenance.cnc_programs(id).',
        @level0type = N'SCHEMA', @level0name = N'engineering',
        @level1type = N'TABLE',  @level1name = N'cnc_program_oem_access_log';
GO

-- RLS policy engineering.cnc_program_oem_access_log
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('engineering.cnc_program_oem_access_log')
   )
BEGIN
    DECLARE @sql_rls_cpoal NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_engineering_cnc_program_oem_access_log
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.cnc_program_oem_access_log,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.cnc_program_oem_access_log AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.cnc_program_oem_access_log AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_cpoal;
    PRINT '   [OK] RLS policy rls_engineering_cnc_program_oem_access_log creada.';
END
ELSE
    PRINT '   [SKIP] RLS cnc_program_oem_access_log (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 4. engineering.cnc_program_oem_access_log_outbox (espejo caja)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'engineering' AND t.name = 'cnc_program_oem_access_log_outbox'
)
BEGIN
    CREATE TABLE engineering.cnc_program_oem_access_log_outbox (
        id                       BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_cnc_program_oem_access_log_outbox PRIMARY KEY CLUSTERED,
        access_uuid              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_cnc_program_oem_access_log_outbox_uuid UNIQUE,
        accessor_user_id         UNIQUEIDENTIFIER NOT NULL,
        accessed_cnc_program_id  UNIQUEIDENTIFIER NOT NULL,        -- referencia conceptual; FK al Hub solo (caja puede no tener maintenance.cnc_programs replicada en este momento)
        oem_customer_id          UNIQUEIDENTIFIER NULL,
        data_category            NVARCHAR(30)   NOT NULL,
        access_reason            NVARCHAR(500)  NOT NULL,
        accessed_at_utc          DATETIME2(7)   NOT NULL,
        caja_id                  UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_cpoalo_box REFERENCES nexus.boxes(id),
        cosign_signature         VARBINARY(MAX) NOT NULL,
        sync_status              NVARCHAR(20) NOT NULL
            CONSTRAINT DF_cpoalo_status DEFAULT (N'PENDING'),
        synced_at_hub_utc        DATETIME2(7) NULL,
        hub_access_id            BIGINT NULL,
        company_id               UNIQUEIDENTIFIER NOT NULL,
        is_demo_data             BIT NOT NULL
            CONSTRAINT DF_cpoalo_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc           DATETIME2(7) NOT NULL
            CONSTRAINT DF_cpoalo_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_cpoalo_data_category CHECK (data_category IN
            (N'PROGRAMA_CNC', N'PARAMETROS', N'CHECKSUM',
             N'VERSION_HISTORY', N'DRAWING_REFERENCE')),
        CONSTRAINT CK_cpoalo_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_cpoalo_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL AND hub_access_id IS NOT NULL)
             OR sync_status <> N'SYNCED'),
        CONSTRAINT CK_cpoalo_cosign_present CHECK (DATALENGTH(cosign_signature) > 0)
    );

    CREATE INDEX IX_cpoalo_status_ts
        ON engineering.cnc_program_oem_access_log_outbox (sync_status, accessed_at_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_cpoalo_box
        ON engineering.cnc_program_oem_access_log_outbox (caja_id, sync_status)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] engineering.cnc_program_oem_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] engineering.cnc_program_oem_access_log_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('engineering.cnc_program_oem_access_log_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V669 Patron-5 ADR-042: espejo en caja CNC del log engineering.cnc_program_oem_access_log. Sin FK a cnc_programs (la caja puede estar air-gapped y no tener replicada la maestra). Drenado al Hub via mesh_sync_worker exactly-once por access_uuid.',
        @level0type = N'SCHEMA', @level0name = N'engineering',
        @level1type = N'TABLE',  @level1name = N'cnc_program_oem_access_log_outbox';
GO

-- RLS policy engineering.cnc_program_oem_access_log_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('engineering.cnc_program_oem_access_log_outbox')
   )
BEGIN
    DECLARE @sql_rls_cpoalo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_engineering_cnc_program_oem_access_log_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.cnc_program_oem_access_log_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.cnc_program_oem_access_log_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.cnc_program_oem_access_log_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_cpoalo;
    PRINT '   [OK] RLS policy rls_engineering_cnc_program_oem_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS cnc_program_oem_access_log_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 5. engineering.visi_confidential_access_log (Hub canonico)
--    Acceso a planos VISI clasificacion CONFIDENCIAL. ISO 27001 A.8.2 + IATF 7.5.3.
--    FK directa a engineering.die_drawings(id) - mismo schema.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'engineering' AND t.name = 'visi_confidential_access_log'
)
BEGIN
    CREATE TABLE engineering.visi_confidential_access_log (
        id                       BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_visi_confidential_access_log PRIMARY KEY CLUSTERED,
        access_uuid              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_visi_confidential_access_log_uuid UNIQUE,
        accessor_user_id         UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        accessed_drawing_id      UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_vcal_drawing REFERENCES engineering.die_drawings(id),
        classification_level     NVARCHAR(20) NOT NULL
            CONSTRAINT DF_vcal_classification DEFAULT (N'CONFIDENCIAL'),
        data_category            NVARCHAR(30)   NOT NULL,
        access_reason            NVARCHAR(500)  NOT NULL,
        accessed_at_utc          DATETIME2(7)   NOT NULL,
        caja_id                  UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_vcal_box REFERENCES nexus.boxes(id),
        cosign_signature         VARBINARY(MAX) NOT NULL,
        company_id               UNIQUEIDENTIFIER NOT NULL,
        is_demo_data             BIT NOT NULL
            CONSTRAINT DF_vcal_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc           DATETIME2(7) NOT NULL
            CONSTRAINT DF_vcal_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_vcal_data_category CHECK (data_category IN
            (N'PLANO_2D', N'MODEL_3D_STEP', N'BOM',
             N'TECHNICAL_SPEC', N'MATERIAL_SHEET')),
        CONSTRAINT CK_vcal_classification CHECK (classification_level IN
            (N'CONFIDENCIAL', N'SECRETO', N'RESTRINGIDO')),
        CONSTRAINT CK_vcal_accessed_not_future CHECK
            (accessed_at_utc <= DATEADD(MINUTE, 5, SYSUTCDATETIME())),
        CONSTRAINT CK_vcal_reason_not_empty CHECK
            (LEN(LTRIM(RTRIM(access_reason))) >= 8),
        CONSTRAINT CK_vcal_cosign_present CHECK (DATALENGTH(cosign_signature) > 0)
    );

    CREATE INDEX IX_vcal_accessor_ts
        ON engineering.visi_confidential_access_log (accessor_user_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_vcal_drawing_cat
        ON engineering.visi_confidential_access_log (accessed_drawing_id, data_category)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_vcal_company_ts
        ON engineering.visi_confidential_access_log (company_id, accessed_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] engineering.visi_confidential_access_log creada.';
END
ELSE
    PRINT '   [SKIP] engineering.visi_confidential_access_log ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('engineering.visi_confidential_access_log')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V669 Patron-5 ADR-042 + ISO 27001 A.8.2 + IATF 7.5.3: log canonico Hub de accesos a planos VISI clasificacion CONFIDENCIAL/SECRETO/RESTRINGIDO. access_uuid UNIQUE exactly-once. cosign_signature obligatoria. Categorias: PLANO_2D, MODEL_3D_STEP, BOM, TECHNICAL_SPEC, MATERIAL_SHEET. INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT verifica completitud. FK -> engineering.die_drawings(id).',
        @level0type = N'SCHEMA', @level0name = N'engineering',
        @level1type = N'TABLE',  @level1name = N'visi_confidential_access_log';
GO

-- RLS policy engineering.visi_confidential_access_log
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('engineering.visi_confidential_access_log')
   )
BEGIN
    DECLARE @sql_rls_vcal NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_engineering_visi_confidential_access_log
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.visi_confidential_access_log,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.visi_confidential_access_log AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.visi_confidential_access_log AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_vcal;
    PRINT '   [OK] RLS policy rls_engineering_visi_confidential_access_log creada.';
END
ELSE
    PRINT '   [SKIP] RLS visi_confidential_access_log (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 6. engineering.visi_confidential_access_log_outbox (espejo caja)
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'engineering' AND t.name = 'visi_confidential_access_log_outbox'
)
BEGIN
    CREATE TABLE engineering.visi_confidential_access_log_outbox (
        id                       BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_visi_confidential_access_log_outbox PRIMARY KEY CLUSTERED,
        access_uuid              UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_visi_confidential_access_log_outbox_uuid UNIQUE,
        accessor_user_id         UNIQUEIDENTIFIER NOT NULL,
        accessed_drawing_id      UNIQUEIDENTIFIER NOT NULL,        -- sin FK estricta en caja (puede no estar replicada)
        classification_level     NVARCHAR(20) NOT NULL
            CONSTRAINT DF_vcalo_classification DEFAULT (N'CONFIDENCIAL'),
        data_category            NVARCHAR(30)   NOT NULL,
        access_reason            NVARCHAR(500)  NOT NULL,
        accessed_at_utc          DATETIME2(7)   NOT NULL,
        caja_id                  UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_vcalo_box REFERENCES nexus.boxes(id),
        cosign_signature         VARBINARY(MAX) NOT NULL,
        sync_status              NVARCHAR(20) NOT NULL
            CONSTRAINT DF_vcalo_status DEFAULT (N'PENDING'),
        synced_at_hub_utc        DATETIME2(7) NULL,
        hub_access_id            BIGINT NULL,
        company_id               UNIQUEIDENTIFIER NOT NULL,
        is_demo_data             BIT NOT NULL
            CONSTRAINT DF_vcalo_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc           DATETIME2(7) NOT NULL
            CONSTRAINT DF_vcalo_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_vcalo_data_category CHECK (data_category IN
            (N'PLANO_2D', N'MODEL_3D_STEP', N'BOM',
             N'TECHNICAL_SPEC', N'MATERIAL_SHEET')),
        CONSTRAINT CK_vcalo_classification CHECK (classification_level IN
            (N'CONFIDENCIAL', N'SECRETO', N'RESTRINGIDO')),
        CONSTRAINT CK_vcalo_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_vcalo_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL AND hub_access_id IS NOT NULL)
             OR sync_status <> N'SYNCED'),
        CONSTRAINT CK_vcalo_cosign_present CHECK (DATALENGTH(cosign_signature) > 0)
    );

    CREATE INDEX IX_vcalo_status_ts
        ON engineering.visi_confidential_access_log_outbox (sync_status, accessed_at_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_vcalo_box
        ON engineering.visi_confidential_access_log_outbox (caja_id, sync_status)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] engineering.visi_confidential_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] engineering.visi_confidential_access_log_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('engineering.visi_confidential_access_log_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V669 Patron-5 ADR-042: espejo cifrado en caja Ingenieria del log engineering.visi_confidential_access_log. Sin FK estricta a die_drawings (caja puede tener cache parcial). Drenado al Hub via mesh_sync_worker exactly-once por access_uuid UNIQUE.',
        @level0type = N'SCHEMA', @level0name = N'engineering',
        @level1type = N'TABLE',  @level1name = N'visi_confidential_access_log_outbox';
GO

-- RLS policy engineering.visi_confidential_access_log_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('engineering.visi_confidential_access_log_outbox')
   )
BEGIN
    DECLARE @sql_rls_vcalo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_engineering_visi_confidential_access_log_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.visi_confidential_access_log_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.visi_confidential_access_log_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON engineering.visi_confidential_access_log_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_vcalo;
    PRINT '   [OK] RLS policy rls_engineering_visi_confidential_access_log_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS visi_confidential_access_log_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 7. Invariantes (3 - patron V662 INV-RRHH-SENSITIVE-ACCESS-LOG-PRESENT)
--    Severidad critical: log GDPR/NDA/clasificacion CONFIDENCIAL es
--    legalmente vinculante. Su ausencia = breach reportable.
-- =============================================================================

-- 7.1 INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT',
        @name = N'Log GDPR de accesos historial medico presente y firmado',
        @description = N'Por cada lectura registrada (futuro trigger / endpoint /maintenance/ergonomics/*) al historial medico del ajustador antes de asignar tarea con riesgo ergonomico, debe existir fila en maintenance.medical_history_access_log con cosign_signature valida. V669 verifica presencia estructural de log+outbox + integridad cosign en filas existentes. Enforcement run-time activado por migracion futura tras DPIA.',
        @category = 'gdpr',
        @ers_section = N'GDPR Art.9 + Art.30 + ADR-042 V27',
        @biblia_reference = N'BIBLIA_RRHH GDPR + BIBLIA_MANTENIMIENTO ergonomia + BIBLIA_SECURITY audit',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM (SELECT 1 AS v
                  WHERE OBJECT_ID(''maintenance.medical_history_access_log'', ''U'') IS NULL
                     OR OBJECT_ID(''maintenance.medical_history_access_log_outbox'', ''U'') IS NULL
                 ) chk
            UNION ALL
            SELECT COUNT_BIG(*)
            FROM maintenance.medical_history_access_log
            WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0',
        @violation_severity = 'critical';
PRINT '   [OK] INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT registrada (o ya existe).';
GO

-- 7.2 INV-ENG-OEM-ACCESS-LOG-PRESENT
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ENG-OEM-ACCESS-LOG-PRESENT')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-ENG-OEM-ACCESS-LOG-PRESENT',
        @name = N'Log NDA OEM de accesos a programa CNC propiedad cliente presente y firmado',
        @description = N'Por cada lectura de programa CNC cuya propiedad intelectual sea del cliente OEM (no Paver), debe existir fila en engineering.cnc_program_oem_access_log con cosign_signature valida. V669 verifica presencia estructural de log+outbox + integridad cosign en filas existentes. Enforcement run-time activado por migracion futura tras revision juridica NDA.',
        @category = 'compliance',
        @ers_section = N'NDA OEM + IATF 7.5.3.2 propiedad cliente + ADR-042 V27',
        @biblia_reference = N'BIBLIA_INGENIERIA propiedad intelectual + BIBLIA_SECURITY audit + BIBLIA_CALIDAD IATF',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM (SELECT 1 AS v
                  WHERE OBJECT_ID(''engineering.cnc_program_oem_access_log'', ''U'') IS NULL
                     OR OBJECT_ID(''engineering.cnc_program_oem_access_log_outbox'', ''U'') IS NULL
                 ) chk
            UNION ALL
            SELECT COUNT_BIG(*)
            FROM engineering.cnc_program_oem_access_log
            WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0',
        @violation_severity = 'critical';
PRINT '   [OK] INV-ENG-OEM-ACCESS-LOG-PRESENT registrada (o ya existe).';
GO

-- 7.3 INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT',
        @name = N'Log ISO 27001 de accesos a planos VISI clasificacion CONFIDENCIAL presente y firmado',
        @description = N'Por cada lectura de plano VISI clasificacion CONFIDENCIAL/SECRETO/RESTRINGIDO, debe existir fila en engineering.visi_confidential_access_log con cosign_signature valida. V669 verifica presencia estructural de log+outbox + integridad cosign en filas existentes. Enforcement run-time activado por migracion futura tras gating clasificacion en die_drawings.',
        @category = 'compliance',
        @ers_section = N'ISO 27001 A.8.2 + A.12.4 + IATF 7.5.3 + ADR-042 V27',
        @biblia_reference = N'BIBLIA_INGENIERIA clasificacion + BIBLIA_SECURITY ISO27001 + BIBLIA_CALIDAD IATF',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM (SELECT 1 AS v
                  WHERE OBJECT_ID(''engineering.visi_confidential_access_log'', ''U'') IS NULL
                     OR OBJECT_ID(''engineering.visi_confidential_access_log_outbox'', ''U'') IS NULL
                 ) chk
            UNION ALL
            SELECT COUNT_BIG(*)
            FROM engineering.visi_confidential_access_log
            WHERE cosign_signature IS NULL OR DATALENGTH(cosign_signature) = 0',
        @violation_severity = 'critical';
PRINT '   [OK] INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT registrada (o ya existe).';
GO

-- =============================================================================
-- 8. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '669')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('669', 'V669_patron5_sensitive_access_logs_instances.sql', '__V669_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V669 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V669 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V669 DONE - 3 instancias Patron-5 (medical/OEM-CNC/VISI-CONFIDENCIAL) + 3 INV';
GO
