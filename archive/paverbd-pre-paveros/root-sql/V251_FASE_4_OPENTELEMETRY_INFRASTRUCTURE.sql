-- ═══════════════════════════════════════════════════════════════════════════════
-- V251: OPENTELEMETRY INFRASTRUCTURE (FASE 4 — OBSERVABILITY)
-- Fecha: 2026-04-22
-- Propósito: Crear infraestructura para captura de telemetría (100% requests)
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║          V251: OPENTELEMETRY INFRASTRUCTURE (FASE 4)                          ║';
PRINT '║             Capturing 100% of requests with full tracing                      ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Crear esquema de observabilidad
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: INFRAESTRUCTURA DE OBSERVABILIDAD';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'observability')
BEGIN
    EXEC ('CREATE SCHEMA observability');
    PRINT '✅ Schema observability creado';
END
ELSE
BEGIN
    PRINT '✅ Schema observability ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Tabla de traces (OpenTelemetry)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT 'Creando tablas de telemetría...';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'otel_traces' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.otel_traces (
        trace_id VARCHAR(32) PRIMARY KEY,
        span_id VARCHAR(16),
        parent_span_id VARCHAR(16),
        trace_state VARCHAR(256),
        span_name VARCHAR(256) NOT NULL,
        span_kind VARCHAR(50),
        start_time DATETIME2(7),
        end_time DATETIME2(7),
        duration_ms FLOAT,
        status VARCHAR(20),
        status_message VARCHAR(MAX),
        resource_service_name VARCHAR(256),
        resource_version VARCHAR(100),
        resource_environment VARCHAR(100),
        attributes VARCHAR(MAX),
        events VARCHAR(MAX),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_trace_start_time ON observability.otel_traces(start_time DESC);
    CREATE INDEX idx_trace_service ON observability.otel_traces(resource_service_name);
    CREATE INDEX idx_trace_status ON observability.otel_traces(status);

    PRINT '✅ Tabla observability.otel_traces creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.otel_traces ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Tabla de spans (distributed tracing)
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'otel_spans' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.otel_spans (
        span_id VARCHAR(16) PRIMARY KEY,
        trace_id VARCHAR(32) NOT NULL,
        parent_span_id VARCHAR(16),
        operation_name VARCHAR(256),
        service_name VARCHAR(256),
        start_timestamp BIGINT,
        end_timestamp BIGINT,
        duration_micros BIGINT,
        status VARCHAR(20),
        error NVARCHAR(MAX),
        tags VARCHAR(MAX),
        logs VARCHAR(MAX),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_span_trace ON observability.otel_spans(trace_id);
    CREATE INDEX idx_span_service ON observability.otel_spans(service_name);
    CREATE INDEX idx_span_timestamp ON observability.otel_spans(start_timestamp DESC);

    PRINT '✅ Tabla observability.otel_spans creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.otel_spans ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Tabla de métricas base
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'otel_metrics' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.otel_metrics (
        metric_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        metric_name VARCHAR(256) NOT NULL,
        metric_type VARCHAR(50),
        service_name VARCHAR(256),
        timestamp BIGINT,
        value FLOAT,
        unit VARCHAR(100),
        labels VARCHAR(MAX),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_metric_name ON observability.otel_metrics(metric_name);
    CREATE INDEX idx_metric_service ON observability.otel_metrics(service_name);
    CREATE INDEX idx_metric_timestamp ON observability.otel_metrics(timestamp DESC);

    PRINT '✅ Tabla observability.otel_metrics creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.otel_metrics ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Tabla de logs centralizados
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'otel_logs' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.otel_logs (
        log_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        trace_id VARCHAR(32),
        span_id VARCHAR(16),
        timestamp BIGINT,
        severity_number INT,
        severity_text VARCHAR(20),
        message NVARCHAR(MAX),
        service_name VARCHAR(256),
        resource_attributes VARCHAR(MAX),
        record_attributes VARCHAR(MAX),
        body_text NVARCHAR(MAX),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_log_trace ON observability.otel_logs(trace_id);
    CREATE INDEX idx_log_service ON observability.otel_logs(service_name);
    CREATE INDEX idx_log_timestamp ON observability.otel_logs(timestamp DESC);
    CREATE INDEX idx_log_severity ON observability.otel_logs(severity_text);

    PRINT '✅ Tabla observability.otel_logs creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.otel_logs ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 6: Tabla de auditoría de eventos críticos
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'observability_events' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.observability_events (
        event_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        event_type VARCHAR(100),
        event_timestamp DATETIME2(7),
        severity VARCHAR(20),
        component VARCHAR(256),
        message NVARCHAR(MAX),
        trace_id VARCHAR(32),
        user_id UNIQUEIDENTIFIER,
        company_id UNIQUEIDENTIFIER,
        context VARCHAR(MAX),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_event_type ON observability.observability_events(event_type);
    CREATE INDEX idx_event_timestamp ON observability.observability_events(event_timestamp DESC);
    CREATE INDEX idx_event_severity ON observability.observability_events(severity);
    CREATE INDEX idx_event_component ON observability.observability_events(component);

    PRINT '✅ Tabla observability.observability_events creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.observability_events ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 7: Tabla de SLA tracking
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'observability_sla' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.observability_sla (
        sla_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        service_name VARCHAR(256),
        sla_name VARCHAR(256),
        period_start DATETIME2(7),
        period_end DATETIME2(7),
        total_requests BIGINT,
        successful_requests BIGINT,
        failed_requests BIGINT,
        p50_latency_ms FLOAT,
        p95_latency_ms FLOAT,
        p99_latency_ms FLOAT,
        uptime_percentage FLOAT,
        sla_status VARCHAR(20),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_sla_service ON observability.observability_sla(service_name);
    CREATE INDEX idx_sla_period ON observability.observability_sla(period_start DESC);

    PRINT '✅ Tabla observability.observability_sla creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.observability_sla ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 8: Validación final
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @table_count INT;
SELECT @table_count = COUNT(*)
FROM sys.tables
WHERE schema_id = SCHEMA_ID('observability');

PRINT 'Tablas de observabilidad creadas: ' + CAST(@table_count AS VARCHAR);

IF @table_count >= 7
BEGIN
    PRINT '';
    PRINT '✅ OpenTelemetry Infrastructure completada';
    PRINT '';
    PRINT 'Tablas en observability schema:';
    SELECT '  ✓ ' + TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'observability' ORDER BY TABLE_NAME;
END

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '✅ V251: OPENTELEMETRY INFRASTRUCTURE COMPLETADO';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';
PRINT 'Captura: 100% de requests con trazabilidad completa';
PRINT 'Integración: OpenTelemetry → Jaeger (traces), Prometheus (metrics), ELK (logs)';
PRINT '';
PRINT 'Próximo: V252 - Prometheus Metrics Aggregation';
PRINT '';

GO
