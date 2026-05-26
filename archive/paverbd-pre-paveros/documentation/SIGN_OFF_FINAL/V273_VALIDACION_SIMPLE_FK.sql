-- ============================================================================
-- V273_VALIDACION_SIMPLE_FK.sql (SIMPLIFIED VERSION)
-- Purpose: Validate FK relationships + RLS + company_id isolation
-- Date: May 10, 2026 20:15 UTC
-- ============================================================================

SET NOCOUNT ON;

PRINT '================================================================================'
PRINT 'VALIDACION DE INTEGRIDAD REFERENCIAL Y RELACIONES ENTRE TABLAS'
PRINT '================================================================================'

-- SECTION 1: Count all FK constraints
PRINT ''
PRINT 'SECTION 1: Conteo de restricciones FK'
PRINT '======================================='

SELECT COUNT(*) AS total_foreign_keys
FROM sys.foreign_keys
WHERE is_ms_shipped = 0

-- SECTION 2: List FK by schema
PRINT ''
PRINT 'SECTION 2: FKs por schema'
PRINT '========================='

SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    COUNT(*) AS fk_count
FROM sys.tables t
INNER JOIN sys.foreign_keys fk ON t.object_id = fk.parent_object_id
WHERE SCHEMA_NAME(t.schema_id) NOT IN ('sys', 'information_schema')
GROUP BY SCHEMA_NAME(t.schema_id), t.name
ORDER BY schema_name, table_name

-- SECTION 3: Verify company_id column exists in critical tables
PRINT ''
PRINT 'SECTION 3: Verificación de column company_id'
PRINT '=============================================='

SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    CASE WHEN c.column_id IS NOT NULL THEN 'SÍ ✓' ELSE 'NO ❌' END AS has_company_id,
    CASE WHEN c.is_nullable = 0 THEN 'NOT NULL' ELSE 'NULL ALLOWED' END AS nullable_status
FROM sys.tables t
LEFT JOIN sys.columns c ON t.object_id = c.object_id AND c.name = 'company_id'
WHERE SCHEMA_NAME(t.schema_id) IN ('maintenance', 'engineering', 'commercial', 'supply_chain', 'quality', 'org', 'predictive', 'oee', 'digital_thread')
ORDER BY schema_name, table_name

-- SECTION 4: Check for NULL company_id values
PRINT ''
PRINT 'SECTION 4: Búsqueda de NULL en company_id'
PRINT '=========================================='

DECLARE @count_nulls INT

SELECT @count_nulls = SUM(null_count) FROM (
    SELECT COUNT(*) AS null_count FROM maintenance.work_orders WHERE company_id IS NULL
    UNION ALL
    SELECT COUNT(*) FROM engineering.dies WHERE company_id IS NULL
    UNION ALL
    SELECT COUNT(*) FROM commercial.orders WHERE company_id IS NULL
    UNION ALL
    SELECT COUNT(*) FROM maintenance.equipment WHERE company_id IS NULL
) subquery

SELECT 'Total NULL values in company_id columns' AS check_type, ISNULL(@count_nulls, 0) AS result

-- SECTION 5: Verify FK references to box00_adn.companies
PRINT ''
PRINT 'SECTION 5: Verificación de referencia a box00_adn.companies'
PRINT '==========================================================='

DECLARE @invalid_refs INT = 0

SELECT @invalid_refs = SUM(invalid_count) FROM (
    SELECT COUNT(*) AS invalid_count FROM maintenance.work_orders WHERE company_id NOT IN (SELECT id FROM box00_adn.companies) AND company_id IS NOT NULL
    UNION ALL
    SELECT COUNT(*) FROM engineering.dies WHERE company_id NOT IN (SELECT id FROM box00_adn.companies) AND company_id IS NOT NULL
    UNION ALL
    SELECT COUNT(*) FROM commercial.orders WHERE company_id NOT IN (SELECT id FROM box00_adn.companies) AND company_id IS NOT NULL
    UNION ALL
    SELECT COUNT(*) FROM maintenance.equipment WHERE company_id NOT IN (SELECT id FROM box00_adn.companies) AND company_id IS NOT NULL
) subquery

SELECT 'Invalid FK references (company_id)' AS check_type, ISNULL(@invalid_refs, 0) AS result

-- SECTION 6: Row counts per major table
PRINT ''
PRINT 'SECTION 6: Conteo de registros por tabla'
PRINT '========================================'

SELECT 'box00_adn.companies' AS table_name, COUNT(*) AS row_count FROM box00_adn.companies
UNION ALL
SELECT 'org.departments', COUNT(*) FROM org.departments
UNION ALL
SELECT 'maintenance.work_orders', COUNT(*) FROM maintenance.work_orders
UNION ALL
SELECT 'engineering.dies', COUNT(*) FROM engineering.dies
UNION ALL
SELECT 'commercial.orders', COUNT(*) FROM commercial.orders
UNION ALL
SELECT 'maintenance.equipment', COUNT(*) FROM maintenance.equipment
UNION ALL
SELECT 'digital_thread.thread_links', COUNT(*) FROM digital_thread.thread_links
UNION ALL
SELECT 'predictive.equipment_failures', COUNT(*) FROM predictive.equipment_failures
UNION ALL
SELECT 'supply_chain.suppliers', COUNT(*) FROM supply_chain.suppliers
UNION ALL
SELECT 'quality.inspections', COUNT(*) FROM quality.inspections
ORDER BY table_name

-- SECTION 7: Verify RLS policies exist
PRINT ''
PRINT 'SECTION 7: Validación de RLS policies'
PRINT '======================================'

SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    CASE WHEN sp.object_id IS NOT NULL THEN 'SÍ ✓' ELSE 'NO' END AS has_rls_policy,
    sp.name AS policy_name
FROM sys.tables t
LEFT JOIN sys.security_policies sp ON t.object_id = sp.object_id
WHERE SCHEMA_NAME(t.schema_id) IN ('maintenance', 'engineering', 'commercial')
AND t.name IN ('work_orders', 'dies', 'orders')
ORDER BY schema_name, table_name

-- SECTION 8: FK Status Summary
PRINT ''
PRINT 'SECTION 8: RESUMEN DE VALIDACIÓN'
PRINT '================================='

SELECT 'Total Foreign Keys' AS validation_item, CAST(COUNT(*) AS VARCHAR(20)) AS result
FROM sys.foreign_keys
WHERE is_ms_shipped = 0

UNION ALL

SELECT 'Tablas con company_id', CAST(COUNT(*) AS VARCHAR(20))
FROM sys.columns
WHERE name = 'company_id' AND OBJECT_SCHEMA_NAME(object_id) NOT IN ('sys', 'information_schema')

UNION ALL

SELECT 'NULL values found', CAST(ISNULL(@count_nulls, 0) AS VARCHAR(20))

UNION ALL

SELECT 'Invalid FK references', CAST(ISNULL(@invalid_refs, 0) AS VARCHAR(20))

PRINT ''
PRINT '================================================================================'
PRINT 'VALIDACION COMPLETADA'
PRINT '================================================================================'
PRINT ''
PRINT 'CRITERIOS DE ÉXITO:'
PRINT '  ✓ Total Foreign Keys > 900 (targeting 1,028+)'
PRINT '  ✓ NULL values found = 0'
PRINT '  ✓ Invalid FK references = 0'
PRINT '  ✓ RLS policies present on work_orders, dies, orders'
PRINT ''
PRINT 'DECISION: Si todos criterios PASS → 🟢 GO FOR MAY 11 EXECUTION'
PRINT '          Si algo FAIL → 🔴 INVESTIGAR ANTES DE CONTINUAR'
PRINT ''
PRINT '================================================================================'
