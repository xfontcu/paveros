-- =============================================================================
--  V661 - Mesh Outbox Dependencies (prerequisitos V662)
--  2026-06-02 - Director / Sonnet equipo PaverOS
--
--  Anade 3 dependencias aditivas requeridas por las invariantes V662:
--
--    1. nexus.boxes.last_hub_heartbeat_utc DATETIME2(7) NULL
--         -> usada por INV-MESH-OFFLINE-DRAIN para detectar Hub recuperado.
--
--    2. nexus.box_domains (tabla N:N caja <-> dominio funcional)
--         -> usada por INV-MEC-CALIB-CERT-REPLICATED y futuras INV por dominio.
--
--    3. dome_core.director_escalations (registro escalado al Director)
--         -> usada por INV-RRHH-PAYROLL-OUTBOX-DRAIN para excluir filas
--            con escalado activo del veredicto de violacion.
--
--  Cumple norma BD Perfecta:
--    - Idempotente (NOT EXISTS / IF NOT EXISTS)
--    - Doble marca ADR-005 (company_id + is_demo_data) en todas las tablas
--    - DEFAULT dbo.fn_resolve_is_demo_from_session() para is_demo_data
--    - RLS policies con fn_rls_company_and_demo
--    - MS_Description en tablas y columnas
--    - Indices supporting FK + criterios de query frecuentes
--    - Sin parches, sin cross-schema FK (paralelo a V659/V660)
--    - migration_history entry V661 con checksum auto
--
--  Para aplicar (antes de V662):
--    sqlcmd -S (local) -d PaverBD -E -i V661_mesh_dependencies_for_outbox.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V661 Mesh Outbox Dependencies -----------------------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'661')
BEGIN
    PRINT '   V661 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. nexus.boxes.last_hub_heartbeat_utc DATETIME2(7) NULL
--    Verificada existencia previa para idempotencia. Usada por
--    INV-MESH-OFFLINE-DRAIN (V662) que detecta cajas con Hub recuperado.
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('nexus.boxes')
      AND name = 'last_hub_heartbeat_utc'
)
BEGIN
    ALTER TABLE nexus.boxes ADD last_hub_heartbeat_utc DATETIME2(7) NULL;
    PRINT '   [OK] nexus.boxes.last_hub_heartbeat_utc anadida.';
END
ELSE
    PRINT '   [SKIP] nexus.boxes.last_hub_heartbeat_utc ya existe.';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('nexus.boxes')
      AND minor_id = (SELECT column_id FROM sys.columns
                      WHERE object_id = OBJECT_ID('nexus.boxes')
                        AND name = 'last_hub_heartbeat_utc')
      AND name = 'MS_Description'
)
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V661 ADR-042: ultimo heartbeat recibido del Hub (NULL si nunca conectada). NULL o > 5min => caja considerada offline; tras recuperar, el mesh_sync_worker drena dome_core.mesh_offline_queue (INV-MESH-OFFLINE-DRAIN).',
        @level0type = N'SCHEMA', @level0name = N'nexus',
        @level1type = N'TABLE',  @level1name = N'boxes',
        @level2type = N'COLUMN', @level2name = N'last_hub_heartbeat_utc';
GO

-- Indice de soporte a INV-MESH-OFFLINE-DRAIN
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('nexus.boxes')
      AND name = 'IX_nexus_boxes_last_hub_heartbeat_utc'
)
BEGIN
    CREATE INDEX IX_nexus_boxes_last_hub_heartbeat_utc
        ON nexus.boxes (last_hub_heartbeat_utc)
        INCLUDE (is_active, company_id)
        WITH (DATA_COMPRESSION = PAGE);
    PRINT '   [OK] IX_nexus_boxes_last_hub_heartbeat_utc creado.';
END
ELSE
    PRINT '   [SKIP] IX_nexus_boxes_last_hub_heartbeat_utc ya existe.';
GO

-- =============================================================================
-- 2. nexus.box_domains (N:N caja <-> dominio funcional)
--    Cada caja puede servir uno o varios dominios (MECANIZADO, RRHH, etc.).
--    Lista cerrada de 15 dominios = 14 cajas constitucionales + HUB.
--    Usada por INV-MEC-CALIB-CERT-REPLICATED (caja con dominio MECANIZADO
--    requiere cert calibracion vigente).
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'nexus' AND t.name = 'box_domains'
)
BEGIN
    CREATE TABLE nexus.box_domains (
        id              BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_box_domains PRIMARY KEY CLUSTERED,
        box_id          UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_box_domains_box REFERENCES nexus.boxes(id),
        domain          NVARCHAR(40) NOT NULL,
        is_active       BIT NOT NULL
            CONSTRAINT DF_box_domains_is_active DEFAULT (1),
        company_id      UNIQUEIDENTIFIER NOT NULL,
        is_demo_data    BIT NOT NULL
            CONSTRAINT DF_box_domains_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at      DATETIME2(7) NOT NULL
            CONSTRAINT DF_box_domains_created_at DEFAULT (SYSUTCDATETIME()),
        created_by      NVARCHAR(128) NOT NULL
            CONSTRAINT DF_box_domains_created_by DEFAULT (SUSER_SNAME()),
        modified_at     DATETIME2(7) NOT NULL
            CONSTRAINT DF_box_domains_modified_at DEFAULT (SYSUTCDATETIME()),
        modified_by     NVARCHAR(128) NOT NULL
            CONSTRAINT DF_box_domains_modified_by DEFAULT (SUSER_SNAME()),
        CONSTRAINT UQ_box_domains_box_domain UNIQUE (box_id, domain),
        CONSTRAINT CK_box_domains_domain CHECK (domain IN
            (N'MECANIZADO', N'MANTENIMIENTO', N'CALIDAD', N'PRODUCCION',
             N'INGENIERIA', N'ADMINISTRACION', N'RECAMBIOS', N'RRHH',
             N'COMERCIAL', N'COMPRAS', N'LOGISTICA', N'COMPLIANCE',
             N'IT', N'RDI', N'HUB'))
    );

    CREATE INDEX IX_box_domains_domain
        ON nexus.box_domains (domain, is_active)
        INCLUDE (box_id, company_id)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_box_domains_box
        ON nexus.box_domains (box_id)
        INCLUDE (domain, is_active)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_box_domains_company
        ON nexus.box_domains (company_id, is_demo_data)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] nexus.box_domains creada con 3 indices.';
END
ELSE
    PRINT '   [SKIP] nexus.box_domains ya existe.';
GO

-- MS_Description tabla box_domains
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('nexus.box_domains')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V661 ADR-042: N:N caja <-> dominio funcional. Cada caja del enjambre sirve uno o varios dominios constitucionales (MECANIZADO, RRHH, HUB, ...). Lista cerrada de 15 dominios (CK_box_domains_domain). UNIQUE (box_id, domain) impide duplicados. Usada por INV-MEC-CALIB-CERT-REPLICATED y futuras invariantes por dominio.',
        @level0type = N'SCHEMA', @level0name = N'nexus',
        @level1type = N'TABLE',  @level1name = N'box_domains';
GO

-- MS_Description columnas box_domains
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('nexus.box_domains')
                 AND minor_id = (SELECT column_id FROM sys.columns
                                 WHERE object_id = OBJECT_ID('nexus.box_domains')
                                   AND name = 'domain')
                 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Dominio funcional servido por la caja. Lista cerrada de 15 valores constitucionales.',
        @level0type = N'SCHEMA', @level0name = N'nexus',
        @level1type = N'TABLE',  @level1name = N'box_domains',
        @level2type = N'COLUMN', @level2name = N'domain';
GO

-- RLS policy box_domains
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('nexus.box_domains')
   )
BEGIN
    DECLARE @sql_rls_bd NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY nexus.rls_box_domains
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON nexus.box_domains,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON nexus.box_domains AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON nexus.box_domains AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_bd;
    PRINT '   [OK] RLS policy nexus.rls_box_domains creada.';
END
ELSE
    PRINT '   [SKIP] RLS box_domains (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 3. dome_core.director_escalations (escalado Director)
--    Registro de incidencias que requieren atencion explicita del Director.
--    No es una rule (eso ya existe en dome_core.escalation_rules); aqui se
--    persiste la INSTANCIA del evento escalado.
--    Usada por INV-RRHH-PAYROLL-OUTBOX-DRAIN para excluir filas que ya tienen
--    escalado activo del veredicto de violacion (>72h sin attention).
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'dome_core' AND t.name = 'director_escalations'
)
BEGIN
    CREATE TABLE dome_core.director_escalations (
        id                          BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_director_escalations PRIMARY KEY CLUSTERED,
        escalation_uuid             UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_director_escalations_uuid DEFAULT (NEWID())
            CONSTRAINT UQ_director_escalations_uuid UNIQUE,
        source_schema               NVARCHAR(64)  NOT NULL,
        source_table                NVARCHAR(128) NOT NULL,
        source_row_uuid             UNIQUEIDENTIFIER NOT NULL,
        escalated_at_utc            DATETIME2(7) NOT NULL
            CONSTRAINT DF_director_escalations_escalated_at DEFAULT (SYSUTCDATETIME()),
        reason_code                 NVARCHAR(40) NOT NULL,
        severity                    NVARCHAR(20) NOT NULL,
        acknowledged_at_utc         DATETIME2(7) NULL,
        acknowledged_by_staff_id    UNIQUEIDENTIFIER NULL,
        resolution_notes            NVARCHAR(MAX) NULL,
        resolved_at_utc             DATETIME2(7) NULL,
        company_id                  UNIQUEIDENTIFIER NOT NULL,
        is_demo_data                BIT NOT NULL
            CONSTRAINT DF_director_escalations_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at                  DATETIME2(7) NOT NULL
            CONSTRAINT DF_director_escalations_created_at DEFAULT (SYSUTCDATETIME()),
        created_by                  NVARCHAR(128) NOT NULL
            CONSTRAINT DF_director_escalations_created_by DEFAULT (SUSER_SNAME()),
        modified_at                 DATETIME2(7) NOT NULL
            CONSTRAINT DF_director_escalations_modified_at DEFAULT (SYSUTCDATETIME()),
        modified_by                 NVARCHAR(128) NOT NULL
            CONSTRAINT DF_director_escalations_modified_by DEFAULT (SUSER_SNAME()),
        CONSTRAINT CK_director_escalations_severity CHECK (severity IN
            (N'LOW', N'MEDIUM', N'HIGH', N'CRITICAL')),
        CONSTRAINT CK_director_escalations_resolve_coherence CHECK
            ((resolved_at_utc IS NULL)
             OR (resolved_at_utc IS NOT NULL AND acknowledged_at_utc IS NOT NULL
                 AND resolved_at_utc >= acknowledged_at_utc)),
        CONSTRAINT CK_director_escalations_ack_window CHECK
            (acknowledged_at_utc IS NULL OR acknowledged_at_utc >= escalated_at_utc)
    );

    CREATE INDEX IX_director_escalations_severity_ts
        ON dome_core.director_escalations (severity, escalated_at_utc DESC)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_director_escalations_source
        ON dome_core.director_escalations (source_schema, source_table, source_row_uuid)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_director_escalations_pending
        ON dome_core.director_escalations (escalated_at_utc DESC)
        INCLUDE (severity, reason_code, source_schema, source_table)
        WHERE resolved_at_utc IS NULL
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_director_escalations_company
        ON dome_core.director_escalations (company_id, is_demo_data)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] dome_core.director_escalations creada con 4 indices.';
END
ELSE
    PRINT '   [SKIP] dome_core.director_escalations ya existe.';
GO

-- MS_Description tabla director_escalations
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('dome_core.director_escalations')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V661 ADR-042 + ADR-008 BD Perfecta: registro de INSTANCIAS de escalado al Director (NO confundir con dome_core.escalation_rules que define reglas). Cada fila apunta a una fila origen (source_schema/source_table/source_row_uuid) que ha disparado el escalado. INV-RRHH-PAYROLL-OUTBOX-DRAIN usa esta tabla para excluir disputas ya escaladas del veredicto de violacion. Filtered index IX_director_escalations_pending (WHERE resolved_at_utc IS NULL) acelera dashboard pendientes.',
        @level0type = N'SCHEMA', @level0name = N'dome_core',
        @level1type = N'TABLE',  @level1name = N'director_escalations';
GO

-- MS_Description columnas relevantes
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('dome_core.director_escalations')
                 AND minor_id = (SELECT column_id FROM sys.columns
                                 WHERE object_id = OBJECT_ID('dome_core.director_escalations')
                                   AND name = 'source_row_uuid')
                 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'UUID logico de la fila origen escalada (p.ej. rrhh.payroll_disputes_outbox.dispute_uuid). NO FK fisica para evitar coupling cross-schema; integridad referencial verificada por triggers o workers.',
        @level0type = N'SCHEMA', @level0name = N'dome_core',
        @level1type = N'TABLE',  @level1name = N'director_escalations',
        @level2type = N'COLUMN', @level2name = N'source_row_uuid';
GO

IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('dome_core.director_escalations')
                 AND minor_id = (SELECT column_id FROM sys.columns
                                 WHERE object_id = OBJECT_ID('dome_core.director_escalations')
                                   AND name = 'severity')
                 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Severidad del escalado: LOW, MEDIUM, HIGH, CRITICAL. CRITICAL exige notificacion Director sincrona via Cupula.',
        @level0type = N'SCHEMA', @level0name = N'dome_core',
        @level1type = N'TABLE',  @level1name = N'director_escalations',
        @level2type = N'COLUMN', @level2name = N'severity';
GO

-- RLS policy director_escalations
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('dome_core.director_escalations')
   )
BEGIN
    DECLARE @sql_rls_de NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY dome_core.rls_director_escalations
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.director_escalations,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.director_escalations AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON dome_core.director_escalations AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls_de;
    PRINT '   [OK] RLS policy dome_core.rls_director_escalations creada.';
END
ELSE
    PRINT '   [SKIP] RLS director_escalations (fn ausente o policy ya existe).';
GO

-- =============================================================================
-- 4. dbo.migration_history entry V661
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '661')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('661', 'V661_mesh_dependencies_for_outbox.sql', '__V661_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V661 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V661 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V661 DONE - Mesh Outbox Dependencies (col + box_domains + director_escalations)';
GO
