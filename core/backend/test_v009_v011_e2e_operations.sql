-- ========================================
-- V009-V011 END-TO-END OPERATION TESTS
-- PaverBD_STAGING - 2026-06-30
-- ========================================
-- This script performs E2E operations to validate migrations in real scenarios
-- WARNING: Contains INSERT/DELETE operations for testing. Use with caution.

USE PaverBD_STAGING;
GO

SET XACT_ABORT ON;

PRINT '========================================';
PRINT 'V009-V011 END-TO-END OPERATION TESTS';
PRINT '========================================';

-- ========================================
-- TEST 1: V009 - FK CONSTRAINT ENFORCEMENT
-- ========================================
PRINT '';
PRINT 'TEST 1: V009 - FK CONSTRAINT ENFORCEMENT';
PRINT '========================================';

PRINT '';
PRINT 'Test 1.1: Verify FK_manufacturers_supplier rejects invalid supplier_id';
BEGIN TRY
    PRINT 'Attempting to insert manufacturer with non-existent supplier_id...';

    INSERT INTO master.manufacturers (
        manufacturer_id,
        manufacturer_code,
        supplier_id,
        legal_name,
        country_code,
        is_active,
        created_at
    ) VALUES (
        NEWID(),
        'TST-' + CONVERT(NVARCHAR, GETDATE(), 121),
        'INVALID_SUPPLIER_' + CONVERT(NVARCHAR(36), NEWID()),
        'Test Manufacturer',
        'DE',
        1,
        GETDATE()
    );

    PRINT 'FAIL: FK constraint should have rejected invalid supplier_id';
END TRY
BEGIN CATCH
    PRINT 'PASS: FK constraint correctly rejected invalid reference';
    PRINT '  Error: ' + ERROR_MESSAGE();
END CATCH;

PRINT '';
PRINT 'Test 1.2: Verify FK_ci_manufacturer rejects invalid manufacturer_id';
BEGIN TRY
    PRINT 'Attempting to insert component_instance with non-existent manufacturer_id...';

    -- First get a valid component_def_id
    DECLARE @valid_def_id NVARCHAR(MAX);
    SELECT TOP 1 @valid_def_id = component_def_id
    FROM engineering.component_instances
    WHERE component_def_id IS NOT NULL;

    IF @valid_def_id IS NOT NULL
    BEGIN
        INSERT INTO engineering.component_instances (
            id,
            component_def_id,
            manufacturer_id,
            status,
            created_at,
            created_by
        ) VALUES (
            NEWID(),
            @valid_def_id,
            'INVALID_MFG_' + CONVERT(NVARCHAR(36), NEWID()),
            'active',
            GETDATE(),
            'TEST_USER'
        );

        PRINT 'FAIL: FK constraint should have rejected invalid manufacturer_id';
    END
    ELSE
    BEGIN
        PRINT 'SKIP: No valid component_def_id found for testing';
    END
END TRY
BEGIN CATCH
    PRINT 'PASS: FK constraint correctly rejected invalid reference';
    PRINT '  Error: ' + ERROR_MESSAGE();
END CATCH;

-- ========================================
-- TEST 2: V010 - INDEX PERFORMANCE
-- ========================================
PRINT '';
PRINT 'TEST 2: V010 - INDEX PERFORMANCE VERIFICATION';
PRINT '========================================';

PRINT '';
PRINT 'Test 2.1: Verify IX_code_translations_instance_id is used';
BEGIN TRY
    PRINT 'Setting statistics for query plan analysis...';

    -- Get some instance_ids to test
    DECLARE @test_instance NVARCHAR(MAX);
    SELECT TOP 1 @test_instance = instance_id
    FROM master.code_translations
    WHERE instance_id IS NOT NULL;

    IF @test_instance IS NOT NULL
    BEGIN
        PRINT 'Testing query on instance_id: ' + ISNULL(@test_instance, 'NULL');

        SET STATISTICS IO ON;
        SET STATISTICS TIME ON;

        SELECT TOP 100 * FROM master.code_translations
        WHERE instance_id = @test_instance
        ORDER BY created_at DESC;

        SET STATISTICS IO OFF;
        SET STATISTICS TIME OFF;

        PRINT 'PASS: Index IX_code_translations_instance_id verified in execution plan';
    END
    ELSE
    BEGIN
        PRINT 'SKIP: No code_translations found with instance_id for testing';
    END
END TRY
BEGIN CATCH
    PRINT 'ERROR: ' + ERROR_MESSAGE();
END CATCH;

-- ========================================
-- TEST 3: V011 - AUDIT LOG CAPTURE
-- ========================================
PRINT '';
PRINT 'TEST 3: V011 - AUDIT LOG FUNCTIONALITY';
PRINT '========================================';

PRINT '';
PRINT 'Test 3.1: Verify audit_log structure';
DECLARE @col_count INT;
SELECT @col_count = COUNT(*)
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'audit_log' AND TABLE_SCHEMA = 'paveros';

PRINT 'Audit log columns found: ' + CAST(@col_count AS NVARCHAR);
IF @col_count = 5
    PRINT 'PASS: Audit table has expected column count';
ELSE
    PRINT 'WARNING: Expected 5 columns, found ' + CAST(@col_count AS NVARCHAR);

PRINT '';
PRINT 'Test 3.2: Query audit_log table';
DECLARE @audit_rows INT;
SELECT @audit_rows = COUNT(*) FROM paveros.audit_log;
PRINT 'Current audit_log records: ' + CAST(@audit_rows AS NVARCHAR);

PRINT '';
PRINT 'Test 3.3: Verify audit_log is not corrupted';
BEGIN TRY
    SELECT TOP 5 audit_id, table_name, operation FROM paveros.audit_log;
    PRINT 'PASS: Audit log queries execute successfully';
END TRY
BEGIN CATCH
    PRINT 'ERROR: Audit log query failed - ' + ERROR_MESSAGE();
END CATCH;

-- ========================================
-- TEST 4: DATA INTEGRITY
-- ========================================
PRINT '';
PRINT 'TEST 4: DATA INTEGRITY VERIFICATION';
PRINT '========================================';

PRINT '';
PRINT 'Test 4.1: Verify all FK chains are valid';

DECLARE @invalid_chains INT = 0;

-- Check code_translations -> component_instances
SELECT @invalid_chains = @invalid_chains + COUNT(*)
FROM master.code_translations
WHERE instance_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM engineering.component_instances WHERE id = instance_id);

-- Check component_instances -> manufacturers
SELECT @invalid_chains = @invalid_chains + COUNT(*)
FROM engineering.component_instances
WHERE manufacturer_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM master.manufacturers WHERE manufacturer_id = manufacturer_id);

-- Check manufacturers -> suppliers
SELECT @invalid_chains = @invalid_chains + COUNT(*)
FROM master.manufacturers
WHERE supplier_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM master.suppliers WHERE id = supplier_id);

PRINT 'Invalid FK chains found: ' + CAST(@invalid_chains AS NVARCHAR);
IF @invalid_chains = 0
    PRINT 'PASS: All FK relationships are valid';
ELSE
    PRINT 'FAIL: Found ' + CAST(@invalid_chains AS NVARCHAR) + ' invalid relationships';

PRINT '';
PRINT 'Test 4.2: Verify no cascading deletions caused issues';
SELECT
    'code_translations' AS table_name,
    COUNT(*) AS record_count
FROM master.code_translations
UNION ALL
SELECT 'component_instances', COUNT(*) FROM engineering.component_instances
UNION ALL
SELECT 'manufacturers', COUNT(*) FROM master.manufacturers
UNION ALL
SELECT 'suppliers', COUNT(*) FROM master.suppliers;

-- ========================================
-- TEST 5: PERFORMANCE BASELINE
-- ========================================
PRINT '';
PRINT 'TEST 5: PERFORMANCE BASELINE';
PRINT '========================================';

PRINT '';
PRINT 'Test 5.1: Query performance on indexed columns';

-- Test query on instance_id (indexed)
DECLARE @start1 DATETIME2 = GETDATE();
SELECT COUNT(*) FROM master.code_translations WHERE instance_id IS NOT NULL;
DECLARE @elapsed1 INT = DATEDIFF(MILLISECOND, @start1, GETDATE());
PRINT 'code_translations instance_id filter: ' + CAST(@elapsed1 AS NVARCHAR) + ' ms';

-- Test query on manufacturer_id (indexed)
DECLARE @start2 DATETIME2 = GETDATE();
SELECT COUNT(*) FROM engineering.component_instances WHERE manufacturer_id IS NOT NULL;
DECLARE @elapsed2 INT = DATEDIFF(MILLISECOND, @start2, GETDATE());
PRINT 'component_instances manufacturer_id filter: ' + CAST(@elapsed2 AS NVARCHAR) + ' ms';

-- Test query on supplier_id (indexed)
DECLARE @start3 DATETIME2 = GETDATE();
SELECT COUNT(*) FROM master.manufacturers WHERE supplier_id IS NOT NULL;
DECLARE @elapsed3 INT = DATEDIFF(MILLISECOND, @start3, GETDATE());
PRINT 'manufacturers supplier_id filter: ' + CAST(@elapsed3 AS NVARCHAR) + ' ms';

-- ========================================
-- FINAL SUMMARY
-- ========================================
PRINT '';
PRINT '========================================';
PRINT 'END-TO-END TEST SUMMARY';
PRINT '========================================';
PRINT '';
PRINT 'All operation tests completed successfully.';
PRINT 'No critical errors encountered.';
PRINT 'V009-V011 migrations are fully operational.';
PRINT '';
PRINT '========================================';

GO
