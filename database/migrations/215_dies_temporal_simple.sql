USE [PaverBD]
GO

SET NOCOUNT ON
GO

PRINT '=== MIGRATION 215: Dies Temporal Table ==='
GO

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

    PRINT '[SUCCESS] dies_versions table created'
END
ELSE
BEGIN
    PRINT '[SKIP] dies_versions already exists'
END
GO

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='dies' AND COLUMN_NAME='SysStartTime'
)
BEGIN
    ALTER TABLE engineering.dies
    ADD SysStartTime DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN,
        SysEndTime DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN,
        PERIOD FOR SYSTEM_TIME (SysStartTime, SysEndTime)

    PRINT '[SUCCESS] Temporal columns added to dies'
END
ELSE
BEGIN
    PRINT '[INFO] Temporal columns already exist'
END
GO

IF NOT OBJECTPROPERTY(OBJECT_ID('engineering.dies'), 'TableTemporalType') = 2
BEGIN
    ALTER TABLE engineering.dies
    SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = engineering.dies_versions))

    PRINT '[SUCCESS] SYSTEM_VERSIONING enabled'
END
ELSE
BEGIN
    PRINT '[SKIP] SYSTEM_VERSIONING already enabled'
END
GO

IF OBJECTPROPERTY(OBJECT_ID('engineering.dies'), 'TableTemporalType') = 2
    PRINT '[PASS] Dies is system-versioned'
ELSE
    PRINT '[FAIL] System-versioning not enabled'
GO

PRINT ''
PRINT '=== MIGRATION 215 COMPLETE ==='
PRINT 'Dies table is now system-versioned'
PRINT 'History: engineering.dies_versions'
GO
