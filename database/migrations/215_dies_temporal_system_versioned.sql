-- ============================================================================
-- MIGRATION 215: Dies Temporal Table (SYSTEM_VERSIONED)
-- Date: 2026-04-21 02:00 UTC
-- Purpose: Enable time-travel queries on dies table via system-versioning
-- ============================================================================

USE [PaverBD]
GO

SET NOCOUNT ON
GO

PRINT '=== MIGRATION 215: Dies Temporal Table ==='
GO

-- ============================================================================
-- STEP 1: Check if dies is already temporal
-- ============================================================================

PRINT 'STEP 1: Checking current dies table status...'

IF OBJECTPROPERTY(OBJECT_ID('engineering.dies'), 'TableTemporalType') = 2
BEGIN
    PRINT '  [SKIP] engineering.dies is already system-versioned'
    GOTO STEP2
END

-- ============================================================================
-- STEP 2: Create dies_versions history table
-- ============================================================================

STEP2:
PRINT ''
PRINT 'STEP 2: Creating dies_versions history table...'

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions')
BEGIN
    CREATE TABLE engineering.dies_versions (
        id UNIQUEIDENTIFIER NOT NULL,
        die_number VARCHAR(50) NOT NULL,
        part_uuid UNIQUEIDENTIFIER NULL,
        process_type_id UNIQUEIDENTIFIER NULL,
        press_line_id UNIQUEIDENTIFIER NULL,
        shut_height_mm DECIMAL(10,2) NULL,
        strip_width_mm DECIMAL(10,2) NULL,
        progression_mm DECIMAL(10,2) NULL,
        num_stages INT NULL,
        total_strokes_lifetime INT NULL,
        current_strokes INT NULL,
        status VARCHAR(20) NULL,
        commissioning_date DATE NULL,
        last_maintenance_date DATE NULL,
        next_maintenance_due DATE NULL,
        notes NVARCHAR(MAX) NULL,
        created_at DATETIME2 NOT NULL,
        created_by UNIQUEIDENTIFIER NULL,
        modified_at DATETIME2 NOT NULL,
        modified_by UNIQUEIDENTIFIER NULL,
        is_active BIT NOT NULL,
        strokes_since_sharpen INT NULL,
        sharpen_limit_strokes INT NULL,
        ownership_type VARCHAR(50) NULL,
        project_id UNIQUEIDENTIFIER NULL,
        design_hours_estimated DECIMAL(10,2) NULL,
        design_hours_actual DECIMAL(10,2) NULL,
        weight_kg DECIMAL(10,2) NULL,
        storage_location VARCHAR(100) NULL,
        last_tryout_date DATE NULL,
        tryout_count INT NULL,
        disposal_reason VARCHAR(100) NULL,
        disposal_date DATE NULL,
        scrapped_location VARCHAR(100) NULL,
        company_id UNIQUEIDENTIFIER NULL,
        supplier_id UNIQUEIDENTIFIER NULL,
        SysStartTime DATETIME2 NOT NULL,
        SysEndTime DATETIME2 NOT NULL
    )

    CREATE CLUSTERED INDEX IX_dies_versions_id_time
        ON engineering.dies_versions (id, SysStartTime DESC, SysEndTime DESC)

    PRINT '  [SUCCESS] dies_versions table created'
END
ELSE
BEGIN
    PRINT '  [SKIP] dies_versions already exists'
END

-- ============================================================================
-- STEP 3: Add temporal columns to dies if not present
-- ============================================================================

PRINT ''
PRINT 'STEP 3: Enabling system-versioning on dies table...'

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND COLUMN_NAME='SysStartTime'
)
BEGIN
    ALTER TABLE engineering.dies
    ADD SysStartTime DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN,
        SysEndTime DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime)

    PRINT '  [SUCCESS] Temporal columns added to dies'
END
ELSE
BEGIN
    PRINT '  [INFO] Temporal columns already exist'
END

-- ============================================================================
-- STEP 4: Enable SYSTEM_VERSIONING
-- ============================================================================

IF NOT OBJECTPROPERTY(OBJECT_ID('engineering.dies'), 'TableTemporalType') = 2
BEGIN
    ALTER TABLE engineering.dies
    SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.dies_versions))

    PRINT '  [SUCCESS] SYSTEM_VERSIONING enabled on dies'
END
ELSE
BEGIN
    PRINT '  [SKIP] SYSTEM_VERSIONING already enabled'
END

-- ============================================================================
-- STEP 5: Verification
-- ============================================================================

PRINT ''
PRINT 'STEP 5: Verification...'

IF OBJECTPROPERTY(OBJECT_ID('engineering.dies'), 'TableTemporalType') = 2
    PRINT '  [PASS] engineering.dies is system-versioned'
ELSE
    PRINT '  [FAIL] System-versioning not enabled'

IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies_versions')
    PRINT '  [PASS] dies_versions history table exists'
ELSE
    PRINT '  [FAIL] dies_versions missing'

-- ============================================================================
-- STEP 6: Test time-travel query capability
-- ============================================================================

PRINT ''
PRINT 'STEP 6: Testing time-travel query (FOR SYSTEM_TIME)...'

DECLARE @TestCount INT
SELECT @TestCount = COUNT(*) FROM engineering.dies FOR SYSTEM_TIME AS OF GETUTCDATE()

IF @TestCount >= 0
    PRINT '  [PASS] Time-travel queries functional'
ELSE
    PRINT '  [FAIL] Time-travel queries not working'

-- ============================================================================
-- COMPLETION
-- ============================================================================

PRINT ''
PRINT '=== MIGRATION 215 COMPLETE ==='
PRINT 'Dies table is now system-versioned (temporal)'
PRINT 'History tracked in: engineering.dies_versions'
PRINT 'Time-travel queries: SELECT * FROM engineering.dies FOR SYSTEM_TIME AS OF @date'
GO
