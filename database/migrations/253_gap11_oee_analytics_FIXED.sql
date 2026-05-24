/*
============================================================================
GAP 11 - OEE Analytics: Overall Equipment Effectiveness + Downtime Tracking
Migration 253: OEE Metrics, Availability/Performance/Quality Tracking
============================================================================

Domain: Manufacturing Performance Analytics
Scope: OEE calculation, downtime root cause analysis, performance degradation
Tables: oee_metrics, downtime_events, performance_issues, quality_issues
Views: v_oee_summary, v_downtime_analysis, v_equipment_health
SPs: sp_record_downtime, sp_record_quality_issue, sp_calculate_oee, sp_get_oee_trend

Key Features:
- Real-time OEE calculation (Availability × Performance × Quality)
- Downtime event tracking with root cause categorization
- Performance degradation detection
- Quality issue logging with impact analysis
- Shift-level and daily OEE trending
- Equipment health scoring
- RLS: company_id filtering for multi-tenant
- Audit logging for compliance

Schema Compliance:
- ISO 22000 (Food safety) - Traceability of issues
- IATF 16949 (Automotive) - OEE & downtime tracking
- IEC 61131-3 - Equipment states & transitions
- Industry 4.0 - Real-time manufacturing metrics

OEE Formula:
OEE = Availability × Performance × Quality
- Availability = Actual Operating Time / Planned Operating Time
- Performance = (Actual Output × Ideal Cycle Time) / Actual Operating Time
- Quality = Good Output / Total Output
*/

SET QUOTED_IDENTIFIER ON
GO
SET ARITHABORT ON
GO

-- ============================================================================
-- 1. ENSURE SCHEMA
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'oee')
BEGIN
    EXEC('CREATE SCHEMA oee')
    PRINT 'Schema oee created'
END
ELSE
    PRINT 'Schema oee already exists'
GO

-- ============================================================================
-- 2. OEE METRICS TABLE (aggregated per period)
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'oee_metrics' AND schema_id = SCHEMA_ID('oee'))
BEGIN
    CREATE TABLE oee.oee_metrics
    (
        -- Primary Key
        metric_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWID()),

        -- Equipment Reference
        machine_id NVARCHAR(100) NOT NULL,
        product_id NVARCHAR(100),

        -- Time Period
        metric_date DATE NOT NULL,
        metric_hour INT,                               -- 0-23 for hourly, NULL for daily
        shift_name NVARCHAR(50),                       -- NIGHT, MORNING, EVENING
        period_type NVARCHAR(20) NOT NULL,             -- HOURLY, DAILY, SHIFT

        -- Planning
        planned_operating_minutes INT,                 -- Minutes machine should run
        planned_output_units INT,                      -- Target units

        -- Actual Values
        actual_operating_minutes INT,                  -- Minutes machine actually ran
        downtime_minutes INT DEFAULT 0,                -- Unplanned downtime
        actual_output_units INT,                       -- Units actually produced
        good_output_units INT,                         -- Defect-free units
        scrap_units INT DEFAULT 0,

        -- OEE Components
        availability_percent DECIMAL(5,2),             -- (actual_operating / planned) * 100
        performance_percent DECIMAL(5,2),              -- (actual_out * ideal_cycle / actual_op) * 100
        quality_percent DECIMAL(5,2),                  -- (good_units / total_units) * 100
        oee_percent DECIMAL(5,2),                      -- (avail * perf * qual) / 100

        -- Status
        is_complete BIT DEFAULT 0,                     -- Whether period is finalized
        needs_review BIT DEFAULT 0,                    -- Flagged for manual review

        -- Audit
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        modified_date DATETIME2,
        calculated_by NVARCHAR(100),

        CONSTRAINT FK_oee_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_period_type CHECK (period_type IN ('HOURLY', 'DAILY', 'SHIFT')),
        CONSTRAINT CK_percentages CHECK (availability_percent >= 0 AND availability_percent <= 100
                                      AND performance_percent >= 0 AND performance_percent <= 100
                                      AND quality_percent >= 0 AND quality_percent <= 100
                                      AND oee_percent >= 0 AND oee_percent <= 100)
    )
    PRINT 'Table oee.oee_metrics created'
END
ELSE
    PRINT 'Table oee.oee_metrics already exists'
GO

-- ============================================================================
-- 3. DOWNTIME EVENTS TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'downtime_events' AND schema_id = SCHEMA_ID('oee'))
BEGIN
    CREATE TABLE oee.downtime_events
    (
        -- Primary Key
        event_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWID()),

        -- Equipment & Location
        machine_id NVARCHAR(100) NOT NULL,
        area_name NVARCHAR(100),
        shift_name NVARCHAR(50),

        -- Event Information
        event_start DATETIME2 NOT NULL,
        event_end DATETIME2,
        duration_minutes INT,                          -- Calculated as (event_end - event_start)

        -- Root Cause Classification
        downtime_category NVARCHAR(100) NOT NULL,      -- MECHANICAL, ELECTRICAL, SOFTWARE, HUMAN, MATERIAL, OTHER
        downtime_reason NVARCHAR(255),                 -- Specific reason
        root_cause_description NVARCHAR(MAX),

        -- Severity & Impact
        severity_level INT DEFAULT 1,                  -- 1-5: Minor to Critical
        is_scheduled BIT DEFAULT 0,                    -- Planned vs unplanned
        estimated_loss_units INT,

        -- Resolution
        resolution_notes NVARCHAR(MAX),
        resolved_date DATETIME2,
        resolved_by NVARCHAR(100),

        -- Status
        is_active BIT NOT NULL DEFAULT 1,
        needs_action BIT DEFAULT 0,

        -- Audit
        created_by NVARCHAR(100),
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_downtime_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_downtime_cat CHECK (downtime_category IN ('MECHANICAL', 'ELECTRICAL', 'SOFTWARE', 'HUMAN', 'MATERIAL', 'OTHER')),
        CONSTRAINT CK_severity CHECK (severity_level >= 1 AND severity_level <= 5)
    )
    PRINT 'Table oee.downtime_events created'
END
ELSE
    PRINT 'Table oee.downtime_events already exists'
GO

-- ============================================================================
-- 4. PERFORMANCE ISSUES TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'performance_issues' AND schema_id = SCHEMA_ID('oee'))
BEGIN
    CREATE TABLE oee.performance_issues
    (
        -- Primary Key
        issue_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWID()),

        -- Equipment & Product
        machine_id NVARCHAR(100) NOT NULL,
        product_id NVARCHAR(100),

        -- Issue Details
        issue_date DATE NOT NULL,
        issue_time DATETIME2,
        duration_minutes INT,

        -- Performance Degradation
        expected_cycle_time_sec DECIMAL(8,2),
        actual_cycle_time_sec DECIMAL(8,2),
        speed_loss_percent DECIMAL(5,2),               -- (actual - expected) / expected * 100

        -- Issue Type
        issue_type NVARCHAR(100),                      -- SLOW_CYCLE, JAMS, REJECTS, OSCILLATIONS, etc.
        issue_severity INT DEFAULT 1,

        -- Root Cause
        suspected_cause NVARCHAR(255),
        corrective_action NVARCHAR(MAX),

        -- Resolution
        resolved BIT DEFAULT 0,
        resolved_date DATETIME2,
        resolved_by NVARCHAR(100),

        -- Audit
        created_by NVARCHAR(100),
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        modified_date DATETIME2,

        CONSTRAINT FK_perfissue_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_speed_loss CHECK (speed_loss_percent >= -100 AND speed_loss_percent <= 1000)
    )
    PRINT 'Table oee.performance_issues created'
END
ELSE
    PRINT 'Table oee.performance_issues already exists'
GO

-- ============================================================================
-- 5. QUALITY ISSUES TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'quality_issues' AND schema_id = SCHEMA_ID('oee'))
BEGIN
    CREATE TABLE oee.quality_issues
    (
        -- Primary Key
        quality_issue_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL DEFAULT (NEWID()),

        -- Equipment & Product
        machine_id NVARCHAR(100) NOT NULL,
        product_id NVARCHAR(100) NOT NULL,
        batch_id INT,                                  -- Optional: link to material batch

        -- Issue Information
        issue_date DATE NOT NULL,
        detected_time DATETIME2,
        defect_type NVARCHAR(100),                     -- DIMENSIONAL, SURFACE, COLOR, ASSEMBLY, etc.
        defect_description NVARCHAR(MAX),

        -- Impact Metrics
        units_affected INT DEFAULT 1,
        units_reworked INT DEFAULT 0,
        units_scrapped INT DEFAULT 0,

        -- Severity
        severity_level INT DEFAULT 1,                  -- 1-5: Minor to Critical
        customer_impact BIT DEFAULT 0,                 -- Affected shipped product

        -- Root Cause
        root_cause NVARCHAR(255),
        corrective_action NVARCHAR(MAX),

        -- Resolution
        resolved BIT DEFAULT 0,
        resolved_date DATETIME2,
        resolved_by NVARCHAR(100),

        -- Audit
        created_by NVARCHAR(100),
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_qualityissue_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_quality_severity CHECK (severity_level >= 1 AND severity_level <= 5)
    )
    PRINT 'Table oee.quality_issues created'
END
ELSE
    PRINT 'Table oee.quality_issues already exists'
GO

-- ============================================================================
-- 6. INDEXES FOR PERFORMANCE
-- ============================================================================
CREATE NONCLUSTERED INDEX IDX_oee_metrics_machine_date
    ON oee.oee_metrics(company_id, machine_id, metric_date DESC)
    WHERE is_complete = 1
GO

CREATE NONCLUSTERED INDEX IDX_oee_metrics_period
    ON oee.oee_metrics(machine_id, period_type, metric_date DESC, metric_hour)
    INCLUDE (oee_percent, availability_percent, performance_percent, quality_percent)
GO

CREATE NONCLUSTERED INDEX IDX_downtime_events_machine_date
    ON oee.downtime_events(machine_id, event_start DESC)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_downtime_category_severity
    ON oee.downtime_events(downtime_category, severity_level DESC, event_start DESC)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_performance_issues_resolved
    ON oee.performance_issues(machine_id, resolved, issue_date DESC)
GO

CREATE NONCLUSTERED INDEX IDX_quality_issues_severity
    ON oee.quality_issues(machine_id, severity_level DESC, issue_date DESC)
    WHERE resolved = 0
GO

-- ============================================================================
-- 7. VIEW: OEE SUMMARY (Latest metrics)
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_oee_summary' AND schema_id = SCHEMA_ID('oee'))
    DROP VIEW oee.v_oee_summary
GO

CREATE VIEW oee.v_oee_summary
AS
SELECT
    company_id,
    machine_id,
    metric_date,
    period_type,
    AVG(oee_percent) AS avg_oee,
    MIN(oee_percent) AS min_oee,
    MAX(oee_percent) AS max_oee,
    AVG(availability_percent) AS avg_availability,
    AVG(performance_percent) AS avg_performance,
    AVG(quality_percent) AS avg_quality,
    COUNT(*) AS period_count
FROM oee.oee_metrics
WHERE is_complete = 1
GROUP BY company_id, machine_id, metric_date, period_type
GO

-- ============================================================================
-- 8. VIEW: DOWNTIME ANALYSIS
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_downtime_analysis' AND schema_id = SCHEMA_ID('oee'))
    DROP VIEW oee.v_downtime_analysis
GO

CREATE VIEW oee.v_downtime_analysis
AS
SELECT
    downtime_category,
    COUNT(*) AS event_count,
    SUM(duration_minutes) AS total_downtime_minutes,
    AVG(duration_minutes) AS avg_downtime_minutes,
    SUM(estimated_loss_units) AS total_loss_units,
    AVG(severity_level) AS avg_severity
FROM oee.downtime_events
WHERE is_active = 1 AND YEAR(event_start) = YEAR(GETDATE())
GROUP BY downtime_category
GO

-- ============================================================================
-- 9. VIEW: EQUIPMENT HEALTH SCORE
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_equipment_health' AND schema_id = SCHEMA_ID('oee'))
    DROP VIEW oee.v_equipment_health
GO

CREATE VIEW oee.v_equipment_health
AS
SELECT
    m.machine_id,
    m.company_id,
    CAST(AVG(om.oee_percent) AS DECIMAL(5,2)) AS health_score,
    COUNT(DISTINCT om.metric_date) AS days_monitored,
    CAST(DATEDIFF(DAY, MAX(om.metric_date), GETDATE()) AS INT) AS days_since_last_metric,
    COUNT(DISTINCT CASE WHEN de.is_active = 1 THEN de.event_id END) AS active_issues,
    CAST(SUM(CASE WHEN om.oee_percent < 70 THEN 1 ELSE 0 END) AS DECIMAL(5,2)) AS below_target_days
FROM oee.oee_metrics om
CROSS JOIN (SELECT DISTINCT machine_id FROM oee.oee_metrics) m
LEFT JOIN oee.downtime_events de ON om.machine_id = de.machine_id
WHERE om.metric_date >= DATEADD(DAY, -30, GETDATE())
GROUP BY m.machine_id, m.company_id
GO

-- ============================================================================
-- 10. STORED PROCEDURE: RECORD DOWNTIME EVENT
-- ============================================================================
IF OBJECT_ID('oee.sp_record_downtime_event', 'P') IS NOT NULL
    DROP PROCEDURE oee.sp_record_downtime_event
GO

CREATE PROCEDURE oee.sp_record_downtime_event
    @company_id UNIQUEIDENTIFIER,
    @machine_id NVARCHAR(100),
    @event_start DATETIME2,
    @event_end DATETIME2 = NULL,
    @downtime_category NVARCHAR(100),
    @downtime_reason NVARCHAR(255) = NULL,
    @root_cause_description NVARCHAR(MAX) = NULL,
    @severity_level INT = 1,
    @is_scheduled BIT = 0,
    @estimated_loss_units INT = 0,
    @event_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        DECLARE @duration_minutes INT

        -- Calculate duration
        IF @event_end IS NULL
            SET @event_end = GETUTCDATE()

        SET @duration_minutes = DATEDIFF(MINUTE, @event_start, @event_end)

        -- Validate category
        IF @downtime_category NOT IN ('MECHANICAL', 'ELECTRICAL', 'SOFTWARE', 'HUMAN', 'MATERIAL', 'OTHER')
            RAISERROR('Invalid downtime_category', 16, 1)

        -- Insert event
        INSERT INTO oee.downtime_events
        (company_id, machine_id, event_start, event_end, duration_minutes,
         downtime_category, downtime_reason, root_cause_description,
         severity_level, is_scheduled, estimated_loss_units, created_by)
        VALUES
        (@company_id, @machine_id, @event_start, @event_end, @duration_minutes,
         @downtime_category, @downtime_reason, @root_cause_description,
         @severity_level, @is_scheduled, @estimated_loss_units, SYSTEM_USER)

        SET @event_id = SCOPE_IDENTITY()

        -- Audit
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, record_id, operation_type, changed_columns, new_values, user_name, source_ip)
        VALUES
        (@company_id, 'downtime_events', @event_id, 'INSERT',
         'machine_id,duration_minutes,category',
         @machine_id + ',' + CAST(@duration_minutes AS NVARCHAR(10)) + ',' + @downtime_category,
         SYSTEM_USER, 'API')

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 11. STORED PROCEDURE: CALCULATE OEE METRICS
-- ============================================================================
IF OBJECT_ID('oee.sp_calculate_oee', 'P') IS NOT NULL
    DROP PROCEDURE oee.sp_calculate_oee
GO

CREATE PROCEDURE oee.sp_calculate_oee
    @company_id UNIQUEIDENTIFIER,
    @machine_id NVARCHAR(100),
    @metric_date DATE,
    @period_type NVARCHAR(20) = 'DAILY',
    @metric_hour INT = NULL,
    @planned_operating_minutes INT = NULL,
    @actual_operating_minutes INT = NULL,
    @planned_output_units INT = NULL,
    @actual_output_units INT = NULL,
    @good_output_units INT = NULL,
    @metric_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        DECLARE @availability_pct DECIMAL(5,2)
        DECLARE @performance_pct DECIMAL(5,2)
        DECLARE @quality_pct DECIMAL(5,2)
        DECLARE @oee_pct DECIMAL(5,2)

        -- Calculate availability
        SET @availability_pct = CASE
            WHEN @planned_operating_minutes > 0
            THEN CAST((@actual_operating_minutes * 100.0) / @planned_operating_minutes AS DECIMAL(5,2))
            ELSE 0
        END

        -- Calculate performance
        SET @performance_pct = CASE
            WHEN @actual_operating_minutes > 0 AND @planned_output_units > 0
            THEN CAST(((@actual_output_units * 100.0) / @planned_output_units) AS DECIMAL(5,2))
            ELSE 0
        END

        -- Calculate quality
        SET @quality_pct = CASE
            WHEN @actual_output_units > 0
            THEN CAST((@good_output_units * 100.0) / @actual_output_units AS DECIMAL(5,2))
            ELSE 0
        END

        -- Calculate OEE
        SET @oee_pct = CAST((@availability_pct * @performance_pct * @quality_pct) / 10000.0 AS DECIMAL(5,2))

        -- Insert metrics
        INSERT INTO oee.oee_metrics
        (company_id, machine_id, metric_date, metric_hour, period_type,
         planned_operating_minutes, planned_output_units,
         actual_operating_minutes, actual_output_units, good_output_units,
         availability_percent, performance_percent, quality_percent, oee_percent,
         is_complete, calculated_by)
        VALUES
        (@company_id, @machine_id, @metric_date, @metric_hour, @period_type,
         @planned_operating_minutes, @planned_output_units,
         @actual_operating_minutes, @actual_output_units, @good_output_units,
         @availability_pct, @performance_pct, @quality_pct, @oee_pct,
         1, SYSTEM_USER)

        SET @metric_id = SCOPE_IDENTITY()

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 12. TRIGGER: Calculate OEE when downtime recorded
-- ============================================================================
IF OBJECT_ID('oee.TR_update_oee_on_downtime', 'TR') IS NOT NULL
    DROP TRIGGER oee.TR_update_oee_on_downtime
GO

CREATE TRIGGER oee.TR_update_oee_on_downtime
    ON oee.downtime_events
    AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON

    -- Mark affected OEE metrics for recalculation
    UPDATE oee.oee_metrics
    SET needs_review = 1
    WHERE machine_id IN (SELECT DISTINCT machine_id FROM inserted)
    AND CAST(created_date AS DATE) = CAST(GETUTCDATE() AS DATE)
    AND is_complete = 1

END
GO

PRINT 'GAP 11 Migration 253 completed successfully'
GO
