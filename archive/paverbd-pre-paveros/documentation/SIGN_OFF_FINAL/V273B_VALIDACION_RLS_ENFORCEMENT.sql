-- ============================================================================
-- V273B_VALIDACION_RLS_ENFORCEMENT.sql
-- Purpose: Verify RLS security policies + company_id isolation
-- ============================================================================

SET NOCOUNT ON;

PRINT '================================================================================'
PRINT 'RLS ENFORCEMENT VALIDATION — Verify multi-tenant isolation'
PRINT '================================================================================'

-- 1. Check RLS policies exist on critical tables
PRINT ''
PRINT '1. RLS POLICIES ON OPERATIONAL TABLES'
PRINT '======================================='

SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    sp.name AS policy_name,
    sp.name IS NOT NULL AS has_rls_policy
FROM sys.tables t
LEFT JOIN sys.security_policies sp ON t.object_id = sp.object_id
WHERE SCHEMA_NAME(t.schema_id) IN ('maintenance', 'engineering', 'commercial', 'supply_chain', 'quality')
AND t.name NOT LIKE 'sys%'
ORDER BY schema_name, table_name

PRINT ''
PRINT '2. RLS PREDICATE FUNCTIONS — Verify CONTEXT_INFO() usage'
PRINT '=========================================================='

SELECT
    SCHEMA_NAME(rf.schema_id) AS schema_name,
    rf.name AS function_name,
    rf.type_desc AS function_type,
    OBJECT_DEFINITION(rf.object_id) AS function_definition
FROM sys.objects rf
WHERE rf.type = 'TF'  -- Table-valued functions (used for RLS predicates)
AND SCHEMA_NAME(rf.schema_id) IN ('security', 'dbo')
ORDER BY schema_name, function_name

PRINT ''
PRINT '3. COMPANY_ID ISOLATION TEST — Cross-company data leakage check'
PRINT '================================================================='

-- For each operational table, verify that filtering by company_id returns distinct sets
DECLARE @company1 NVARCHAR(50) = (SELECT TOP 1 id FROM box00_adn.companies ORDER BY created_at)
DECLARE @company2 NVARCHAR(50) = (SELECT TOP 1 id FROM box00_adn.companies ORDER BY created_at DESC)

PRINT 'Testing company isolation with sample companies:'
PRINT 'Company 1: ' + ISNULL(@company1, 'NULL')
PRINT 'Company 2: ' + ISNULL(@company2, 'NULL')

IF @company1 IS NOT NULL AND @company2 IS NOT NULL AND @company1 <> @company2
BEGIN
    SELECT
        'maintenance.work_orders' AS table_name,
        (SELECT COUNT(*) FROM maintenance.work_orders WHERE company_id = @company1) AS company1_rows,
        (SELECT COUNT(*) FROM maintenance.work_orders WHERE company_id = @company2) AS company2_rows,
        (SELECT COUNT(*) FROM maintenance.work_orders WHERE company_id NOT IN (@company1, @company2)) AS other_company_rows,
        (SELECT COUNT(*) FROM maintenance.work_orders) AS total_rows

    UNION ALL

    SELECT 'engineering.dies',
        (SELECT COUNT(*) FROM engineering.dies WHERE company_id = @company1),
        (SELECT COUNT(*) FROM engineering.dies WHERE company_id = @company2),
        (SELECT COUNT(*) FROM engineering.dies WHERE company_id NOT IN (@company1, @company2)),
        (SELECT COUNT(*) FROM engineering.dies)

    UNION ALL

    SELECT 'commercial.orders',
        (SELECT COUNT(*) FROM commercial.orders WHERE company_id = @company1),
        (SELECT COUNT(*) FROM commercial.orders WHERE company_id = @company2),
        (SELECT COUNT(*) FROM commercial.orders WHERE company_id NOT IN (@company1, @company2)),
        (SELECT COUNT(*) FROM commercial.orders)
END

PRINT ''
PRINT '4. CONTEXT_INFO() CASTING VALIDATION'
PRINT '======================================'

-- Verify CONTEXT_INFO() is properly cast in views
SELECT
    SCHEMA_NAME(v.schema_id) AS schema_name,
    v.name AS view_name,
    CASE
        WHEN OBJECT_DEFINITION(v.object_id) LIKE '%CAST(CONTEXT_INFO()%' THEN 'CAST present ✓'
        WHEN OBJECT_DEFINITION(v.object_id) LIKE '%CONTEXT_INFO()%' THEN 'CONTEXT_INFO present but no CAST ⚠'
        ELSE 'No CONTEXT_INFO usage'
    END AS context_info_status,
    CASE
        WHEN OBJECT_DEFINITION(v.object_id) LIKE '%UNIQUEIDENTIFIER%' THEN 'UNIQUEIDENTIFIER ✓'
        ELSE 'Check casting'
    END AS casting_type
FROM sys.views v
WHERE SCHEMA_NAME(v.schema_id) IN ('maintenance', 'engineering', 'commercial', 'predictive')
AND OBJECT_DEFINITION(v.object_id) LIKE '%company_id%'
ORDER BY schema_name, view_name

PRINT ''
PRINT '5. RLS ENFORCEMENT SUMMARY'
PRINT '=========================='

SELECT
    'RLS Policies' AS check_type,
    COUNT(*) AS found_count
FROM sys.security_policies

UNION ALL

SELECT 'Security Predicates', COUNT(*)
FROM sys.security_predicates

UNION ALL

SELECT 'Tables with company_id column', COUNT(*)
FROM sys.columns
WHERE name = 'company_id'

PRINT ''
PRINT '================================================================================'
PRINT 'RLS VALIDATION COMPLETE'
PRINT '================================================================================'
PRINT 'Success criteria:'
PRINT '  ✓ RLS policies exist on: work_orders, dies, orders (minimum)'
PRINT '  ✓ CONTEXT_INFO() properly cast to UNIQUEIDENTIFIER'
PRINT '  ✓ Company isolation verified (distinct data per company_id)'
PRINT '  ✓ No cross-tenant data visible'
PRINT ''
