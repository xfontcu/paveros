-- V601 — Esquema stub federated learning + IoCs (ADR-036)
-- Director 2026-05-30 directiva mesh + federated + IoC propagation.
-- Tablas mínimas para que workers 20+21 (federated_learning + ioc_propagator)
-- puedan operar contra BD sin gracefully fallback. Sin populate.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- ── ai.federated_uploads ────────────────────────────────────────────────────
-- Cada caja sube weights/gradients aquí (vía telemetría inversa).
-- Hub aggregator lee + valida cosign + procesa.
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='federated_uploads' AND schema_id=SCHEMA_ID('ai'))
BEGIN
    CREATE TABLE ai.federated_uploads (
        upload_id           UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        batch_window        NVARCHAR(20) NOT NULL,   -- YYYY-MM-DD (UTC)
        box_id              UNIQUEIDENTIFIER NOT NULL,
        model_type          NVARCHAR(50) NOT NULL,   -- 'paverbd-experts:7b' | 'paverbd-vision' | 'paverbd-security'
        weights_blob_path   NVARCHAR(500) NOT NULL,  -- path al blob cifrado en hub/modelos-ia/incoming/
        cosign_signature    NVARCHAR(MAX) NOT NULL,  -- firma cosign del blob
        sample_count        INT NOT NULL DEFAULT 0,  -- # samples usadas localmente
        accuracy_local      DECIMAL(5,4) NULL,       -- accuracy reportada por caja (sanity check)
        status              NVARCHAR(30) NOT NULL DEFAULT 'pending'
                            CHECK (status IN ('pending','verifying','aggregated','rejected','expired')),
        aggregated_model_id UNIQUEIDENTIFIER NULL,
        rejection_reason    NVARCHAR(500) NULL,
        uploaded_at         DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        processed_at        DATETIME2 NULL,
        is_active           BIT NOT NULL DEFAULT 1,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session())
    );
    CREATE INDEX IX_fed_uploads_batch_status ON ai.federated_uploads(batch_window, status) WHERE is_active=1;
    CREATE INDEX IX_fed_uploads_box ON ai.federated_uploads(box_id);
    PRINT 'V601 — ai.federated_uploads creada.';
END
GO

-- ── ai.federated_aggregated_models ──────────────────────────────────────────
-- Modelo agregado FedProx que se redistribuye a las cajas.
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='federated_aggregated_models' AND schema_id=SCHEMA_ID('ai'))
BEGIN
    CREATE TABLE ai.federated_aggregated_models (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        batch_window        NVARCHAR(20) NOT NULL,
        model_type          NVARCHAR(50) NOT NULL,
        n_clients           INT NOT NULL,            -- nº cajas que contribuyeron
        aggregation_method  NVARCHAR(50) NOT NULL,   -- 'FedProx' | 'FedAvg' | 'Krum' | 'FedProx_stub'
        outliers_filtered   INT NOT NULL DEFAULT 0,  -- Byzantine fault tolerance
        weights_blob_path   NVARCHAR(500) NULL,      -- path al modelo agregado
        cosign_signature    NVARCHAR(MAX) NULL,      -- firma cosign del modelo agregado
        metadata_json       NVARCHAR(MAX) NULL,
        broadcast_at        DATETIME2 NULL,
        boxes_notified      INT NOT NULL DEFAULT 0,
        boxes_applied       INT NOT NULL DEFAULT 0,  -- ACK telemetría inversa
        is_active           BIT NOT NULL DEFAULT 1,
        created_at          DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
    );
    CREATE INDEX IX_fed_aggregated_window ON ai.federated_aggregated_models(batch_window, model_type);
    PRINT 'V601 — ai.federated_aggregated_models creada.';
END
GO

-- FK federated_uploads → federated_aggregated_models (post-aggregation)
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_fed_uploads_aggregated')
BEGIN
    ALTER TABLE ai.federated_uploads WITH NOCHECK
    ADD CONSTRAINT FK_fed_uploads_aggregated
    FOREIGN KEY (aggregated_model_id) REFERENCES ai.federated_aggregated_models(id);
    BEGIN TRY
        ALTER TABLE ai.federated_uploads WITH CHECK CHECK CONSTRAINT FK_fed_uploads_aggregated;
    END TRY BEGIN CATCH END CATCH
END
GO

-- ── compliance.iocs ─────────────────────────────────────────────────────────
-- Indicators of Compromise — detección local + propagación mesh.
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name='iocs' AND schema_id=SCHEMA_ID('compliance'))
BEGIN
    CREATE TABLE compliance.iocs (
        ioc_id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID() PRIMARY KEY,
        ioc_type            NVARCHAR(50) NOT NULL
                            CHECK (ioc_type IN (
                                'HASH_MALICIOUS', 'IP_SUSPICIOUS', 'PATTERN_ATTACK',
                                'SIGNATURE_CVE', 'BEHAVIOR_ANOMALY', 'CREDENTIAL_LEAK',
                                'YARA_RULE_MATCH'
                            )),
        ioc_value           NVARCHAR(2000) NOT NULL,  -- hash/IP/regex/CVE-ID/etc.
        source_box_id       UNIQUEIDENTIFIER NULL,    -- caja origen detección
        severity            NVARCHAR(20) NOT NULL DEFAULT 'MEDIUM'
                            CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
        confidence_score    DECIMAL(3,2) NOT NULL DEFAULT 0.80
                            CHECK (confidence_score >= 0 AND confidence_score <= 1),
        propagated          BIT NOT NULL DEFAULT 0,   -- ya broadcast a mesh?
        propagated_at       DATETIME2 NULL,
        boxes_notified      INT NOT NULL DEFAULT 0,
        quarantine_active   BIT NOT NULL DEFAULT 0,   -- threshold cajas alcanzado?
        action_taken        NVARCHAR(MAX) NULL,       -- 'BLOCK' | 'QUARANTINE' | 'ALERT' | 'NONE'
        notes               NVARCHAR(MAX) NULL,
        detected_at         DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        expires_at          DATETIME2 NULL,            -- IoC TTL (default 30d)
        is_active           BIT NOT NULL DEFAULT 1,
        is_demo_data        BIT NOT NULL DEFAULT (dbo.fn_resolve_is_demo_from_session())
    );
    CREATE INDEX IX_iocs_propagated ON compliance.iocs(propagated, severity) WHERE is_active=1;
    CREATE INDEX IX_iocs_type_value ON compliance.iocs(ioc_type, ioc_value) WHERE is_active=1;
    CREATE INDEX IX_iocs_source_box ON compliance.iocs(source_box_id);
    PRINT 'V601 — compliance.iocs creada.';
END
GO

-- ── Invariantes BD para las nuevas tablas ───────────────────────────────────

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-FED-UPLOADS-SCHEMA')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-FED-UPLOADS-SCHEMA',
        'ai.federated_uploads esquema operativo (ADR-036)',
        N'Worker 20 federated_learning_aggregator depende de esta tabla. Si DROP → worker degrada a no_uploads silente.',
        'ai', 'BD', N'V601 ADR-036',
        N'Tabla debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''ai.federated_uploads'') IS NULL THEN 1 ELSE 0 END AS violations',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-IOCS-SCHEMA')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-IOCS-SCHEMA',
        'compliance.iocs esquema operativo (ADR-036 ciberseguridad mesh)',
        N'Worker 21 ioc_propagator depende. Si DROP → IoC detectados localmente NO se propagan al mesh.',
        'security', 'BD', N'V601 ADR-036',
        N'Tabla debe existir.',
        N'SELECT CASE WHEN OBJECT_ID(''compliance.iocs'') IS NULL THEN 1 ELSE 0 END AS violations',
        'HIGH', 1, SYSUTCDATETIME()
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='601')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('601', 'V601_federated_iocs_schema_stub.sql', '__V601_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V601 — esquema stub federated + iocs (ADR-036) aplicado.';
GO
