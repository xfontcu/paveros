-- ============================================================
-- V910 - GAP 4: maintenance.alert_log + threshold seed
-- AlertManager operacional: CPU>80%, Mem>85%, Latency>5s, RLS fail-closed
-- Autor: Sistema automático GAP-4 — 2026-06-30
-- ============================================================

-- 1. Crear tabla maintenance.alert_log
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'alert_log'
)
BEGIN
    CREATE TABLE maintenance.alert_log (
        alert_log_id    BIGINT          IDENTITY(1,1) PRIMARY KEY,
        rule_name       NVARCHAR(100)   NOT NULL,
        severity        NVARCHAR(20)    NOT NULL
            CONSTRAINT CK_alert_log_severity CHECK (severity IN ('INFO','WARNING','CRITICAL')),
        metric_name     NVARCHAR(100)   NOT NULL,
        metric_value    FLOAT           NOT NULL,
        threshold_value FLOAT           NOT NULL,
        alert_message   NVARCHAR(1000)  NOT NULL,
        email_sent      BIT             NOT NULL DEFAULT 0,
        email_recipients NVARCHAR(500)  NULL,
        email_sent_at   DATETIME2       NULL,
        resolved_at     DATETIME2       NULL,
        is_active       BIT             NOT NULL DEFAULT 1,
        fired_at        DATETIME2       NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_alert_log_metric_value CHECK (metric_value >= 0),
        CONSTRAINT CK_alert_log_threshold CHECK (threshold_value >= 0)
    );

    -- Index for active alert queries
    CREATE INDEX IX_alert_log_active_fired
        ON maintenance.alert_log (is_active, fired_at DESC);

    -- Index for deduplication (prevent alert storms)
    CREATE INDEX IX_alert_log_rule_active
        ON maintenance.alert_log (rule_name, is_active, fired_at DESC);

    PRINT 'TABLE maintenance.alert_log CREATED';
END
ELSE
BEGIN
    PRINT 'TABLE maintenance.alert_log already exists — skipping';
END
GO

-- 2. Upsert alert thresholds for GAP-4 rules (ADR spec values)
-- Rule: CPU > 80%
IF NOT EXISTS (SELECT 1 FROM maintenance.alert_thresholds WHERE metric_name = 'cpu_usage_percent' AND threshold_value = 80.0)
BEGIN
    UPDATE maintenance.alert_thresholds
    SET threshold_value = 80.0, alert_severity = 'CRITICAL', enabled = 1
    WHERE metric_name = 'cpu_usage_percent';
    IF @@ROWCOUNT = 0
        INSERT INTO maintenance.alert_thresholds (metric_name, threshold_value, alert_severity, enabled)
        VALUES ('cpu_usage_percent', 80.0, 'CRITICAL', 1);
    PRINT 'THRESHOLD cpu_usage_percent set to 80.0 CRITICAL';
END
GO

-- Rule: Memory > 85%
IF NOT EXISTS (SELECT 1 FROM maintenance.alert_thresholds WHERE metric_name = 'memory_usage_percent' AND threshold_value = 85.0)
BEGIN
    UPDATE maintenance.alert_thresholds
    SET threshold_value = 85.0, alert_severity = 'CRITICAL', enabled = 1
    WHERE metric_name = 'memory_usage_percent';
    IF @@ROWCOUNT = 0
        INSERT INTO maintenance.alert_thresholds (metric_name, threshold_value, alert_severity, enabled)
        VALUES ('memory_usage_percent', 85.0, 'CRITICAL', 1);
    PRINT 'THRESHOLD memory_usage_percent set to 85.0 CRITICAL';
END
GO

-- Rule: Latency > 5s (5000ms)
IF NOT EXISTS (SELECT 1 FROM maintenance.alert_thresholds WHERE metric_name = 'latency_p99_ms' AND threshold_value = 5000.0)
BEGIN
    UPDATE maintenance.alert_thresholds
    SET threshold_value = 5000.0, alert_severity = 'CRITICAL', enabled = 1
    WHERE metric_name = 'latency_p99_ms';
    IF @@ROWCOUNT = 0
        INSERT INTO maintenance.alert_thresholds (metric_name, threshold_value, alert_severity, enabled)
        VALUES ('latency_p99_ms', 5000.0, 'CRITICAL', 1);
    PRINT 'THRESHOLD latency_p99_ms set to 5000.0 CRITICAL';
END
GO

-- Rule: RLS fail-closed violation
IF NOT EXISTS (SELECT 1 FROM maintenance.alert_thresholds WHERE metric_name = 'rls_fail_closed_violated')
BEGIN
    INSERT INTO maintenance.alert_thresholds (metric_name, threshold_value, alert_severity, enabled)
    VALUES ('rls_fail_closed_violated', 1.0, 'CRITICAL', 1);
    PRINT 'THRESHOLD rls_fail_closed_violated=1.0 CRITICAL INSERTED';
END
GO

-- 3. Verify
SELECT 'alert_log exists' AS check_name, COUNT(*) AS result
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='alert_log'

UNION ALL

SELECT 'alert_thresholds count', COUNT(*)
FROM maintenance.alert_thresholds
WHERE enabled = 1;
GO
