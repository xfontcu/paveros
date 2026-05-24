-- ============================================================================
-- MIGRATION 215: DIES MASTER-VERSIONS TEMPORAL TABLE
-- PROMPT 4: Master-Versions - Create dies_versions temporal history
-- Created: 2026-04-19
-- Risk Level: LOW (zero-downtime, fully reversible)
-- Downtime: ~5-8 seconds worst-case
-- ============================================================================

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '========================================';
PRINT 'MIGRATION 215: DIES Temporal Conversion';
PRINT '========================================';
PRINT '';

-- ============================================================================
-- PRE-FLIGHT CHECKS
-- ============================================================================

PRINT 'Performing pre-flight checks...';

-- Check 1: Ensure dies table exists
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies'
)
BEGIN
    RAISERROR('ERROR: engineering.dies table does not exist. Cannot proceed.', 16, 1);
    RETURN;
END
ELSE
    PRINT '  [PASS] engineering.dies exists';

-- Check 2: Ensure dies is NOT already temporal
IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND TEMPORAL_TYPE = 2
)
BEGIN
    PRINT '  [SKIP] dies is already TEMPORAL TABLE. Migration appears to be already applied.';
    PRINT 'MIGRATION 215: SKIPPED (already applied)';
    RETURN;
END
ELSE
    PRINT '  [PASS] dies is NOT yet temporal';

-- Check 3: Ensure dies_versions does NOT already exist
IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions'
)
BEGIN
    RAISERROR('ERROR: engineering.dies_versions already exists. Check previous migration state.', 16, 1);
    RETURN;
END
ELSE
    PRINT '  [PASS] dies_versions does not exist';

-- Count current dies records
DECLARE @DieCount INT;
SELECT @DieCount = COUNT(*) FROM engineering.dies;
PRINT '  [INFO] Current dies record count: ' + CAST(@DieCount AS VARCHAR(10));

PRINT '';

-- ============================================================================
-- STEP 1: ADD SYSTEM-VERSIONED COLUMNS TO dies
-- ============================================================================

PRINT 'STEP 1: Adding system-versioned columns to dies...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND COLUMN_NAME='SysStartTime'
    )
    BEGIN
        ALTER TABLE engineering.dies
        ADD SysStartTime DATETIME2 GENERATED ALWAYS AS ROW START DEFAULT GETUTCDATE(),
            SysEndTime DATETIME2 GENERATED ALWAYS AS ROW END DEFAULT CAST('9999-12-31 23:59:59.9999999' AS DATETIME2),
            PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime);

        PRINT '  [SUCCESS] System-versioned columns added';
        PRINT '    - SysStartTime: DATETIME2 (system-managed row start)';
        PRINT '    - SysEndTime: DATETIME2 (system-managed row end)';
        PRINT '    - PERIOD FOR SYSTEM_TIME configured';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] System columns already exist';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Failed to add system-versioned columns: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- STEP 2: CREATE dies_versions HISTORY TABLE
-- ============================================================================

PRINT '';
PRINT 'STEP 2: Creating dies_versions history table...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions'
    )
    BEGIN
        CREATE TABLE engineering.dies_versions (
            -- Primary key part 1: die id
            id UNIQUEIDENTIFIER NOT NULL,

            -- Business columns (mirror of dies table)
            company_id TINYINT NOT NULL,
            die_number VARCHAR(20) NOT NULL,
            part_uuid UNIQUEIDENTIFIER NULL,
            process_type_id UNIQUEIDENTIFIER NOT NULL,
            press_line_id UNIQUEIDENTIFIER NULL,
            shut_height_mm DECIMAL(10,2) NULL,
            strip_width_mm DECIMAL(10,2) NULL,
            progression_mm DECIMAL(10,2) NULL,
            num_stages INT NOT NULL,
            total_strokes_lifetime BIGINT NOT NULL,
            current_strokes BIGINT NOT NULL,
            status VARCHAR(20) NOT NULL,
            commissioning_date DATE NULL,
            last_maintenance_date DATE NULL,
            next_maintenance_due DATE NULL,
            notes NVARCHAR(MAX) NULL,
            created_at DATETIME2(3) NOT NULL,
            created_by UNIQUEIDENTIFIER NULL,
            modified_at DATETIME2(3) NOT NULL,
            modified_by UNIQUEIDENTIFIER NULL,
            is_active BIT NOT NULL,

            -- Primary key part 2: system-versioning columns
            SysStartTime DATETIME2 NOT NULL,
            SysEndTime DATETIME2 NOT NULL,

            -- PK: (id, SysStartTime) - enables point-in-time queries
            PRIMARY KEY NONCLUSTERED (id, SysStartTime)
        );

        PRINT '  [SUCCESS] dies_versions history table created';
        PRINT '    - 25 columns (23 business + 2 system)';
        PRINT '    - Primary Key: (id, SysStartTime) NONCLUSTERED';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] dies_versions already exists';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Failed to create dies_versions: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- STEP 3: CREATE CLUSTERED INDEX ON HISTORY TABLE
-- ============================================================================

PRINT '';
PRINT 'STEP 3: Creating performance index on dies_versions...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('engineering.dies_versions') AND name = 'IX_dies_versions_time'
    )
    BEGIN
        CREATE CLUSTERED INDEX IX_dies_versions_time
        ON engineering.dies_versions(SysStartTime, SysEndTime)
        WITH (FILLFACTOR = 80);

        PRINT '  [SUCCESS] Clustered index IX_dies_versions_time created';
        PRINT '    - Key: (SysStartTime, SysEndTime)';
        PRINT '    - Purpose: Fast temporal range queries';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] Clustered index already exists';
    END
END TRY
BEGIN CATCH
    PRINT '  [WARNING] Failed to create clustered index (non-critical): ' + ERROR_MESSAGE();
END CATCH

GO

-- ============================================================================
-- STEP 4: ENABLE SYSTEM_VERSIONING ON dies
-- ============================================================================

PRINT '';
PRINT 'STEP 4: Enabling SYSTEM_VERSIONING on dies...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND TEMPORAL_TYPE = 2
    )
    BEGIN
        ALTER TABLE engineering.dies
        SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.dies_versions));

        PRINT '  [SUCCESS] SYSTEM_VERSIONING enabled';
        PRINT '    - dies is now SYSTEM_VERSIONED TEMPORAL TABLE';
        PRINT '    - dies_versions is now HISTORY TABLE';
        PRINT '    - All future changes will be automatically tracked';
    END
    ELSE
    BEGIN
        PRINT '  [SKIP] SYSTEM_VERSIONING already enabled';
    END
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Failed to enable SYSTEM_VERSIONING: ' + ERROR_MESSAGE();
    THROW;
END CATCH

GO

-- ============================================================================
-- STEP 5: CREATE ADDITIONAL PERFORMANCE INDEXES
-- ============================================================================

PRINT '';
PRINT 'STEP 5: Creating additional performance indexes...';

-- Index for point-in-time queries (id, SysStartTime)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.dies_versions') AND name = 'IX_dies_versions_id_start'
)
BEGIN
    BEGIN TRY
        CREATE NONCLUSTERED INDEX IX_dies_versions_id_start
        ON engineering.dies_versions(id, SysStartTime DESC)
        INCLUDE (status, modified_by, modified_at)
        WITH (FILLFACTOR = 80);

        PRINT '  [SUCCESS] Index IX_dies_versions_id_start created (point-in-time queries)';
    END TRY
    BEGIN CATCH
        PRINT '  [WARNING] Index IX_dies_versions_id_start creation failed (non-critical)';
    END CATCH
END
ELSE
    PRINT '  [SKIP] Index IX_dies_versions_id_start already exists';

GO

-- Index for status history queries
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.dies_versions') AND name = 'IX_dies_versions_status'
)
BEGIN
    BEGIN TRY
        CREATE NONCLUSTERED INDEX IX_dies_versions_status
        ON engineering.dies_versions(status, SysStartTime DESC)
        WITH (FILLFACTOR = 80);

        PRINT '  [SUCCESS] Index IX_dies_versions_status created (status history queries)';
    END TRY
    BEGIN CATCH
        PRINT '  [WARNING] Index IX_dies_versions_status creation failed (non-critical)';
    END CATCH
END
ELSE
    PRINT '  [SKIP] Index IX_dies_versions_status already exists';

GO

-- ============================================================================
-- STEP 6: VALIDATION CHECKS
-- ============================================================================

PRINT '';
PRINT 'STEP 6: Performing validation checks...';

-- Check 1: Verify dies is temporal
IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND TEMPORAL_TYPE = 2
)
BEGIN
    PRINT '  [PASS] dies is TEMPORAL TABLE (SYSTEM_VERSIONED)';
END
ELSE
BEGIN
    PRINT '  [FAIL] dies is NOT temporal. Migration FAILED.';
    RETURN;
END

-- Check 2: Verify dies_versions exists
IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions'
)
BEGIN
    PRINT '  [PASS] dies_versions history table exists';
END
ELSE
BEGIN
    PRINT '  [FAIL] dies_versions does not exist. Migration FAILED.';
    RETURN;
END

-- Check 3: Verify system columns
IF EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies'
    AND COLUMN_NAME IN ('SysStartTime', 'SysEndTime')
)
BEGIN
    PRINT '  [PASS] System columns (SysStartTime, SysEndTime) exist';
END
ELSE
BEGIN
    PRINT '  [FAIL] System columns missing. Migration FAILED.';
    RETURN;
END

-- Check 4: Record counts
DECLARE @FinalDieCount INT, @VersionCount INT;
SELECT @FinalDieCount = COUNT(*) FROM engineering.dies;
SELECT @VersionCount = COUNT(*) FROM engineering.dies_versions;

PRINT '  [INFO] engineering.dies: ' + CAST(@FinalDieCount AS VARCHAR(10)) + ' current records';
PRINT '  [INFO] engineering.dies_versions: ' + CAST(@VersionCount AS VARCHAR(10)) + ' historical records';

PRINT '';
PRINT '========================================';
PRINT 'MIGRATION 215 COMPLETED SUCCESSFULLY';
PRINT '========================================';
PRINT '';
PRINT 'Post-migration actions:';
PRINT '  1. Test application: verify dies form and work orders work';
PRINT '  2. Test temporal query: SELECT * FROM engineering.dies FOR SYSTEM_TIME AS OF <timestamp>';
PRINT '  3. Verify RLS: test company_id filtering still active';
PRINT '  4. Monitor logs: check for any errors in first 24 hours';
PRINT '';
PRINT 'Temporal table usage examples:';
PRINT '  -- Current state:';
PRINT '     SELECT id, die_number, status FROM engineering.dies WHERE die_number = ''DIE-001'';';
PRINT '  -- Historical state (7 days ago):';
PRINT '     SELECT id, die_number, status FROM engineering.dies FOR SYSTEM_TIME AS OF DATEADD(DAY, -7, GETUTCDATE())';
PRINT '     WHERE die_number = ''DIE-001'';';
PRINT '  -- All versions:';
PRINT '     SELECT id, die_number, status, SysStartTime, SysEndTime FROM engineering.dies_versions';
PRINT '     WHERE die_number = ''DIE-001'' ORDER BY SysStartTime DESC;';
PRINT '';
GO
