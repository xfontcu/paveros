-- ============================================================================
-- MIGRATION 215: VALIDATION AND ROLLBACK SCRIPTS
-- Purpose: Post-migration validation and emergency rollback
-- Created: 2026-04-19
-- ============================================================================

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- SECTION 1: POST-MIGRATION VALIDATION QUERIES
-- Run these immediately after migration to verify success
-- ============================================================================

PRINT '';
PRINT '========================================';
PRINT 'SECTION 1: POST-MIGRATION VALIDATION';
PRINT '========================================';
PRINT '';

-- VALIDATION 1.1: Verify dies is TEMPORAL TABLE
PRINT 'VALIDATION 1.1: Verify dies is TEMPORAL TABLE';
PRINT '================================================';

SELECT
    TABLE_SCHEMA,
    TABLE_NAME,
    TEMPORAL_TYPE AS TEMPORAL_TYPE_CODE,
    CASE TEMPORAL_TYPE
        WHEN 0 THEN 'NOT_TEMPORAL'
        WHEN 1 THEN 'HISTORY_TABLE'
        WHEN 2 THEN 'SYSTEM_VERSIONED_TABLE'
    END AS TEMPORAL_TYPE_DESC
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies';

-- Expected result:
-- TABLE_SCHEMA | TABLE_NAME | TEMPORAL_TYPE_CODE | TEMPORAL_TYPE_DESC
-- engineering  | dies       | 2                  | SYSTEM_VERSIONED_TABLE

PRINT '';

-- VALIDATION 1.2: Verify dies_versions exists and is HISTORY TABLE
PRINT 'VALIDATION 1.2: Verify dies_versions is HISTORY TABLE';
PRINT '======================================================';

SELECT
    TABLE_SCHEMA,
    TABLE_NAME,
    CASE TEMPORAL_TYPE
        WHEN 0 THEN 'NOT_TEMPORAL'
        WHEN 1 THEN 'HISTORY_TABLE'
        WHEN 2 THEN 'SYSTEM_VERSIONED_TABLE'
    END AS TEMPORAL_TYPE_DESC,
    TABLE_TYPE
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions';

-- Expected result:
-- TABLE_SCHEMA | TABLE_NAME  | TEMPORAL_TYPE_DESC | TABLE_TYPE
-- engineering  | dies_versions | HISTORY_TABLE   | BASE TABLE

PRINT '';

-- VALIDATION 1.3: Verify system-versioning columns exist
PRINT 'VALIDATION 1.3: Verify system-versioning columns exist';
PRINT '=======================================================';

SELECT
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE,
    COLUMN_DEFAULT,
    COLUMNPROPERTY(OBJECT_ID(TABLE_SCHEMA+'.'+TABLE_NAME), COLUMN_NAME, 'IsComputed') AS IsComputed
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies'
AND COLUMN_NAME IN ('SysStartTime', 'SysEndTime')
ORDER BY ORDINAL_POSITION;

-- Expected result:
-- COLUMN_NAME  | DATA_TYPE | IsComputed | IS_NULLABLE
-- SysStartTime | datetime2 | 1          | NO
-- SysEndTime   | datetime2 | 1          | NO

PRINT '';

-- VALIDATION 1.4: Verify PERIOD FOR SYSTEM_TIME exists
PRINT 'VALIDATION 1.4: Verify PERIOD FOR SYSTEM_TIME configured';
PRINT '==========================================================';

SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    c1.name AS period_start_column,
    c2.name AS period_end_column
FROM sys.tables t
INNER JOIN sys.periods p ON t.object_id = p.object_id
INNER JOIN sys.columns c1 ON p.start_column_id = c1.column_id AND t.object_id = c1.object_id
INNER JOIN sys.columns c2 ON p.end_column_id = c2.column_id AND t.object_id = c2.object_id
WHERE SCHEMA_NAME(t.schema_id) = 'engineering' AND t.name = 'dies';

-- Expected result:
-- schema_name | table_name | period_start_column | period_end_column
-- engineering | dies       | SysStartTime        | SysEndTime

PRINT '';

-- VALIDATION 1.5: Record count in dies and dies_versions
PRINT 'VALIDATION 1.5: Record count in dies and dies_versions';
PRINT '========================================================';

DECLARE @DieCount INT, @VersionCount INT;

SELECT @DieCount = COUNT(*) FROM engineering.dies;
SELECT @VersionCount = COUNT(*) FROM engineering.dies_versions;

SELECT
    'dies' AS TableName,
    @DieCount AS RecordCount
UNION ALL
SELECT
    'dies_versions' AS TableName,
    @VersionCount AS RecordCount;

-- Expected result:
-- TableName     | RecordCount
-- dies          | [number of current dies]
-- dies_versions | [typically 0 immediately after migration; grows as changes occur]

PRINT '';

-- VALIDATION 1.6: Verify ForeignKey relationships intact
PRINT 'VALIDATION 1.6: Verify ForeignKey relationships still valid';
PRINT '===========================================================';

SELECT
    CONSTRAINT_NAME,
    TABLE_SCHEMA,
    TABLE_NAME,
    REFERENCED_TABLE_SCHEMA,
    REFERENCED_TABLE_NAME,
    COUNT(*) AS FK_Count
FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS rc
INNER JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE kcu ON rc.CONSTRAINT_NAME = kcu.CONSTRAINT_NAME
WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'dies'
GROUP BY CONSTRAINT_NAME, TABLE_SCHEMA, TABLE_NAME, REFERENCED_TABLE_SCHEMA, REFERENCED_TABLE_NAME
ORDER BY CONSTRAINT_NAME;

-- Expected result:
-- CONSTRAINT_NAME          | TABLE_NAME | REFERENCED_TABLE_NAME
-- FK_dies_company          | dies       | companies
-- FK_dies_process_type     | dies       | process_types
-- FK_dies_press_line       | dies       | press_lines
-- (3 FKs, all intact)

PRINT '';

-- VALIDATION 1.7: Verify triggers still enforce immutability
PRINT 'VALIDATION 1.7: Verify immutability trigger still exists';
PRINT '==========================================================';

SELECT
    name AS trigger_name,
    is_disabled,
    CASE WHEN is_disabled = 0 THEN 'ENABLED' ELSE 'DISABLED' END AS status
FROM sys.triggers
WHERE parent_class = 1 AND parent_id = OBJECT_ID('engineering.dies')
AND name = 'TR_dies_immutable_die_number';

-- Expected result:
-- trigger_name                      | status
-- TR_dies_immutable_die_number     | ENABLED

PRINT '';

-- VALIDATION 1.8: Test immutability trigger (should FAIL)
PRINT 'VALIDATION 1.8: Test immutability trigger';
PRINT '==========================================';

PRINT 'Attempting to update die_number (should FAIL)...';

BEGIN TRY
    DECLARE @TestDieId UNIQUEIDENTIFIER;
    SELECT TOP 1 @TestDieId = id FROM engineering.dies WHERE is_active = 1;

    UPDATE engineering.dies
    SET die_number = 'TEST-INVALID'
    WHERE id = @TestDieId;

    PRINT '  [FAIL] Immutability trigger did NOT fire. Something is wrong!';
END TRY
BEGIN CATCH
    PRINT '  [PASS] Immutability trigger fired as expected: ' + ERROR_MESSAGE();
END CATCH

PRINT '';

-- VALIDATION 1.9: Verify indexes on dies_versions
PRINT 'VALIDATION 1.9: Verify indexes on dies_versions';
PRINT '================================================';

SELECT
    i.name AS index_name,
    i.type_desc AS index_type,
    ic.column_id,
    c.name AS column_name,
    ic.key_ordinal
FROM sys.indexes i
INNER JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
INNER JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
WHERE OBJECT_NAME(i.object_id) = 'dies_versions' AND SCHEMA_NAME(OBJECT_SCHEMA_ID(i.object_id)) = 'engineering'
ORDER BY i.name, ic.key_ordinal;

-- Expected result:
-- index_name                        | index_type        | column_name
-- IX_dies_versions_time             | CLUSTERED         | SysStartTime
-- IX_dies_versions_time             | CLUSTERED         | SysEndTime
-- IX_dies_versions_id_start         | NONCLUSTERED      | id
-- IX_dies_versions_id_start         | NONCLUSTERED      | SysStartTime
-- IX_dies_versions_status           | NONCLUSTERED      | status
-- (Multiple indexes for query performance)

PRINT '';

-- VALIDATION 1.10: Test temporal query (current state)
PRINT 'VALIDATION 1.10: Test temporal query - current state';
PRINT '=====================================================';

SELECT TOP 3
    id,
    die_number,
    status,
    SysStartTime,
    SysEndTime,
    DATEDIFF(DAY, SysStartTime, SysEndTime) AS VersionAgeInDays
FROM engineering.dies
WHERE is_active = 1
ORDER BY modified_at DESC;

PRINT '';

-- VALIDATION 1.11: Performance baseline (SELECT without temporal filtering)
PRINT 'VALIDATION 1.11: Performance baseline query';
PRINT '============================================';

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT TOP 100
    id,
    die_number,
    status,
    current_strokes,
    modified_at
FROM engineering.dies
WHERE is_active = 1
AND status IN ('active', 'maintenance')
ORDER BY modified_at DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

-- Expected: <100ms, similar to pre-migration performance

PRINT '';
PRINT '========================================';
PRINT 'VALIDATION COMPLETE';
PRINT '========================================';
PRINT '';

GO

-- ============================================================================
-- SECTION 2: EMERGENCY ROLLBACK SCRIPT
-- Only run this if migration MUST be reverted
-- WARNING: All temporal history will be lost!
-- ============================================================================

/*
IMPORTANT: Read before executing rollback

The rollback script below will:
1. Disable SYSTEM_VERSIONING on dies
2. Drop engineering.dies_versions (PERMANENT DATA LOSS)
3. Remove temporal columns (SysStartTime, SysEndTime)
4. Return dies table to pre-migration state

This CANNOT be undone without restoring from backup.

Only execute if:
- Application is completely broken after migration
- Critical bugs prevent normal operation
- Business cannot accept 5-8 second fix time

Steps to execute rollback:
1. Uncomment the entire SECTION 2 block
2. Review each step carefully
3. Take full backup BEFORE executing
4. Have DBA present
5. Confirm execution with team lead
6. Execute rollback script
7. Re-test application immediately
8. Document reasons in migration log
*/

-- ============================================================================
-- ROLLBACK MIGRATION 215 - EMERGENCY ONLY
-- ============================================================================
/*

PRINT '';
PRINT '========================================';
PRINT 'EMERGENCY ROLLBACK: MIGRATION 215';
PRINT '========================================';
PRINT '';
PRINT 'WARNING: This will delete all temporal history!';
PRINT 'Ensure backup exists before proceeding.';
PRINT '';

-- ROLLBACK STEP 1: Disable SYSTEM_VERSIONING
PRINT 'ROLLBACK STEP 1: Disabling SYSTEM_VERSIONING...';

BEGIN TRY
    IF EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND TEMPORAL_TYPE = 2
    )
    BEGIN
        ALTER TABLE engineering.dies
        SET (SYSTEM_VERSIONING = OFF);

        PRINT '  [SUCCESS] SYSTEM_VERSIONING disabled';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] dies is not temporal, versioning already off';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Failed to disable SYSTEM_VERSIONING: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ROLLBACK STEP 2: Drop history table
PRINT '';
PRINT 'ROLLBACK STEP 2: Dropping dies_versions history table...';

BEGIN TRY
    IF EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions'
    )
    BEGIN
        DROP TABLE engineering.dies_versions;
        PRINT '  [SUCCESS] dies_versions dropped (PERMANENT DATA LOSS)';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] dies_versions does not exist';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Failed to drop dies_versions: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ROLLBACK STEP 3: Remove PERIOD FOR SYSTEM_TIME
PRINT '';
PRINT 'ROLLBACK STEP 3: Removing PERIOD FOR SYSTEM_TIME...';

BEGIN TRY
    IF EXISTS (
        SELECT 1 FROM sys.periods
        WHERE object_id = OBJECT_ID('engineering.dies')
    )
    BEGIN
        ALTER TABLE engineering.dies
        DROP PERIOD FOR SYSTEM_TIME;

        PRINT '  [SUCCESS] PERIOD removed';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] PERIOD does not exist';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Failed to remove PERIOD: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ROLLBACK STEP 4: Drop system columns
PRINT '';
PRINT 'ROLLBACK STEP 4: Dropping system columns...';

BEGIN TRY
    IF EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND COLUMN_NAME='SysStartTime'
    )
    BEGIN
        ALTER TABLE engineering.dies
        DROP COLUMN SysStartTime, SysEndTime;

        PRINT '  [SUCCESS] System columns dropped';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] System columns do not exist';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Failed to drop system columns: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ROLLBACK STEP 5: Verify rollback
PRINT '';
PRINT 'ROLLBACK STEP 5: Verifying rollback...';

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND TEMPORAL_TYPE = 2
)
BEGIN
    PRINT '  [PASS] dies is no longer TEMPORAL TABLE';
END
ELSE
BEGIN
    PRINT '  [FAIL] dies is still TEMPORAL. Rollback incomplete!';
END

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions'
)
BEGIN
    PRINT '  [PASS] dies_versions no longer exists';
END
ELSE
BEGIN
    PRINT '  [FAIL] dies_versions still exists. Rollback incomplete!';
END

PRINT '';
PRINT '========================================';
PRINT 'ROLLBACK COMPLETED';
PRINT '========================================';
PRINT '';
PRINT 'Post-rollback actions:';
PRINT '  1. Restart application';
PRINT '  2. Verify dies forms work normally';
PRINT '  3. Check for errors in logs';
PRINT '  4. Document reasons for rollback';
PRINT '  5. Schedule team discussion';
PRINT '';

*/

GO

-- ============================================================================
-- SECTION 3: MONITORING QUERIES
-- Run periodically to monitor temporal table health
-- ============================================================================

PRINT '';
PRINT '========================================';
PRINT 'SECTION 3: MONITORING QUERIES';
PRINT '========================================';
PRINT '';
PRINT 'Run these queries periodically (daily, weekly) to monitor';
PRINT 'the health and size of the temporal table.';
PRINT '';

-- MONITORING 3.1: dies_versions table size
PRINT 'MONITORING 3.1: Table and index sizes';
PRINT '======================================';

SELECT
    OBJECT_NAME(i.object_id) AS table_name,
    i.name AS index_name,
    (ps.in_row_data_page_count + ps.lob_used_page_count) * 8 / 1024 AS size_mb,
    CASE WHEN i.index_id = 0 THEN 'HEAP' ELSE i.type_desc END AS index_type
FROM sys.dm_db_partition_stats ps
INNER JOIN sys.indexes i ON ps.object_id = i.object_id AND ps.index_id = i.index_id
WHERE OBJECT_NAME(i.object_id) IN ('dies', 'dies_versions')
AND SCHEMA_NAME(OBJECT_SCHEMA_ID(i.object_id)) = 'engineering'
ORDER BY table_name, size_mb DESC;

PRINT '';

-- MONITORING 3.2: Historical version growth
PRINT 'MONITORING 3.2: Historical version count by status';
PRINT '===================================================';

SELECT
    status,
    COUNT(*) AS version_count,
    MIN(SysStartTime) AS oldest_version,
    MAX(SysStartTime) AS newest_version,
    DATEDIFF(DAY, MIN(SysStartTime), MAX(SysStartTime)) AS age_in_days
FROM engineering.dies_versions
GROUP BY status
ORDER BY version_count DESC;

PRINT '';

-- MONITORING 3.3: Most frequently changed dies
PRINT 'MONITORING 3.3: Most frequently changed dies';
PRINT '==============================================';

SELECT TOP 10
    dv.die_number,
    COUNT(*) AS change_count,
    MIN(dv.SysStartTime) AS first_change,
    MAX(dv.SysStartTime) AS last_change,
    COUNT(DISTINCT dv.modified_by) AS users_who_changed
FROM engineering.dies_versions dv
GROUP BY dv.die_number
ORDER BY change_count DESC;

PRINT '';

-- MONITORING 3.4: Query for dies not changed since migration
PRINT 'MONITORING 3.4: Dies with no changes since migration';
PRINT '======================================================';

SELECT
    d.id,
    d.die_number,
    d.status,
    d.SysStartTime,
    DATEDIFF(DAY, d.SysStartTime, GETUTCDATE()) AS days_since_migration
FROM engineering.dies d
LEFT JOIN engineering.dies_versions dv ON d.id = dv.id
WHERE dv.id IS NULL
AND d.is_active = 1
ORDER BY d.SysStartTime;

-- Expected: All dies created before migration should be in this list

PRINT '';
PRINT '========================================';
PRINT 'MONITORING QUERIES COMPLETE';
PRINT '========================================';
PRINT '';

GO
