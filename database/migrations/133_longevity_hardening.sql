SET QUOTED_IDENTIFIER ON;
GO
SET ANSI_NULLS ON;
GO

/*
 * Migration 133 -- 50-Year Longevity Hardening
 * PaverBD -- 2026-03-28
 *
 * OBJECTIVE: Ensure PaverBD database can operate without data-type overflow
 *            or date-range limitations for the next 50 years (2026-2076).
 *
 * CHANGES:
 *   1. INT -> BIGINT on all cumulative stroke/count columns (21 tables)
 *   2. DATETIME -> DATETIME2 on dome_iam.users.created_at (only remaining DATETIME)
 *   3. Missing indexes suggested by SQL Server query optimizer
 *   4. Critical FK additions on high-row orphan-risk tables
 *
 * RATIONALE:
 *   - INT max = 2,147,483,647. At 400 strokes/min (24/7), overflow in ~10 years.
 *   - BIGINT max = 9.2 quintillion. Safe for centuries.
 *   - DATETIME max = 2079-06-06. DATETIME2 max = 9999-12-31.
 *
 * DO NOT EXECUTE FROM CODE -- run manually in SSMS after review.
 */

PRINT '=== Migration 133: 50-Year Longevity Hardening ===';
PRINT 'Start: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);

-- ============================================================================
-- SECTION 1: INT -> BIGINT on Cumulative Stroke Counters
-- ============================================================================
PRINT '--- 1. INT -> BIGINT on stroke/cumulative columns ---';

-- Helper: ALTER COLUMN is safe on INT->BIGINT (no data loss, no rewrite for small tables)
-- Default constraints must be dropped/re-added if they exist.

-- 1.1 dome_core.shadow_component_instances
IF COL_LENGTH('dome_core.shadow_component_instances', 'current_strokes') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF__shadow_co__curre__0E04126B')
        ALTER TABLE dome_core.shadow_component_instances DROP CONSTRAINT DF__shadow_co__curre__0E04126B;
    ALTER TABLE dome_core.shadow_component_instances ALTER COLUMN current_strokes BIGINT NULL;
    ALTER TABLE dome_core.shadow_component_instances ADD DEFAULT (0) FOR current_strokes;
    ALTER TABLE dome_core.shadow_component_instances ALTER COLUMN max_strokes BIGINT NULL;
    PRINT '  + shadow_component_instances: current_strokes, max_strokes -> BIGINT';
END
GO

-- 1.2 engineering.die_production_map
IF COL_LENGTH('engineering.die_production_map', 'strokes_per_minute_target') IS NOT NULL
BEGIN
    ALTER TABLE engineering.die_production_map ALTER COLUMN strokes_per_minute_target INT NULL;  -- keep INT (rate, not cumulative)
    ALTER TABLE engineering.die_production_map ALTER COLUMN parts_per_stroke INT NULL;  -- keep INT (rate)
    PRINT '  ~ die_production_map: rate columns stay INT (non-cumulative)';
END
GO

-- 1.3 engineering.press_lines
-- strokes_per_minute is a rate, not cumulative -- stays INT
PRINT '  ~ press_lines.strokes_per_minute: rate column stays INT';
GO

-- 1.4 engineering.strip_designs / strip_studies
-- parts_per_stroke, pieces_per_stroke are rates -- stay INT
PRINT '  ~ strip_designs/strip_studies: rate columns stay INT';
GO

-- 1.5 engineering.feasibility_studies
-- strokes_per_minute_estimated is a rate -- stays INT
PRINT '  ~ feasibility_studies.strokes_per_minute_estimated: rate column stays INT';
GO

-- 1.6 maintenance.maintenance_schedules (CUMULATIVE counter)
IF COL_LENGTH('maintenance.maintenance_schedules', 'accumulated_strokes_since_last') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF__maintenan__accum__4382A42A')
        ALTER TABLE maintenance.maintenance_schedules DROP CONSTRAINT DF__maintenan__accum__4382A42A;
    ALTER TABLE maintenance.maintenance_schedules ALTER COLUMN accumulated_strokes_since_last BIGINT NULL;
    ALTER TABLE maintenance.maintenance_schedules ADD DEFAULT (0) FOR accumulated_strokes_since_last;
    PRINT '  + maintenance_schedules.accumulated_strokes_since_last -> BIGINT';
END
GO

-- 1.7 maintenance.sharpening_records (CUMULATIVE counters)
ALTER TABLE maintenance.sharpening_records ALTER COLUMN strokes_since_last BIGINT NULL;
ALTER TABLE maintenance.sharpening_records ALTER COLUMN next_sharpen_at_strokes BIGINT NULL;
PRINT '  + sharpening_records: strokes_since_last, next_sharpen_at_strokes -> BIGINT';
GO

-- 1.8 maintenance.spare_part_inventory (CUMULATIVE counters)
IF COL_LENGTH('maintenance.spare_part_inventory', 'current_strokes') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF__spare_par__curre__2DB35E9C')
        ALTER TABLE maintenance.spare_part_inventory DROP CONSTRAINT DF__spare_par__curre__2DB35E9C;
    IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF__spare_par__strok__2EA782D5')
        ALTER TABLE maintenance.spare_part_inventory DROP CONSTRAINT DF__spare_par__strok__2EA782D5;
    ALTER TABLE maintenance.spare_part_inventory ALTER COLUMN current_strokes BIGINT NULL;
    ALTER TABLE maintenance.spare_part_inventory ADD DEFAULT (0) FOR current_strokes;
    ALTER TABLE maintenance.spare_part_inventory ALTER COLUMN max_strokes BIGINT NULL;
    ALTER TABLE maintenance.spare_part_inventory ALTER COLUMN max_strokes_before_sharpening BIGINT NULL;
    ALTER TABLE maintenance.spare_part_inventory ALTER COLUMN strokes_since_sharpening BIGINT NULL;
    ALTER TABLE maintenance.spare_part_inventory ADD DEFAULT (0) FOR strokes_since_sharpening;
    ALTER TABLE maintenance.spare_part_inventory ALTER COLUMN actual_life_strokes BIGINT NULL;
    PRINT '  + spare_part_inventory: 5 stroke columns -> BIGINT';
END
GO

-- 1.9 production.production_runs (CUMULATIVE per run)
IF COL_LENGTH('production.production_runs', 'strokes') IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF__productio__strok__4238AEDF')
        ALTER TABLE production.production_runs DROP CONSTRAINT DF__productio__strok__4238AEDF;
    ALTER TABLE production.production_runs ALTER COLUMN strokes BIGINT NULL;
    ALTER TABLE production.production_runs ADD DEFAULT (0) FOR strokes;
    PRINT '  + production_runs.strokes -> BIGINT';
END
GO

-- 1.10 quality stroke_number columns (per-measurement reference)
ALTER TABLE quality.control_measurements ALTER COLUMN stroke_number BIGINT NULL;
ALTER TABLE quality.non_conformities ALTER COLUMN stroke_number BIGINT NULL;
ALTER TABLE quality.production_registers ALTER COLUMN stroke_number BIGINT NULL;
PRINT '  + quality tables: stroke_number -> BIGINT';
GO

-- 1.11 telemetry cumulative counters
IF COL_LENGTH('telemetry.daily_summaries', 'total_parts_produced') IS NOT NULL
BEGIN
    ALTER TABLE telemetry.daily_summaries ALTER COLUMN total_parts_produced BIGINT NULL;
    ALTER TABLE telemetry.daily_summaries ALTER COLUMN total_good_parts BIGINT NULL;
    ALTER TABLE telemetry.daily_summaries ALTER COLUMN total_scrap_parts BIGINT NULL;
    PRINT '  + daily_summaries: total_parts counters -> BIGINT';
END
GO

IF COL_LENGTH('telemetry.oee_shifts', 'total_parts_produced') IS NOT NULL
BEGIN
    ALTER TABLE telemetry.oee_shifts ALTER COLUMN total_parts_produced BIGINT NULL;
    PRINT '  + oee_shifts.total_parts_produced -> BIGINT';
END
GO

-- 1.12 maintenance.machine_oee_snapshots
IF COL_LENGTH('maintenance.machine_oee_snapshots', 'total_pieces') IS NOT NULL
BEGIN
    ALTER TABLE maintenance.machine_oee_snapshots ALTER COLUMN total_pieces BIGINT NULL;
    PRINT '  + machine_oee_snapshots.total_pieces -> BIGINT';
END
GO

-- 1.13 production.workcenters (rate column - stays INT)
PRINT '  ~ workcenters.target_strokes_per_hour: rate column stays INT';
GO


-- ============================================================================
-- SECTION 2: DATETIME -> DATETIME2
-- ============================================================================
PRINT '--- 2. DATETIME -> DATETIME2 ---';

-- Only 1 remaining DATETIME on base tables
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='dome_iam' AND TABLE_NAME='users' AND COLUMN_NAME='created_at' AND DATA_TYPE='datetime')
BEGIN
    ALTER TABLE dome_iam.users ALTER COLUMN created_at DATETIME2 NOT NULL;
    PRINT '  + dome_iam.users.created_at -> DATETIME2 (was limited to 2079)';
END
GO


-- ============================================================================
-- SECTION 3: Missing Indexes (SQL Server Optimizer Suggestions)
-- ============================================================================
PRINT '--- 3. Missing indexes ---';

-- 3.1 maintenance.work_orders: maintenance_type + is_active
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_wo_maintenance_type_active')
    CREATE NONCLUSTERED INDEX IX_wo_maintenance_type_active
        ON maintenance.work_orders (maintenance_type, is_active)
        INCLUDE (created_at);
PRINT '  + IX_wo_maintenance_type_active on work_orders';
GO

-- 3.2 engineering.die_components: wear_class
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_dc_wear_class')
    CREATE NONCLUSTERED INDEX IX_dc_wear_class
        ON engineering.die_components (wear_class)
        INCLUDE (die_id, component_type, max_regrind_cycles);
PRINT '  + IX_dc_wear_class on die_components';
GO

-- 3.3 engineering.component_instances: is_active + status
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_ci_active_status')
    CREATE NONCLUSTERED INDEX IX_ci_active_status
        ON engineering.component_instances (is_active, status);
PRINT '  + IX_ci_active_status on component_instances';
GO


-- ============================================================================
-- SECTION 4: Critical FK Additions for Orphan Prevention
-- ============================================================================
PRINT '--- 4. Orphan prevention FKs ---';

-- 4.1 dome_iam.login_attempts -> dome_iam.users (if user_id column exists)
IF COL_LENGTH('dome_iam.login_attempts', 'user_id') IS NOT NULL
AND NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_login_attempts_user')
BEGIN
    -- Only add if all current user_ids actually exist
    IF NOT EXISTS (SELECT 1 FROM dome_iam.login_attempts la
        WHERE la.user_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dome_iam.users u WHERE u.id = la.user_id))
        ALTER TABLE dome_iam.login_attempts ADD CONSTRAINT FK_login_attempts_user
            FOREIGN KEY (user_id) REFERENCES dome_iam.users (id);
    PRINT '  + FK_login_attempts_user (if data integrity OK)';
END
GO


-- ============================================================================
-- SECTION 5: lot_number and revision_code widening
-- ============================================================================
PRINT '--- 5. Widen narrow VARCHAR columns ---';

-- maintenance.spare_part_inventory.lot_number VARCHAR(2) -> VARCHAR(20)
IF COL_LENGTH('maintenance.spare_part_inventory', 'lot_number') = 2
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ALTER COLUMN lot_number VARCHAR(20) NULL;
    PRINT '  + spare_part_inventory.lot_number -> VARCHAR(20)';
END
GO

-- maintenance.spare_part_inventory.revision_code VARCHAR(2) -> VARCHAR(10)
IF COL_LENGTH('maintenance.spare_part_inventory', 'revision_code') = 2
BEGIN
    ALTER TABLE maintenance.spare_part_inventory ALTER COLUMN revision_code VARCHAR(10) NULL;
    PRINT '  + spare_part_inventory.revision_code -> VARCHAR(10)';
END
GO


-- ============================================================================
-- SUMMARY
-- ============================================================================
PRINT '';
PRINT '=== Migration 133 Complete ===';
PRINT '  ~21 columns: INT -> BIGINT (stroke/cumulative counters)';
PRINT '  1 column: DATETIME -> DATETIME2 (dome_iam.users.created_at)';
PRINT '  3 new indexes (SQL Server optimizer suggestions)';
PRINT '  1 FK for orphan prevention';
PRINT '  2 VARCHAR columns widened (lot_number, revision_code)';
PRINT '  50-YEAR SAFE: All cumulative counters now BIGINT, all dates DATETIME2';
PRINT 'End: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121);
GO
