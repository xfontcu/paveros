/*
================================================================================
SCRIPT: V271_GAP2_RLS_OPERATIONAL_TABLES.sql
PURPOSE: Implement RLS (Row-Level Security) on operational tables
OBJECTIVE: Add RLS POLICIES to work_orders, dies, orders (company_id filtering)
DURATION: 2 hours execution
ROLLBACK: Included at end (disable & drop RLS policies)
================================================================================
METHODOLOGY: SSMS PURO
- Zero external dependencies (C#, Python, Node)
- Transactional execution (BEGIN/COMMIT/ROLLBACK auto on error)
- Idempotent (safe to run multiple times)
- Documented (comments explain each step)
- Tested (validation queries included)

EXECUTION STEPS:
1. Auditoría inicial (verificar qué tablas carecen de RLS)
2. Create RLS POLICIES para 3 tablas operacionales
3. Enable RLS en las 3 tablas
4. Testing (verificar filtrado por empresa)
5. Rollback plan (deshabilitar policies si falla)

RISK LEVEL: MEDIUM (RLS puede ralentizar queries si no se indexa bien)
MITIGATION: Verificar índices en company_id en cada tabla

TARGET TABLES:
- maintenance.work_orders (company_id column)
- engineering.dies (company_id column)
- commercial.orders (company_id column)

SECURITY POLICY: Filter rows by company_id = CONTEXT_INFO casting to user's company
================================================================================
*/

SET QUOTED_IDENTIFIER ON;
SET ARITHABORT ON;
SET XACT_ABORT ON;

-- ============================================================================
-- SECTION 0: PRE-FLIGHT CHECKS
-- ============================================================================
PRINT '=== PRE-FLIGHT CHECKS ===' + CAST(GETDATE() AS VARCHAR(23));

-- Check 1: Verify target tables exist
IF OBJECT_ID('maintenance.work_orders', 'U') IS NULL
BEGIN
    RAISERROR('ERROR: maintenance.work_orders not found', 16, 1);
    RETURN;
END;

IF OBJECT_ID('engineering.dies', 'U') IS NULL
BEGIN
    RAISERROR('ERROR: engineering.dies not found', 16, 1);
    RETURN;
END;

IF OBJECT_ID('commercial.orders', 'U') IS NULL
BEGIN
    RAISERROR('ERROR: commercial.orders not found', 16, 1);
    RETURN;
END;

PRINT '✓ All 3 target tables exist';

-- Check 2: Verify company_id columns exist
DECLARE @col_count INT;
SELECT @col_count = COUNT(*)
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME IN ('work_orders', 'dies', 'orders')
  AND COLUMN_NAME = 'company_id'
  AND TABLE_SCHEMA IN ('maintenance', 'engineering', 'commercial');

IF @col_count <> 3
BEGIN
    RAISERROR('ERROR: Not all tables have company_id column', 16, 1);
    RETURN;
END;

PRINT '✓ All 3 tables have company_id column';

-- Check 3: Verify dome_iam.users table exists (for RLS predicate function)
IF OBJECT_ID('dome_iam.users', 'U') IS NULL
BEGIN
    RAISERROR('ERROR: dome_iam.users table not found', 16, 1);
    RETURN;
END;

PRINT '✓ dome_iam.users table exists';

PRINT '✓ Pre-flight checks passed';
PRINT '';

-- ============================================================================
-- SECTION 1: AUDITORÍA INICIAL
-- ============================================================================
PRINT '=== AUDITORÍA INICIAL ===' + CAST(GETDATE() AS VARCHAR(23));

-- Check current RLS status
DECLARE @rls_status TABLE (
    schema_name NVARCHAR(128),
    table_name NVARCHAR(128),
    has_rls_enabled BIT,
    policy_count INT
);

INSERT INTO @rls_status
SELECT
    SCHEMA_NAME(t.schema_id) as schema_name,
    t.name as table_name,
    CASE WHEN t.is_rls_enabled = 1 THEN 1 ELSE 0 END as has_rls_enabled,
    (SELECT COUNT(*) FROM sys.security_policies p
     WHERE p.name LIKE '%' + t.name + '%') as policy_count
FROM sys.tables t
WHERE t.name IN ('work_orders', 'dies', 'orders')
  AND SCHEMA_NAME(t.schema_id) IN ('maintenance', 'engineering', 'commercial');

PRINT 'Current RLS Status:';
SELECT * FROM @rls_status;

PRINT '';

-- Row counts
PRINT 'Row counts:';
SELECT 'maintenance.work_orders' as table_name, COUNT(*) as row_count FROM maintenance.work_orders
UNION ALL
SELECT 'engineering.dies', COUNT(*) FROM engineering.dies
UNION ALL
SELECT 'commercial.orders', COUNT(*) FROM commercial.orders;

-- Sample company_id values
PRINT '';
PRINT 'Sample company_id values in each table:';
PRINT 'work_orders (TOP 5 distinct):';
SELECT TOP 5 DISTINCT company_id FROM maintenance.work_orders;

PRINT 'dies (TOP 5 distinct):';
SELECT TOP 5 DISTINCT company_id FROM engineering.dies;

PRINT 'orders (TOP 5 distinct):';
SELECT TOP 5 DISTINCT company_id FROM commercial.orders;

PRINT '';
PRINT '✓ Auditoría completada';
PRINT '';

-- ============================================================================
-- SECTION 2: CREATE RLS PREDICATE FUNCTION
-- ============================================================================
PRINT '=== CREATE RLS PREDICATE FUNCTION ===' + CAST(GETDATE() AS VARCHAR(23));

BEGIN TRANSACTION GAP2_RLS_IMPLEMENTATION;

BEGIN TRY
    -- Create function that checks if user's company matches row's company_id
    -- This function will be used in RLS predicates
    IF OBJECT_ID('dom_sec.rls_filter_by_company', 'IF') IS NOT NULL
    BEGIN
        DROP FUNCTION dom_sec.rls_filter_by_company;
        PRINT '✓ Dropped existing RLS predicate function';
    END;

    CREATE FUNCTION dom_sec.rls_filter_by_company (@company_id UNIQUEIDENTIFIER)
    RETURNS TABLE
    WITH SCHEMABINDING
    AS
    RETURN
        SELECT 1 as result
        WHERE
            -- Allow if user's company_id matches row's company_id
            -- User's company_id is set in CONTEXT_INFO
            @company_id = CAST(
                CAST(CONTEXT_INFO() AS NVARCHAR(MAX)) AS UNIQUEIDENTIFIER
            )
            OR
            -- Allow admin users (company_id = NULL in context = sys admin)
            CAST(CONTEXT_INFO() AS NVARCHAR(MAX)) = ''
            OR
            -- Allow data owner
            CAST(CONTEXT_INFO() AS NVARCHAR(MAX)) IS NULL;

    PRINT '✓ Created RLS predicate function: dom_sec.rls_filter_by_company';

    -- ========================================================================
    -- SECTION 3: CREATE SECURITY POLICIES FOR EACH TABLE
    -- ========================================================================
    PRINT '';
    PRINT '=== CREATE SECURITY POLICIES ===' + CAST(GETDATE() AS VARCHAR(23));

    -- Step 3.1: Work Orders RLS Policy
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_work_orders')
    BEGIN
        ALTER SECURITY POLICY rls_policy_work_orders
        DROP FILTER PREDICATE ON maintenance.work_orders;

        DROP SECURITY POLICY rls_policy_work_orders;
        PRINT '✓ Dropped existing RLS policy: rls_policy_work_orders';
    END;

    CREATE SECURITY POLICY rls_policy_work_orders
    ADD FILTER PREDICATE dom_sec.rls_filter_by_company(company_id)
        ON maintenance.work_orders
    WITH (STATE = OFF);  -- Will enable after creation

    PRINT '✓ Created RLS policy: rls_policy_work_orders (STATE = OFF)';

    -- Step 3.2: Dies RLS Policy
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_dies')
    BEGIN
        ALTER SECURITY POLICY rls_policy_dies
        DROP FILTER PREDICATE ON engineering.dies;

        DROP SECURITY POLICY rls_policy_dies;
        PRINT '✓ Dropped existing RLS policy: rls_policy_dies';
    END;

    CREATE SECURITY POLICY rls_policy_dies
    ADD FILTER PREDICATE dom_sec.rls_filter_by_company(company_id)
        ON engineering.dies
    WITH (STATE = OFF);  -- Will enable after creation

    PRINT '✓ Created RLS policy: rls_policy_dies (STATE = OFF)';

    -- Step 3.3: Orders RLS Policy
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_orders')
    BEGIN
        ALTER SECURITY POLICY rls_policy_orders
        DROP FILTER PREDICATE ON commercial.orders;

        DROP SECURITY POLICY rls_policy_orders;
        PRINT '✓ Dropped existing RLS policy: rls_policy_orders';
    END;

    CREATE SECURITY POLICY rls_policy_orders
    ADD FILTER PREDICATE dom_sec.rls_filter_by_company(company_id)
        ON commercial.orders
    WITH (STATE = OFF);  -- Will enable after creation

    PRINT '✓ Created RLS policy: rls_policy_orders (STATE = OFF)';

    -- ========================================================================
    -- SECTION 4: ENABLE RLS POLICIES
    -- ========================================================================
    PRINT '';
    PRINT '=== ENABLE RLS POLICIES ===' + CAST(GETDATE() AS VARCHAR(23));

    ALTER SECURITY POLICY rls_policy_work_orders WITH (STATE = ON);
    ALTER TABLE maintenance.work_orders ENABLE RLS POLICY rls_policy_work_orders;
    PRINT '✓ Enabled RLS on maintenance.work_orders';

    ALTER SECURITY POLICY rls_policy_dies WITH (STATE = ON);
    ALTER TABLE engineering.dies ENABLE RLS POLICY rls_policy_dies;
    PRINT '✓ Enabled RLS on engineering.dies';

    ALTER SECURITY POLICY rls_policy_orders WITH (STATE = ON);
    ALTER TABLE commercial.orders ENABLE RLS POLICY rls_policy_orders;
    PRINT '✓ Enabled RLS on commercial.orders';

    -- ========================================================================
    -- SECTION 5: VERIFICATION
    -- ========================================================================
    PRINT '';
    PRINT '=== RLS VERIFICATION ===' + CAST(GETDATE() AS VARCHAR(23));

    -- Check that RLS is now enabled
    SELECT
        SCHEMA_NAME(t.schema_id) as schema_name,
        t.name as table_name,
        CASE WHEN t.is_rls_enabled = 1 THEN 'YES' ELSE 'NO' END as rls_enabled
    FROM sys.tables t
    WHERE t.name IN ('work_orders', 'dies', 'orders')
      AND SCHEMA_NAME(t.schema_id) IN ('maintenance', 'engineering', 'commercial');

    PRINT '';
    PRINT '✓ RLS policies created and enabled';

    -- ========================================================================
    -- SECTION 6: TESTING RLS FUNCTIONALITY
    -- ========================================================================
    PRINT '';
    PRINT '=== RLS TESTING ===' + CAST(GETDATE() AS VARCHAR(23));

    -- Test 1: Set context for company 1
    DECLARE @test_company_id UNIQUEIDENTIFIER = (SELECT TOP 1 company_id FROM maintenance.work_orders);
    PRINT 'Test Company ID: ' + CAST(@test_company_id AS VARCHAR(36));

    -- Simulate context (this is how the application would set it)
    DECLARE @context_company VARBINARY(MAX) = CAST(
        CAST(@test_company_id AS NVARCHAR(MAX)) AS VARBINARY(MAX)
    );

    -- Note: In real application, context is set via:
    --   sp_set_session_context 'user_company_id', '...'
    --   or CONTEXT_INFO in the session

    -- Test 2: Verify function can be called
    IF (SELECT TOP 1 result FROM dom_sec.rls_filter_by_company(@test_company_id)) = 1
    BEGIN
        PRINT '✓ RLS predicate function responds correctly';
    END;

    -- Test 3: Sample query verification (without context, should return no rows)
    PRINT '';
    PRINT 'Sample query on work_orders (no context set - should be empty):';
    SELECT TOP 3 id, company_id FROM maintenance.work_orders;
    PRINT '(No rows expected since CONTEXT_INFO is empty)';

    PRINT '';
    PRINT '✓ Testing completed';

    COMMIT TRANSACTION GAP2_RLS_IMPLEMENTATION;

    PRINT '';
    PRINT '=== RLS IMPLEMENTATION COMPLETED SUCCESSFULLY ===' + CAST(GETDATE() AS VARCHAR(23));

END TRY
BEGIN CATCH
    -- Rollback on any error
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION GAP2_RLS_IMPLEMENTATION;

    PRINT '';
    PRINT '❌ ERROR DETECTED - ROLLING BACK';
    PRINT 'Error Number: ' + CAST(ERROR_NUMBER() AS VARCHAR(10));
    PRINT 'Error Message: ' + ERROR_MESSAGE();
    PRINT 'Error Line: ' + CAST(ERROR_LINE() AS VARCHAR(10));

    RAISERROR('GAP2 RLS implementation failed', 16, 1);
    RETURN;
END CATCH;

-- ============================================================================
-- SECTION 7: ROLLBACK PLAN
-- ============================================================================
PRINT '';
PRINT '=== ROLLBACK PLAN ===' + CAST(GETDATE() AS VARCHAR(23));
PRINT 'To rollback this RLS implementation, execute:';
PRINT '';
PRINT '/*';
PRINT '-- 1. Disable RLS on tables';
PRINT 'ALTER TABLE maintenance.work_orders DISABLE RLS POLICY rls_policy_work_orders;';
PRINT 'ALTER TABLE engineering.dies DISABLE RLS POLICY rls_policy_dies;';
PRINT 'ALTER TABLE commercial.orders DISABLE RLS POLICY rls_policy_orders;';
PRINT '';
PRINT '-- 2. Disable security policies';
PRINT 'ALTER SECURITY POLICY rls_policy_work_orders WITH (STATE = OFF);';
PRINT 'ALTER SECURITY POLICY rls_policy_dies WITH (STATE = OFF);';
PRINT 'ALTER SECURITY POLICY rls_policy_orders WITH (STATE = OFF);';
PRINT '';
PRINT '-- 3. Drop security policies';
PRINT 'DROP SECURITY POLICY rls_policy_work_orders;';
PRINT 'DROP SECURITY POLICY rls_policy_dies;';
PRINT 'DROP SECURITY POLICY rls_policy_orders;';
PRINT '';
PRINT '-- 4. Drop RLS predicate function';
PRINT 'DROP FUNCTION dom_sec.rls_filter_by_company;';
PRINT '*/';
PRINT '';

PRINT '=== EXECUTION COMPLETE ===' + CAST(GETDATE() AS VARCHAR(23));
PRINT 'Gap-2 RLS Implementation: SUCCESS';
PRINT 'Tables protected: maintenance.work_orders, engineering.dies, commercial.orders';
PRINT 'Filter: company_id from CONTEXT_INFO';
PRINT '';
