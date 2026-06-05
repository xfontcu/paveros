-- V603 — Schema mesh.peer_topology + mesh.telemetry_inverse_buffer
-- Backing para Workers 25 (mesh_peer_discovery) + 26 (telemetry_inverse)
-- ADR-025 enjambre + ADR-036 mesh propagation
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name='mesh')
BEGIN EXEC('CREATE SCHEMA mesh'); END
GO

-- ── mesh.peer_topology ──────────────────────────────────────────────────────
-- Worker 25 mesh_peer_discovery escribe aquí cada 10min.
-- Cada peer = una caja física H3 + Hub.
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='peer_topology' AND schema_id=SCHEMA_ID('mesh'))
BEGIN
    CREATE TABLE mesh.peer_topology (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        peer_id             NVARCHAR(200) NOT NULL,  -- 'paver/caja-16-recambios' | 'hub'
        empresa             NVARCHAR(50) NULL,
        caja_num            INT NULL,
        caja_slug           NVARCHAR(100) NULL,
        tier                NVARCHAR(20) NULL
                            CHECK (tier IS NULL OR tier IN ('full','standard','minimal','hub')),
        vpn_peers_json      NVARCHAR(MAX) NULL,
        ports_inbound_json  NVARCHAR(MAX) NULL,
        manifest_path       NVARCHAR(500) NULL,
        last_reachable_at   DATETIME2 NULL,
        reachability_status NVARCHAR(20) NOT NULL DEFAULT 'unknown'
                            CHECK (reachability_status IN ('reachable','unreachable','quarantined','unknown')),
        latency_p95_ms      INT NULL,
        discovered_at       DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active           BIT NOT NULL DEFAULT 1,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session())
    );
    CREATE INDEX IX_peer_topology_active ON mesh.peer_topology(peer_id, is_active);
    CREATE INDEX IX_peer_topology_reach ON mesh.peer_topology(reachability_status) WHERE is_active=1;
    PRINT 'V603 — mesh.peer_topology creada.';
END
GO

-- ── mesh.telemetry_inverse_buffer ───────────────────────────────────────────
-- Worker 26 telemetry_inverse escribe aquí cada 5min.
-- Hub agregador (futuro Worker 27) consume buffer + push Grafana.
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='telemetry_inverse_buffer' AND schema_id=SCHEMA_ID('mesh'))
BEGIN
    CREATE TABLE mesh.telemetry_inverse_buffer (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        caja_id             NVARCHAR(200) NOT NULL,
        batch_timestamp     DATETIME2 NOT NULL,
        payload_json        NVARCHAR(MAX) NOT NULL,
        payload_size_bytes  AS DATALENGTH(payload_json),
        pushed_to_hub       BIT NOT NULL DEFAULT 0,
        pushed_at           DATETIME2 NULL,
        push_attempts       INT NOT NULL DEFAULT 0,
        last_error          NVARCHAR(1000) NULL,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active           BIT NOT NULL DEFAULT 1
    );
    CREATE INDEX IX_telemetry_pending ON mesh.telemetry_inverse_buffer(pushed_to_hub, created_at) WHERE is_active=1;
    CREATE INDEX IX_telemetry_caja ON mesh.telemetry_inverse_buffer(caja_id, batch_timestamp);
    PRINT 'V603 — mesh.telemetry_inverse_buffer creada.';
END
GO

-- ── Invariantes ──────────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MESH-TOPOLOGY-SCHEMA')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-MESH-TOPOLOGY-SCHEMA',
        'mesh.peer_topology schema operativo (ADR-036)',
        N'Worker 25 mesh_peer_discovery escribe topología enjambre. Si tabla missing → invisible peers.',
        'mesh', 'BD', N'V603 ADR-036',
        N'Tabla debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''mesh.peer_topology'') IS NULL THEN 1 ELSE 0 END AS violations',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-TELEMETRY-BUFFER-SCHEMA')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-TELEMETRY-BUFFER-SCHEMA',
        'mesh.telemetry_inverse_buffer schema operativo (ADR-025)',
        N'Worker 26 telemetry_inverse buffer canal inverso. Sin tabla telemetría perdida.',
        'mesh', 'BD', N'V603 ADR-025',
        N'Tabla debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''mesh.telemetry_inverse_buffer'') IS NULL THEN 1 ELSE 0 END AS violations',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-MESH-PEERS-ALL-REACHABLE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-MESH-PEERS-ALL-REACHABLE',
        'Mesh peers todos alcanzables (excepto quarantined)',
        N'Peer unreachable >24h indica caja down físicamente. SLA ADR-036 <60s.',
        'mesh', 'BD', N'ADR-036',
        N'0 unreachable peers en últimas 24h.',
        N'SELECT COUNT(*) AS violations FROM mesh.peer_topology '
        + N'WHERE is_active = 1 AND reachability_status = ''unreachable'' '
        + N'  AND (last_reachable_at IS NULL OR last_reachable_at < DATEADD(HOUR, -24, GETDATE()))',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-TELEMETRY-BUFFER-NOT-STALE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-TELEMETRY-BUFFER-NOT-STALE',
        'mesh.telemetry_inverse_buffer no acumula >1000 batches sin pushed_to_hub',
        N'Hub agregador (Worker 27 futuro) debe consumir. Si >1000 stalled → Hub down.',
        'mesh', 'BD', N'ADR-025 + ADR-027',
        N'Pending push <1000 rows.',
        N'SELECT CASE WHEN COUNT(*) > 1000 THEN COUNT(*) - 1000 ELSE 0 END AS violations '
        + N'FROM mesh.telemetry_inverse_buffer WHERE pushed_to_hub = 0 AND is_active = 1',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='603')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('603', 'V603_mesh_topology_telemetry_schema.sql', '__V603_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V603 — mesh.peer_topology + telemetry_inverse_buffer + 4 invariantes aplicado.';
GO
