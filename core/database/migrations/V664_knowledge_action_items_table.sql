-- =============================================================================
--  V664 - knowledge.action_items (bug pre-migracion: 11 workers la usan, no existe)
--
--  Contexto: workers bcp_health_monitor, calibration_scheduler, cosign_rotation_monitor,
--  drill_scheduler, epi_expiry_notifier, hash_chain_watchdog, hub_telemetry_aggregator,
--  ioc_propagator, mesh_peer_discovery, pcf_carbon_batch, reminder_worker
--  intentan INSERT/SELECT sobre knowledge.action_items pero la tabla nunca se creo.
--
--  V604 ya intento crear indice en esta tabla (sin crear la tabla primero), comentado.
--  V643 ya documento como "Eliminada subquery a knowledge.action_items (tabla inexistente)".
--
--  Schema esperado extraido de los 11 workers (patron unificado):
--    - id UNIQUEIDENTIFIER PK DEFAULT NEWID()
--    - title NVARCHAR(500) NOT NULL
--    - priority NVARCHAR(10) CHECK IN ('P0','P1','P2','P3','P4')
--    - status NVARCHAR(20) CHECK IN ('open','in_progress','resolved','closed','dismissed')
--    - source_table NVARCHAR(128) NOT NULL
--    - source_id NVARCHAR(64) NOT NULL  (varia: UUID o codigo libre)
--    - assigned_to_staff_id UNIQUEIDENTIFIER NULL
--    - metadata_json NVARCHAR(MAX) NULL (JSON validado)
--    - created_at DATETIME2(7) NOT NULL DEFAULT GETDATE() (workers usan GETDATE)
--    - created_by NVARCHAR(128) NOT NULL (nombre worker)
--    - modified_at, modified_by (audit pattern ADR-008)
--    - is_active BIT NOT NULL DEFAULT 1
--    - company_id UNIQUEIDENTIFIER NOT NULL (ADR-005 RLS)
--    - is_demo_data BIT NOT NULL DEFAULT (UDF) (ADR-005)
--
--  Indices:
--    - (source_table, status) [Performance V604 originalmente]
--    - (source_id, source_table) [Lookup individual]
--    - (status, priority, created_at) [Dashboard pendientes]
--    - (assigned_to_staff_id, status) [Mis acciones]
--
--  RLS: fn_rls_company_and_demo (ADR-005)
--
--  Para aplicar:
--    sqlcmd -S '(local)' -d PaverBD -E -i V664_knowledge_action_items_table.sql
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V664 knowledge.action_items (fix bug pre-migracion) -----------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'664')
BEGIN
    PRINT '   V664 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- Verificar schema knowledge existe
IF SCHEMA_ID('knowledge') IS NULL
BEGIN
    RAISERROR('Schema knowledge no existe. Bug grave de pre-existencia.', 16, 1);
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. knowledge.action_items
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE s.name = 'knowledge' AND t.name = 'action_items'
)
BEGIN
    CREATE TABLE knowledge.action_items (
        id                   UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT PK_knowledge_action_items PRIMARY KEY CLUSTERED
            CONSTRAINT DF_kai_id DEFAULT (NEWID()),
        title                NVARCHAR(500) NOT NULL,
        priority             NVARCHAR(10)  NOT NULL,
        status               NVARCHAR(20)  NOT NULL
            CONSTRAINT DF_kai_status DEFAULT (N'open'),
        source_table         NVARCHAR(128) NOT NULL,
        source_id            NVARCHAR(64)  NOT NULL,
        assigned_to_staff_id UNIQUEIDENTIFIER NULL,
        metadata_json        NVARCHAR(MAX) NULL,
        is_active            BIT NOT NULL
            CONSTRAINT DF_kai_is_active DEFAULT (1),
        company_id           UNIQUEIDENTIFIER NOT NULL,
        is_demo_data         BIT NOT NULL
            CONSTRAINT DF_kai_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()),
        created_at           DATETIME2(7) NOT NULL
            CONSTRAINT DF_kai_created_at DEFAULT (SYSUTCDATETIME()),
        created_by           NVARCHAR(128) NOT NULL,
        modified_at          DATETIME2(7) NOT NULL
            CONSTRAINT DF_kai_modified_at DEFAULT (SYSUTCDATETIME()),
        modified_by          NVARCHAR(128) NULL,
        CONSTRAINT CK_kai_priority CHECK (priority IN
            (N'P0', N'P1', N'P2', N'P3', N'P4')),
        CONSTRAINT CK_kai_status CHECK (status IN
            (N'open', N'in_progress', N'resolved', N'closed', N'dismissed')),
        CONSTRAINT CK_kai_metadata_isjson CHECK
            (metadata_json IS NULL OR ISJSON(metadata_json) = 1),
        CONSTRAINT CK_kai_resolved_status CHECK
            ((status IN (N'resolved', N'closed', N'dismissed') OR status IN (N'open', N'in_progress')))
    );

    -- Indices performance
    CREATE INDEX IX_kai_source_status
        ON knowledge.action_items (source_table, status)
        INCLUDE (priority, source_id)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_kai_source_lookup
        ON knowledge.action_items (source_id, source_table)
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_kai_dashboard
        ON knowledge.action_items (status, priority, created_at DESC)
        INCLUDE (title, assigned_to_staff_id)
        WHERE status IN (N'open', N'in_progress')
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_kai_assigned
        ON knowledge.action_items (assigned_to_staff_id, status)
        WHERE assigned_to_staff_id IS NOT NULL
        WITH (DATA_COMPRESSION = PAGE);

    CREATE INDEX IX_kai_company
        ON knowledge.action_items (company_id, status)
        WITH (DATA_COMPRESSION = PAGE);

    PRINT '   [OK] knowledge.action_items creada con 5 indices performance';
END
ELSE
    PRINT '   [SKIP] knowledge.action_items ya existe';
GO

-- MS_Description tabla + columnas clave
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
               WHERE major_id = OBJECT_ID('knowledge.action_items')
                 AND minor_id = 0 AND name = 'MS_Description')
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'V664 fix bug pre-migracion: 11 workers (bcp_health_monitor, calibration_scheduler, cosign_rotation_monitor, drill_scheduler, epi_expiry_notifier, hash_chain_watchdog, hub_telemetry_aggregator, ioc_propagator, mesh_peer_discovery, pcf_carbon_batch, reminder_worker) crean items de accion seguimiento aqui. source_table+source_id apuntan a entidad origen. metadata_json contiene contexto especifico (e.g. bcp_risk_level, drill_severity, cert_expiry_days). RLS por company_id heredada ADR-005.',
        @level0type = N'SCHEMA', @level0name = N'knowledge',
        @level1type = N'TABLE',  @level1name = N'action_items';
GO

-- RLS policy
IF OBJECT_ID('dbo.fn_rls_company_and_demo', 'IF') IS NOT NULL
   AND NOT EXISTS (
       SELECT 1 FROM sys.security_predicates sp
       WHERE sp.target_object_id = OBJECT_ID('knowledge.action_items')
   )
BEGIN
    DECLARE @sql_rls NVARCHAR(MAX) = N'
        CREATE SECURITY POLICY rls_knowledge_action_items
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON knowledge.action_items,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON knowledge.action_items AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data)
            ON knowledge.action_items AFTER UPDATE
        WITH (STATE = ON);';
    EXEC sp_executesql @sql_rls;
    PRINT '   [OK] RLS policy rls_knowledge_action_items creada';
END
GO

-- =============================================================================
-- 2. INV nueva: workers NO deben tener action_items orfanos (>7d open)
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-KAI-NO-STALE-OPEN')
    EXEC dbo.sp_upsert_invariant
        @code = 'INV-KAI-NO-STALE-OPEN',
        @name = N'knowledge.action_items sin orfanos abiertos > 30 dias',
        @description = N'Ningun action_item en estado open puede tener > 30 dias sin actividad (created_at + sin modified_at posterior). Indicador de bloqueos operativos.',
        @category = 'operations',
        @ers_section = N'ADR-008 BD Perfecta + workers monitoring',
        @biblia_reference = N'BIBLIA_OPERACIONES seguimiento',
        @enforcement_mechanism = N'check_query',
        @verification_query = N'
            SELECT COUNT_BIG(*) AS violations
            FROM knowledge.action_items
            WHERE status = N''open''
              AND created_at < DATEADD(DAY, -30, SYSUTCDATETIME())
              AND modified_at < DATEADD(DAY, -30, SYSUTCDATETIME())',
        @violation_severity = 'medium';
PRINT '   [OK] INV-KAI-NO-STALE-OPEN registrada';
GO

-- =============================================================================
-- 3. migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '664')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('664', 'V664_knowledge_action_items_table.sql', '__V664_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V664 insertada';
END
GO

SET NOEXEC OFF;
GO

PRINT '-- V664 DONE - knowledge.action_items + 5 indices + RLS + INV-KAI-NO-STALE-OPEN';
PRINT '   Workers fix: bcp_health_monitor, calibration_scheduler, cosign_rotation_monitor,';
PRINT '                drill_scheduler, epi_expiry_notifier, hash_chain_watchdog,';
PRINT '                hub_telemetry_aggregator, ioc_propagator, mesh_peer_discovery,';
PRINT '                pcf_carbon_batch, reminder_worker';
GO
