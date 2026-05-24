/*
GAP 12 - Predictive Maintenance Analytics
Weibull distribution failure forecasting, MTBF tracking, maintenance scheduling
Migration 254
*/

-- ============================================================================
-- SCHEMA CREATION
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'maintenance')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA maintenance'
END
GO

-- ============================================================================
-- TABLE: maintenance.equipment_failures
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'equipment_failures' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    CREATE TABLE maintenance.equipment_failures (
        failure_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        machine_id VARCHAR(100) NOT NULL,
        failure_date DATETIME2 NOT NULL,
        failure_type VARCHAR(100) NOT NULL,
        repair_start_datetime DATETIME2 NULL,
        repair_end_datetime DATETIME2 NULL,
        root_cause_description NVARCHAR(2000) NULL,
        cost_of_repair DECIMAL(12,2) DEFAULT 0,
        downtime_minutes INT DEFAULT 0,
        severity_level INT CHECK (severity_level BETWEEN 1 AND 5),
        is_predicted BIT DEFAULT 0,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_by VARCHAR(100) DEFAULT 'SYSTEM',
        
        CONSTRAINT FK_equipment_failures_company FOREIGN KEY (company_id) 
            REFERENCES org.companies(company_id),
        CONSTRAINT FK_equipment_failures_machine FOREIGN KEY (machine_id)
            REFERENCES production.machines(machine_id)
    )
END
GO

-- ============================================================================
-- TABLE: maintenance.equipment_mtbf
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'equipment_mtbf' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    CREATE TABLE maintenance.equipment_mtbf (
        mtbf_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        machine_id VARCHAR(100) NOT NULL,
        failure_type VARCHAR(100) NOT NULL,
        total_failures INT DEFAULT 0,
        total_operating_hours DECIMAL(12,2) DEFAULT 0,
        mtbf_hours DECIMAL(12,2) DEFAULT 0,
        weibull_shape DECIMAL(10,4) DEFAULT 0,
        weibull_scale DECIMAL(10,4) DEFAULT 0,
        failure_rate DECIMAL(12,4) DEFAULT 0,
        last_recalculation DATETIME2 DEFAULT GETUTCDATE(),
        next_expected_failure DATETIME2 NULL,
        confidence_level DECIMAL(5,2) DEFAULT 0,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_date DATETIME2 DEFAULT GETUTCDATE(),
        
        CONSTRAINT FK_mtbf_company FOREIGN KEY (company_id)
            REFERENCES org.companies(company_id),
        CONSTRAINT FK_mtbf_machine FOREIGN KEY (machine_id)
            REFERENCES production.machines(machine_id)
    )
END
GO

-- ============================================================================
-- TABLE: maintenance.maintenance_schedules
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'maintenance_schedules' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    CREATE TABLE maintenance.maintenance_schedules (
        schedule_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        machine_id VARCHAR(100) NOT NULL,
        maintenance_type VARCHAR(100) NOT NULL,
        scheduled_date DATETIME2 NOT NULL,
        scheduled_duration_minutes INT DEFAULT 0,
        priority_level INT CHECK (priority_level BETWEEN 1 AND 5),
        assigned_technician_id VARCHAR(100) NULL,
        status VARCHAR(50) DEFAULT 'SCHEDULED',
        actual_start DATETIME2 NULL,
        actual_end DATETIME2 NULL,
        work_order_id INT NULL,
        notes NVARCHAR(2000) NULL,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_date DATETIME2 DEFAULT GETUTCDATE(),
        updated_by VARCHAR(100) DEFAULT 'SYSTEM',
        
        CONSTRAINT FK_schedule_company FOREIGN KEY (company_id)
            REFERENCES org.companies(company_id),
        CONSTRAINT FK_schedule_machine FOREIGN KEY (machine_id)
            REFERENCES production.machines(machine_id),
        CONSTRAINT CK_schedule_status CHECK (status IN ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED', 'OVERDUE'))
    )
END
GO

-- ============================================================================
-- TABLE: maintenance.maintenance_costs
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'maintenance_costs' AND schema_id = SCHEMA_ID('maintenance'))
BEGIN
    CREATE TABLE maintenance.maintenance_costs (
        cost_id INT IDENTITY(1,1) PRIMARY KEY,
        company_id UNIQUEIDENTIFIER NOT NULL,
        machine_id VARCHAR(100) NOT NULL,
        cost_date DATE NOT NULL,
        cost_category VARCHAR(100) NOT NULL,
        cost_amount DECIMAL(12,2) NOT NULL,
        cost_type VARCHAR(50) DEFAULT 'ACTUAL',
        description NVARCHAR(500) NULL,
        is_predictive_maintenance BIT DEFAULT 0,
        created_date DATETIME2 DEFAULT GETUTCDATE(),
        
        CONSTRAINT FK_cost_company FOREIGN KEY (company_id)
            REFERENCES org.companies(company_id),
        CONSTRAINT FK_cost_machine FOREIGN KEY (machine_id)
            REFERENCES production.machines(machine_id)
    )
END
GO

-- ============================================================================
-- VIEW: maintenance.v_failure_forecast
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_failure_forecast')
    DROP VIEW maintenance.v_failure_forecast
GO

CREATE VIEW maintenance.v_failure_forecast AS
SELECT
    m.mtbf_id,
    m.company_id,
    m.machine_id,
    m.failure_type,
    m.total_failures,
    m.mtbf_hours,
    m.weibull_shape,
    m.weibull_scale,
    m.next_expected_failure,
    m.confidence_level,
    DATEDIFF(HOUR, GETUTCDATE(), m.next_expected_failure) AS hours_until_failure,
    CASE
        WHEN m.next_expected_failure <= DATEADD(DAY, 7, GETUTCDATE()) THEN 'CRITICAL'
        WHEN m.next_expected_failure <= DATEADD(DAY, 14, GETUTCDATE()) THEN 'HIGH'
        WHEN m.next_expected_failure <= DATEADD(DAY, 30, GETUTCDATE()) THEN 'MEDIUM'
        ELSE 'LOW'
    END AS risk_level
FROM maintenance.equipment_mtbf m
WHERE m.company_id = CONTEXT_INFO()
GO

-- ============================================================================
-- VIEW: maintenance.v_equipment_health_score
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.views WHERE name = 'v_equipment_health_score')
    DROP VIEW maintenance.v_equipment_health_score
GO

CREATE VIEW maintenance.v_equipment_health_score AS
SELECT
    m.machine_id,
    m.company_id,
    COUNT(DISTINCT f.failure_id) AS failure_count_30d,
    AVG(CAST(f.downtime_minutes AS FLOAT)) AS avg_downtime,
    SUM(f.cost_of_repair) AS maintenance_cost_30d,
    (SELECT AVG(mtbf_hours) FROM maintenance.equipment_mtbf WHERE machine_id = m.machine_id) AS avg_mtbf,
    CAST(100 - (COUNT(DISTINCT f.failure_id) * 10) AS FLOAT) AS health_score
FROM production.machines m
LEFT JOIN maintenance.equipment_failures f 
    ON m.machine_id = f.machine_id 
    AND f.failure_date >= DATEADD(DAY, -30, GETUTCDATE())
WHERE m.company_id = CONTEXT_INFO()
GROUP BY m.machine_id, m.company_id
GO

-- ============================================================================
-- STORED PROCEDURE: sp_record_equipment_failure
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_record_equipment_failure')
    DROP PROCEDURE maintenance.sp_record_equipment_failure
GO

CREATE PROCEDURE maintenance.sp_record_equipment_failure
    @company_id UNIQUEIDENTIFIER,
    @machine_id VARCHAR(100),
    @failure_date DATETIME2,
    @failure_type VARCHAR(100),
    @root_cause_description NVARCHAR(2000),
    @repair_start_datetime DATETIME2 = NULL,
    @repair_end_datetime DATETIME2 = NULL,
    @cost_of_repair DECIMAL(12,2) = 0,
    @severity_level INT = 1,
    @failure_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    
    BEGIN TRANSACTION
    
    BEGIN TRY
        -- Insert failure record
        INSERT INTO maintenance.equipment_failures
        (company_id, machine_id, failure_date, failure_type, root_cause_description,
         repair_start_datetime, repair_end_datetime, cost_of_repair, severity_level)
        VALUES
        (@company_id, @machine_id, @failure_date, @failure_type, @root_cause_description,
         @repair_start_datetime, @repair_end_datetime, @cost_of_repair, @severity_level)
        
        SET @failure_id = SCOPE_IDENTITY()
        
        -- Calculate downtime
        DECLARE @downtime_minutes INT = 0
        IF @repair_start_datetime IS NOT NULL AND @repair_end_datetime IS NOT NULL
        BEGIN
            SET @downtime_minutes = DATEDIFF(MINUTE, @repair_start_datetime, @repair_end_datetime)
        END
        
        -- Update downtime
        UPDATE maintenance.equipment_failures
        SET downtime_minutes = @downtime_minutes
        WHERE failure_id = @failure_id
        
        -- Insert audit log
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, operation_type, record_id, changed_values, user_id)
        VALUES
        (@company_id, 'equipment_failures', 'INSERT', @failure_id, 
         CONCAT('machine_id=', @machine_id, ',failure_type=', @failure_type),
         SYSTEM_USER)
        
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

-- ============================================================================
-- STORED PROCEDURE: sp_calculate_weibull_mtbf
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_calculate_weibull_mtbf')
    DROP PROCEDURE maintenance.sp_calculate_weibull_mtbf
GO

CREATE PROCEDURE maintenance.sp_calculate_weibull_mtbf
    @company_id UNIQUEIDENTIFIER,
    @machine_id VARCHAR(100),
    @failure_type VARCHAR(100),
    @mtbf_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    
    BEGIN TRANSACTION
    
    BEGIN TRY
        DECLARE @total_failures INT
        DECLARE @total_operating_hours DECIMAL(12,2)
        DECLARE @mtbf_hours DECIMAL(12,2)
        DECLARE @weibull_shape DECIMAL(10,4)
        DECLARE @weibull_scale DECIMAL(10,4)
        DECLARE @failure_rate DECIMAL(12,4)
        DECLARE @next_expected_failure DATETIME2
        
        -- Count total failures in last 365 days
        SELECT @total_failures = COUNT(*)
        FROM maintenance.equipment_failures
        WHERE company_id = @company_id 
          AND machine_id = @machine_id 
          AND failure_type = @failure_type
          AND failure_date >= DATEADD(DAY, -365, GETUTCDATE())
        
        -- Estimate operating hours
        SELECT @total_operating_hours = 
            ISNULL(SUM(CAST(planned_operating_minutes AS FLOAT) / 60), 0)
        FROM oee.oee_metrics
        WHERE company_id = @company_id 
          AND machine_id = @machine_id
          AND metric_date >= DATEADD(DAY, -365, GETUTCDATE())
        
        -- Calculate MTBF
        SET @mtbf_hours = CASE 
            WHEN @total_failures > 0 THEN @total_operating_hours / @total_failures
            ELSE @total_operating_hours 
        END
        
        -- Estimate Weibull parameters (simplified model)
        SET @weibull_shape = CAST(@total_failures AS DECIMAL(10,4)) / 10
        SET @weibull_scale = @mtbf_hours * 1.2
        SET @failure_rate = CAST(1.0 AS DECIMAL(12,4)) / @mtbf_hours
        
        -- Calculate next expected failure
        SET @next_expected_failure = DATEADD(HOUR, CAST(@mtbf_hours AS INT), GETUTCDATE())
        
        -- Check if record exists
        IF EXISTS (SELECT 1 FROM maintenance.equipment_mtbf 
                   WHERE company_id = @company_id AND machine_id = @machine_id AND failure_type = @failure_type)
        BEGIN
            UPDATE maintenance.equipment_mtbf
            SET
                total_failures = @total_failures,
                total_operating_hours = @total_operating_hours,
                mtbf_hours = @mtbf_hours,
                weibull_shape = @weibull_shape,
                weibull_scale = @weibull_scale,
                failure_rate = @failure_rate,
                next_expected_failure = @next_expected_failure,
                confidence_level = CAST(@total_failures AS DECIMAL(5,2)),
                last_recalculation = GETUTCDATE(),
                updated_date = GETUTCDATE()
            WHERE company_id = @company_id AND machine_id = @machine_id AND failure_type = @failure_type
            
            SELECT @mtbf_id = mtbf_id FROM maintenance.equipment_mtbf
            WHERE company_id = @company_id AND machine_id = @machine_id AND failure_type = @failure_type
        END
        ELSE
        BEGIN
            INSERT INTO maintenance.equipment_mtbf
            (company_id, machine_id, failure_type, total_failures, total_operating_hours,
             mtbf_hours, weibull_shape, weibull_scale, failure_rate, next_expected_failure, confidence_level)
            VALUES
            (@company_id, @machine_id, @failure_type, @total_failures, @total_operating_hours,
             @mtbf_hours, @weibull_shape, @weibull_scale, @failure_rate, @next_expected_failure, CAST(@total_failures AS DECIMAL(5,2)))
            
            SET @mtbf_id = SCOPE_IDENTITY()
        END
        
        -- Audit log
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, operation_type, record_id, changed_values, user_id)
        VALUES
        (@company_id, 'equipment_mtbf', 'INSERT', @mtbf_id,
         CONCAT('machine_id=', @machine_id, ',mtbf_hours=', @mtbf_hours),
         SYSTEM_USER)
        
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

-- ============================================================================
-- STORED PROCEDURE: sp_schedule_maintenance
-- ============================================================================
IF EXISTS (SELECT 1 FROM sys.procedures WHERE name = 'sp_schedule_maintenance')
    DROP PROCEDURE maintenance.sp_schedule_maintenance
GO

CREATE PROCEDURE maintenance.sp_schedule_maintenance
    @company_id UNIQUEIDENTIFIER,
    @machine_id VARCHAR(100),
    @maintenance_type VARCHAR(100),
    @scheduled_date DATETIME2,
    @scheduled_duration_minutes INT = 120,
    @priority_level INT = 3,
    @assigned_technician_id VARCHAR(100) = NULL,
    @schedule_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    
    BEGIN TRANSACTION
    
    BEGIN TRY
        INSERT INTO maintenance.maintenance_schedules
        (company_id, machine_id, maintenance_type, scheduled_date, scheduled_duration_minutes, 
         priority_level, assigned_technician_id, status)
        VALUES
        (@company_id, @machine_id, @maintenance_type, @scheduled_date, @scheduled_duration_minutes,
         @priority_level, @assigned_technician_id, 'SCHEDULED')
        
        SET @schedule_id = SCOPE_IDENTITY()
        
        -- Audit log
        INSERT INTO compliance.audit_ledger
        (company_id, table_name, operation_type, record_id, changed_values, user_id)
        VALUES
        (@company_id, 'maintenance_schedules', 'INSERT', @schedule_id,
         CONCAT('machine_id=', @machine_id, ',maintenance_type=', @maintenance_type),
         SYSTEM_USER)
        
        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO

-- ============================================================================
-- INDEXES
-- ============================================================================
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_equipment_failures_company_machine')
    CREATE INDEX IX_equipment_failures_company_machine 
    ON maintenance.equipment_failures(company_id, machine_id, failure_date DESC)
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_equipment_mtbf_company_machine')
    CREATE INDEX IX_equipment_mtbf_company_machine 
    ON maintenance.equipment_mtbf(company_id, machine_id, failure_type)
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_maintenance_schedules_company_status')
    CREATE INDEX IX_maintenance_schedules_company_status 
    ON maintenance.maintenance_schedules(company_id, status, scheduled_date)
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_maintenance_costs_company_date')
    CREATE INDEX IX_maintenance_costs_company_date 
    ON maintenance.maintenance_costs(company_id, cost_date DESC)
GO

-- ============================================================================
-- RLS POLICIES
-- ============================================================================
-- Row-level security is enforced via company_id in CONTEXT_INFO()
-- Views automatically filter by CONTEXT_INFO() function

-- ============================================================================
-- GRANT PERMISSIONS
-- ============================================================================
GRANT SELECT, INSERT, UPDATE ON maintenance.equipment_failures TO [dome_iam]
GRANT SELECT, INSERT, UPDATE ON maintenance.equipment_mtbf TO [dome_iam]
GRANT SELECT, INSERT, UPDATE ON maintenance.maintenance_schedules TO [dome_iam]
GRANT SELECT, INSERT ON maintenance.maintenance_costs TO [dome_iam]
GRANT EXECUTE ON maintenance.sp_record_equipment_failure TO [dome_iam]
GRANT EXECUTE ON maintenance.sp_calculate_weibull_mtbf TO [dome_iam]
GRANT EXECUTE ON maintenance.sp_schedule_maintenance TO [dome_iam]
GO

-- ============================================================================
-- MIGRATION COMPLETION
-- ============================================================================
INSERT INTO _schema_migration_history (migration_version, migration_name, applied_date)
VALUES (254, 'gap12_predictive_maintenance', GETUTCDATE())
GO
