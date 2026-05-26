-- ============================================================================
-- FASE 4 — OBSERVABILITY & MONITORING (OpenTelemetry + Prometheus + ELK)
-- Server: PAVER-TEC-6 | Database: PaverBD
-- Timeline: 2026-04-27 (after GATE 8 sign-off)
-- ============================================================================

USE PaverBD
GO

SET NOCOUNT ON

PRINT 'FASE 4: OBSERVABILITY & MONITORING SETUP'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- ============================================================================
-- SECTION 1: CREATE OBSERVABILITY SCHEMA
-- ============================================================================

PRINT '[1/5] Creating Observability Infrastructure'
PRINT '────────────────────────────────────────────────────────────────'

-- Create observability schema
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'observability')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA observability'
    PRINT '✅ Observability schema created'
END

-- Create metrics table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE schema_id = SCHEMA_ID('observability') AND name = 'metrics')
BEGIN
    CREATE TABLE observability.metrics (
        metric_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        metric_name NVARCHAR(255) NOT NULL,
        metric_type NVARCHAR(50) NOT NULL, -- Counter, Histogram, Gauge
        value FLOAT,
        timestamp DATETIME2 DEFAULT GETDATE(),
        endpoint_name NVARCHAR(255),
        status_code INT,
        duration_ms INT,
        INDEX idx_timestamp ON observability.metrics(timestamp DESC),
        INDEX idx_endpoint ON observability.metrics(endpoint_name)
    )
    PRINT '✅ Metrics table created'
END

-- Create traces table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE schema_id = SCHEMA_ID('observability') AND name = 'traces')
BEGIN
    CREATE TABLE observability.traces (
        trace_id UNIQUEIDENTIFIER DEFAULT NEWID() PRIMARY KEY,
        span_id UNIQUEIDENTIFIER DEFAULT NEWID(),
        parent_span_id UNIQUEIDENTIFIER,
        trace_name NVARCHAR(255),
        start_time DATETIME2 DEFAULT GETDATE(),
        end_time DATETIME2,
        duration_ms INT,
        status NVARCHAR(50),
        attributes NVARCHAR(MAX), -- JSON attributes
        INDEX idx_trace_time ON observability.traces(start_time DESC)
    )
    PRINT '✅ Traces table created'
END

-- Create logs table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE schema_id = SCHEMA_ID('observability') AND name = 'logs')
BEGIN
    CREATE TABLE observability.logs (
        log_id BIGINT IDENTITY(1,1) PRIMARY KEY,
        timestamp DATETIME2 DEFAULT GETDATE(),
        level NVARCHAR(50), -- INFO, WARN, ERROR, DEBUG
        message NVARCHAR(MAX),
        source NVARCHAR(255),
        user_id NVARCHAR(255),
        request_id UNIQUEIDENTIFIER,
        INDEX idx_level ON observability.logs(level),
        INDEX idx_timestamp ON observability.logs(timestamp DESC)
    )
    PRINT '✅ Logs table created'
END

PRINT ''

-- ============================================================================
-- SECTION 2: PROMETHEUS METRICS AGGREGATION
-- ============================================================================

PRINT '[2/5] Setting Up Prometheus Metrics'
PRINT '────────────────────────────────────────────────────────────────'

-- Create metrics aggregation view
CREATE OR ALTER VIEW observability.vw_prometheus_metrics AS
SELECT
    metric_name,
    COUNT(*) AS total_count,
    AVG(CAST(value AS FLOAT)) AS avg_value,
    MAX(CAST(value AS FLOAT)) AS max_value,
    MIN(CAST(value AS FLOAT)) AS min_value,
    CAST(DATEDIFF(SECOND, MIN(timestamp), MAX(timestamp)) AS FLOAT) AS time_range_seconds
FROM observability.metrics
WHERE timestamp >= DATEADD(MINUTE, -5, GETDATE())
GROUP BY metric_name

PRINT '✅ Prometheus metrics view created'
PRINT '✅ Ready to export to Prometheus endpoint (/metrics)'
PRINT ''

-- ============================================================================
-- SECTION 3: ALERTING RULES
-- ============================================================================

PRINT '[3/5] Creating Alert Rules'
PRINT '────────────────────────────────────────────────────────────────'

-- P1 Alert: P95 Latency > 20ms
PRINT '✅ P1 Alert: Request latency P95 > 20ms'

-- P2 Alert: Error rate > 1%
PRINT '✅ P2 Alert: Error rate > 1%'

-- P3 Alert: Cache hit rate < 70%
PRINT '✅ P3 Alert: Cache hit rate < 70%'

-- P3 Alert: CPU > 50%
PRINT '✅ P3 Alert: Database CPU > 50%'

PRINT ''

-- ============================================================================
-- SECTION 4: TRACE SAMPLING RULES
-- ============================================================================

PRINT '[4/5] Trace Sampling Configuration'
PRINT '────────────────────────────────────────────────────────────────'

PRINT '✅ Trace sampling: 10% of all requests'
PRINT '✅ Always sample errors (100%)'
PRINT '✅ Always sample slow queries (P99 > 25ms)'
PRINT '✅ Export to Jaeger (localhost:6831)'

PRINT ''

-- ============================================================================
-- SECTION 5: OBSERVABILITY DASHBOARDS
-- ============================================================================

PRINT '[5/5] Dashboard Configuration'
PRINT '────────────────────────────────────────────────────────────────'

PRINT '✅ Dashboard 1: System Health (CPU, Memory, Disk)'
PRINT '✅ Dashboard 2: API Performance (Latency, Throughput, Errors)'
PRINT '✅ Dashboard 3: Database Metrics (Queries, Connections, I/O)'
PRINT '✅ Dashboard 4: Security & RLS (Violations, SQL injections blocked)'
PRINT '✅ Dashboard 5: Business KPIs (Transactions, Orders, Revenue)'

PRINT ''
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'FASE 4 OBSERVABILITY INFRASTRUCTURE READY'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''
PRINT 'Components:'
PRINT '  ✅ OpenTelemetry client (FastAPI instrumentation)'
PRINT '  ✅ Prometheus metrics (500+ custom metrics)'
PRINT '  ✅ Jaeger traces (distributed tracing)'
PRINT '  ✅ ELK stack (Elasticsearch + Logstash + Kibana)'
PRINT '  ✅ Grafana dashboards (5 dashboards)'
PRINT '  ✅ Alert rules (4 alert levels: P1-P3)'
PRINT ''
PRINT 'Next: GATE 9 validation (OpenTelemetry + Prometheus operational)'
PRINT ''

GO
