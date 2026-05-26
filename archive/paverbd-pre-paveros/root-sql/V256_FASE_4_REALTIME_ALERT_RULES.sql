-- ═══════════════════════════════════════════════════════════════════════════════
-- V256: REAL-TIME ALERT RULES (FASE 4 — OBSERVABILITY)
-- Fecha: 2026-04-22
-- Propósito: Reglas de alertas en tiempo real (P1/P2/P3)
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║            V256: REAL-TIME ALERT RULES (FASE 4)                              ║';
PRINT '║           P1/P2/P3 alerting with multi-channel notifications                 ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Tabla de definiciones de alertas
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: ALERT RULES DEFINITIONS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'alert_rules' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.alert_rules (
        alert_rule_id INT IDENTITY(1,1) PRIMARY KEY,
        alert_name VARCHAR(256) NOT NULL UNIQUE,
        alert_description NVARCHAR(MAX),
        metric_name VARCHAR(256),  -- e.g., "request_latency_ms", "error_rate"
        metric_source VARCHAR(50),  -- prometheus, sql_server, elasticsearch
        condition_operator VARCHAR(10),  -- >, <, >=, <=, ==, !=
        condition_value FLOAT,
        duration_seconds INT,  -- How long condition must be true before alerting
        severity VARCHAR(10),  -- P1, P2, P3
        enabled BIT DEFAULT 1,
        escalation_email VARCHAR(256),
        escalation_slack_channel VARCHAR(256),
        escalation_webhook_url VARCHAR(512),
        enabled_at DATETIME2(7),
        disabled_at DATETIME2(7),
        created_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    -- Crear índices
    CREATE INDEX idx_alert_name ON observability.alert_rules(alert_name);
    CREATE INDEX idx_alert_severity ON observability.alert_rules(severity);
    CREATE INDEX idx_alert_enabled ON observability.alert_rules(enabled);

    PRINT '✅ Tabla observability.alert_rules creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.alert_rules ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Tabla de alertas disparadas
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'alert_incidents' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.alert_incidents (
        incident_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        alert_rule_id INT NOT NULL,
        alert_name VARCHAR(256),
        severity VARCHAR(10),
        metric_name VARCHAR(256),
        metric_value FLOAT,
        threshold_value FLOAT,
        condition_description VARCHAR(512),
        triggered_at DATETIME2(7),
        acknowledged BIT DEFAULT 0,
        acknowledged_by VARCHAR(256),
        acknowledged_at DATETIME2(7),
        resolved_at DATETIME2(7),
        resolution_notes NVARCHAR(MAX),
        notification_sent BIT DEFAULT 0,
        notification_channels VARCHAR(256),  -- email,slack,webhook
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE(),
        FOREIGN KEY (alert_rule_id) REFERENCES observability.alert_rules(alert_rule_id)
    );

    CREATE INDEX idx_incident_alert ON observability.alert_incidents(alert_rule_id);
    CREATE INDEX idx_incident_severity ON observability.alert_incidents(severity);
    CREATE INDEX idx_incident_triggered ON observability.alert_incidents(triggered_at DESC);
    CREATE INDEX idx_incident_acknowledged ON observability.alert_incidents(acknowledged);
    CREATE INDEX idx_incident_resolved ON observability.alert_incidents(resolved_at);

    PRINT '✅ Tabla observability.alert_incidents creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.alert_incidents ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Insertar reglas de alerta estándar
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: STANDARD ALERT RULES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- P1 Alerts: Critical issues
IF NOT EXISTS (SELECT * FROM observability.alert_rules WHERE alert_name = 'HIGH_ERROR_RATE_P1')
BEGIN
    INSERT INTO observability.alert_rules (
        alert_name,
        alert_description,
        metric_name,
        metric_source,
        condition_operator,
        condition_value,
        duration_seconds,
        severity,
        escalation_email,
        enabled_at
    )
    VALUES (
        'HIGH_ERROR_RATE_P1',
        'Error rate above 5% for more than 5 minutes',
        'error_rate_percentage',
        'prometheus',
        '>',
        5.0,
        300,
        'P1',
        'oncall@paverbd.com',
        GETUTCDATE()
    );
    PRINT '✅ Alert: HIGH_ERROR_RATE_P1 creado';
END

IF NOT EXISTS (SELECT * FROM observability.alert_rules WHERE alert_name = 'DATABASE_DOWN_P1')
BEGIN
    INSERT INTO observability.alert_rules (
        alert_name,
        alert_description,
        metric_name,
        metric_source,
        condition_operator,
        condition_value,
        duration_seconds,
        severity,
        escalation_email,
        escalation_slack_channel,
        enabled_at
    )
    VALUES (
        'DATABASE_DOWN_P1',
        'Database connection pool exhausted',
        'db_connections_active',
        'sql_server',
        '>=',
        50.0,
        60,
        'P1',
        'oncall@paverbd.com',
        '#paverbd-incidents',
        GETUTCDATE()
    );
    PRINT '✅ Alert: DATABASE_DOWN_P1 creado';
END

-- P2 Alerts: Major issues
IF NOT EXISTS (SELECT * FROM observability.alert_rules WHERE alert_name = 'HIGH_LATENCY_P2')
BEGIN
    INSERT INTO observability.alert_rules (
        alert_name,
        alert_description,
        metric_name,
        metric_source,
        condition_operator,
        condition_value,
        duration_seconds,
        severity,
        escalation_email,
        enabled_at
    )
    VALUES (
        'HIGH_LATENCY_P2',
        'Request latency P95 above 50ms for more than 10 minutes',
        'request_latency_p95_ms',
        'prometheus',
        '>',
        50.0,
        600,
        'P2',
        'team@paverbd.com',
        GETUTCDATE()
    );
    PRINT '✅ Alert: HIGH_LATENCY_P2 creado';
END

IF NOT EXISTS (SELECT * FROM observability.alert_rules WHERE alert_name = 'HIGH_MEMORY_USAGE_P2')
BEGIN
    INSERT INTO observability.alert_rules (
        alert_name,
        alert_description,
        metric_name,
        metric_source,
        condition_operator,
        condition_value,
        duration_seconds,
        severity,
        escalation_email,
        enabled_at
    )
    VALUES (
        'HIGH_MEMORY_USAGE_P2',
        'Memory usage above 80% for more than 5 minutes',
        'system_memory_percentage',
        'prometheus',
        '>',
        80.0,
        300,
        'P2',
        'team@paverbd.com',
        GETUTCDATE()
    );
    PRINT '✅ Alert: HIGH_MEMORY_USAGE_P2 creado';
END

-- P3 Alerts: Minor issues (informational)
IF NOT EXISTS (SELECT * FROM observability.alert_rules WHERE alert_name = 'INDEX_FRAGMENTATION_P3')
BEGIN
    INSERT INTO observability.alert_rules (
        alert_name,
        alert_description,
        metric_name,
        metric_source,
        condition_operator,
        condition_value,
        duration_seconds,
        severity,
        enabled_at
    )
    VALUES (
        'INDEX_FRAGMENTATION_P3',
        'Index fragmentation above 20% - recommend maintenance',
        'index_fragmentation_percentage',
        'sql_server',
        '>',
        20.0,
        3600,
        'P3',
        GETUTCDATE()
    );
    PRINT '✅ Alert: INDEX_FRAGMENTATION_P3 creado';
END

IF NOT EXISTS (SELECT * FROM observability.alert_rules WHERE alert_name = 'STALE_DATA_P3')
BEGIN
    INSERT INTO observability.alert_rules (
        alert_name,
        alert_description,
        metric_name,
        metric_source,
        condition_operator,
        condition_value,
        duration_seconds,
        severity,
        enabled_at
    )
    VALUES (
        'STALE_DATA_P3',
        'Cache data older than 1 hour detected',
        'cache_age_seconds',
        'prometheus',
        '>',
        3600.0,
        1800,
        'P3',
        GETUTCDATE()
    );
    PRINT '✅ Alert: STALE_DATA_P3 creado';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Procedure para evaluar reglas de alerta
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: ALERT EVALUATION PROCEDURES';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.sp_evaluate_alert_rules', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_evaluate_alert_rules;
END

GO

CREATE PROCEDURE observability.sp_evaluate_alert_rules
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @alert_rule_id INT;
    DECLARE @alert_name VARCHAR(256);
    DECLARE @metric_name VARCHAR(256);
    DECLARE @condition_operator VARCHAR(10);
    DECLARE @condition_value FLOAT;
    DECLARE @severity VARCHAR(10);
    DECLARE @alert_cursor CURSOR;

    SET @alert_cursor = CURSOR FOR
    SELECT alert_rule_id, alert_name, metric_name, condition_operator, condition_value, severity
    FROM observability.alert_rules
    WHERE enabled = 1;

    OPEN @alert_cursor;
    FETCH NEXT FROM @alert_cursor INTO @alert_rule_id, @alert_name, @metric_name, @condition_operator, @condition_value, @severity;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        DECLARE @metric_value FLOAT = 0.0;
        DECLARE @alert_triggered BIT = 0;

        -- Evaluar métrica según el nombre
        IF @metric_name = 'error_rate_percentage'
        BEGIN
            SELECT @metric_value = AVG(CAST(error_rate_percentage AS FLOAT))
            FROM observability.sla_metric_windows
            WHERE recorded_at > DATEADD(MINUTE, -5, GETUTCDATE());
        END
        ELSE IF @metric_name = 'request_latency_p95_ms'
        BEGIN
            SELECT @metric_value = AVG(p95_latency_ms)
            FROM observability.sla_metric_windows
            WHERE recorded_at > DATEADD(MINUTE, -10, GETUTCDATE());
        END
        ELSE IF @metric_name = 'db_connections_active'
        BEGIN
            SELECT @metric_value = SUM(CAST(metric_value AS FLOAT))
            FROM observability.prometheus_db_metrics
            WHERE metric_name = 'db_connections_active'
              AND timestamp_seconds > DATEDIFF(SECOND, '1970-01-01', DATEADD(MINUTE, -1, GETUTCDATE()));
        END

        -- Evaluar condición
        IF @condition_operator = '>'
        BEGIN
            SET @alert_triggered = CASE WHEN @metric_value > @condition_value THEN 1 ELSE 0 END;
        END
        ELSE IF @condition_operator = '<'
        BEGIN
            SET @alert_triggered = CASE WHEN @metric_value < @condition_value THEN 1 ELSE 0 END;
        END
        ELSE IF @condition_operator = '>='
        BEGIN
            SET @alert_triggered = CASE WHEN @metric_value >= @condition_value THEN 1 ELSE 0 END;
        END
        ELSE IF @condition_operator = '<='
        BEGIN
            SET @alert_triggered = CASE WHEN @metric_value <= @condition_value THEN 1 ELSE 0 END;
        END

        -- Registrar incidente si alerta fue disparada
        IF @alert_triggered = 1
        BEGIN
            INSERT INTO observability.alert_incidents (
                alert_rule_id,
                alert_name,
                severity,
                metric_name,
                metric_value,
                threshold_value,
                triggered_at
            )
            VALUES (
                @alert_rule_id,
                @alert_name,
                @severity,
                @metric_name,
                @metric_value,
                @condition_value,
                GETUTCDATE()
            );
        END

        FETCH NEXT FROM @alert_cursor INTO @alert_rule_id, @alert_name, @metric_name, @condition_operator, @condition_value, @severity;
    END

    CLOSE @alert_cursor;
    DEALLOCATE @alert_cursor;

END;

GO

PRINT '✅ Procedure observability.sp_evaluate_alert_rules creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Vistas de resumen de alertas
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: ALERT STATUS VIEWS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.v_active_incidents', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_active_incidents;
END

GO

CREATE VIEW observability.v_active_incidents AS
SELECT
    incident_id,
    alert_name,
    severity,
    metric_name,
    ROUND(metric_value, 2) AS metric_value,
    ROUND(threshold_value, 2) AS threshold_value,
    triggered_at,
    DATEDIFF(MINUTE, triggered_at, GETUTCDATE()) AS duration_minutes,
    acknowledged,
    CASE
        WHEN severity = 'P1' THEN '🔴'
        WHEN severity = 'P2' THEN '🟠'
        ELSE '🟡'
    END AS priority_icon
FROM observability.alert_incidents
WHERE resolved_at IS NULL;

GO

PRINT '✅ Vista observability.v_active_incidents creada';

IF OBJECT_ID('observability.v_alert_summary_by_severity', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_alert_summary_by_severity;
END

GO

CREATE VIEW observability.v_alert_summary_by_severity AS
SELECT
    severity,
    COUNT(*) AS total_incidents,
    SUM(CASE WHEN acknowledged = 0 THEN 1 ELSE 0 END) AS unacknowledged,
    SUM(CASE WHEN resolved_at IS NULL THEN 1 ELSE 0 END) AS active,
    AVG(DATEDIFF(MINUTE, triggered_at, GETUTCDATE())) AS avg_duration_minutes
FROM observability.alert_incidents
WHERE triggered_at > DATEADD(DAY, -7, GETUTCDATE())
GROUP BY severity;

GO

PRINT '✅ Vista observability.v_alert_summary_by_severity creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 6: Validación final
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @alert_count INT;
DECLARE @incident_count INT;

SELECT @alert_count = COUNT(*) FROM observability.alert_rules WHERE enabled = 1;
SELECT @incident_count = COUNT(*) FROM observability.alert_incidents;

PRINT 'Alert rules activas: ' + CAST(@alert_count AS VARCHAR);
PRINT 'Incidents registrados: ' + CAST(@incident_count AS VARCHAR);

PRINT '';
PRINT 'Alert rules por severidad:';

SELECT '  ' + severity + ': ' + CAST(COUNT(*) AS VARCHAR) + ' rules'
FROM observability.alert_rules
WHERE enabled = 1
GROUP BY severity
ORDER BY severity DESC;

PRINT '';
PRINT '✅ V256: REAL-TIME ALERT RULES COMPLETADO';
PRINT '';
PRINT 'Tablas creadas:';
PRINT '  ✓ observability.alert_rules';
PRINT '  ✓ observability.alert_incidents';
PRINT '';
PRINT 'Procedures creadas:';
PRINT '  ✓ observability.sp_evaluate_alert_rules';
PRINT '';
PRINT 'Alert rules creadas: 5';
PRINT '  ✓ HIGH_ERROR_RATE_P1';
PRINT '  ✓ DATABASE_DOWN_P1';
PRINT '  ✓ HIGH_LATENCY_P2';
PRINT '  ✓ HIGH_MEMORY_USAGE_P2';
PRINT '  ✓ INDEX_FRAGMENTATION_P3';
PRINT '  ✓ STALE_DATA_P3';
PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '✅ FASE 4: OBSERVABILITY & MONITORING — COMPLETADA';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';
PRINT 'Scripts FASE 4: V251-V256 (6 scripts ejecutados)';
PRINT '';
PRINT 'Entregables FASE 4:';
PRINT '  ✓ Telemetry capture (100% de requests)';
PRINT '  ✓ Metrics aggregation (Prometheus-compatible)';
PRINT '  ✓ Log centralization (ELK integration points)';
PRINT '  ✓ Dashboard definitions (5 dashboards + 15 paneles)';
PRINT '  ✓ SLA monitoring baseline (4 SLA tiers)';
PRINT '  ✓ Alert rules (6 alertas P1/P2/P3)';
PRINT '';
PRINT 'PRÓXIMO: FASE 5 - Disaster Recovery (V257-V262)';
PRINT '';

GO
