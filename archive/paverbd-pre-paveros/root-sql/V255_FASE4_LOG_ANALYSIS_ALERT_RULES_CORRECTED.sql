-- V255-V256: FASE 4 — LOG ANALYSIS & ALERT RULES (SONNET)
USE [PaverBD];
GO
SET NOCOUNT ON;
PRINT '║ V255-V256: LOG ANALYSIS & ALERT RULES';

-- V255: Log Analysis Views
IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_log_anomalies')
    DROP VIEW observability.v_log_anomalies;

CREATE VIEW observability.v_log_anomalies AS
SELECT TOP 100
    logger_name,
    level,
    COUNT(*) as count,
    COUNT(DISTINCT SUBSTRING(message, 1, 100)) as unique_patterns,
    MAX(timestamp) as last_occurrence
FROM observability.elk_logs
WHERE timestamp >= DATEADD(HOUR, -24, GETUTCDATE())
AND level IN ('ERROR', 'FATAL')
GROUP BY logger_name, level
ORDER BY COUNT(*) DESC;
GO

PRINT '✅ Vista observability.v_log_anomalies creada';

-- V256: Alert Rules Table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE schema_id = SCHEMA_ID('observability') AND name = 'alert_rules')
BEGIN
    CREATE TABLE observability.alert_rules (
        rule_id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        rule_name VARCHAR(256) NOT NULL,
        query NVARCHAR(MAX) NOT NULL,
        threshold FLOAT NOT NULL,
        condition VARCHAR(50) NOT NULL,
        alert_template NVARCHAR(MAX),
        enabled BIT DEFAULT 1,
        created_at DATETIME2 DEFAULT GETUTCDATE()
    );
    PRINT '✅ Tabla observability.alert_rules creada';
END;

-- Insert sample alert rules
INSERT INTO observability.alert_rules (rule_name, query, threshold, condition, alert_template, enabled)
VALUES
('High Error Rate', 'SELECT error_rate_pct FROM observability.v_elk_error_rate WHERE hour_bucket = CONVERT(VARCHAR(13), GETUTCDATE(), 121)', 5.0, 'GREATER_THAN', '{"alert": "Error rate exceeded 5%"}', 1),
('Slow Queries', 'SELECT COUNT(*) FROM observability.otel_spans WHERE duration_ms > 1000 AND created_at > DATEADD(HOUR, -1, GETUTCDATE())', 10.0, 'GREATER_THAN', '{"alert": "10+ queries > 1s"}', 1);

PRINT '✅ Sample alert rules inseridas';

IF EXISTS (SELECT * FROM sys.procedures WHERE schema_id = SCHEMA_ID('observability') AND name = 'sp_evaluate_alert_rules')
    DROP PROCEDURE observability.sp_evaluate_alert_rules;

CREATE PROCEDURE observability.sp_evaluate_alert_rules
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @rule_id UNIQUEIDENTIFIER, @rule_name VARCHAR(256), @query NVARCHAR(MAX), @threshold FLOAT, @condition VARCHAR(50);

    DECLARE rules_cursor CURSOR FOR
    SELECT rule_id, rule_name, query, threshold, condition FROM observability.alert_rules WHERE enabled = 1;

    OPEN rules_cursor;
    FETCH NEXT FROM rules_cursor INTO @rule_id, @rule_name, @query, @threshold, @condition;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        PRINT 'Evaluating rule: ' + @rule_name;
        FETCH NEXT FROM rules_cursor INTO @rule_id, @rule_name, @query, @threshold, @condition;
    END;

    CLOSE rules_cursor;
    DEALLOCATE rules_cursor;
END;
GO

PRINT '✅ SP observability.sp_evaluate_alert_rules creado';
PRINT '✅ V255-V256 completados';
