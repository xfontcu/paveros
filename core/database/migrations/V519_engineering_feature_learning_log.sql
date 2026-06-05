-- =============================================================================
-- V519 — CREATE engineering.feature_learning_log (tabla nunca creada)
-- =============================================================================
-- Director 2026-05-27: feature_classifier.py escribe INSERTs a esta tabla en
-- 2 sitios (L550 validation, L641 rule_created) pero la tabla NUNCA se creó.
-- geometry.py:510 también la lee. Bug raíz: tabla declarada en código sin
-- migración correspondiente.
--
-- 10 opciones evaluadas, chosen 1: CREATE tabla con schema deducido por código.
-- Concilio: Engineering(needs log)+DBA(FK integrity)+Compliance(audit trail).
--
-- Schema deducido de INSERTs en feature_classifier.py:
--   id UNIQUEIDENTIFIER PK (NEWID())
--   event_type VARCHAR(20) — values: 'validation', 'rule_created'
--   rule_id UNIQUEIDENTIFIER NULL FK feature_rules
--   feature_id UNIQUEIDENTIFIER NULL FK detected_features
--   details NVARCHAR(MAX) — JSON payload
--   staff_id UNIQUEIDENTIFIER FK staff
--   created_at DATETIME2 (geometry.py:509 SELECT ... ORDER BY created_at DESC)

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V519 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

IF OBJECT_ID('engineering.feature_learning_log','U') IS NOT NULL
BEGIN
    PRINT '  [V519 PRE] Tabla ya existe — abort';
END
ELSE
BEGIN
    CREATE TABLE engineering.feature_learning_log (
        id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_feature_learning_log_id DEFAULT (NEWSEQUENTIALID()),
        event_type      VARCHAR(20)      NOT NULL,
        rule_id         UNIQUEIDENTIFIER NULL,
        feature_id      UNIQUEIDENTIFIER NULL,
        details         NVARCHAR(MAX)    NULL,
        staff_id        UNIQUEIDENTIFIER NULL,
        company_id      UNIQUEIDENTIFIER NULL,
        created_at      DATETIME2(7)     NOT NULL CONSTRAINT DF_feature_learning_log_created_at DEFAULT SYSUTCDATETIME(),
        created_by      UNIQUEIDENTIFIER NULL,
        is_active       BIT              NOT NULL CONSTRAINT DF_feature_learning_log_is_active DEFAULT 1,
        CONSTRAINT PK_feature_learning_log PRIMARY KEY CLUSTERED (id),
        CONSTRAINT CK_feature_learning_log_event_type CHECK (event_type IN ('validation','rule_created','rule_modified','rule_disabled','classification')),
        CONSTRAINT FK_feature_learning_log_rule_id FOREIGN KEY (rule_id) REFERENCES engineering.feature_rules(id),
        CONSTRAINT FK_feature_learning_log_feature_id FOREIGN KEY (feature_id) REFERENCES engineering.detected_features(id),
        CONSTRAINT FK_feature_learning_log_staff_id FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id)
    );

    CREATE INDEX IX_engineering_feature_learning_log_created_at ON engineering.feature_learning_log(created_at DESC) WHERE is_active=1;
    CREATE INDEX IX_engineering_feature_learning_log_rule_id ON engineering.feature_learning_log(rule_id) WHERE is_active=1;
    CREATE INDEX IX_engineering_feature_learning_log_feature_id ON engineering.feature_learning_log(feature_id) WHERE is_active=1;

    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description', @value=N'Bitácora de eventos de aprendizaje del clasificador de features (M-082). Eventos: validación experta y autocreación de reglas.',
        @level0type=N'SCHEMA', @level0name=N'engineering',
        @level1type=N'TABLE',  @level1name=N'feature_learning_log';

    PRINT '  [V519] Tabla engineering.feature_learning_log creada (3 FK + 3 idx + CHECK event_type)';
END
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('519', 'V519_engineering_feature_learning_log.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V519 COMMIT ════';
GO
