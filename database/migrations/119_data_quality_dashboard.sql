/*
 * Migration 119 — Data Quality Dashboard
 * Creates v_data_quality_report view for comprehensive data quality analysis.
 *
 * Checks: empty tables, missing FKs, stock alerts, wear alerts, orphaned data,
 * data freshness, duplicate codes, missing required fields.
 */

-- ============================================================================
-- VIEW: dbo.v_data_quality_report
-- Comprehensive data quality report across all critical PaverBD tables
-- ============================================================================

IF OBJECT_ID('dbo.v_data_quality_report', 'V') IS NOT NULL
    DROP VIEW dbo.v_data_quality_report;
GO

CREATE VIEW dbo.v_data_quality_report AS

-- 1. Tables with zero data (should have data in production)
SELECT
    'empty_table' AS check_type,
    'warning' AS severity,
    s.name + '.' + t.name AS entity,
    'Tabla vacia - sin datos de produccion' AS message,
    0 AS value,
    GETDATE() AS checked_at
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE t.name NOT LIKE '%History%'
  AND t.name NOT LIKE '%shadow%'
  AND t.name NOT LIKE '%archive%'
  AND t.name NOT LIKE '%temp%'
  AND t.name NOT LIKE '%backup%'
  AND t.is_ms_shipped = 0
  AND t.temporal_type <> 1  -- exclude temporal history tables
GROUP BY s.name, t.name
HAVING SUM(p.rows) = 0

UNION ALL

-- 2. Active work orders without die (for mecanizado/afilado types)
SELECT
    'missing_fk' AS check_type,
    'warning' AS severity,
    'maintenance.work_orders' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' OTs activas sin troquel asignado' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM maintenance.work_orders
WHERE is_active = 1
  AND die_id IS NULL
  AND maintenance_type IN ('mecanizado', 'afilado')
HAVING COUNT(*) > 0

UNION ALL

-- 3. Active staff without department
SELECT
    'missing_data' AS check_type,
    'info' AS severity,
    'box00_adn.staff' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' empleados activos sin departamento' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM box00_adn.staff
WHERE is_active = 1
  AND department_id IS NULL
HAVING COUNT(*) > 0

UNION ALL

-- 4. Dies without die_number
SELECT
    'missing_data' AS check_type,
    'warning' AS severity,
    'engineering.dies' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' troqueles sin numero asignado' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM engineering.dies
WHERE die_number IS NULL OR die_number = ''
HAVING COUNT(*) > 0

UNION ALL

-- 5. Machines without company assignment
SELECT
    'missing_fk' AS check_type,
    'warning' AS severity,
    'master.machines' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' maquinas sin empresa asignada' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM master.machines
WHERE company_id IS NULL
  AND is_active = 1
HAVING COUNT(*) > 0

UNION ALL

-- 6. Manufacturing orders without die
SELECT
    'missing_fk' AS check_type,
    'info' AS severity,
    'maintenance.manufacturing_orders' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' OFs sin troquel vinculado' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM maintenance.manufacturing_orders
WHERE die_id IS NULL
  AND status NOT IN ('completada', 'cancelada', 'cancelled')
HAVING COUNT(*) > 0

UNION ALL

-- 7. Die wear counters above sharpening threshold (>80%)
SELECT
    'wear_alert' AS check_type,
    'critical' AS severity,
    'engineering.die_wear_counters' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' troqueles con desgaste >80% del umbral' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM engineering.die_wear_counters
WHERE hits_before_sharpen > 0
  AND hits_since_sharpen > hits_before_sharpen * 0.8
HAVING COUNT(*) > 0

UNION ALL

-- 8. Products without customer assignment
SELECT
    'missing_fk' AS check_type,
    'info' AS severity,
    'engineering.products' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' productos sin cliente asignado' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM engineering.products
WHERE customer_id IS NULL
HAVING COUNT(*) > 0

UNION ALL

-- 9. Suppliers without contact info
SELECT
    'missing_data' AS check_type,
    'info' AS severity,
    'master.suppliers' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' proveedores sin email ni telefono' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM master.suppliers
WHERE (contact_email IS NULL OR contact_email = '')
  AND (contact_phone IS NULL OR contact_phone = '')
  AND is_active = 1
HAVING COUNT(*) > 0

UNION ALL

-- 10. Table row counts for critical tables (data freshness indicator)
SELECT
    'row_count' AS check_type,
    'info' AS severity,
    s.name + '.' + t.name AS entity,
    CAST(SUM(p.rows) AS VARCHAR(20)) + ' registros' AS message,
    CAST(SUM(p.rows) AS INT) AS value,
    GETDATE() AS checked_at
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE CONCAT(s.name, '.', t.name) IN (
    'engineering.dies',
    'maintenance.work_orders',
    'maintenance.manufacturing_orders',
    'master.machines',
    'box00_adn.staff',
    'engineering.products',
    'production.production_orders',
    'master.suppliers',
    'maintenance.spare_part_inventory'
)
GROUP BY s.name, t.name

UNION ALL

-- 11. Duplicate die numbers
SELECT
    'duplicate' AS check_type,
    'critical' AS severity,
    'engineering.dies' AS entity,
    'Numero duplicado: ' + die_number + ' (' + CAST(COUNT(*) AS VARCHAR(10)) + ' veces)' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM engineering.dies
WHERE die_number IS NOT NULL AND die_number <> ''
GROUP BY die_number
HAVING COUNT(*) > 1

UNION ALL

-- 12. Production orders with zero or negative quantities
SELECT
    'data_integrity' AS check_type,
    'warning' AS severity,
    'production.production_orders' AS entity,
    CAST(COUNT(*) AS VARCHAR(20)) + ' ordenes con cantidad <= 0' AS message,
    COUNT(*) AS value,
    GETDATE() AS checked_at
FROM production.production_orders
WHERE quantity_ordered <= 0
HAVING COUNT(*) > 0
GO

-- ============================================================================
-- VIEW: dbo.v_data_quality_score
-- Overall data quality score (0-100) based on weighted checks
-- ============================================================================

IF OBJECT_ID('dbo.v_data_quality_score', 'V') IS NOT NULL
    DROP VIEW dbo.v_data_quality_score;
GO

CREATE VIEW dbo.v_data_quality_score AS
SELECT
    -- Base score 100, subtract points per issue type
    CAST(GREATEST(0,
        100
        - (SELECT ISNULL(COUNT(*), 0) * 2 FROM dbo.v_data_quality_report WHERE check_type = 'empty_table')
        - (SELECT ISNULL(SUM(value), 0) FROM dbo.v_data_quality_report WHERE check_type = 'missing_fk' AND severity = 'warning')
        - (SELECT ISNULL(SUM(value), 0) * 2 FROM dbo.v_data_quality_report WHERE check_type = 'missing_fk' AND severity = 'critical')
        - (SELECT ISNULL(SUM(value), 0) * 3 FROM dbo.v_data_quality_report WHERE check_type = 'duplicate' AND severity = 'critical')
        - (SELECT ISNULL(SUM(value), 0) FROM dbo.v_data_quality_report WHERE check_type = 'wear_alert')
        - (SELECT ISNULL(SUM(value), 0) FROM dbo.v_data_quality_report WHERE check_type = 'data_integrity')
    ) AS INT) AS score,
    (SELECT COUNT(*) FROM dbo.v_data_quality_report WHERE severity = 'critical') AS critical_count,
    (SELECT COUNT(*) FROM dbo.v_data_quality_report WHERE severity = 'warning') AS warning_count,
    (SELECT COUNT(*) FROM dbo.v_data_quality_report WHERE severity = 'info') AS info_count,
    (SELECT COUNT(*) FROM dbo.v_data_quality_report) AS total_checks,
    GETDATE() AS computed_at
GO

PRINT '=== Migration 119: Data Quality Dashboard views created ==='
GO
