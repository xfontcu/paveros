/*
  Migration 116: Add Missing Secondary Indexes (I-03)

  Tables with >50 rows and NO secondary indexes:
    1. production.smed_tasks         (2580 rows) - changeover_id, status, is_active
    2. procurement.purchase_order_lines (293 rows) - po_id, is_active
    3. dome_sec.ddl_audit_log        (192 rows) - event_type, event_date
    4. production.smed_changeovers   (172 rows) - company_id, status, is_active
    5. procurement.supplier_ratings  (88 rows) - supplier_id, company_id, is_active
    6. compliance.audit_results_2026_03_24 (80 rows) - varies

  Also add indexes to other high-traffic tables missing them from the full list.
*/

SET NOCOUNT ON;

PRINT '=== Migration 116: Add Missing Secondary Indexes ===';
PRINT 'Started at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);

-- 1. production.smed_tasks (2580 rows)
BEGIN TRY
CREATE NONCLUSTERED INDEX IX_smed_tasks_changeover ON production.smed_tasks(changeover_id)
    INCLUDE (status, is_active);
PRINT 'IX_smed_tasks_changeover -> OK';
END TRY BEGIN CATCH PRINT 'IX_smed_tasks_changeover SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

BEGIN TRY
CREATE NONCLUSTERED INDEX IX_smed_tasks_status ON production.smed_tasks(status, is_active);
PRINT 'IX_smed_tasks_status -> OK';
END TRY BEGIN CATCH PRINT 'IX_smed_tasks_status SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 2. procurement.purchase_order_lines (293 rows)
BEGIN TRY
CREATE NONCLUSTERED INDEX IX_po_lines_po ON procurement.purchase_order_lines(po_id)
    INCLUDE (is_active);
PRINT 'IX_po_lines_po -> OK';
END TRY BEGIN CATCH PRINT 'IX_po_lines_po SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 3. dome_sec.ddl_audit_log (192 rows)
BEGIN TRY
CREATE NONCLUSTERED INDEX IX_ddl_audit_event_type ON dome_sec.ddl_audit_log(event_type);
PRINT 'IX_ddl_audit_event_type -> OK';
END TRY BEGIN CATCH PRINT 'IX_ddl_audit_event_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

BEGIN TRY
CREATE NONCLUSTERED INDEX IX_ddl_audit_object_type ON dome_sec.ddl_audit_log(object_type);
PRINT 'IX_ddl_audit_object_type -> OK';
END TRY BEGIN CATCH PRINT 'IX_ddl_audit_object_type SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 4. production.smed_changeovers (172 rows)
BEGIN TRY
CREATE NONCLUSTERED INDEX IX_smed_changeovers_status ON production.smed_changeovers(status, is_active)
    INCLUDE (company_id);
PRINT 'IX_smed_changeovers_status -> OK';
END TRY BEGIN CATCH PRINT 'IX_smed_changeovers_status SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

BEGIN TRY
CREATE NONCLUSTERED INDEX IX_smed_changeovers_company ON production.smed_changeovers(company_id, is_active);
PRINT 'IX_smed_changeovers_company -> OK';
END TRY BEGIN CATCH PRINT 'IX_smed_changeovers_company SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 5. procurement.supplier_ratings (88 rows)
BEGIN TRY
CREATE NONCLUSTERED INDEX IX_supplier_ratings_supplier ON procurement.supplier_ratings(supplier_id)
    INCLUDE (is_active, overall_score);
PRINT 'IX_supplier_ratings_supplier -> OK';
END TRY BEGIN CATCH PRINT 'IX_supplier_ratings_supplier SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

BEGIN TRY
CREATE NONCLUSTERED INDEX IX_supplier_ratings_company ON procurement.supplier_ratings(company_id, is_active);
PRINT 'IX_supplier_ratings_company -> OK';
END TRY BEGIN CATCH PRINT 'IX_supplier_ratings_company SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- 6. compliance.audit_results_2026_03_24 (80 rows)
BEGIN TRY
CREATE NONCLUSTERED INDEX IX_audit_results_created ON compliance.audit_results_2026_03_24(created_at);
PRINT 'IX_audit_results_created -> OK';
END TRY BEGIN CATCH PRINT 'IX_audit_results_created SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- ============================================================
-- BONUS: Add indexes to other important tables from the full
-- list that have >50 rows and would benefit from indexes
-- on created_at, is_active, or FK columns
-- ============================================================

-- quality.spc_readings - high volume, add created_at index
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_spc_readings_created' AND object_id = OBJECT_ID('quality.spc_readings'))
CREATE NONCLUSTERED INDEX IX_spc_readings_created ON quality.spc_readings(measured_at DESC)
    INCLUDE (chart_id, is_out_of_control);
PRINT 'IX_spc_readings_created -> OK';
END TRY BEGIN CATCH PRINT 'IX_spc_readings_created SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- rrhh.calendar_days - likely queried by date
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_calendar_days_date' AND object_id = OBJECT_ID('rrhh.calendar_days'))
    AND OBJECT_ID('rrhh.calendar_days') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_calendar_days_date ON rrhh.calendar_days(day_date);
PRINT 'IX_calendar_days_date -> OK';
END TRY BEGIN CATCH PRINT 'IX_calendar_days_date SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- nexus.event_bus - high traffic event table
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_event_bus_created' AND object_id = OBJECT_ID('nexus.event_bus'))
    AND OBJECT_ID('nexus.event_bus') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_event_bus_created ON nexus.event_bus(created_at DESC);
PRINT 'IX_event_bus_created -> OK';
END TRY BEGIN CATCH PRINT 'IX_event_bus_created SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- telemetry.data_points - high volume telemetry
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_data_points_created' AND object_id = OBJECT_ID('telemetry.data_points'))
    AND OBJECT_ID('telemetry.data_points') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_data_points_created ON telemetry.data_points(created_at DESC);
PRINT 'IX_data_points_created -> OK';
END TRY BEGIN CATCH PRINT 'IX_data_points_created SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- telemetry.oee_shifts - queried by date
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_oee_shifts_date' AND object_id = OBJECT_ID('telemetry.oee_shifts'))
    AND OBJECT_ID('telemetry.oee_shifts') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_oee_shifts_date ON telemetry.oee_shifts(shift_date DESC);
PRINT 'IX_oee_shifts_date -> OK';
END TRY BEGIN CATCH PRINT 'IX_oee_shifts_date SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- telemetry.daily_summaries - queried by date
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_daily_summaries_date' AND object_id = OBJECT_ID('telemetry.daily_summaries'))
    AND OBJECT_ID('telemetry.daily_summaries') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_daily_summaries_date ON telemetry.daily_summaries(summary_date DESC);
PRINT 'IX_daily_summaries_date -> OK';
END TRY BEGIN CATCH PRINT 'IX_daily_summaries_date SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- dome_iam.login_attempts - security table, queried by date
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_login_attempts_date' AND object_id = OBJECT_ID('dome_iam.login_attempts'))
    AND OBJECT_ID('dome_iam.login_attempts') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_login_attempts_date ON dome_iam.login_attempts(attempted_at DESC);
PRINT 'IX_login_attempts_date -> OK';
END TRY BEGIN CATCH PRINT 'IX_login_attempts_date SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- dome_sec.login_attempts - security table
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_sec_login_attempts_date' AND object_id = OBJECT_ID('dome_sec.login_attempts'))
    AND OBJECT_ID('dome_sec.login_attempts') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_sec_login_attempts_date ON dome_sec.login_attempts(attempted_at DESC);
PRINT 'IX_sec_login_attempts_date -> OK';
END TRY BEGIN CATCH PRINT 'IX_sec_login_attempts_date SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

-- nexus.change_log - audit table
BEGIN TRY
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_change_log_created' AND object_id = OBJECT_ID('nexus.change_log'))
    AND OBJECT_ID('nexus.change_log') IS NOT NULL
CREATE NONCLUSTERED INDEX IX_change_log_created ON nexus.change_log(created_at DESC);
PRINT 'IX_change_log_created -> OK';
END TRY BEGIN CATCH PRINT 'IX_change_log_created SKIP: ' + ERROR_MESSAGE(); END CATCH;
GO

PRINT '';
PRINT '=== Migration 116 COMPLETE ===';
PRINT 'Finished at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);
GO
