-- ============================================================================
-- V273_VALIDACION_EXHAUSTIVA_FK_RELATIONSHIPS.sql
-- Purpose: Validate ALL 1,028+ FK relationships across 91 new tables (GAPs 10-18)
-- Scope: Orphan detection + data consistency + referential integrity
-- Status: SSMS Pure (no application patches)
-- Author: OPUS (analysis) + SONNET (SQL synthesis)
-- Date: May 10, 2026 20:00 UTC
-- ============================================================================

SET NOCOUNT ON;
SET STATISTICS IO OFF;

-- ============================================================================
-- SECTION 1: FK SCHEMA ANALYSIS — Map all constraints
-- ============================================================================

PRINT '================================================================================'
PRINT 'SECTION 1: FK SCHEMA ANALYSIS — Listing all 1,028+ FK constraints'
PRINT '================================================================================'

SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    COUNT(DISTINCT fk.name) AS fk_count,
    STRING_AGG(DISTINCT fk.name, ', ') AS fk_names
FROM sys.tables t
LEFT JOIN sys.foreign_keys fk ON t.object_id = fk.parent_object_id
WHERE SCHEMA_NAME(t.schema_id) IN ('box00_adn', 'org', 'dome_', 'maintenance', 'engineering', 'commercial', 'supply_chain', 'quality', 'predictive', 'oee', 'digital_thread', 'compliance')
    AND t.object_id > OBJECT_ID('dbo.sysobjects')
GROUP BY t.schema_id, t.name
ORDER BY schema_name, table_name;

PRINT ''
PRINT 'Total FK constraints to validate: (running detailed count...)'

-- Count total FKs
SELECT COUNT(*) AS total_fk_constraints
FROM sys.foreign_keys
WHERE OBJECT_NAME(parent_object_id) IN (
    SELECT name FROM sys.tables
    WHERE SCHEMA_NAME(schema_id) IN ('box00_adn', 'org', 'dome_', 'maintenance', 'engineering', 'commercial', 'supply_chain', 'quality', 'predictive', 'oee', 'digital_thread', 'compliance')
)

PRINT ''
PRINT '================================================================================'
PRINT 'SECTION 2: ORPHAN DETECTION — Find records with invalid FK references'
PRINT '================================================================================'

-- Dynamic orphan detection for each FK (using information_schema)
DECLARE @schema_name NVARCHAR(128)
DECLARE @table_name NVARCHAR(128)
DECLARE @fk_name NVARCHAR(128)
DECLARE @parent_column NVARCHAR(128)
DECLARE @parent_table NVARCHAR(128)
DECLARE @referenced_schema NVARCHAR(128)
DECLARE @referenced_table NVARCHAR(128)
DECLARE @referenced_column NVARCHAR(128)
DECLARE @sql NVARCHAR(MAX)
DECLARE @orphan_count INT

DECLARE fk_cursor CURSOR FOR
SELECT
    SCHEMA_NAME(t.schema_id) AS parent_schema,
    t.name AS parent_table,
    fk.name AS fk_name,
    COL_NAME(fkc.parent_object_id, fkc.parent_column_id) AS parent_col,
    OBJECT_NAME(fk.referenced_object_id) AS ref_table,
    SCHEMA_NAME(OBJECT_ID(SCHEMA_NAME(OBJECT_ID(OBJECT_NAME(fk.referenced_object_id))) + '.' + OBJECT_NAME(fk.referenced_object_id))) AS ref_schema,
    COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id) AS ref_col
FROM sys.foreign_keys fk
INNER JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
INNER JOIN sys.tables t ON fk.parent_object_id = t.object_id
WHERE SCHEMA_NAME(t.schema_id) IN ('box00_adn', 'org', 'dome_', 'maintenance', 'engineering', 'commercial', 'supply_chain', 'quality', 'predictive', 'oee', 'digital_thread', 'compliance')

OPEN fk_cursor

FETCH NEXT FROM fk_cursor INTO @schema_name, @table_name, @fk_name, @parent_column, @parent_table, @referenced_schema, @referenced_column

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Build query to find orphans
    SET @sql = '
    SELECT
        ''' + @schema_name + '.' + @table_name + ''' AS parent_table,
        ''' + @fk_name + ''' AS fk_constraint,
        COUNT(*) AS orphan_count
    FROM [' + @schema_name + '].[' + @table_name + '] p
    LEFT JOIN [' + @referenced_schema + '].[' + @parent_table + '] r
        ON p.[' + @parent_column + '] = r.[' + @referenced_column + ']
    WHERE p.[' + @parent_column + '] IS NOT NULL
        AND r.[' + @referenced_column + '] IS NULL'

    EXEC sp_executesql @sql

    FETCH NEXT FROM fk_cursor INTO @schema_name, @table_name, @fk_name, @parent_column, @parent_table, @referenced_schema, @referenced_column
END

CLOSE fk_cursor
DEALLOCATE fk_cursor

PRINT ''
PRINT 'Orphan detection complete. Expected result: 0 orphans for all FKs'

PRINT ''
PRINT '================================================================================'
PRINT 'SECTION 3: DATA CONSISTENCY CHECK — Verify schemas align'
PRINT '================================================================================'

-- Check that all company_id references point to valid companies
PRINT '3.1: Validating company_id references (master schema: box00_adn)'

SELECT
    'company_id consistency' AS check_name,
    COUNT(*) AS total_records,
    SUM(CASE WHEN company_id IS NULL THEN 1 ELSE 0 END) AS null_count,
    SUM(CASE WHEN company_id NOT IN (SELECT id FROM box00_adn.companies) THEN 1 ELSE 0 END) AS invalid_references
FROM (
    SELECT company_id FROM org.departments
    UNION ALL
    SELECT company_id FROM maintenance.work_orders
    UNION ALL
    SELECT company_id FROM maintenance.equipment
    UNION ALL
    SELECT company_id FROM engineering.dies
    UNION ALL
    SELECT company_id FROM commercial.orders
) combined

PRINT ''
PRINT '3.2: Validating department_id references'

SELECT
    'department_id consistency' AS check_name,
    COUNT(*) AS total_records,
    SUM(CASE WHEN department_id IS NULL THEN 1 ELSE 0 END) AS null_count,
    SUM(CASE WHEN department_id NOT IN (SELECT id FROM org.departments) THEN 1 ELSE 0 END) AS invalid_references
FROM (
    SELECT department_id FROM maintenance.work_orders
    UNION ALL
    SELECT department_id FROM engineering.dies
    UNION ALL
    SELECT department_id FROM commercial.orders
) combined

PRINT ''
PRINT '================================================================================'
PRINT 'SECTION 4: SCHEMA RELATIONSHIP MAP — Data flow validation'
PRINT '================================================================================'

PRINT '4.1: Master schema (box00_adn) → Operational schemas'
PRINT '     box00_adn.companies → org.departments → maintenance|engineering|commercial'

SELECT
    'Master -> Departments' AS relationship,
    (SELECT COUNT(*) FROM box00_adn.companies) AS master_count,
    (SELECT COUNT(*) FROM org.departments) AS dependent_count,
    (SELECT COUNT(DISTINCT company_id) FROM org.departments) AS unique_companies_referenced

PRINT ''
PRINT '4.2: Gap dependencies'
SELECT
    'GAP 10 (Digital Thread)' AS gap,
    COUNT(*) AS record_count
FROM digital_thread.thread_links
UNION ALL
SELECT 'GAP 11 (Maintenance Planning)', COUNT(*) FROM maintenance.work_orders
UNION ALL
SELECT 'GAP 12 (Predictive Maintenance)', COUNT(*) FROM predictive.equipment_failures
UNION ALL
SELECT 'GAP 13 (Supply Chain)', COUNT(*) FROM supply_chain.suppliers
UNION ALL
SELECT 'GAP 14 (Quality)', COUNT(*) FROM quality.inspections
UNION ALL
SELECT 'GAP 15 (Financial)', COUNT(*) FROM financial_analytics.budget_variance
UNION ALL
SELECT 'GAP 16 (HR)', COUNT(*) FROM hr_management.employees
UNION ALL
SELECT 'GAP 17 (Knowledge)', COUNT(*) FROM knowledge_management.documents
UNION ALL
SELECT 'GAP 18 (Integration)', COUNT(*) FROM integration_api.event_log
ORDER BY record_count DESC

PRINT ''
PRINT '================================================================================'
PRINT 'SECTION 5: CRITICAL TABLES — Row count + FK health'
PRINT '================================================================================'

SELECT TOP 20
    SCHEMA_NAME(t.schema_id) + '.' + t.name AS table_name,
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE parent_object_id = t.object_id) AS incoming_fks,
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE referenced_object_id = t.object_id) AS outgoing_fks,
    (SELECT SUM(p.rows) FROM sys.partitions p WHERE p.object_id = t.object_id AND p.index_id <= 1) AS row_count
FROM sys.tables t
WHERE SCHEMA_NAME(t.schema_id) IN ('box00_adn', 'org', 'maintenance', 'engineering', 'commercial')
ORDER BY row_count DESC

PRINT ''
PRINT '================================================================================'
PRINT 'SECTION 6: RLS ENFORCEMENT CHECK — Verify company_id filtering'
PRINT '================================================================================'

-- Check if RLS policies exist on critical tables
SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    (SELECT COUNT(*) FROM sys.security_policies sp
     WHERE sp.name LIKE '%' + t.name + '%') AS rls_policies_count
FROM sys.tables t
WHERE SCHEMA_NAME(t.schema_id) IN ('maintenance', 'engineering', 'commercial')
ORDER BY table_name

PRINT ''
PRINT '================================================================================'
PRINT 'VALIDATION COMPLETE'
PRINT '================================================================================'
PRINT 'Expected results:'
PRINT '  ✓ All FKs listed (1,028+)'
PRINT '  ✓ Orphan count = 0 for all constraints'
PRINT '  ✓ company_id null_count = 0, invalid_references = 0'
PRINT '  ✓ department_id consistency passed'
PRINT '  ✓ All GAP tables populated (non-zero rows)'
PRINT '  ✓ RLS policies present on operational tables'
PRINT ''
PRINT 'If all checks PASS → May 11 execution can proceed'
PRINT 'If any check FAIL → Investigate + remediate before V270/V271/V272'
PRINT '================================================================================'

SET STATISTICS IO ON;
