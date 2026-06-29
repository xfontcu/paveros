/*
 * TASK #28: SAMPLE DATA VALIDATION & QUERY GUIDE
 * Purpose: Verify inserted sample data and demonstrate common queries
 *
 * Date: 2026-06-16
 * Context: Post-migration validation queries for receiving_inspection_log
 *
 * Run these queries AFTER TASK28_receiving_inspection_log.sql execution
 */

USE [PaverBD];
GO

PRINT '═════════════════════════════════════════════════════════════════════════════'
PRINT 'TASK #28: SAMPLE DATA VALIDATION & QUERY GUIDE'
PRINT '═════════════════════════════════════════════════════════════════════════════'
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 1: View All Sample Data Inserted
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 1: All Sample Data ---'
PRINT 'Purpose: View the 3 demo rows (PASS/CONDITIONAL/FAIL results)'
PRINT ''

SELECT
    id,
    lot_number,
    supplier_id,
    quantity_received,
    quantity_accepted,
    quantity_rejected,
    inspection_result,
    CASE
        WHEN defect_description IS NULL THEN '(No defects)'
        ELSE SUBSTRING(defect_description, 1, 60) + '...'
    END AS defect_summary,
    inspection_date,
    is_demo_data
FROM rdi.receiving_inspection_log
WHERE is_demo_data = 1
ORDER BY inspection_date
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 2: Sample Data with Supplier & Inspector Details
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 2: Sample Data with Full Details ---'
PRINT 'Purpose: Join to suppliers and users to see complete context'
PRINT ''

SELECT
    ril.lot_number,
    s.supplier_name,
    ril.quantity_received,
    ril.quantity_accepted,
    ril.quantity_rejected,
    ril.inspection_result,
    u.first_name + ' ' + u.last_name AS inspector_name,
    FORMAT(ril.inspection_date, 'yyyy-MM-dd HH:mm:ss') AS inspection_datetime_utc
FROM rdi.receiving_inspection_log ril
LEFT JOIN master.suppliers s ON ril.supplier_id = s.id
LEFT JOIN dome_iam.users u ON ril.inspection_performed_by = u.id
WHERE ril.is_demo_data = 1
ORDER BY ril.inspection_date
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 3: Inspection Result Summary (IATF Report)
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 3: Inspection Summary Statistics ---'
PRINT 'Purpose: IATF §8.5.6 summary - acceptance rate by result type'
PRINT ''

SELECT
    inspection_result AS result_status,
    COUNT(*) AS record_count,
    SUM(quantity_received) AS total_received,
    SUM(quantity_accepted) AS total_accepted,
    SUM(quantity_rejected) AS total_rejected,
    CAST(
        100.0 * SUM(quantity_accepted) / NULLIF(SUM(quantity_received), 0)
        AS DECIMAL(5, 2)
    ) AS acceptance_rate_pct
FROM rdi.receiving_inspection_log
WHERE is_demo_data = 1
GROUP BY inspection_result
ORDER BY inspection_result
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 4: Audit Trail Verification
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 4: Audit Trail from Trigger ---'
PRINT 'Purpose: Verify TR_receiving_inspection_audit trigger is logging to audit_ledger'
PRINT ''

SELECT TOP 10
    FORMAT(al.timestamp, 'yyyy-MM-dd HH:mm:ss') AS event_time,
    al.action,
    al.entity_type,
    al.user_id,
    SUBSTRING(al.details, 1, 80) AS details_preview
FROM dbo.audit_ledger al
WHERE al.entity_type = 'receiving_inspection_log'
ORDER BY al.timestamp DESC
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 5: Constraint Enforcement Test (Negative Test)
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 5: Constraint Validation Test ---'
PRINT 'Purpose: Attempt invalid insert to verify constraints work'
PRINT ''

DECLARE @test_supplier_id UNIQUEIDENTIFIER
DECLARE @test_user_id UNIQUEIDENTIFIER

SELECT TOP 1 @test_supplier_id = id FROM master.suppliers WHERE is_active = 1
SELECT TOP 1 @test_user_id = id FROM dome_iam.users WHERE is_active = 1

IF @test_supplier_id IS NOT NULL AND @test_user_id IS NOT NULL
BEGIN
    PRINT '✓ Found valid supplier and user for testing'

    -- Test 1: Invalid quantity (accepted + rejected > received)
    PRINT ''
    PRINT 'Test 1A: Attempt to insert invalid quantity...'
    BEGIN TRY
        INSERT INTO rdi.receiving_inspection_log (
            spare_part_id, inspection_performed_by, supplier_id,
            inspection_date, lot_number, quantity_received, quantity_accepted, quantity_rejected,
            inspection_result, created_by
        )
        VALUES (
            NULL, @test_user_id, @test_supplier_id,
            GETUTCDATE(), 'TEST-INVALID-QTY', 100, 60, 50,  -- 60 + 50 > 100 (INVALID)
            'PASS', @test_user_id
        )
        PRINT '❌ ERROR: Quantity constraint was NOT enforced (BUG DETECTED)'
    END TRY
    BEGIN CATCH
        PRINT '✅ PASS: Constraint correctly rejected invalid insert'
        PRINT '   Error: ' + ERROR_MESSAGE()
    END CATCH

    -- Test 1B: Valid quantity (accepted + rejected = received)
    PRINT ''
    PRINT 'Test 1B: Attempt to insert VALID quantity...'
    BEGIN TRY
        INSERT INTO rdi.receiving_inspection_log (
            spare_part_id, inspection_performed_by, supplier_id,
            inspection_date, lot_number, quantity_received, quantity_accepted, quantity_rejected,
            inspection_result, created_by
        )
        VALUES (
            NULL, @test_user_id, @test_supplier_id,
            GETUTCDATE(), 'TEST-VALID-QTY', 100, 95, 5,  -- 95 + 5 = 100 (VALID)
            'CONDITIONAL', @test_user_id
        )
        PRINT '✅ PASS: Valid quantity accepted'

        -- Clean up test data
        DELETE FROM rdi.receiving_inspection_log
        WHERE lot_number = 'TEST-VALID-QTY'
    END TRY
    BEGIN CATCH
        PRINT '❌ ERROR: Valid quantity was rejected (constraint is too strict)'
        PRINT '   Error: ' + ERROR_MESSAGE()
    END CATCH

    -- Test 2: Invalid inspection result
    PRINT ''
    PRINT 'Test 2: Attempt to insert invalid inspection_result...'
    BEGIN TRY
        INSERT INTO rdi.receiving_inspection_log (
            spare_part_id, inspection_performed_by, supplier_id,
            inspection_date, lot_number, quantity_received, quantity_accepted, quantity_rejected,
            inspection_result, created_by
        )
        VALUES (
            NULL, @test_user_id, @test_supplier_id,
            GETUTCDATE(), 'TEST-INVALID-RESULT', 100, 100, 0,
            'UNKNOWN', @test_user_id  -- Invalid enum value
        )
        PRINT '❌ ERROR: Inspection result constraint was NOT enforced (BUG DETECTED)'
    END TRY
    BEGIN CATCH
        PRINT '✅ PASS: Constraint correctly rejected invalid result'
        PRINT '   Error: ' + ERROR_MESSAGE()
    END CATCH
END
ELSE
BEGIN
    PRINT '⚠️  Could not run tests: missing valid supplier or user reference'
END
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 6: RLS Policy Verification
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 6: RLS Policy Status ---'
PRINT 'Purpose: Verify RLS policy is active and configured correctly'
PRINT ''

SELECT
    sp.name AS policy_name,
    CASE WHEN sp.state = 1 THEN 'ENABLED' ELSE 'DISABLED' END AS policy_state,
    o.name AS table_name,
    f.name AS filter_function,
    spp.column_name AS filter_column
FROM sys.security_policies sp
JOIN sys.security_policy_predicates spp ON sp.policy_id = spp.policy_id
JOIN sys.objects o ON spp.target_object_id = o.object_id
JOIN sys.objects f ON spp.predicate_definition_id = f.object_id
WHERE sp.name = 'rls_policy_receiving_inspection_log'
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 7: Table Structure Verification
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 7: Table Column Structure ---'
PRINT 'Purpose: Verify all 19 columns exist with correct types'
PRINT ''

SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE,
    COLUMN_DEFAULT
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'rdi' AND TABLE_NAME = 'receiving_inspection_log'
ORDER BY ORDINAL_POSITION
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 8: Indexes Verification
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 8: Indexes Created ---'
PRINT 'Purpose: Verify all 5 performance indexes are present'
PRINT ''

SELECT
    i.name AS index_name,
    i.type_desc AS index_type,
    STRING_AGG(c.name, ', ') AS columns,
    i.is_unique,
    i.is_disabled
FROM sys.indexes i
JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
WHERE i.object_id = OBJECT_ID('rdi.receiving_inspection_log')
    AND i.index_id > 0  -- Exclude heap
GROUP BY i.name, i.type_desc, i.is_unique, i.is_disabled
ORDER BY i.name
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 9: Foreign Key Constraints Verification
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 9: Foreign Key Constraints ---'
PRINT 'Purpose: Verify all 6 FKs are defined correctly'
PRINT ''

SELECT
    fk.name AS fk_name,
    col.name AS child_column,
    ref_table.name AS parent_table,
    ref_col.name AS parent_column,
    CASE WHEN fk.delete_referential_action = 0 THEN 'NO ACTION'
         WHEN fk.delete_referential_action = 1 THEN 'CASCADE'
         WHEN fk.delete_referential_action = 2 THEN 'SET NULL'
         WHEN fk.delete_referential_action = 3 THEN 'SET DEFAULT'
         ELSE 'RESTRICT' END AS delete_action
FROM sys.foreign_keys fk
JOIN sys.tables t ON fk.parent_object_id = t.object_id
JOIN sys.tables ref_table ON fk.referenced_object_id = ref_table.object_id
JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
JOIN sys.columns col ON fkc.parent_object_id = col.object_id AND fkc.parent_column_id = col.column_id
JOIN sys.columns ref_col ON fkc.referenced_object_id = ref_col.object_id AND fkc.referenced_column_id = ref_col.column_id
WHERE t.schema_id = SCHEMA_ID('rdi') AND t.name = 'receiving_inspection_log'
ORDER BY fk.name
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- QUERY 10: CHECK Constraints Verification
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '--- QUERY 10: CHECK Constraints ---'
PRINT 'Purpose: Verify all 4 business logic constraints exist'
PRINT ''

SELECT
    cc.name AS constraint_name,
    cc.definition AS constraint_definition,
    cc.is_disabled
FROM sys.check_constraints cc
JOIN sys.objects o ON cc.parent_object_id = o.object_id
WHERE o.schema_id = SCHEMA_ID('rdi') AND o.name = 'receiving_inspection_log'
ORDER BY cc.name
GO

-- ═══════════════════════════════════════════════════════════════════════════════
-- FINAL SUMMARY
-- ═══════════════════════════════════════════════════════════════════════════════

PRINT ''
PRINT '═════════════════════════════════════════════════════════════════════════════'
PRINT 'SAMPLE DATA VALIDATION COMPLETE'
PRINT '═════════════════════════════════════════════════════════════════════════════'
PRINT ''
PRINT 'Expected Results:'
PRINT '  ✓ QUERY 1-2: 3 sample rows visible (PASS, CONDITIONAL, FAIL)'
PRINT '  ✓ QUERY 3: Summary shows acceptance rates'
PRINT '  ✓ QUERY 4: 3+ audit log entries from trigger'
PRINT '  ✓ QUERY 5: Constraints properly enforce validation'
PRINT '  ✓ QUERY 6: RLS policy ENABLED'
PRINT '  ✓ QUERY 7: 19 columns with correct types'
PRINT '  ✓ QUERY 8: 5 indexes active'
PRINT '  ✓ QUERY 9: 6 foreign keys defined'
PRINT '  ✓ QUERY 10: 4 CHECK constraints active'
PRINT ''
PRINT 'If any results differ from expected, review the migration script output'
PRINT 'for error messages. Contact DBA for troubleshooting.'
PRINT ''
