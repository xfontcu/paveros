-- V602 — Schema security.cryptographic_keys + compliance.dr_drills
-- Backing para Workers 23 (cosign_rotation) + 24 (drill_scheduler)
-- ADR-031 cert distribution + ADR-027 RTO/RPO BCP + ISO 22301 §8.5
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- ── security.cryptographic_keys ─────────────────────────────────────────────
-- Registry custodian de claves cosign + TDE + backup encryption
-- Worker 23 cosign_rotation_monitor consume esta tabla

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name='security')
BEGIN EXEC('CREATE SCHEMA security'); END
GO

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='cryptographic_keys' AND schema_id=SCHEMA_ID('security'))
BEGIN
    CREATE TABLE security.cryptographic_keys (
        key_id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        key_name            NVARCHAR(200) NOT NULL,
        key_type            NVARCHAR(50) NOT NULL
                            CHECK (key_type IN (
                                'TDE_MASTER',        -- master key SQL Server
                                'TDE_DATABASE_CERT', -- per database TDE cert
                                'COSIGN_SIGNING',    -- cosign sign/verify
                                'BACKUP_ENCRYPTION', -- backup AES-256
                                'WEBAUTHN_ATTESTATION', -- FIDO2 attestation
                                'GPG_TELEMETRY',     -- GPG sign telemetría inversa
                                'TLS_SERVER',        -- TLS server cert
                                'JWT_SIGNING',       -- JWT auth signing
                                'MESH_PEER_AUTH'     -- mesh peer authentication
                            )),
        purpose             NVARCHAR(500) NOT NULL,
        custodian_name      NVARCHAR(200) NULL,  -- "Director Xavier" | "Iron Mountain"
        cosign_fingerprint  NVARCHAR(200) NULL,  -- SHA-256 fingerprint
        thumbprint          NVARCHAR(64) NULL,
        issued_at           DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        expiry_date         DATETIME2 NOT NULL,
        algorithm           NVARCHAR(50) NOT NULL DEFAULT 'AES-256',
        rotation_interval_days INT NOT NULL DEFAULT 365,  -- 12 meses default
        last_rotated_at     DATETIME2 NULL,
        rotation_notes      NVARCHAR(MAX) NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        notes               NVARCHAR(MAX) NULL,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by          NVARCHAR(256) NULL,
        modified_at         DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by         NVARCHAR(256) NULL,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session())
    );
    CREATE INDEX IX_crypto_keys_expiry ON security.cryptographic_keys(expiry_date) WHERE is_active=1;
    CREATE INDEX IX_crypto_keys_type ON security.cryptographic_keys(key_type) WHERE is_active=1;
    PRINT 'V602 — security.cryptographic_keys creada.';
END
GO

-- ── compliance.dr_drills ────────────────────────────────────────────────────
-- Registry DR drill ejecutados (ISO 22301 §8.5 BCP testing)
-- Worker 24 drill_scheduler consume esta tabla

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='dr_drills' AND schema_id=SCHEMA_ID('compliance'))
BEGIN
    CREATE TABLE compliance.dr_drills (
        drill_id            UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        drill_type          NVARCHAR(50) NOT NULL
                            CHECK (drill_type IN (
                                'DB_BACKUP_RESTORE',     -- Restore backup encrypted + verify
                                'HUB_FAILOVER',          -- Hub HA activa-pasiva
                                'CAJA_FAILOVER_GEMELA',  -- ADR-029 matriz réplica
                                'NETWORK_MESH_SPLIT',    -- split-brain ADR-036
                                'IOC_PROPAGATION',       -- IoC mesh test
                                'GDPR_SUBJECT_RIGHTS',   -- derechos GDPR Art. 15-22
                                'CYBER_TABLETOP',        -- ejercicio mesa ciberseguridad
                                'BCP_FORMULARIOS_PAPEL'  -- ADR-027 backup ops
                            )),
        scope_description   NVARCHAR(MAX) NOT NULL,
        scheduled_at        DATETIME2 NOT NULL,
        executed_at         DATETIME2 NULL,
        executed_by_staff_id UNIQUEIDENTIFIER NULL,
        director_present    BIT NOT NULL DEFAULT 0,
        director_signature  NVARCHAR(MAX) NULL,
        success             BIT NULL,                    -- NULL hasta ejecutar
        -- RTO/RPO medidos
        rto_minutes_actual  INT NULL,
        rto_minutes_target  INT NOT NULL DEFAULT 60,
        rpo_minutes_actual  INT NULL,
        rpo_minutes_target  INT NOT NULL DEFAULT 0,
        verdict             NVARCHAR(20) NULL
                            CHECK (verdict IN (
                                NULL, 'PASS', 'PASS_WITH_OBS', 'FAIL', 'PARTIAL'
                            )),
        observations        NVARCHAR(MAX) NULL,
        lessons_learned     NVARCHAR(MAX) NULL,
        evidence_path       NVARCHAR(500) NULL,  -- ZIP firmado SHA-256 evidence pack
        evidence_sha256     NVARCHAR(64) NULL,
        next_drill_due      DATETIME2 NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        notes               NVARCHAR(MAX) NULL,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by          NVARCHAR(256) NULL,
        modified_at         DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by         NVARCHAR(256) NULL,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session())
    );
    CREATE INDEX IX_dr_drills_type_executed ON compliance.dr_drills(drill_type, executed_at) WHERE is_active=1 AND success=1;
    CREATE INDEX IX_dr_drills_next_due ON compliance.dr_drills(next_drill_due) WHERE is_active=1;
    PRINT 'V602 — compliance.dr_drills creada.';
END
GO

-- ── Invariantes BD ──────────────────────────────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-CRYPTO-KEYS-SCHEMA')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-CRYPTO-KEYS-SCHEMA',
        'security.cryptographic_keys schema operativo (ADR-031)',
        N'Worker 23 cosign_rotation_monitor depende. Si DROP → certs no rotados → expiración silenciosa.',
        'security', 'BD', N'V602 ADR-031',
        N'Tabla debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''security.cryptographic_keys'') IS NULL THEN 1 ELSE 0 END AS violations',
        'CRITICAL', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-DR-DRILLS-SCHEMA')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-DR-DRILLS-SCHEMA',
        'compliance.dr_drills schema operativo (ISO 22301 §8.5)',
        N'Worker 24 drill_scheduler depende. Si DROP → BCP gap detectable.',
        'compliance', 'BD', N'V602 ADR-027 ISO 22301',
        N'Tabla debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''compliance.dr_drills'') IS NULL THEN 1 ELSE 0 END AS violations',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-CERT-NOT-EXPIRED-30D')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-CERT-NOT-EXPIRED-30D',
        'security.cryptographic_keys ningún cert activo vencido + alert <30d',
        N'Certs activos con expiry_date <= 30d sin rotación = action_item open requerido.',
        'security', 'BD', N'ADR-031 + ISO 27001 A.10.1',
        N'0 violations (todos certs activos vigentes o action_item en progreso).',
        N'SELECT COUNT(*) AS violations FROM security.cryptographic_keys '
        + N'WHERE is_active = 1 AND DATEDIFF(DAY, GETDATE(), expiry_date) <= 30 '
        + N'  AND NOT EXISTS (SELECT 1 FROM knowledge.action_items ai '
        + N'    WHERE ai.metadata_json LIKE ''%'' + CONVERT(NVARCHAR(50), security.cryptographic_keys.key_id) + ''%'' '
        + N'    AND ai.status IN (''open'',''in_progress''))',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-DR-DRILL-RECENT-30D')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-DR-DRILL-RECENT-30D',
        'compliance.dr_drills cada drill_type ejecutado en últimos 30d',
        N'ISO 22301 §8.5 obliga BCP testing periódico. ADR-027 mensual.',
        'compliance', 'BD', N'ISO 22301 §8.5 + ADR-027',
        N'0 violations (todos los drill_types con drill success=1 últimos 30d).',
        N'SELECT COUNT(*) AS violations FROM (VALUES '
        + N'(''DB_BACKUP_RESTORE''),(''HUB_FAILOVER''),(''CAJA_FAILOVER_GEMELA''),'
        + N'(''NETWORK_MESH_SPLIT''),(''IOC_PROPAGATION''),(''GDPR_SUBJECT_RIGHTS'') '
        + N') AS dt(drill_type) '
        + N'WHERE NOT EXISTS (SELECT 1 FROM compliance.dr_drills d '
        + N'  WHERE d.drill_type = dt.drill_type AND d.success = 1 AND d.is_active = 1 '
        + N'  AND d.executed_at >= DATEADD(DAY, -30, GETDATE()))',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='602')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('602', 'V602_cosign_drills_schema.sql', '__V602_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V602 — security.cryptographic_keys + compliance.dr_drills aplicado.';
GO
