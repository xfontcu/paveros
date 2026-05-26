-- ═══════════════════════════════════════════════════════════════════════════════
-- V253: ELK STACK INTEGRATION POINTS (FASE 4 — OBSERVABILITY)
-- Fecha: 2026-04-22
-- Propósito: Integración con Elasticsearch/Logstash/Kibana para centralized logging
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║         V253: ELK STACK INTEGRATION POINTS (FASE 4)                          ║';
PRINT '║        Centralized logging with Elasticsearch/Logstash/Kibana support        ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Tabla para staging de logs hacia ELK
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: ELK LOG STAGING';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'elk_log_staging' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.elk_log_staging (
        log_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        timestamp_utc DATETIME2(7) NOT NULL,
        log_level VARCHAR(20),  -- INFO, WARNING, ERROR, CRITICAL
        service_name VARCHAR(256),
        endpoint VARCHAR(512),
        request_id VARCHAR(256),
        user_id UNIQUEIDENTIFIER,
        company_id UNIQUEIDENTIFIER,
        http_method VARCHAR(10),
        http_status_code INT,
        response_time_ms FLOAT,
        error_message NVARCHAR(MAX),
        stack_trace NVARCHAR(MAX),
        request_body_hash VARCHAR(64),
        response_body_hash VARCHAR(64),
        client_ip VARCHAR(45),
        user_agent VARCHAR(512),
        trace_id VARCHAR(32),
        span_id VARCHAR(16),
        tags VARCHAR(MAX),  -- JSON format
        exported_to_elk BIT DEFAULT 0,
        export_timestamp DATETIME2(7),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_elk_timestamp ON observability.elk_log_staging(timestamp_utc DESC);
    CREATE INDEX idx_elk_level ON observability.elk_log_staging(log_level);
    CREATE INDEX idx_elk_service ON observability.elk_log_staging(service_name);
    CREATE INDEX idx_elk_exported ON observability.elk_log_staging(exported_to_elk, export_timestamp);
    CREATE INDEX idx_elk_user ON observability.elk_log_staging(user_id);
    CREATE INDEX idx_elk_company ON observability.elk_log_staging(company_id);

    PRINT '✅ Tabla observability.elk_log_staging creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.elk_log_staging ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Tabla de campos mapeados para Kibana
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'elk_field_mapping' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.elk_field_mapping (
        mapping_id INT IDENTITY(1,1) PRIMARY KEY,
        sql_field_name VARCHAR(256),
        elasticsearch_field_name VARCHAR(256),
        field_type VARCHAR(50),  -- keyword, text, integer, float, date
        analyzer VARCHAR(50),  -- standard, keyword, etc
        searchable BIT DEFAULT 1,
        aggregatable BIT DEFAULT 1,
        created_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    -- Insertar mapeos estándar
    INSERT INTO observability.elk_field_mapping (sql_field_name, elasticsearch_field_name, field_type, analyzer, searchable, aggregatable)
    VALUES
        ('timestamp_utc', '@timestamp', 'date', NULL, 1, 1),
        ('log_level', 'level', 'keyword', 'keyword', 1, 1),
        ('service_name', 'service.name', 'keyword', 'keyword', 1, 1),
        ('endpoint', 'http.request.path', 'text', 'standard', 1, 0),
        ('http_method', 'http.method', 'keyword', 'keyword', 1, 1),
        ('http_status_code', 'http.response.status_code', 'integer', NULL, 1, 1),
        ('response_time_ms', 'http.response.time_ms', 'float', NULL, 1, 1),
        ('user_id', 'user.id', 'keyword', 'keyword', 1, 1),
        ('company_id', 'organization.id', 'keyword', 'keyword', 1, 1),
        ('client_ip', 'client.ip', 'keyword', 'keyword', 1, 1),
        ('error_message', 'error.message', 'text', 'standard', 1, 0),
        ('trace_id', 'trace.id', 'keyword', 'keyword', 1, 1),
        ('span_id', 'span.id', 'keyword', 'keyword', 1, 1);

    PRINT '✅ Tabla observability.elk_field_mapping creada (13 mapeos)';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.elk_field_mapping ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Vista que genera JSON compatible con Elasticsearch
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: VISTAS PARA KIBANA';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.v_elk_json_export', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_elk_json_export;
END

GO

CREATE VIEW observability.v_elk_json_export AS
SELECT
    log_id,
    (
        SELECT
            FORMAT(timestamp_utc, 'O') AS '@timestamp',
            log_level AS level,
            service_name,
            endpoint,
            request_id,
            CAST(user_id AS VARCHAR(36)) AS user_id,
            CAST(company_id AS VARCHAR(36)) AS company_id,
            http_method,
            http_status_code,
            response_time_ms,
            error_message,
            client_ip,
            trace_id,
            span_id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    ) AS json_document,
    exported_to_elk,
    recorded_at
FROM observability.elk_log_staging
WHERE exported_to_elk = 0;

GO

PRINT '✅ Vista observability.v_elk_json_export creada';

IF OBJECT_ID('observability.v_elk_summary_by_service', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_elk_summary_by_service;
END

GO

CREATE VIEW observability.v_elk_summary_by_service AS
SELECT
    service_name,
    log_level,
    COUNT(*) AS log_count,
    AVG(response_time_ms) AS avg_response_time_ms,
    MIN(response_time_ms) AS min_response_time_ms,
    MAX(response_time_ms) AS max_response_time_ms,
    MIN(timestamp_utc) AS earliest_log,
    MAX(timestamp_utc) AS latest_log
FROM observability.elk_log_staging
GROUP BY service_name, log_level;

GO

PRINT '✅ Vista observability.v_elk_summary_by_service creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Procedure para insertar logs desde spans
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: PROCEDURES PARA LOGSTASH';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.sp_import_logs_from_spans', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_import_logs_from_spans;
END

GO

CREATE PROCEDURE observability.sp_import_logs_from_spans
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO observability.elk_log_staging (
        timestamp_utc,
        log_level,
        service_name,
        response_time_ms,
        trace_id,
        span_id
    )
    SELECT
        DATEADD(MICROSECOND, s.start_timestamp, '1970-01-01') AS timestamp_utc,
        CASE
            WHEN s.status = 'ERROR' THEN 'ERROR'
            WHEN s.status = 'OK' THEN 'INFO'
            ELSE 'WARNING'
        END AS log_level,
        s.service_name,
        CAST(s.duration_micros / 1000.0 AS FLOAT) AS response_time_ms,
        s.trace_id,
        s.span_id
    FROM observability.otel_spans s
    WHERE NOT EXISTS (
        SELECT 1 FROM observability.elk_log_staging els
        WHERE els.trace_id = s.trace_id AND els.span_id = s.span_id
    );

END;

GO

PRINT '✅ Procedure observability.sp_import_logs_from_spans creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Procedure para marcar logs como exportados
-- ═════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('observability.sp_mark_logs_exported', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_mark_logs_exported;
END

GO

CREATE PROCEDURE observability.sp_mark_logs_exported
    @batch_size INT = 1000
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE TOP (@batch_size) observability.elk_log_staging
    SET exported_to_elk = 1,
        export_timestamp = GETUTCDATE()
    WHERE exported_to_elk = 0;

END;

GO

PRINT '✅ Procedure observability.sp_mark_logs_exported creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 6: Inicialización de datos de prueba
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: INICIALIZACIÓN DE LOGS DE PRUEBA';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

EXEC observability.sp_import_logs_from_spans;

PRINT '✅ Logs importados desde spans';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 7: Validación final
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @log_count INT;
DECLARE @mapping_count INT;

SELECT @log_count = COUNT(*) FROM observability.elk_log_staging;
SELECT @mapping_count = COUNT(*) FROM observability.elk_field_mapping;

PRINT 'Logs en staging: ' + CAST(@log_count AS VARCHAR);
PRINT 'Mapeos de campos: ' + CAST(@mapping_count AS VARCHAR);

PRINT '';
PRINT '✅ V253: ELK STACK INTEGRATION COMPLETADO';
PRINT '';
PRINT 'Tablas creadas:';
PRINT '  ✓ observability.elk_log_staging';
PRINT '  ✓ observability.elk_field_mapping';
PRINT '';
PRINT 'Vistas creadas:';
PRINT '  ✓ observability.v_elk_json_export';
PRINT '  ✓ observability.v_elk_summary_by_service';
PRINT '';
PRINT 'Procedures creadas:';
PRINT '  ✓ observability.sp_import_logs_from_spans';
PRINT '  ✓ observability.sp_mark_logs_exported';
PRINT '';
PRINT 'Próximo: V254 - Grafana Dashboard Definitions';
PRINT '';

GO
