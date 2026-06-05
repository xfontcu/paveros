-- =============================================================================
--  V667 - Outbox PATRON-1 instancias: Mantenimiento + CNC + PGO
--  2026-06-02 - Sonnet equipo PaverOS Director Xavier Fontcuberta
--
--  ADR-042 V27 PATRON-1: Outbox transaccional offline (cajas air-gapped).
--  Base canonica: rrhh.payroll_disputes_outbox (V662).
--
--  Instancias creadas en V667 (3):
--    1. maintenance.maintenance_order_disputes_outbox
--       Disputas OF mantenimiento offline (simetria con V357 maintenance_order_disputes
--       que NO existe en BD — FK diferida BIGINT sin REFERENCES; documentado).
--    2. manufacturing.cnc_run_disputes_outbox
--       Disputas fase CNC mecanizado offline. Schema 'manufacturing' NO existe —
--       se crea idempotente AUTHORIZATION dbo. FK diferida BIGINT.
--    3. rrhh.pgo_evaluation_disputes_outbox
--       Disputas evaluacion PGO offline. Parent rrhh.pgo_evaluations EXISTE
--       con PK UNIQUEIDENTIFIER (no BIGINT) — divergencia documentada: la
--       columna evaluation_uuid actua como FK real al parent y la columna
--       hub_evaluation_id mantiene el slot BIGINT del patron para espejo Hub.
--
--  Especificacion canonica PATRON-1 (replicada de V662 lineas 254-309):
--    id BIGINT IDENTITY PK
--    <entity>_uuid UNIQUEIDENTIFIER UNIQUE (idempotencia exactly-once)
--    <entity>_id BIGINT NOT NULL (FK al recurso disputado en Hub)
--    disputed_by UNIQUEIDENTIFIER NOT NULL (box00_adn.staff.id conceptual)
--    dispute_reason NVARCHAR(2000) NOT NULL
--    disputed_at_caja_utc DATETIME2(7) NOT NULL
--    caja_id UNIQUEIDENTIFIER NOT NULL FK nexus.boxes(id)
--    cosign_signature VARBINARY(MAX) NOT NULL
--    sync_status NVARCHAR(20) CHECK IN (PENDING,SYNCED,REJECTED,CONFLICT_REVIEW)
--    synced_at_hub_utc DATETIME2(7) NULL
--    hub_<entity>_id BIGINT NULL
--    company_id UNIQUEIDENTIFIER NOT NULL
--    is_demo_data BIT NOT NULL DEFAULT dbo.fn_resolve_is_demo_from_session()
--    created_at_utc DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME()
--    Indices: (sync_status, disputed_at_caja_utc), (<entity>_id)
--    RLS policy con dbo.fn_rls_company_and_demo(company_id, is_demo_data)
--    MS_Description en tabla
--    INV asociada INV-<DOMINIO>-OUTBOX-DRAIN severity=high (patron V662 INV-RRHH-PAYROLL-OUTBOX-DRAIN)
--
--  Dependencias verificadas en BD (2026-06-02):
--    - nexus.boxes(id) UNIQUEIDENTIFIER: confirmado V592 line 33
--    - box00_adn.staff.id UNIQUEIDENTIFIER: conceptual (sin FK explicita)
--    - dbo.fn_resolve_is_demo_from_session(): confirmado (default V662)
--    - dbo.fn_rls_company_and_demo(): confirmado (RLS V662)
--    - dome_core.director_escalations: confirmado (V661)
--    - SCHEMA_ID('maintenance') = 10: existe
--    - SCHEMA_ID('rrhh') = 12: existe
--    - SCHEMA_ID('manufacturing') = NULL: NO existe → se crea en V667
--    - OBJECT_ID('maintenance.maintenance_order_disputes') = NULL: NO existe → FK diferida
--    - OBJECT_ID('manufacturing.cnc_runs') = NULL: NO existe → FK diferida
--    - OBJECT_ID('rrhh.pgo_evaluations') = 148195578: EXISTE (PK UNIQUEIDENTIFIER)
--
--  Para aplicar:
--    sqlcmd -S (local) -d PaverBD -E -i V667_outbox_instances_maintenance_cnc_pgo.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V667 Outbox PATRON-1 instancias Mantenimiento + CNC + PGO -------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'667')
BEGIN
    PRINT '   V667 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 0. Schema 'manufacturing' (idempotente). Sin AUTHORIZATION explicita el owner
--    sera el usuario actual; se fija a dbo para coherencia con resto de schemas.
-- =============================================================================
IF SCHEMA_ID(N'manufacturing') IS NULL
BEGIN
    EXEC(N'CREATE SCHEMA manufacturing AUTHORIZATION dbo;');
    PRINT '   [OK] Schema manufacturing creado (AUTHORIZATION dbo).';
END
ELSE
    PRINT '   [SKIP] Schema manufacturing ya existe.';
GO

-- =============================================================================
-- 1. maintenance.maintenance_order_disputes_outbox
--    Disputas OF mantenimiento generadas en caja sin Hub.
--    FK al parent maintenance.maintenance_order_disputes DIFERIDA (parent V357
--    no existe en BD actual; se documenta para futura migracion).
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'maintenance' AND t.name = 'maintenance_order_disputes_outbox'
)
BEGIN
    CREATE TABLE maintenance.maintenance_order_disputes_outbox (
        id                      BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_maintenance_order_disputes_outbox PRIMARY KEY CLUSTERED,
        dispute_uuid            UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_maintenance_order_disputes_outbox_uuid UNIQUE,
        maintenance_order_dispute_id BIGINT NOT NULL,            -- FK diferida (parent maintenance.maintenance_order_disputes no existe)
        disputed_by             UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        dispute_reason          NVARCHAR(2000) NOT NULL,
        disputed_at_caja_utc    DATETIME2(7) NOT NULL,
        caja_id                 UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_maintenance_order_disputes_outbox_box REFERENCES nexus.boxes(id),
        cosign_signature        VARBINARY(MAX) NOT NULL,
        sync_status             NVARCHAR(20) NOT NULL
            CONSTRAINT DF_maintenance_order_disputes_outbox_status DEFAULT (N'PENDING'),
        synced_at_hub_utc       DATETIME2(7) NULL,
        hub_maintenance_order_dispute_id BIGINT NULL,
        company_id              UNIQUEIDENTIFIER NOT NULL,
        is_demo_data            BIT NOT NULL
            CONSTRAINT DF_maintenance_order_disputes_outbox_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc          DATETIME2(7) NOT NULL
            CONSTRAINT DF_maintenance_order_disputes_outbox_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_maintenance_order_disputes_outbox_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_maintenance_order_disputes_outbox_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL AND hub_maintenance_order_dispute_id IS NOT NULL)
             OR sync_status <> N'SYNCED')
    );

    CREATE INDEX IX_maintenance_order_disputes_outbox_status_ts
        ON maintenance.maintenance_order_disputes_outbox (sync_status, disputed_at_caja_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_maintenance_order_disputes_outbox_entity
        ON maintenance.maintenance_order_disputes_outbox (maintenance_order_dispute_id)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] maintenance.maintenance_order_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] maintenance.maintenance_order_disputes_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('maintenance.maintenance_order_disputes_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V667 ADR-042 V27 PATRON-1: outbox para disputas de orden de mantenimiento generadas en caja air-gapped/offline. dispute_uuid UNIQUE garantiza idempotencia exactly-once. Drenado por dome_core.mesh_sync_worker tras heartbeat Hub recuperado. INV-MAINT-ORDER-DISPUTE-OUTBOX-DRAIN: ninguna fila PENDING > 72h sin escalado Director. FK al parent maintenance.maintenance_order_disputes diferida (tabla parent no existe aun en BD; documentado para futura migracion).',
        @level0type = N'SCHEMA', @level0name = N'maintenance',
        @level1type = N'TABLE',  @level1name = N'maintenance_order_disputes_outbox';
GO

-- RLS policy maintenance.maintenance_order_disputes_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('maintenance.maintenance_order_disputes_outbox')
   )
BEGIN
    DECLARE @sql_rls_modo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_maintenance_maintenance_order_disputes_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.maintenance_order_disputes_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.maintenance_order_disputes_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON maintenance.maintenance_order_disputes_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_modo;
    PRINT '   [OK] RLS policy rls_maintenance_maintenance_order_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS maintenance_order_disputes_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 2. manufacturing.cnc_run_disputes_outbox
--    Disputas fase CNC mecanizado generadas en caja sin Hub.
--    FK al parent manufacturing.cnc_runs DIFERIDA (parent no existe en BD;
--    schema manufacturing creado en seccion 0).
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'manufacturing' AND t.name = 'cnc_run_disputes_outbox'
)
BEGIN
    CREATE TABLE manufacturing.cnc_run_disputes_outbox (
        id                      BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_cnc_run_disputes_outbox PRIMARY KEY CLUSTERED,
        dispute_uuid            UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_cnc_run_disputes_outbox_uuid UNIQUE,
        cnc_run_id              BIGINT NOT NULL,                  -- FK diferida (parent manufacturing.cnc_runs no existe)
        disputed_by             UNIQUEIDENTIFIER NOT NULL,        -- box00_adn.staff.id (conceptual)
        dispute_reason          NVARCHAR(2000) NOT NULL,
        disputed_at_caja_utc    DATETIME2(7) NOT NULL,
        caja_id                 UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_cnc_run_disputes_outbox_box REFERENCES nexus.boxes(id),
        cosign_signature        VARBINARY(MAX) NOT NULL,
        sync_status             NVARCHAR(20) NOT NULL
            CONSTRAINT DF_cnc_run_disputes_outbox_status DEFAULT (N'PENDING'),
        synced_at_hub_utc       DATETIME2(7) NULL,
        hub_cnc_run_id          BIGINT NULL,
        company_id              UNIQUEIDENTIFIER NOT NULL,
        is_demo_data            BIT NOT NULL
            CONSTRAINT DF_cnc_run_disputes_outbox_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc          DATETIME2(7) NOT NULL
            CONSTRAINT DF_cnc_run_disputes_outbox_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_cnc_run_disputes_outbox_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_cnc_run_disputes_outbox_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL AND hub_cnc_run_id IS NOT NULL)
             OR sync_status <> N'SYNCED')
    );

    CREATE INDEX IX_cnc_run_disputes_outbox_status_ts
        ON manufacturing.cnc_run_disputes_outbox (sync_status, disputed_at_caja_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_cnc_run_disputes_outbox_entity
        ON manufacturing.cnc_run_disputes_outbox (cnc_run_id)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] manufacturing.cnc_run_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] manufacturing.cnc_run_disputes_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('manufacturing.cnc_run_disputes_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V667 ADR-042 V27 PATRON-1: outbox para disputas de ejecucion CNC (fase mecanizado) generadas en caja air-gapped/offline. dispute_uuid UNIQUE garantiza idempotencia exactly-once. Drenado por dome_core.mesh_sync_worker tras heartbeat Hub recuperado. INV-MANUF-CNC-RUN-DISPUTE-OUTBOX-DRAIN: ninguna fila PENDING > 72h sin escalado Director. FK al parent manufacturing.cnc_runs diferida (tabla parent no existe aun en BD; schema manufacturing creado en V667). Aplica a Caja Mecanizado del enjambre.',
        @level0type = N'SCHEMA', @level0name = N'manufacturing',
        @level1type = N'TABLE',  @level1name = N'cnc_run_disputes_outbox';
GO

-- RLS policy manufacturing.cnc_run_disputes_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('manufacturing.cnc_run_disputes_outbox')
   )
BEGIN
    DECLARE @sql_rls_crdo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_manufacturing_cnc_run_disputes_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON manufacturing.cnc_run_disputes_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON manufacturing.cnc_run_disputes_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON manufacturing.cnc_run_disputes_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_crdo;
    PRINT '   [OK] RLS policy rls_manufacturing_cnc_run_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS cnc_run_disputes_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 3. rrhh.pgo_evaluation_disputes_outbox
--    Disputas evaluacion PGO offline.
--    DIVERGENCIA documentada del patron canonico:
--      rrhh.pgo_evaluations.id es UNIQUEIDENTIFIER (no BIGINT). Por tanto:
--      - evaluation_uuid UNIQUEIDENTIFIER NOT NULL FK rrhh.pgo_evaluations(id)
--        (FK real, no diferida — parent existe)
--      - hub_evaluation_id BIGINT NULL se mantiene como slot del patron,
--        reservado para futuro espejo Hub con identidad numerica si aplica.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'rrhh' AND t.name = 'pgo_evaluation_disputes_outbox'
)
BEGIN
    CREATE TABLE rrhh.pgo_evaluation_disputes_outbox (
        id                      BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_pgo_evaluation_disputes_outbox PRIMARY KEY CLUSTERED,
        dispute_uuid            UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT UQ_pgo_evaluation_disputes_outbox_uuid UNIQUE,
        evaluation_uuid         UNIQUEIDENTIFIER NOT NULL          -- FK real (parent existe)
            CONSTRAINT FK_pgo_evaluation_disputes_outbox_eval REFERENCES rrhh.pgo_evaluations(id),
        disputed_by             UNIQUEIDENTIFIER NOT NULL,         -- box00_adn.staff.id (conceptual)
        dispute_reason          NVARCHAR(2000) NOT NULL,
        disputed_at_caja_utc    DATETIME2(7) NOT NULL,
        caja_id                 UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_pgo_evaluation_disputes_outbox_box REFERENCES nexus.boxes(id),
        cosign_signature        VARBINARY(MAX) NOT NULL,
        sync_status             NVARCHAR(20) NOT NULL
            CONSTRAINT DF_pgo_evaluation_disputes_outbox_status DEFAULT (N'PENDING'),
        synced_at_hub_utc       DATETIME2(7) NULL,
        hub_evaluation_id       BIGINT NULL,                       -- slot patron (Hub puede usar identidad numerica futura)
        company_id              UNIQUEIDENTIFIER NOT NULL,
        is_demo_data            BIT NOT NULL
            CONSTRAINT DF_pgo_evaluation_disputes_outbox_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at_utc          DATETIME2(7) NOT NULL
            CONSTRAINT DF_pgo_evaluation_disputes_outbox_created_at DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT CK_pgo_evaluation_disputes_outbox_status CHECK (sync_status IN
            (N'PENDING', N'SYNCED', N'REJECTED', N'CONFLICT_REVIEW')),
        CONSTRAINT CK_pgo_evaluation_disputes_outbox_synced_coherence CHECK
            ((sync_status = N'SYNCED' AND synced_at_hub_utc IS NOT NULL)
             OR sync_status <> N'SYNCED')
    );

    CREATE INDEX IX_pgo_evaluation_disputes_outbox_status_ts
        ON rrhh.pgo_evaluation_disputes_outbox (sync_status, disputed_at_caja_utc)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_pgo_evaluation_disputes_outbox_entity
        ON rrhh.pgo_evaluation_disputes_outbox (evaluation_uuid)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] rrhh.pgo_evaluation_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] rrhh.pgo_evaluation_disputes_outbox ya existe.';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('rrhh.pgo_evaluation_disputes_outbox')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V667 ADR-042 V27 PATRON-1: outbox para disputas de evaluacion PGO (Principio Generosidad Operativa) generadas en caja air-gapped/offline. dispute_uuid UNIQUE garantiza idempotencia exactly-once. evaluation_uuid es FK real a rrhh.pgo_evaluations(id) (parent existe, PK UNIQUEIDENTIFIER). Divergencia patron canonico: hub_evaluation_id BIGINT NULL se mantiene como slot reservado para futuro espejo Hub con identidad numerica. INV-RRHH-PGO-EVAL-DISPUTE-OUTBOX-DRAIN: ninguna fila PENDING > 72h sin escalado Director. Cumple GDPR Art.30 (cosign_signature obligatoria + RLS doble marca).',
        @level0type = N'SCHEMA', @level0name = N'rrhh',
        @level1type = N'TABLE',  @level1name = N'pgo_evaluation_disputes_outbox';
GO

-- RLS policy rrhh.pgo_evaluation_disputes_outbox
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('rrhh.pgo_evaluation_disputes_outbox')
   )
BEGIN
    DECLARE @sql_rls_pgo NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_rrhh_pgo_evaluation_disputes_outbox
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.pgo_evaluation_disputes_outbox,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.pgo_evaluation_disputes_outbox AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON rrhh.pgo_evaluation_disputes_outbox AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_pgo;
    PRINT '   [OK] RLS policy rls_rrhh_pgo_evaluation_disputes_outbox creada.';
END
ELSE
    PRINT '   [SKIP] RLS pgo_evaluation_disputes_outbox (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 4. Invariantes (business_invariants) - 3 INV severity=high
--    Patron heredado de V662 INV-RRHH-PAYROLL-OUTBOX-DRAIN.
-- =============================================================================

-- 4.1 INV-MAINT-ORDER-DISPUTE-OUTBOX-DRAIN
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MAINT-ORDER-DISPUTE-OUTBOX-DRAIN')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-MAINT-ORDER-DISPUTE-OUTBOX-DRAIN',
        @name = N'Disputas OF mantenimiento drenadas o escaladas en 72h',
        @description = N'Ninguna fila maintenance.maintenance_order_disputes_outbox con sync_status=PENDING puede permanecer > 72h sin escalado al Director (registro en dome_core.director_escalations con source_table apropiada).',
        @category = 'mantenimiento',
        @ers_section = N'ADR-042 V27 PATRON-1 outbox mantenimiento',
        @biblia_reference = N'BIBLIA_MANTENIMIENTO disputas + BIBLIA_NEXUS outbox',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM maintenance.maintenance_order_disputes_outbox o
            WHERE o.sync_status = N''PENDING''
              AND o.disputed_at_caja_utc < DATEADD(HOUR, -72, SYSUTCDATETIME())
              AND NOT EXISTS (
                  SELECT 1 FROM dome_core.director_escalations e
                  WHERE e.source_schema = N''maintenance''
                    AND e.source_table = N''maintenance_order_disputes_outbox''
                    AND e.source_row_uuid = o.dispute_uuid
              )',
        @violation_severity = 'high';
PRINT '   [OK] INV-MAINT-ORDER-DISPUTE-OUTBOX-DRAIN registrada (o ya existe).';
GO

-- 4.2 INV-MANUF-CNC-RUN-DISPUTE-OUTBOX-DRAIN
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MANUF-CNC-RUN-DISPUTE-OUTBOX-DRAIN')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-MANUF-CNC-RUN-DISPUTE-OUTBOX-DRAIN',
        @name = N'Disputas fase CNC drenadas o escaladas en 72h',
        @description = N'Ninguna fila manufacturing.cnc_run_disputes_outbox con sync_status=PENDING puede permanecer > 72h sin escalado al Director (registro en dome_core.director_escalations).',
        @category = 'production',                                  -- 'mecanizado' no esta en CK_business_invariants_category; production cubre CNC
        @ers_section = N'ADR-042 V27 PATRON-1 outbox CNC mecanizado',
        @biblia_reference = N'BIBLIA_MECANIZADOS disputas + BIBLIA_NEXUS outbox',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM manufacturing.cnc_run_disputes_outbox o
            WHERE o.sync_status = N''PENDING''
              AND o.disputed_at_caja_utc < DATEADD(HOUR, -72, SYSUTCDATETIME())
              AND NOT EXISTS (
                  SELECT 1 FROM dome_core.director_escalations e
                  WHERE e.source_schema = N''manufacturing''
                    AND e.source_table = N''cnc_run_disputes_outbox''
                    AND e.source_row_uuid = o.dispute_uuid
              )',
        @violation_severity = 'high';
PRINT '   [OK] INV-MANUF-CNC-RUN-DISPUTE-OUTBOX-DRAIN registrada (o ya existe).';
GO

-- 4.3 INV-RRHH-PGO-EVAL-DISPUTE-OUTBOX-DRAIN
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RRHH-PGO-EVAL-DISPUTE-OUTBOX-DRAIN')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-RRHH-PGO-EVAL-DISPUTE-OUTBOX-DRAIN',
        @name = N'Disputas evaluacion PGO drenadas o escaladas en 72h',
        @description = N'Ninguna fila rrhh.pgo_evaluation_disputes_outbox con sync_status=PENDING puede permanecer > 72h sin escalado al Director (registro en dome_core.director_escalations).',
        @category = 'rrhh',
        @ers_section = N'ADR-042 V27 PATRON-1 outbox PGO + GDPR Art.30',
        @biblia_reference = N'BIBLIA_RRHH evaluacion PGO + BIBLIA_NEXUS outbox',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM rrhh.pgo_evaluation_disputes_outbox o
            WHERE o.sync_status = N''PENDING''
              AND o.disputed_at_caja_utc < DATEADD(HOUR, -72, SYSUTCDATETIME())
              AND NOT EXISTS (
                  SELECT 1 FROM dome_core.director_escalations e
                  WHERE e.source_schema = N''rrhh''
                    AND e.source_table = N''pgo_evaluation_disputes_outbox''
                    AND e.source_row_uuid = o.dispute_uuid
              )',
        @violation_severity = 'high';
PRINT '   [OK] INV-RRHH-PGO-EVAL-DISPUTE-OUTBOX-DRAIN registrada (o ya existe).';
GO

-- =============================================================================
-- 5. dbo.migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '667')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('667', 'V667_outbox_instances_maintenance_cnc_pgo.sql', '__V667_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V667 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V667 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V667 DONE - 3 outbox instances (maintenance + CNC + PGO) + 3 INV ----';
GO
