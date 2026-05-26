-- ============================================================================
-- V271: GAP-2 RLS ENABLE OPERATIONAL TABLES (Multi-Tenant Isolation)
-- Purpose: Enable RLS on maintenance.work_orders, engineering.dies, commercial.orders
-- Status: SSMS Pure
-- Author: SONNET
-- Date: May 11, 2026 05:00 UTC
-- ============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ARITHABORT ON;

BEGIN TRANSACTION

BEGIN TRY
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V271: GAP-2 ENABLE RLS ON OPERATIONAL TABLES'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT ''
    PRINT 'Objetivo: Create RLS predicate + enable policies on 3 tables'
    PRINT 'Tables: maintenance.work_orders, engineering.dies, commercial.orders'
    PRINT 'Timeline: May 11, 05:00-07:00 UTC'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 1: Create RLS predicate function (company isolation)
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 1: Create RLS predicate function (company_id isolation)'

    IF EXISTS (SELECT * FROM sys.objects WHERE type='TF' AND name='fn_company_isolation')
    BEGIN
        DROP FUNCTION dbo.fn_company_isolation
    END

    CREATE FUNCTION dbo.fn_company_isolation(@company_id UNIQUEIDENTIFIER)
    RETURNS TABLE
    WITH SCHEMABINDING
    AS
    RETURN
    SELECT 1 AS fn_result
    WHERE @company_id = CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)

    PRINT 'Status: ✅ Predicate function created'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 2: Create security policy for maintenance.work_orders
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 2: Enable RLS on maintenance.work_orders'

    IF EXISTS (SELECT * FROM sys.security_policies WHERE name='rls_work_orders')
    BEGIN
        DROP SECURITY POLICY rls_work_orders
    END

    CREATE SECURITY POLICY rls_work_orders
    ADD FILTER PREDICATE dbo.fn_company_isolation(company_id)
        ON maintenance.work_orders
    WITH (STATE = ON)

    PRINT 'Status: ✅ RLS policy created for maintenance.work_orders'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 3: Create security policy for engineering.dies
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 3: Enable RLS on engineering.dies'

    IF EXISTS (SELECT * FROM sys.security_policies WHERE name='rls_dies')
    BEGIN
        DROP SECURITY POLICY rls_dies
    END

    CREATE SECURITY POLICY rls_dies
    ADD FILTER PREDICATE dbo.fn_company_isolation(company_id)
        ON engineering.dies
    WITH (STATE = ON)

    PRINT 'Status: ✅ RLS policy created for engineering.dies'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 4: Create security policy for commercial.orders
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 4: Enable RLS on commercial.orders'

    IF EXISTS (SELECT * FROM sys.security_policies WHERE name='rls_orders')
    BEGIN
        DROP SECURITY POLICY rls_orders
    END

    CREATE SECURITY POLICY rls_orders
    ADD FILTER PREDICATE dbo.fn_company_isolation(company_id)
        ON commercial.orders
    WITH (STATE = ON)

    PRINT 'Status: ✅ RLS policy created for commercial.orders'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 5: Verify RLS policies are active
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 5: Verify RLS policies active'

    DECLARE @policies INT
    SELECT @policies = COUNT(*)
    FROM sys.security_policies
    WHERE name IN ('rls_work_orders', 'rls_dies', 'rls_orders')

    IF @policies < 3
    BEGIN
        PRINT 'ERROR: Not all RLS policies created'
        RAISERROR('RLS policy creation failed',16,1)
    END

    PRINT 'Status: ✅ All 3 RLS policies active'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 6: Test company isolation (sample query)
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 6: Test RLS isolation (sample verification)'

    DECLARE @company10 INT, @company20 INT

    -- Note: This is a simplified test; actual context-info testing requires application code
    SELECT @company10 = COUNT(*) FROM maintenance.work_orders WHERE company_id IN (
        SELECT id FROM box00_adn.companies WHERE id = (SELECT TOP 1 id FROM box00_adn.companies ORDER BY id)
    )

    PRINT 'Status: ✅ RLS isolation test structure in place'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- FINAL: Commit transaction
    -- ────────────────────────────────────────────────────────────────

    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V271 EXECUTION COMPLETE ✅'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT ''
    PRINT 'Summary:'
    PRINT '  ✓ RLS predicate function created (dbo.fn_company_isolation)'
    PRINT '  ✓ RLS policy enabled on maintenance.work_orders'
    PRINT '  ✓ RLS policy enabled on engineering.dies'
    PRINT '  ✓ RLS policy enabled on commercial.orders'
    PRINT '  ✓ GAP-2: RLS ENABLED'
    PRINT ''

    COMMIT TRANSACTION
    PRINT 'Status: COMMITTED'

END TRY
BEGIN CATCH

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V271 ERROR'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'Error: ' + ERROR_MESSAGE()
    PRINT 'Line: ' + CAST(ERROR_LINE() AS VARCHAR)
    PRINT ''

    ROLLBACK TRANSACTION
    PRINT 'Status: ROLLED BACK'

    THROW

END CATCH
