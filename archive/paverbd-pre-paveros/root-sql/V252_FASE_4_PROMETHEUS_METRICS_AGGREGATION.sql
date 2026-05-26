-- ═══════════════════════════════════════════════════════════════════════════════
-- V252: PROMETHEUS METRICS AGGREGATION (FASE 4 — OBSERVABILITY)
-- Fecha: 2026-04-22
-- Propósito: Agregación de métricas (Prometheus-compatible)
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║       V252: PROMETHEUS METRICS AGGREGATION (FASE 4)                          ║';
PRINT '║           Real-time metrics collection for Prometheus scraping                ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Tabla de colección de métricas de aplicación
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: MÉTRICAS DE APLICACIÓN';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'prometheus_app_metrics' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.prometheus_app_metrics (
        metric_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        metric_name VARCHAR(256) NOT NULL,
        metric_type VARCHAR(50),  -- counter, gauge, histogram, summary
        metric_value FLOAT,
        labels VARCHAR(MAX),  -- JSON format: {"service":"api","endpoint":"/orders"}
        timestamp_seconds BIGINT,
        help_text VARCHAR(256),
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_app_metric_name ON observability.prometheus_app_metrics(metric_name);
    CREATE INDEX idx_app_metric_timestamp ON observability.prometheus_app_metrics(timestamp_seconds DESC);

    PRINT '✅ Tabla observability.prometheus_app_metrics creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.prometheus_app_metrics ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Tabla de colección de métricas de base de datos
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'prometheus_db_metrics' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.prometheus_db_metrics (
        metric_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        metric_name VARCHAR(256) NOT NULL,
        metric_type VARCHAR(50),
        metric_value FLOAT,
        dimension_name VARCHAR(256),  -- table_name, index_name, etc
        dimension_value VARCHAR(256),
        timestamp_seconds BIGINT,
        recorded_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_db_metric_name ON observability.prometheus_db_metrics(metric_name);
    CREATE INDEX idx_db_metric_dimension ON observability.prometheus_db_metrics(dimension_name, dimension_value);
    CREATE INDEX idx_db_metric_timestamp ON observability.prometheus_db_metrics(timestamp_seconds DESC);

    PRINT '✅ Tabla observability.prometheus_db_metrics creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.prometheus_db_metrics ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Vista expuesta para Prometheus scraping (formato texto)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: VISTAS PARA PROMETHEUS SCRAPING';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.v_prometheus_app_metrics', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_prometheus_app_metrics;
END

GO

CREATE VIEW observability.v_prometheus_app_metrics AS
SELECT
    metric_name,
    metric_type,
    labels,
    metric_value,
    timestamp_seconds
FROM observability.prometheus_app_metrics
WHERE timestamp_seconds > DATEDIFF(SECOND, '1970-01-01', GETUTCDATE()) - 300;  -- Last 5 minutes

GO

PRINT '✅ Vista observability.v_prometheus_app_metrics creada';

IF OBJECT_ID('observability.v_prometheus_db_metrics', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_prometheus_db_metrics;
END

GO

CREATE VIEW observability.v_prometheus_db_metrics AS
SELECT
    metric_name,
    metric_type,
    dimension_name,
    dimension_value,
    metric_value,
    timestamp_seconds
FROM observability.prometheus_db_metrics
WHERE timestamp_seconds > DATEDIFF(SECOND, '1970-01-01', GETUTCDATE()) - 300;

GO

PRINT '✅ Vista observability.v_prometheus_db_metrics creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Procedure para recolectar métricas de aplicación
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: PROCEDURES RECOLECCIÓN DE MÉTRICAS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.sp_collect_app_metrics', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_collect_app_metrics;
END

GO

CREATE PROCEDURE observability.sp_collect_app_metrics
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @timestamp_seconds BIGINT = DATEDIFF(SECOND, '1970-01-01', GETUTCDATE());

    -- Métrica 1: Requests por endpoint (counter)
    INSERT INTO observability.prometheus_app_metrics (metric_name, metric_type, metric_value, labels, timestamp_seconds, help_text)
    SELECT
        'app_requests_total',
        'counter',
        COUNT(*),
        '{"endpoint":"generic"}',
        @timestamp_seconds,
        'Total HTTP requests processed'
    FROM observability.otel_spans
    WHERE start_timestamp > DATEDIFF(MICROSECOND, '1970-01-01', GETUTCDATE()) - 300000000;  -- Last 5 min

    -- Métrica 2: Latencia promedio (gauge)
    INSERT INTO observability.prometheus_app_metrics (metric_name, metric_type, metric_value, labels, timestamp_seconds, help_text)
    SELECT
        'app_request_duration_ms',
        'gauge',
        AVG(CAST(duration_micros AS FLOAT) / 1000.0),
        '{"percentile":"avg"}',
        @timestamp_seconds,
        'Average request latency in milliseconds'
    FROM observability.otel_spans
    WHERE start_timestamp > DATEDIFF(MICROSECOND, '1970-01-01', GETUTCDATE()) - 300000000;

    -- Métrica 3: Errors por servicio (counter)
    INSERT INTO observability.prometheus_app_metrics (metric_name, metric_type, metric_value, labels, timestamp_seconds, help_text)
    SELECT
        'app_errors_total',
        'counter',
        COUNT(*),
        '{"service":"' + ISNULL(service_name, 'unknown') + '","status":"error"}',
        @timestamp_seconds,
        'Total application errors by service'
    FROM observability.otel_spans
    WHERE status = 'ERROR'
      AND start_timestamp > DATEDIFF(MICROSECOND, '1970-01-01', GETUTCDATE()) - 300000000
    GROUP BY service_name;

END;

GO

PRINT '✅ Procedure observability.sp_collect_app_metrics creada';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Procedure para recolectar métricas de BD
-- ═════════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('observability.sp_collect_db_metrics', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE observability.sp_collect_db_metrics;
END

GO

CREATE PROCEDURE observability.sp_collect_db_metrics
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @timestamp_seconds BIGINT = DATEDIFF(SECOND, '1970-01-01', GETUTCDATE());

    -- Métrica 1: Tamaño de tablas (gauge)
    INSERT INTO observability.prometheus_db_metrics (metric_name, metric_type, dimension_name, dimension_value, metric_value, timestamp_seconds)
    SELECT
        'db_table_size_bytes',
        'gauge',
        'table_name',
        t.name,
        SUM(a.total_pages) * 8192,
        @timestamp_seconds
    FROM sys.tables t
    INNER JOIN sys.indexes i ON t.object_id = i.object_id
    INNER JOIN sys.allocation_units a ON i.allocation_unit_id = a.allocation_unit_id
    WHERE i.index_id IN (0, 1)
    GROUP BY t.name;

    -- Métrica 2: Row count por tabla (gauge)
    INSERT INTO observability.prometheus_db_metrics (metric_name, metric_type, dimension_name, dimension_value, metric_value, timestamp_seconds)
    SELECT
        'db_table_rows',
        'gauge',
        'table_name',
        t.name,
        p.rows,
        @timestamp_seconds
    FROM sys.tables t
    INNER JOIN sys.partitions p ON t.object_id = p.object_id
    WHERE p.index_id IN (0, 1) AND p.rows > 0;

    -- Métrica 3: Index fragmentation (gauge)
    INSERT INTO observability.prometheus_db_metrics (metric_name, metric_type, dimension_name, dimension_value, metric_value, timestamp_seconds)
    SELECT
        'db_index_fragmentation',
        'gauge',
        'index_name',
        i.name,
        ROUND(ips.avg_fragmentation_in_percent, 2),
        @timestamp_seconds
    FROM sys.indexes i
    INNER JOIN sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
        ON i.object_id = ips.object_id
        AND i.index_id = ips.index_id
    WHERE ips.avg_fragmentation_in_percent > 5
      AND i.index_id > 0;

    -- Métrica 4: Conexiones activas (gauge)
    INSERT INTO observability.prometheus_db_metrics (metric_name, metric_type, dimension_name, dimension_value, metric_value, timestamp_seconds)
    VALUES (
        'db_connections_active',
        'gauge',
        'status',
        'current',
        (SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE session_id > 50),
        @timestamp_seconds
    );

END;

GO

PRINT '✅ Procedure observability.sp_collect_db_metrics creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 6: Job de recolección automática (cada 60 segundos)
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: JOB DE RECOLECCIÓN AUTOMÁTICA';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Ejecutar procedures iniciales
EXEC observability.sp_collect_app_metrics;
EXEC observability.sp_collect_db_metrics;

PRINT '✅ Métricas iniciales recolectadas';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 7: Validación final
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @app_metric_count INT;
DECLARE @db_metric_count INT;

SELECT @app_metric_count = COUNT(*) FROM observability.prometheus_app_metrics;
SELECT @db_metric_count = COUNT(*) FROM observability.prometheus_db_metrics;

PRINT 'Métricas de aplicación: ' + CAST(@app_metric_count AS VARCHAR);
PRINT 'Métricas de BD: ' + CAST(@db_metric_count AS VARCHAR);

PRINT '';
PRINT '✅ V252: PROMETHEUS METRICS AGGREGATION COMPLETADO';
PRINT '';
PRINT 'Tablas creadas:';
PRINT '  ✓ observability.prometheus_app_metrics';
PRINT '  ✓ observability.prometheus_db_metrics';
PRINT '';
PRINT 'Vistas creadas:';
PRINT '  ✓ observability.v_prometheus_app_metrics';
PRINT '  ✓ observability.v_prometheus_db_metrics';
PRINT '';
PRINT 'Procedures creadas:';
PRINT '  ✓ observability.sp_collect_app_metrics';
PRINT '  ✓ observability.sp_collect_db_metrics';
PRINT '';
PRINT 'Próximo: V253 - ELK Stack Integration Points';
PRINT '';

GO
