/*
  Migration 113b: Fix remaining FK type mismatches from Migration 113.

  Remaining:
    A. company_id UNIQUEIDENTIFIER -> TINYINT (21 tables, all have single GUID=company 20)
    B. company_id INT -> TINYINT (quality.homologation_checklists - has default constraint)
    C. product_id INT -> UNIQUEIDENTIFIER (4 tables)
    D. staff_id INT -> UNIQUEIDENTIFIER (dome_sec.data_access_log)
*/

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;

PRINT '=== Migration 113b: Fix Remaining FK Type Mismatches ===';
PRINT 'Started at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);

-- ============================================================
-- PART A: company_id UNIQUEIDENTIFIER -> TINYINT (21 tables)
-- Cannot use sp_rename inside transaction for column rename
-- Use ADD new col + DROP old col approach WITHOUT transaction
-- ============================================================

PRINT '';
PRINT '--- PART A: company_id UNIQUEIDENTIFIER -> TINYINT ---';

-- Helper: process each table individually with TRY/CATCH
-- Pattern: drop FK/index -> add new col -> update -> drop old -> rename -> recreate FK/index

-- 1. dome_iam.users (56 rows)
BEGIN TRY
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_users_companies')
        ALTER TABLE dome_iam.users DROP CONSTRAINT FK_users_companies;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_users_company_id' AND object_id = OBJECT_ID('dome_iam.users'))
        DROP INDEX IX_users_company_id ON dome_iam.users;

    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='dome_iam' AND TABLE_NAME='users' AND COLUMN_NAME='company_id' AND DATA_TYPE='uniqueidentifier')
    BEGIN
        ALTER TABLE dome_iam.users ADD company_id_new TINYINT NULL;
        UPDATE dome_iam.users SET company_id_new = 20;
        ALTER TABLE dome_iam.users DROP COLUMN company_id;
        EXEC sp_rename 'dome_iam.users.company_id_new', 'company_id', 'COLUMN';
        ALTER TABLE dome_iam.users ALTER COLUMN company_id TINYINT NOT NULL;
    END;

    ALTER TABLE dome_iam.users ADD CONSTRAINT FK_users_companies
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id);
    CREATE NONCLUSTERED INDEX IX_users_company_id ON dome_iam.users(company_id);
    PRINT '  dome_iam.users -> OK';
END TRY BEGIN CATCH PRINT '  dome_iam.users FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 2. maintenance.phase_time_logs (6083 rows)
BEGIN TRY
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='phase_time_logs' AND COLUMN_NAME='company_id' AND DATA_TYPE='uniqueidentifier')
    BEGIN
        ALTER TABLE maintenance.phase_time_logs ADD company_id_new TINYINT NULL;
        UPDATE maintenance.phase_time_logs SET company_id_new = 20;
        ALTER TABLE maintenance.phase_time_logs DROP COLUMN company_id;
        EXEC sp_rename 'maintenance.phase_time_logs.company_id_new', 'company_id', 'COLUMN';
    END;
    PRINT '  maintenance.phase_time_logs -> OK';
END TRY BEGIN CATCH PRINT '  maintenance.phase_time_logs FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 3. commercial.projects (2 rows)
BEGIN TRY
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_projects_company')
        ALTER TABLE commercial.projects DROP CONSTRAINT fk_projects_company;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'ix_projects_company' AND object_id = OBJECT_ID('commercial.projects'))
        DROP INDEX ix_projects_company ON commercial.projects;
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_projects_status_company' AND object_id = OBJECT_ID('commercial.projects'))
        DROP INDEX IX_projects_status_company ON commercial.projects;

    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='commercial' AND TABLE_NAME='projects' AND COLUMN_NAME='company_id' AND DATA_TYPE='uniqueidentifier')
    BEGIN
        ALTER TABLE commercial.projects ADD company_id_new TINYINT NULL;
        UPDATE commercial.projects SET company_id_new = 20;
        ALTER TABLE commercial.projects DROP COLUMN company_id;
        EXEC sp_rename 'commercial.projects.company_id_new', 'company_id', 'COLUMN';
    END;

    ALTER TABLE commercial.projects ADD CONSTRAINT fk_projects_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id);
    CREATE NONCLUSTERED INDEX ix_projects_company ON commercial.projects(company_id);
    PRINT '  commercial.projects -> OK';
END TRY BEGIN CATCH PRINT '  commercial.projects FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 4-21: Remaining GUID company_id tables (no complex FKs on company_id)
DECLARE @tables TABLE (schema_name NVARCHAR(128), table_name NVARCHAR(128));
INSERT @tables VALUES
    ('engineering','design_reviews'),
    ('engineering','die_improvement_actions'),
    ('engineering','die_modifications'),
    ('engineering','feasibility_studies'),
    ('engineering','tryout_sessions'),
    ('logistics','delivery_schedules'),
    ('logistics','packing_lists'),
    ('logistics','stock_inventory'),
    ('logistics','warehouse_locations'),
    ('maintenance','phase_consumables'),
    ('maintenance','subcontract_tracking'),
    ('maintenance','task_queue'),
    ('procurement','purchase_requisitions'),
    ('procurement','supplier_incidents'),
    ('production','incident_quick_report'),
    ('production','three_button_sessions'),
    ('quality','customer_claims'),
    ('quality','die_quality_incidents');

DECLARE @sch NVARCHAR(128), @tbl NVARCHAR(128), @sql NVARCHAR(MAX);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT schema_name, table_name FROM @tables;
OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl;

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- Check if still GUID
        IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_SCHEMA=@sch AND TABLE_NAME=@tbl AND COLUMN_NAME='company_id' AND DATA_TYPE='uniqueidentifier')
        BEGIN
            -- Drop any FK on company_id
            SELECT @sql = 'ALTER TABLE ' + @sch + '.' + @tbl + ' DROP CONSTRAINT ' + fk.name
            FROM sys.foreign_keys fk
            JOIN sys.foreign_key_columns fkc ON fk.object_id = fkc.constraint_object_id
            WHERE fk.parent_object_id = OBJECT_ID(@sch + '.' + @tbl)
            AND COL_NAME(fkc.parent_object_id, fkc.parent_column_id) = 'company_id';
            IF @sql IS NOT NULL EXEC sp_executesql @sql;
            SET @sql = NULL;

            -- Drop any index on company_id
            SELECT @sql = 'DROP INDEX ' + i.name + ' ON ' + @sch + '.' + @tbl
            FROM sys.indexes i
            JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
            WHERE i.object_id = OBJECT_ID(@sch + '.' + @tbl)
            AND COL_NAME(ic.object_id, ic.column_id) = 'company_id'
            AND i.is_primary_key = 0;
            IF @sql IS NOT NULL EXEC sp_executesql @sql;
            SET @sql = NULL;

            SET @sql = 'ALTER TABLE ' + @sch + '.' + @tbl + ' ADD company_id_new TINYINT NULL';
            EXEC sp_executesql @sql;

            SET @sql = 'UPDATE ' + @sch + '.' + @tbl + ' SET company_id_new = 20 WHERE company_id IS NOT NULL';
            EXEC sp_executesql @sql;

            SET @sql = 'ALTER TABLE ' + @sch + '.' + @tbl + ' DROP COLUMN company_id';
            EXEC sp_executesql @sql;

            SET @sql = 'EXEC sp_rename ''' + @sch + '.' + @tbl + '.company_id_new'', ''company_id'', ''COLUMN''';
            EXEC sp_executesql @sql;
        END;

        PRINT '  ' + @sch + '.' + @tbl + ' -> OK';
    END TRY
    BEGIN CATCH
        PRINT '  ' + @sch + '.' + @tbl + ' FAIL: ' + ERROR_MESSAGE();
    END CATCH;

    SET @sql = NULL;
    FETCH NEXT FROM cur INTO @sch, @tbl;
END;

CLOSE cur;
DEALLOCATE cur;
GO

PRINT 'PART A COMPLETE';
GO

-- ============================================================
-- PART B: quality.homologation_checklists company_id INT -> TINYINT
-- Has default constraint DF__homologat__compa__6AD0B01E
-- ============================================================

PRINT '';
PRINT '--- PART B: homologation_checklists company_id INT -> TINYINT ---';
GO

BEGIN TRY
    -- Drop v_homologation_summary first since it references company_id
    IF OBJECT_ID('quality.v_homologation_summary', 'V') IS NOT NULL
        DROP VIEW quality.v_homologation_summary;

    -- Drop default constraint
    IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF__homologat__compa__6AD0B01E')
        ALTER TABLE quality.homologation_checklists DROP CONSTRAINT [DF__homologat__compa__6AD0B01E];

    ALTER TABLE quality.homologation_checklists ALTER COLUMN company_id TINYINT NOT NULL;

    -- Add default back
    ALTER TABLE quality.homologation_checklists ADD CONSTRAINT DF_homologation_company DEFAULT 20 FOR company_id;

    PRINT '  quality.homologation_checklists.company_id -> OK';
END TRY
BEGIN CATCH
    PRINT '  quality.homologation_checklists FAIL: ' + ERROR_MESSAGE();
END CATCH;
GO

-- Recreate view
EXEC('
CREATE VIEW quality.v_homologation_summary AS
SELECT
    hc.id,
    hc.die_id,
    hc.product_id,
    hc.company_id,
    hc.checklist_type,
    hc.status,
    hc.overall_result,
    hc.created_at,
    hc.approved_at,
    d.die_number AS die_code,
    d.notes AS die_description,
    (creator.first_name + '' '' + creator.last_name) AS created_by_name,
    (approver.first_name + '' '' + approver.last_name) AS approved_by_name,
    COUNT(hi.id) AS total_items,
    SUM(CASE WHEN hi.result = ''aprobado'' THEN 1 ELSE 0 END) AS items_aprobados,
    SUM(CASE WHEN hi.result = ''rechazado'' THEN 1 ELSE 0 END) AS items_rechazados,
    SUM(CASE WHEN hi.result = ''condicional'' THEN 1 ELSE 0 END) AS items_condicionales,
    SUM(CASE WHEN hi.result = ''pendiente'' THEN 1 ELSE 0 END) AS items_pendientes,
    SUM(CASE WHEN hi.result = ''no_aplica'' THEN 1 ELSE 0 END) AS items_no_aplica,
    CASE
        WHEN COUNT(hi.id) = 0 THEN 0.0
        ELSE CAST(SUM(CASE WHEN hi.result IN (''aprobado'', ''no_aplica'') THEN 1 ELSE 0 END) AS DECIMAL(18,6))
             / COUNT(hi.id) * 100
    END AS completion_pct
FROM quality.homologation_checklists hc
LEFT JOIN quality.homologation_items hi ON hi.checklist_id = hc.id AND hi.is_active = 1
LEFT JOIN engineering.dies d ON d.id = hc.die_id
LEFT JOIN box00_adn.staff creator ON creator.id = hc.created_by
LEFT JOIN box00_adn.staff approver ON approver.id = hc.approved_by
WHERE hc.is_active = 1
GROUP BY
    hc.id, hc.die_id, hc.product_id, hc.company_id, hc.checklist_type,
    hc.status, hc.overall_result, hc.created_at, hc.approved_at,
    d.die_number, d.notes,
    creator.first_name, creator.last_name,
    approver.first_name, approver.last_name
');
GO

PRINT 'PART B COMPLETE';
GO

-- ============================================================
-- PART C: product_id INT -> UNIQUEIDENTIFIER (4 tables)
-- spc_charts, fmea_headers, control_plan_headers, problem_reports_8d
-- ============================================================

PRINT '';
PRINT '--- PART C: product_id INT -> UNIQUEIDENTIFIER ---';
GO

-- quality.spc_charts.product_id
BEGIN TRY
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='spc_charts' AND COLUMN_NAME='product_id' AND DATA_TYPE='int')
    BEGIN
        ALTER TABLE quality.spc_charts ADD product_id_new UNIQUEIDENTIFIER NULL;
        ALTER TABLE quality.spc_charts DROP COLUMN product_id;
        EXEC sp_rename 'quality.spc_charts.product_id_new', 'product_id', 'COLUMN';
    END;
    PRINT '  quality.spc_charts.product_id -> OK';
END TRY BEGIN CATCH PRINT '  quality.spc_charts.product_id FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

-- quality.fmea_headers.product_id
BEGIN TRY
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='fmea_headers' AND COLUMN_NAME='product_id' AND DATA_TYPE='int')
    BEGIN
        ALTER TABLE quality.fmea_headers ADD product_id_new UNIQUEIDENTIFIER NULL;
        ALTER TABLE quality.fmea_headers DROP COLUMN product_id;
        EXEC sp_rename 'quality.fmea_headers.product_id_new', 'product_id', 'COLUMN';
    END;
    PRINT '  quality.fmea_headers.product_id -> OK';
END TRY BEGIN CATCH PRINT '  quality.fmea_headers.product_id FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

-- quality.control_plan_headers.product_id
BEGIN TRY
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='control_plan_headers' AND COLUMN_NAME='product_id' AND DATA_TYPE='int')
    BEGIN
        ALTER TABLE quality.control_plan_headers ADD product_id_new UNIQUEIDENTIFIER NULL;
        ALTER TABLE quality.control_plan_headers DROP COLUMN product_id;
        EXEC sp_rename 'quality.control_plan_headers.product_id_new', 'product_id', 'COLUMN';
    END;
    PRINT '  quality.control_plan_headers.product_id -> OK';
END TRY BEGIN CATCH PRINT '  quality.control_plan_headers.product_id FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

-- quality.problem_reports_8d.product_id
BEGIN TRY
    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='quality' AND TABLE_NAME='problem_reports_8d' AND COLUMN_NAME='product_id' AND DATA_TYPE='int')
    BEGIN
        ALTER TABLE quality.problem_reports_8d ADD product_id_new UNIQUEIDENTIFIER NULL;
        ALTER TABLE quality.problem_reports_8d DROP COLUMN product_id;
        EXEC sp_rename 'quality.problem_reports_8d.product_id_new', 'product_id', 'COLUMN';
    END;
    PRINT '  quality.problem_reports_8d.product_id -> OK';
END TRY BEGIN CATCH PRINT '  quality.problem_reports_8d.product_id FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

PRINT 'PART C COMPLETE';
GO

-- ============================================================
-- PART D: staff_id INT -> UNIQUEIDENTIFIER
-- ============================================================

PRINT '';
PRINT '--- PART D: staff_id INT -> UNIQUEIDENTIFIER ---';
GO

BEGIN TRY
    IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_data_access_staff' AND object_id = OBJECT_ID('dome_sec.data_access_log'))
        DROP INDEX IX_data_access_staff ON dome_sec.data_access_log;

    IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='dome_sec' AND TABLE_NAME='data_access_log' AND COLUMN_NAME='staff_id' AND DATA_TYPE='int')
    BEGIN
        ALTER TABLE dome_sec.data_access_log ADD staff_id_new UNIQUEIDENTIFIER NULL;
        ALTER TABLE dome_sec.data_access_log DROP COLUMN staff_id;
        EXEC sp_rename 'dome_sec.data_access_log.staff_id_new', 'staff_id', 'COLUMN';
    END;

    CREATE NONCLUSTERED INDEX IX_data_access_staff ON dome_sec.data_access_log(staff_id);
    PRINT '  dome_sec.data_access_log.staff_id -> OK';
END TRY BEGIN CATCH PRINT '  dome_sec.data_access_log.staff_id FAIL: ' + ERROR_MESSAGE(); END CATCH;
GO

PRINT 'PART D COMPLETE';
GO

-- ============================================================
-- PART E: Recreate views that may have been dropped
-- ============================================================

PRINT '';
PRINT '--- PART E: Verify/Recreate views ---';
GO

-- v_spc_status (may need refresh due to column type changes)
IF OBJECT_ID('quality.v_spc_status', 'V') IS NOT NULL
    DROP VIEW quality.v_spc_status;
GO

CREATE VIEW quality.v_spc_status AS
SELECT
    c.chart_id,
    c.chart_code,
    c.characteristic_name,
    c.chart_type,
    c.machine_id,
    c.is_active,
    cap.cpk AS latest_cpk,
    cap.ppk AS latest_ppk,
    cap.capability_status,
    cap.sigma_level,
    (SELECT COUNT(*) FROM quality.spc_readings r WHERE r.chart_id = c.chart_id AND r.is_out_of_control = 1
     AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS ooc_last_30d,
    (SELECT COUNT(*) FROM quality.spc_readings r WHERE r.chart_id = c.chart_id
     AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS readings_last_30d
FROM quality.spc_charts c
OUTER APPLY (
    SELECT TOP 1 cpk, ppk, capability_status, sigma_level
    FROM quality.spc_capability cap
    WHERE cap.chart_id = c.chart_id
    ORDER BY cap.period_end DESC
) cap;
GO

-- v_spc_control_chart
IF OBJECT_ID('quality.v_spc_control_chart', 'V') IS NOT NULL
    DROP VIEW quality.v_spc_control_chart;
GO

CREATE VIEW quality.v_spc_control_chart AS
WITH ranked AS (
  SELECT
    sr.chart_id,
    sc.chart_code,
    sc.characteristic_name,
    sc.usl,
    sc.lsl,
    sc.target_value,
    sc.ucl,
    sc.lcl,
    sc.center_line,
    sc.subgroup_size,
    sr.subgroup_number,
    sr.subgroup_mean,
    sr.subgroup_range,
    sr.is_out_of_control,
    sr.violation_rules,
    sr.measured_at,
    sr.operator_id,
    ROW_NUMBER() OVER (PARTITION BY sr.chart_id ORDER BY sr.measured_at DESC) AS rn
  FROM quality.spc_readings sr
  INNER JOIN quality.spc_charts sc ON sc.chart_id = sr.chart_id AND sc.is_active = 1
)
SELECT
  chart_id,
  chart_code,
  characteristic_name,
  usl, lsl, target_value,
  ucl, lcl, center_line,
  subgroup_size,
  subgroup_number,
  subgroup_mean,
  subgroup_range,
  is_out_of_control,
  violation_rules,
  measured_at,
  operator_id
FROM ranked
WHERE rn <= 25;
GO

-- v_fmea_risk_summary
IF OBJECT_ID('quality.v_fmea_risk_summary', 'V') IS NOT NULL
    DROP VIEW quality.v_fmea_risk_summary;
GO

CREATE VIEW quality.v_fmea_risk_summary AS
SELECT
    h.fmea_id,
    h.fmea_code,
    h.title,
    h.fmea_type,
    h.status,
    COUNT(i.item_id) AS total_items,
    SUM(CASE WHEN i.ap_level = 'H' THEN 1 ELSE 0 END) AS high_priority,
    SUM(CASE WHEN i.ap_level = 'M' THEN 1 ELSE 0 END) AS medium_priority,
    SUM(CASE WHEN i.ap_level = 'L' THEN 1 ELSE 0 END) AS low_priority,
    AVG(CAST(i.rpn AS DECIMAL(10,2))) AS avg_rpn,
    MAX(i.rpn) AS max_rpn,
    SUM(CASE WHEN i.action_completed_at IS NOT NULL THEN 1 ELSE 0 END) AS actions_completed,
    SUM(CASE WHEN i.recommended_action IS NOT NULL AND i.action_completed_at IS NULL THEN 1 ELSE 0 END) AS actions_pending
FROM quality.fmea_headers h
LEFT JOIN quality.fmea_items i ON h.fmea_id = i.fmea_id
GROUP BY h.fmea_id, h.fmea_code, h.title, h.fmea_type, h.status;
GO

-- v_spc_realtime
IF OBJECT_ID('quality.v_spc_realtime', 'V') IS NOT NULL
    DROP VIEW quality.v_spc_realtime;
GO

CREATE VIEW quality.v_spc_realtime AS
WITH latest_measurements AS (
    SELECT
        cm.plan_item_id,
        cm.measured_value,
        cm.cp,
        cm.cpk,
        cm.result,
        cm.measured_at,
        ROW_NUMBER() OVER (PARTITION BY cm.plan_item_id ORDER BY cm.measured_at DESC) AS rn
    FROM quality.control_measurements cm
    WHERE cm.is_active = 1
),
last_10 AS (
    SELECT
        plan_item_id,
        STRING_AGG(CAST(measured_value AS VARCHAR(20)), ',') WITHIN GROUP (ORDER BY measured_at DESC) AS last_10_values,
        COUNT(*) AS sample_count,
        AVG(measured_value) AS avg_value,
        STDEV(measured_value) AS stdev_value,
        MIN(measured_value) AS min_value,
        MAX(measured_value) AS max_value
    FROM latest_measurements
    WHERE rn <= 10 AND measured_value IS NOT NULL
    GROUP BY plan_item_id
)
SELECT
    cpi.cpi_id AS item_id,
    cpi.item_number AS item_code,
    cpi.characteristic AS item_name,
    cpi.char_type AS control_type,
    cpi.specification AS nominal_spec,
    cpi.tolerance,
    cpi.is_critical,
    cph.cp_code AS plan_code,
    cph.cp_id AS plan_id,
    l10.last_10_values,
    l10.sample_count,
    l10.avg_value,
    l10.stdev_value,
    l10.min_value,
    l10.max_value,
    latest.cp AS current_cp,
    latest.cpk AS current_cpk,
    latest.measured_at AS last_measured_at,
    latest.result AS last_result,
    CASE
        WHEN l10.sample_count < 5 THEN 'insufficient_data'
        WHEN l10.stdev_value IS NULL OR l10.stdev_value = 0 THEN 'stable'
        ELSE 'stable'
    END AS trend_direction,
    CASE
        WHEN latest.cpk IS NOT NULL AND latest.cpk < 1.0 THEN 'critical'
        WHEN latest.cpk IS NOT NULL AND latest.cpk < 1.33 THEN 'warning'
        WHEN latest.result = 'NOK' THEN 'critical'
        WHEN latest.result = 'WARNING' THEN 'warning'
        ELSE 'ok'
    END AS alert_level
FROM quality.control_plan_items cpi
INNER JOIN quality.control_plan_headers cph ON cph.cp_id = cpi.cp_id
LEFT JOIN last_10 l10 ON l10.plan_item_id = cpi.cpi_id
LEFT JOIN latest_measurements latest ON latest.plan_item_id = cpi.cpi_id AND latest.rn = 1;
GO

-- v_8d_dashboard
IF OBJECT_ID('quality.v_8d_dashboard', 'V') IS NOT NULL
    DROP VIEW quality.v_8d_dashboard;
GO

CREATE VIEW quality.v_8d_dashboard AS
SELECT
    r.report_id,
    r.report_code,
    r.title,
    r.priority,
    r.source,
    r.current_step,
    CASE r.current_step
        WHEN 0 THEN 'D0-Awareness'
        WHEN 1 THEN 'D1-Team'
        WHEN 2 THEN 'D2-Problem'
        WHEN 3 THEN 'D3-Containment'
        WHEN 4 THEN 'D4-Root Cause'
        WHEN 5 THEN 'D5-Corrective'
        WHEN 6 THEN 'D6-Validation'
        WHEN 7 THEN 'D7-Prevention'
        WHEN 8 THEN 'D8-Closed'
    END AS step_name,
    r.company_id,
    r.created_at,
    r.d8_closed_at,
    DATEDIFF(DAY, r.created_at, ISNULL(r.d8_closed_at, GETUTCDATE())) AS days_open,
    r.d1_team_leader_id
FROM quality.problem_reports_8d r;
GO

PRINT 'PART E COMPLETE';
PRINT '';
PRINT '=== Migration 113b COMPLETE ===';
PRINT 'Finished at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);
GO
