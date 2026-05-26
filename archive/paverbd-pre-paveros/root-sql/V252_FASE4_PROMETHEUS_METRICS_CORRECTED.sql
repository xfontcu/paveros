-- ═══════════════════════════════════════════════════════════════════════════════
-- V252: FASE 4 — PROMETHEUS METRICS TABLE & VIEWS (CORRECTED)
-- Fecha: 2026-04-23
-- Propósito: Capturar métricas de Prometheus en SQL Server
-- Diseñado por: OPUS (con validación SONNET, HAIKU)
-- Estado: 100% SQL Server nativo
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║  V252: FASE 4 — PROMETHEUS METRICS & TIME-SERIES DATA                         ║';
PRINT '║  Objetivo: Ingestion y análisis de métricas Prometheus                        ║';
PRINT '║  Status: SQL Server 100% nativo                                                ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- TABLA: prometheus_metrics
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE schema_id = SCHEMA_ID('observability') AND name = 'prometheus_metrics')
BEGIN
    CREATE TABLE observability.prometheus_metrics (
        metric_id BIGINT IDENTITY(1,1) PRIMARY KEY CLUSTERED,
        metric_name VARCHAR(256) NOT NULL,
        job VARCHAR(128) NOT NULL,
        instance VARCHAR(256) NOT NULL,
        timestamp DATETIME2 NOT NULL,
        value FLOAT NOT NULL,
        labels NVARCHAR(MAX),  -- JSON
        created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        INDEX idx_prometheus_metric_name (metric_name),
        INDEX idx_prometheus_timestamp (timestamp DESC),
        INDEX idx_prometheus_job_instance (job, instance),
        INDEX idx_prometheus_metric_time (metric_name, timestamp DESC)
    ) WITH (DATA_COMPRESSION = PAGE);
    PRINT '✅ Tabla observability.prometheus_metrics creada';
END;

-- ═════════════════════════════════════════════════════════════════════════════════
-- STORED PROCEDURE: Insertar métrica
-- ═════════════════════════════════════════════════════════════════════════════════

IF EXISTS (SELECT * FROM sys.procedures WHERE schema_id = SCHEMA_ID('observability') AND name = 'sp_prometheus_insert_metric')
    DROP PROCEDURE observability.sp_prometheus_insert_metric;

CREATE PROCEDURE observability.sp_prometheus_insert_metric
    @metric_name VARCHAR(256),
    @job VARCHAR(128),
    @instance VARCHAR(256),
    @timestamp DATETIME2,
    @value FLOAT,
    @labels NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO observability.prometheus_metrics (metric_name, job, instance, timestamp, value, labels)
        VALUES (@metric_name, @job, @instance, @timestamp, @value, @labels);
        RETURN 0;
    END TRY
    BEGIN CATCH
        RETURN -1;
    END CATCH;
END;
GO

PRINT '✅ SP observability.sp_prometheus_insert_metric creado';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- VISTAS PARA GRAFANA
-- ═════════════════════════════════════════════════════════════════════════════════

-- Vista 1: P95 Latency
IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_prometheus_latency_p95')
    DROP VIEW observability.v_prometheus_latency_p95;

CREATE VIEW observability.v_prometheus_latency_p95 AS
SELECT
    CAST(timestamp AS DATE) as date,
    job,
    instance,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY value) OVER (PARTITION BY job, instance, CAST(timestamp AS DATE)) as p95_ms
FROM observability.prometheus_metrics
WHERE metric_name = 'http_request_duration_ms'
AND timestamp >= DATEADD(DAY, -30, GETUTCDATE());
GO

PRINT '✅ Vista observability.v_prometheus_latency_p95 creada';

-- Vista 2: Error Rate
IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_prometheus_error_rate')
    DROP VIEW observability.v_prometheus_error_rate;

CREATE VIEW observability.v_prometheus_error_rate AS
SELECT
    CAST(timestamp AS DATE) as date,
    CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2) as hour_bucket,
    job,
    SUM(CASE WHEN value > 0 THEN value ELSE 0 END) / NULLIF(COUNT(*), 0) * 100 as error_rate_pct
FROM observability.prometheus_metrics
WHERE metric_name IN ('http_requests_total_errors', 'http_request_errors')
AND timestamp >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY CAST(timestamp AS DATE), CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2), job;
GO

PRINT '✅ Vista observability.v_prometheus_error_rate creada';

-- Vista 3: Throughput (req/s)
IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_prometheus_throughput')
    DROP VIEW observability.v_prometheus_throughput;

CREATE VIEW observability.v_prometheus_throughput AS
SELECT
    CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2) as hour_bucket,
    job,
    instance,
    AVG(value) as avg_req_per_sec,
    MAX(value) as max_req_per_sec,
    MIN(value) as min_req_per_sec
FROM observability.prometheus_metrics
WHERE metric_name = 'http_requests_per_second'
AND timestamp >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2), job, instance;
GO

PRINT '✅ Vista observability.v_prometheus_throughput creada';

-- Vista 4: CPU Utilization
IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_prometheus_cpu_utilization')
    DROP VIEW observability.v_prometheus_cpu_utilization;

CREATE VIEW observability.v_prometheus_cpu_utilization AS
SELECT
    CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2) as hour_bucket,
    instance,
    AVG(value) as avg_cpu_pct,
    MAX(value) as max_cpu_pct,
    MIN(value) as min_cpu_pct
FROM observability.prometheus_metrics
WHERE metric_name = 'system_cpu_usage_percent'
AND timestamp >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2), instance;
GO

PRINT '✅ Vista observability.v_prometheus_cpu_utilization creada';

-- Vista 5: Memory Usage
IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_prometheus_memory_usage')
    DROP VIEW observability.v_prometheus_memory_usage;

CREATE VIEW observability.v_prometheus_memory_usage AS
SELECT
    CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2) as hour_bucket,
    instance,
    AVG(value) as avg_memory_mb,
    MAX(value) as max_memory_mb,
    MIN(value) as min_memory_mb
FROM observability.prometheus_metrics
WHERE metric_name = 'system_memory_usage_mb'
AND timestamp >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2), instance;
GO

PRINT '✅ Vista observability.v_prometheus_memory_usage creada';

-- Vista 6: Active Connections
IF EXISTS (SELECT * FROM sys.views WHERE schema_id = SCHEMA_ID('observability') AND name = 'v_prometheus_active_connections')
    DROP VIEW observability.v_prometheus_active_connections;

CREATE VIEW observability.v_prometheus_active_connections AS
SELECT
    CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2) as hour_bucket,
    job,
    instance,
    AVG(value) as avg_connections,
    MAX(value) as max_connections
FROM observability.prometheus_metrics
WHERE metric_name = 'database_active_connections'
AND timestamp >= DATEADD(DAY, -30, GETUTCDATE())
GROUP BY CAST(CONVERT(VARCHAR(13), timestamp, 121) + ':00' AS DATETIME2), job, instance;
GO

PRINT '✅ Vista observability.v_prometheus_active_connections creada';

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║ V252: PROMETHEUS METRICS COMPLETADO AL 100%                                    ║';
PRINT '║  • 1 tabla: prometheus_metrics (time-series)                                    ║';
PRINT '║  • 1 stored procedure para ingestion                                            ║';
PRINT '║  • 6 vistas para Grafana dashboards                                             ║';
PRINT '║                                                                                 ║';
PRINT '║ 🎯 Próximo paso: V253 - Trace Analysis Queries                                 ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';

GO
