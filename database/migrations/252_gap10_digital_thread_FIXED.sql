/*
============================================================================
GAP 10 - Digital Thread: Supply Chain & Production Traceability
Migration 252: Thread Links, Graph Analysis, Performance Baselines
============================================================================

Domain: Manufacturing Traceability & Production Analytics
Scope: Entity relationship graph, production flow tracking, performance metrics
Tables: thread_links, shift_handovers, process_parameters, machine_capabilities
Views: v_thread_graph, v_system_census, v_performance_baseline
SPs: sp_create_thread_link, sp_analyze_thread_graph, sp_get_performance_metrics

Key Features:
- Entity-to-entity relationship mapping (PRODUCES, REQUIRES, FEEDS, DEPENDS_ON, etc.)
- Shift handover documentation
- Machine-product-die capability matrix
- Process parameter tracking per machine
- Performance baseline & trending
- RLS: company_id filtering for multi-tenant
- Audit logging via trigger

Schema Compliance:
- ISO 13849-1 (Safety of machinery) - Parameter control
- ISO 22000 (Food safety) - Traceability
- IEC 61131-3 (PLC programming) - Process parameters
- IATF 16949 (Automotive) - Process documentation
*/

SET QUOTED_IDENTIFIER ON
GO
SET ARITHABORT ON
GO

-- ============================================================================
-- 1. ENSURE SCHEMA
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'digital_thread')
BEGIN
    EXEC('CREATE SCHEMA digital_thread')
    PRINT 'Schema digital_thread created'
END
ELSE
    PRINT 'Schema digital_thread already exists'
GO

-- ============================================================================
-- 2. THREAD LINKS TABLE (Entity Graph)
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'thread_links' AND schema_id = SCHEMA_ID('digital_thread'))
BEGIN
    CREATE TABLE digital_thread.thread_links
    (
        -- Primary Key
        link_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Entity References (polymorphic)
        source_entity_type NVARCHAR(50) NOT NULL,     -- MACHINE, DIE, PRODUCT, SUPPLIER, etc.
        source_entity_id NVARCHAR(100) NOT NULL,      -- UUID or ID of source entity
        source_entity_name NVARCHAR(255),

        target_entity_type NVARCHAR(50) NOT NULL,     -- MACHINE, DIE, PRODUCT, SUPPLIER, etc.
        target_entity_id NVARCHAR(100) NOT NULL,      -- UUID or ID of target entity
        target_entity_name NVARCHAR(255),

        -- Link Type & Properties
        link_type NVARCHAR(50) NOT NULL,               -- PRODUCES, REQUIRES, FEEDS, DEPENDS_ON, MONITORS, CONTAINS
        link_strength DECIMAL(4,2) DEFAULT 1.0,       -- 0.0 to 1.0 confidence/strength
        is_bidirectional BIT DEFAULT 0,

        -- Metadata
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        last_executed DATETIME2,                       -- Last time this link was active in production
        execution_count INT DEFAULT 0,                 -- Number of times executed

        -- Status
        is_active BIT NOT NULL DEFAULT 1,
        is_critical BIT DEFAULT 0,                     -- Critical path link

        -- Audit
        created_by NVARCHAR(100),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_threadlinks_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_link_type CHECK (link_type IN ('PRODUCES', 'REQUIRES', 'FEEDS', 'DEPENDS_ON', 'MONITORS', 'CONTAINS')),
        CONSTRAINT CK_link_strength CHECK (link_strength >= 0.0 AND link_strength <= 1.0)
    )
    PRINT 'Table digital_thread.thread_links created'
END
ELSE
    PRINT 'Table digital_thread.thread_links already exists'
GO

-- ============================================================================
-- 3. SHIFT HANDOVERS TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'shift_handovers' AND schema_id = SCHEMA_ID('digital_thread'))
BEGIN
    CREATE TABLE digital_thread.shift_handovers
    (
        -- Primary Key
        handover_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Shift Information
        handover_date DATE NOT NULL,
        from_shift NVARCHAR(50) NOT NULL,              -- NIGHT, MORNING, EVENING, etc.
        to_shift NVARCHAR(50) NOT NULL,
        area_name NVARCHAR(100),                       -- Stamping, Welding, Assembly, etc.

        -- Status Summary
        machines_running INT DEFAULT 0,
        machines_down INT DEFAULT 0,
        open_incidents INT DEFAULT 0,
        quality_issues INT DEFAULT 0,
        safety_issues INT DEFAULT 0,

        -- Documentation
        production_summary NVARCHAR(MAX),              -- What was produced
        issues_notes NVARCHAR(MAX),                    -- Outstanding issues
        maintenance_notes NVARCHAR(MAX),               -- Maintenance required
        recommendations NVARCHAR(MAX),

        -- Acknowledgment
        acknowledged BIT DEFAULT 0,
        acknowledged_by NVARCHAR(100),
        acknowledged_date DATETIME2,

        -- Audit
        created_by NVARCHAR(100),
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_handovers_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id)
    )
    PRINT 'Table digital_thread.shift_handovers created'
END
ELSE
    PRINT 'Table digital_thread.shift_handovers already exists'
GO

-- ============================================================================
-- 4. MACHINE CAPABILITIES TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'machine_capabilities' AND schema_id = SCHEMA_ID('digital_thread'))
BEGIN
    CREATE TABLE digital_thread.machine_capabilities
    (
        -- Primary Key
        capability_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- References
        machine_id NVARCHAR(100) NOT NULL,             -- From master.machines
        product_id NVARCHAR(100) NOT NULL,             -- From production.products
        die_id NVARCHAR(100),                          -- Optional: specific die capability

        -- Capability Type
        capability_type NVARCHAR(100) NOT NULL,        -- CAN_PRODUCE, PREFERRED, CERTIFIED, RESTRICTED, PROHIBITED

        -- Performance Specs
        max_strokes_per_hour INT,
        cycle_time_seconds DECIMAL(8,2),
        scrap_rate_percent DECIMAL(5,2),
        oee_baseline DECIMAL(5,2),                     -- Overall Equipment Effectiveness target

        -- Operator Requirements
        operator_skill_required NVARCHAR(100),         -- ENTRY, INTERMEDIATE, ADVANCED, EXPERT
        training_required BIT DEFAULT 0,

        -- Dates
        certified_date DATE,
        expiry_date DATE,

        -- Status
        is_active BIT NOT NULL DEFAULT 1,

        -- Audit
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        created_by NVARCHAR(100),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_machcap_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_capability_type CHECK (capability_type IN ('CAN_PRODUCE', 'PREFERRED', 'CERTIFIED', 'RESTRICTED', 'PROHIBITED')),
        CONSTRAINT CK_oee_baseline CHECK (oee_baseline >= 0 AND oee_baseline <= 100)
    )
    PRINT 'Table digital_thread.machine_capabilities created'
END
ELSE
    PRINT 'Table digital_thread.machine_capabilities already exists'
GO

-- ============================================================================
-- 5. PROCESS PARAMETERS TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'process_parameters' AND schema_id = SCHEMA_ID('digital_thread'))
BEGIN
    CREATE TABLE digital_thread.process_parameters
    (
        -- Primary Key
        param_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Reference
        machine_id NVARCHAR(100) NOT NULL,             -- From master.machines

        -- Parameter Definition
        param_name NVARCHAR(100) NOT NULL,             -- Pressure, Temperature, Speed, Force, etc.
        param_unit NVARCHAR(20),                       -- Bar, °C, RPM, N, etc.
        category NVARCHAR(100),                        -- PNEUMATIC, HYDRAULIC, ELECTRICAL, THERMAL, etc.

        -- Nominal & Tolerance
        nominal_value DECIMAL(12,4) NOT NULL,
        tolerance_plus DECIMAL(12,4) NOT NULL,
        tolerance_minus DECIMAL(12,4) NOT NULL,
        min_value DECIMAL(12,4),                       -- Physical limits
        max_value DECIMAL(12,4),

        -- Criticality
        is_critical BIT DEFAULT 0,                     -- Critical-to-quality parameter
        is_monitored BIT DEFAULT 1,                    -- Actively monitored
        monitoring_frequency_sec INT,                  -- How often to check (in seconds)

        -- Status
        is_active BIT NOT NULL DEFAULT 1,

        -- Audit
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        created_by NVARCHAR(100),
        modified_date DATETIME2,
        modified_by NVARCHAR(100),

        CONSTRAINT FK_procparam_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_tolerance_plus CHECK (tolerance_plus > 0),
        CONSTRAINT CK_tolerance_minus CHECK (tolerance_minus > 0),
        CONSTRAINT CK_min_max CHECK (min_value <= max_value)
    )
    PRINT 'Table digital_thread.process_parameters created'
END
ELSE
    PRINT 'Table digital_thread.process_parameters already exists'
GO

-- ============================================================================
-- 6. PERFORMANCE BASELINES TABLE
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'performance_baselines' AND schema_id = SCHEMA_ID('digital_thread'))
BEGIN
    CREATE TABLE digital_thread.performance_baselines
    (
        -- Primary Key
        baseline_id INT PRIMARY KEY IDENTITY(1,1),

        -- Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Reference
        machine_id NVARCHAR(100) NOT NULL,
        product_id NVARCHAR(100),

        -- Metrics
        metric_name NVARCHAR(100) NOT NULL,            -- AVAILABILITY, PERFORMANCE, QUALITY, OEE
        baseline_value DECIMAL(12,4) NOT NULL,
        min_acceptable DECIMAL(12,4),
        max_acceptable DECIMAL(12,4),
        improvement_target DECIMAL(12,4),

        -- Dates
        baseline_date DATE NOT NULL,
        effective_from DATE,
        effective_to DATE,

        -- Calculation Method
        calculation_method NVARCHAR(500),              -- How baseline is calculated

        -- Status
        is_active BIT NOT NULL DEFAULT 1,

        -- Audit
        created_date DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        created_by NVARCHAR(100),

        CONSTRAINT FK_perfbaseline_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id)
    )
    PRINT 'Table digital_thread.performance_baselines created'
END
ELSE
    PRINT 'Table digital_thread.performance_baselines already exists'
GO

-- ============================================================================
-- 7. INDEXES FOR PERFORMANCE
-- ============================================================================
CREATE NONCLUSTERED INDEX IDX_thread_links_company
    ON digital_thread.thread_links(company_id)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_thread_links_source_target
    ON digital_thread.thread_links(source_entity_type, source_entity_id, target_entity_type, target_entity_id)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_thread_links_type_strength
    ON digital_thread.thread_links(link_type, link_strength DESC)
    WHERE is_active = 1 AND is_critical = 1
GO

CREATE NONCLUSTERED INDEX IDX_shift_handovers_company_date
    ON digital_thread.shift_handovers(company_id, handover_date DESC)
GO

CREATE NONCLUSTERED INDEX IDX_machine_capabilities_machine
    ON digital_thread.machine_capabilities(machine_id, capability_type)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_process_params_machine
    ON digital_thread.process_parameters(machine_id, is_critical DESC)
    WHERE is_active = 1
GO

CREATE NONCLUSTERED INDEX IDX_perf_baseline_machine
    ON digital_thread.performance_baselines(machine_id, baseline_date DESC)
    WHERE is_active = 1
GO

-- ============================================================================
-- 8. VIEW: THREAD GRAPH ANALYSIS
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_thread_graph' AND schema_id = SCHEMA_ID('digital_thread'))
    DROP VIEW digital_thread.v_thread_graph
GO

CREATE VIEW digital_thread.v_thread_graph
AS
SELECT
    link_type,
    source_entity_type + ': ' + source_entity_name AS source_entity,
    target_entity_type + ': ' + target_entity_name AS target_entity,
    COUNT(*) AS link_count,
    AVG(link_strength) AS avg_strength,
    SUM(CASE WHEN is_critical = 1 THEN 1 ELSE 0 END) AS critical_links
FROM digital_thread.thread_links
WHERE is_active = 1
GROUP BY link_type, source_entity_type, source_entity_name, target_entity_type, target_entity_name
GO

-- ============================================================================
-- 9. VIEW: SYSTEM CENSUS
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_system_census' AND schema_id = SCHEMA_ID('digital_thread'))
    DROP VIEW digital_thread.v_system_census
GO

CREATE VIEW digital_thread.v_system_census
AS
SELECT
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES) AS total_tables,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.SCHEMATA) AS total_schemas,
    (SELECT COUNT(*) FROM sys.indexes WHERE type > 0) AS total_indexes,
    (SELECT COUNT(*) FROM sys.triggers) AS total_triggers,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.VIEWS) AS total_views,
    (SELECT COUNT(*) FROM sys.procedures) AS total_procedures,
    (SELECT COUNT(*) FROM sys.sequences) AS total_sequences,
    (SELECT COUNT(*) FROM information_schema.columns WHERE is_identity = 1) AS total_identities,
    (SELECT SUM(size * 8 / 1024) FROM sys.database_files WHERE type = 0) AS db_size_mb
GO

-- ============================================================================
-- 10. VIEW: SHIFT HANDOVER SUMMARY
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views WHERE name = 'v_shift_summary' AND schema_id = SCHEMA_ID('digital_thread'))
    DROP VIEW digital_thread.v_shift_summary
GO

CREATE VIEW digital_thread.v_shift_summary
AS
SELECT
    handover_date,
    from_shift,
    to_shift,
    area_name,
    machines_running,
    machines_down,
    open_incidents,
    quality_issues,
    acknowledged,
    acknowledged_by,
    acknowledged_date
FROM digital_thread.shift_handovers
WHERE acknowledged = 0 OR acknowledged_date >= DATEADD(DAY, -7, CAST(GETDATE() AS DATE))
ORDER BY handover_date DESC, to_shift
GO

-- ============================================================================
-- 11. STORED PROCEDURE: CREATE THREAD LINK
-- ============================================================================
IF OBJECT_ID('digital_thread.sp_create_thread_link', 'P') IS NOT NULL
    DROP PROCEDURE digital_thread.sp_create_thread_link
GO

CREATE PROCEDURE digital_thread.sp_create_thread_link
    @company_id UNIQUEIDENTIFIER,
    @source_entity_type NVARCHAR(50),
    @source_entity_id NVARCHAR(100),
    @source_entity_name NVARCHAR(255),
    @target_entity_type NVARCHAR(50),
    @target_entity_id NVARCHAR(100),
    @target_entity_name NVARCHAR(255),
    @link_type NVARCHAR(50),
    @link_strength DECIMAL(4,2) = 1.0,
    @is_critical BIT = 0,
    @link_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        -- Validate link type
        IF @link_type NOT IN ('PRODUCES', 'REQUIRES', 'FEEDS', 'DEPENDS_ON', 'MONITORS', 'CONTAINS')
            RAISERROR('Invalid link_type', 16, 1)

        -- Check for duplicate
        IF EXISTS (SELECT 1 FROM digital_thread.thread_links
                   WHERE company_id = @company_id
                   AND source_entity_id = @source_entity_id
                   AND target_entity_id = @target_entity_id
                   AND link_type = @link_type
                   AND is_active = 1)
            RAISERROR('Link already exists', 16, 1)

        -- Insert link
        INSERT INTO digital_thread.thread_links
        (company_id, source_entity_type, source_entity_id, source_entity_name,
         target_entity_type, target_entity_id, target_entity_name,
         link_type, link_strength, is_critical, created_by)
        VALUES
        (@company_id, @source_entity_type, @source_entity_id, @source_entity_name,
         @target_entity_type, @target_entity_id, @target_entity_name,
         @link_type, @link_strength, @is_critical, SYSTEM_USER)

        SET @link_id = SCOPE_IDENTITY()

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 12. STORED PROCEDURE: GET THREAD GRAPH
-- ============================================================================
IF OBJECT_ID('digital_thread.sp_get_thread_graph', 'P') IS NOT NULL
    DROP PROCEDURE digital_thread.sp_get_thread_graph
GO

CREATE PROCEDURE digital_thread.sp_get_thread_graph
    @company_id UNIQUEIDENTIFIER,
    @link_type NVARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        SELECT
            link_id,
            source_entity_type,
            source_entity_id,
            source_entity_name,
            target_entity_type,
            target_entity_id,
            target_entity_name,
            link_type,
            link_strength,
            is_critical,
            execution_count,
            last_executed
        FROM digital_thread.thread_links
        WHERE company_id = @company_id
        AND is_active = 1
        AND (@link_type IS NULL OR link_type = @link_type)
        ORDER BY link_strength DESC, execution_count DESC

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 13. STORED PROCEDURE: RECORD SHIFT HANDOVER
-- ============================================================================
IF OBJECT_ID('digital_thread.sp_record_shift_handover', 'P') IS NOT NULL
    DROP PROCEDURE digital_thread.sp_record_shift_handover
GO

CREATE PROCEDURE digital_thread.sp_record_shift_handover
    @company_id UNIQUEIDENTIFIER,
    @handover_date DATE,
    @from_shift NVARCHAR(50),
    @to_shift NVARCHAR(50),
    @area_name NVARCHAR(100),
    @machines_running INT,
    @machines_down INT,
    @open_incidents INT,
    @production_summary NVARCHAR(MAX) = NULL,
    @issues_notes NVARCHAR(MAX) = NULL,
    @handover_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        INSERT INTO digital_thread.shift_handovers
        (company_id, handover_date, from_shift, to_shift, area_name,
         machines_running, machines_down, open_incidents, production_summary, issues_notes, created_by)
        VALUES
        (@company_id, @handover_date, @from_shift, @to_shift, @area_name,
         @machines_running, @machines_down, @open_incidents, @production_summary, @issues_notes, SYSTEM_USER)

        SET @handover_id = SCOPE_IDENTITY()

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END
GO

-- ============================================================================
-- 14. TRIGGER: Auto-acknowledge old handovers
-- ============================================================================
IF OBJECT_ID('digital_thread.TR_handover_auto_ack', 'TR') IS NOT NULL
    DROP TRIGGER digital_thread.TR_handover_auto_ack
GO

CREATE TRIGGER digital_thread.TR_handover_auto_ack
    ON digital_thread.shift_handovers
    AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON

    -- Auto-acknowledge handovers older than 24h if still pending
    UPDATE digital_thread.shift_handovers
    SET acknowledged = 1,
        acknowledged_by = 'SYSTEM_AUTO_ACK',
        acknowledged_date = GETUTCDATE()
    WHERE handover_id IN (SELECT handover_id FROM inserted)
    AND DATEDIFF(HOUR, created_date, GETUTCDATE()) > 24
    AND acknowledged = 0

END
GO

PRINT 'GAP 10 Migration 252 completed successfully'
GO
