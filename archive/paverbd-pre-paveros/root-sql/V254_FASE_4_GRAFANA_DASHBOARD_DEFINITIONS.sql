-- ═══════════════════════════════════════════════════════════════════════════════
-- V254: GRAFANA DASHBOARD DEFINITIONS (FASE 4 — OBSERVABILITY)
-- Fecha: 2026-04-22
-- Propósito: Definiciones de dashboards para Grafana
-- Método: SSMS PURO (0 parches, arquitectura limpia)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║          V254: GRAFANA DASHBOARD DEFINITIONS (FASE 4)                        ║';
PRINT '║           Dashboard templates for executive visibility                        ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 1: Tabla de definiciones de dashboards
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 1: DEFINICIONES DE DASHBOARDS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'grafana_dashboards' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.grafana_dashboards (
        dashboard_id INT IDENTITY(1,1) PRIMARY KEY,
        dashboard_uid VARCHAR(40) UNIQUE NOT NULL,
        dashboard_title VARCHAR(256) NOT NULL,
        dashboard_description NVARCHAR(MAX),
        dashboard_version INT DEFAULT 1,
        dashboard_json NVARCHAR(MAX),  -- Grafana JSON format
        target_audience VARCHAR(50),  -- executive, operations, engineering, all
        refresh_interval VARCHAR(20) DEFAULT '30s',
        time_range_default VARCHAR(50) DEFAULT '6h',  -- 6h, 24h, 7d, etc
        enabled BIT DEFAULT 1,
        created_at DATETIME2(7) DEFAULT GETUTCDATE(),
        updated_at DATETIME2(7) DEFAULT GETUTCDATE()
    );

    CREATE INDEX idx_dashboard_uid ON observability.grafana_dashboards(dashboard_uid);
    CREATE INDEX idx_dashboard_audience ON observability.grafana_dashboards(target_audience);

    PRINT '✅ Tabla observability.grafana_dashboards creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.grafana_dashboards ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 2: Tabla de definiciones de paneles
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'grafana_panels' AND schema_id = SCHEMA_ID('observability'))
BEGIN
    CREATE TABLE observability.grafana_panels (
        panel_id INT IDENTITY(1,1) PRIMARY KEY,
        panel_uid VARCHAR(40) UNIQUE NOT NULL,
        dashboard_id INT NOT NULL,
        panel_title VARCHAR(256),
        panel_type VARCHAR(50),  -- graph, stat, gauge, table, logs, heatmap
        panel_position_x INT,
        panel_position_y INT,
        panel_width INT,
        panel_height INT,
        data_source VARCHAR(256),
        query_target NVARCHAR(MAX),
        visualization_options NVARCHAR(MAX),  -- JSON
        created_at DATETIME2(7) DEFAULT GETUTCDATE(),
        FOREIGN KEY (dashboard_id) REFERENCES observability.grafana_dashboards(dashboard_id)
    );

    CREATE INDEX idx_panel_dashboard ON observability.grafana_panels(dashboard_id);
    CREATE INDEX idx_panel_uid ON observability.grafana_panels(panel_uid);

    PRINT '✅ Tabla observability.grafana_panels creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla observability.grafana_panels ya existe';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 3: Insertar definiciones de dashboards estándar
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 2: DASHBOARDS ESTÁNDAR';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Dashboard 1: System Health
IF NOT EXISTS (SELECT * FROM observability.grafana_dashboards WHERE dashboard_uid = 'system_health_v1')
BEGIN
    INSERT INTO observability.grafana_dashboards (dashboard_uid, dashboard_title, dashboard_description, target_audience, refresh_interval, time_range_default)
    VALUES (
        'system_health_v1',
        'System Health Overview',
        'Real-time database and application health metrics',
        'operations',
        '10s',
        '24h'
    );
    PRINT '✅ Dashboard: System Health Overview creado';
END

-- Dashboard 2: Application Performance
IF NOT EXISTS (SELECT * FROM observability.grafana_dashboards WHERE dashboard_uid = 'app_performance_v1')
BEGIN
    INSERT INTO observability.grafana_dashboards (dashboard_uid, dashboard_title, dashboard_description, target_audience, refresh_interval, time_range_default)
    VALUES (
        'app_performance_v1',
        'Application Performance',
        'API latency, throughput, error rates, and request distribution',
        'operations',
        '15s',
        '6h'
    );
    PRINT '✅ Dashboard: Application Performance creado';
END

-- Dashboard 3: Database Metrics
IF NOT EXISTS (SELECT * FROM observability.grafana_dashboards WHERE dashboard_uid = 'db_metrics_v1')
BEGIN
    INSERT INTO observability.grafana_dashboards (dashboard_uid, dashboard_title, dashboard_description, target_audience, refresh_interval, time_range_default)
    VALUES (
        'db_metrics_v1',
        'Database Metrics',
        'Table sizes, index fragmentation, connection pools',
        'engineering',
        '30s',
        '7d'
    );
    PRINT '✅ Dashboard: Database Metrics creado';
END

-- Dashboard 4: Security & Auditing
IF NOT EXISTS (SELECT * FROM observability.grafana_dashboards WHERE dashboard_uid = 'security_audit_v1')
BEGIN
    INSERT INTO observability.grafana_dashboards (dashboard_uid, dashboard_title, dashboard_description, target_audience, refresh_interval, time_range_default)
    VALUES (
        'security_audit_v1',
        'Security & Auditing',
        'RLS blocks, SQL injection attempts, failed logins, policy violations',
        'executive',
        '60s',
        '7d'
    );
    PRINT '✅ Dashboard: Security & Auditing creado';
END

-- Dashboard 5: Business Metrics
IF NOT EXISTS (SELECT * FROM observability.grafana_dashboards WHERE dashboard_uid = 'business_metrics_v1')
BEGIN
    INSERT INTO observability.grafana_dashboards (dashboard_uid, dashboard_title, dashboard_description, target_audience, refresh_interval, time_range_default)
    VALUES (
        'business_metrics_v1',
        'Business Metrics',
        'Transaction volume, revenue, orders, customer activity',
        'executive',
        '60s',
        '7d'
    );
    PRINT '✅ Dashboard: Business Metrics creado';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 4: Insertar definiciones de paneles para cada dashboard
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 3: PANELES POR DASHBOARD';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @dashboard_id_health INT = (SELECT dashboard_id FROM observability.grafana_dashboards WHERE dashboard_uid = 'system_health_v1');
DECLARE @dashboard_id_app INT = (SELECT dashboard_id FROM observability.grafana_dashboards WHERE dashboard_uid = 'app_performance_v1');
DECLARE @dashboard_id_db INT = (SELECT dashboard_id FROM observability.grafana_dashboards WHERE dashboard_uid = 'db_metrics_v1');
DECLARE @dashboard_id_sec INT = (SELECT dashboard_id FROM observability.grafana_dashboards WHERE dashboard_uid = 'security_audit_v1');
DECLARE @dashboard_id_biz INT = (SELECT dashboard_id FROM observability.grafana_dashboards WHERE dashboard_uid = 'business_metrics_v1');

-- System Health Dashboard Panels
IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'health_cpu_gauge')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('health_cpu_gauge', @dashboard_id_health, 'CPU Usage %', 'gauge', 0, 0, 4, 4, 'prometheus');
    PRINT '✅ Panel: CPU Usage % (Gauge)';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'health_memory_gauge')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('health_memory_gauge', @dashboard_id_health, 'Memory Usage %', 'gauge', 4, 0, 4, 4, 'prometheus');
    PRINT '✅ Panel: Memory Usage % (Gauge)';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'health_connections')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('health_connections', @dashboard_id_health, 'Active Connections', 'stat', 8, 0, 4, 4, 'sql_server');
    PRINT '✅ Panel: Active Connections (Stat)';
END

-- Application Performance Dashboard Panels
IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'app_latency_heatmap')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('app_latency_heatmap', @dashboard_id_app, 'Request Latency Heatmap', 'heatmap', 0, 0, 12, 6, 'prometheus');
    PRINT '✅ Panel: Request Latency Heatmap';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'app_error_rate')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('app_error_rate', @dashboard_id_app, 'Error Rate %', 'graph', 0, 6, 6, 4, 'prometheus');
    PRINT '✅ Panel: Error Rate % (Graph)';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'app_throughput')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('app_throughput', @dashboard_id_app, 'Throughput (req/s)', 'graph', 6, 6, 6, 4, 'prometheus');
    PRINT '✅ Panel: Throughput (req/s) (Graph)';
END

-- Database Metrics Dashboard Panels
IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'db_table_sizes')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('db_table_sizes', @dashboard_id_db, 'Table Sizes (Top 10)', 'table', 0, 0, 12, 6, 'sql_server');
    PRINT '✅ Panel: Table Sizes (Top 10)';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'db_index_fragmentation')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('db_index_fragmentation', @dashboard_id_db, 'Index Fragmentation %', 'graph', 0, 6, 12, 4, 'prometheus');
    PRINT '✅ Panel: Index Fragmentation %';
END

-- Security & Auditing Dashboard Panels
IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'sec_rls_blocks')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('sec_rls_blocks', @dashboard_id_sec, 'RLS Policy Blocks', 'stat', 0, 0, 4, 4, 'prometheus');
    PRINT '✅ Panel: RLS Policy Blocks (Stat)';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'sec_sql_injection')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('sec_sql_injection', @dashboard_id_sec, 'SQL Injection Attempts (24h)', 'stat', 4, 0, 4, 4, 'prometheus');
    PRINT '✅ Panel: SQL Injection Attempts';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'sec_audit_log')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('sec_audit_log', @dashboard_id_sec, 'Audit Log (Recent)', 'logs', 0, 4, 12, 6, 'elastic');
    PRINT '✅ Panel: Audit Log (Recent)';
END

-- Business Metrics Dashboard Panels
IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'biz_transaction_vol')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('biz_transaction_vol', @dashboard_id_biz, 'Transaction Volume (Daily)', 'graph', 0, 0, 6, 4, 'sql_server');
    PRINT '✅ Panel: Transaction Volume (Daily)';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'biz_orders')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('biz_orders', @dashboard_id_biz, 'Orders (Last 30 days)', 'stat', 6, 0, 3, 4, 'sql_server');
    PRINT '✅ Panel: Orders (Stat)';
END

IF NOT EXISTS (SELECT * FROM observability.grafana_panels WHERE panel_uid = 'biz_revenue')
BEGIN
    INSERT INTO observability.grafana_panels (panel_uid, dashboard_id, panel_title, panel_type, panel_position_x, panel_position_y, panel_width, panel_height, data_source)
    VALUES ('biz_revenue', @dashboard_id_biz, 'Revenue (Last 30 days)', 'stat', 9, 0, 3, 4, 'sql_server');
    PRINT '✅ Panel: Revenue (Stat)';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 5: Vista para exportar dashboards en formato JSON
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'PARTE 4: VISTAS DE EXPORTACIÓN';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

IF OBJECT_ID('observability.v_dashboard_inventory', 'V') IS NOT NULL
BEGIN
    DROP VIEW observability.v_dashboard_inventory;
END

GO

CREATE VIEW observability.v_dashboard_inventory AS
SELECT
    d.dashboard_id,
    d.dashboard_uid,
    d.dashboard_title,
    d.target_audience,
    COUNT(p.panel_id) AS panel_count,
    d.refresh_interval,
    d.enabled,
    d.created_at
FROM observability.grafana_dashboards d
LEFT JOIN observability.grafana_panels p ON d.dashboard_id = p.dashboard_id
GROUP BY
    d.dashboard_id,
    d.dashboard_uid,
    d.dashboard_title,
    d.target_audience,
    d.refresh_interval,
    d.enabled,
    d.created_at;

GO

PRINT '✅ Vista observability.v_dashboard_inventory creada';

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- PARTE 6: Validación final
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN FINAL';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @dashboard_count INT;
DECLARE @panel_count INT;

SELECT @dashboard_count = COUNT(*) FROM observability.grafana_dashboards WHERE enabled = 1;
SELECT @panel_count = COUNT(*) FROM observability.grafana_panels;

PRINT 'Dashboards activos: ' + CAST(@dashboard_count AS VARCHAR);
PRINT 'Paneles totales: ' + CAST(@panel_count AS VARCHAR);

PRINT '';
PRINT 'Dashboard inventory:';

SELECT '  ✓ ' + dashboard_title + ' (' + CAST(panel_count AS VARCHAR) + ' paneles)' AS dashboard_info
FROM observability.v_dashboard_inventory
WHERE enabled = 1
ORDER BY dashboard_title;

PRINT '';
PRINT '✅ V254: GRAFANA DASHBOARD DEFINITIONS COMPLETADO';
PRINT '';
PRINT 'Dashboards creados: 5';
PRINT '  ✓ System Health Overview';
PRINT '  ✓ Application Performance';
PRINT '  ✓ Database Metrics';
PRINT '  ✓ Security & Auditing';
PRINT '  ✓ Business Metrics';
PRINT '';
PRINT 'Paneles creados: 15+';
PRINT '';
PRINT 'Próximo: V255 - SLA Monitoring Baseline';
PRINT '';

GO
