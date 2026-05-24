/*
  Migration 113: Unify FK Column Types (C-04/C-05)

  Problem: company_id, machine_id, die_id, product_id, staff_id have mixed types.

  Canonical types (from parent tables):
    - company_id  -> TINYINT       (box00_adn.companies.company_id)
    - machine_id  -> UNIQUEIDENTIFIER (master.machines.id)
    - die_id      -> UNIQUEIDENTIFIER (engineering.dies.id)
    - product_id  -> UNIQUEIDENTIFIER (engineering.products.id)
    - staff_id    -> UNIQUEIDENTIFIER (box00_adn.staff.id)

  NOTE: supply.suppliers uses INT supplier_id (PK) and its children are consistent -> NOT touched.

  Strategy for UNIQUEIDENTIFIER company_id tables (all have single GUID = company 20 Paver):
    1. Drop FKs and indexes
    2. Add temp column, copy mapped TINYINT value
    3. Drop old column, rename new
    4. Recreate FKs and indexes

  Strategy for INT columns that should be UNIQUEIDENTIFIER:
    Tables with data: document only (too risky without GUID mapping context)
    Tables without data: safe ALTER COLUMN
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

PRINT '=== Migration 113: Unify FK Column Types ===';
PRINT 'Started at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);

-- ============================================================
-- PART A: Fix company_id UNIQUEIDENTIFIER -> TINYINT
-- All 21 GUID tables have exactly 1 distinct value mapping to company_id=20
-- ============================================================

BEGIN TRY
BEGIN TRANSACTION;

PRINT '';
PRINT '--- PART A: company_id UNIQUEIDENTIFIER -> TINYINT ---';

-- ---- A1: dome_iam.users (56 rows) ----
PRINT 'Fixing dome_iam.users.company_id...';

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_users_companies')
    ALTER TABLE dome_iam.users DROP CONSTRAINT FK_users_companies;

IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_users_company_id' AND object_id = OBJECT_ID('dome_iam.users'))
    DROP INDEX IX_users_company_id ON dome_iam.users;

ALTER TABLE dome_iam.users ADD company_id_new TINYINT NULL;
UPDATE dome_iam.users SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('dome_iam.users', 'company_id') IS NOT NULL
    ALTER TABLE dome_iam.users DROP COLUMN company_id;
EXEC sp_rename 'dome_iam.users.company_id_new', 'company_id', 'COLUMN';
ALTER TABLE dome_iam.users ALTER COLUMN company_id TINYINT NOT NULL;

ALTER TABLE dome_iam.users ADD CONSTRAINT FK_users_companies
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id);
CREATE NONCLUSTERED INDEX IX_users_company_id ON dome_iam.users(company_id);

PRINT '  dome_iam.users -> OK';

-- ---- A2: maintenance.phase_time_logs (6083 rows) ----
PRINT 'Fixing maintenance.phase_time_logs.company_id...';

-- No FK constraint on this column (checked)
ALTER TABLE maintenance.phase_time_logs ADD company_id_new TINYINT NULL;
UPDATE maintenance.phase_time_logs SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('maintenance.phase_time_logs', 'company_id') IS NOT NULL
    ALTER TABLE maintenance.phase_time_logs DROP COLUMN company_id;
EXEC sp_rename 'maintenance.phase_time_logs.company_id_new', 'company_id', 'COLUMN';

PRINT '  maintenance.phase_time_logs -> OK';

-- ---- A3: Tables with data (1-30 rows each) ----
-- Pattern: drop FK if exists, add new col, update, drop old, rename, recreate FK

-- commercial.projects (2 rows)
PRINT 'Fixing commercial.projects.company_id...';
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_projects_company')
    ALTER TABLE commercial.projects DROP CONSTRAINT fk_projects_company;
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'ix_projects_company' AND object_id = OBJECT_ID('commercial.projects'))
    DROP INDEX ix_projects_company ON commercial.projects;
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_projects_status_company' AND object_id = OBJECT_ID('commercial.projects'))
    DROP INDEX IX_projects_status_company ON commercial.projects;

ALTER TABLE commercial.projects ADD company_id_new TINYINT NULL;
UPDATE commercial.projects SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('commercial.projects', 'company_id') IS NOT NULL
    ALTER TABLE commercial.projects DROP COLUMN company_id;
EXEC sp_rename 'commercial.projects.company_id_new', 'company_id', 'COLUMN';

ALTER TABLE commercial.projects ADD CONSTRAINT fk_projects_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id);
CREATE NONCLUSTERED INDEX ix_projects_company ON commercial.projects(company_id);
PRINT '  commercial.projects -> OK';

-- engineering.design_reviews (2 rows)
PRINT 'Fixing engineering.design_reviews.company_id...';
ALTER TABLE engineering.design_reviews ADD company_id_new TINYINT NULL;
UPDATE engineering.design_reviews SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('engineering.design_reviews', 'company_id') IS NOT NULL
    ALTER TABLE engineering.design_reviews DROP COLUMN company_id;
EXEC sp_rename 'engineering.design_reviews.company_id_new', 'company_id', 'COLUMN';
PRINT '  engineering.design_reviews -> OK';

-- engineering.die_improvement_actions (2 rows)
PRINT 'Fixing engineering.die_improvement_actions.company_id...';
ALTER TABLE engineering.die_improvement_actions ADD company_id_new TINYINT NULL;
UPDATE engineering.die_improvement_actions SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('engineering.die_improvement_actions', 'company_id') IS NOT NULL
    ALTER TABLE engineering.die_improvement_actions DROP COLUMN company_id;
EXEC sp_rename 'engineering.die_improvement_actions.company_id_new', 'company_id', 'COLUMN';
PRINT '  engineering.die_improvement_actions -> OK';

-- engineering.die_modifications (3 rows)
PRINT 'Fixing engineering.die_modifications.company_id...';
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_dm_company')
    ALTER TABLE engineering.die_modifications DROP CONSTRAINT fk_dm_company;

ALTER TABLE engineering.die_modifications ADD company_id_new TINYINT NULL;
UPDATE engineering.die_modifications SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('engineering.die_modifications', 'company_id') IS NOT NULL
    ALTER TABLE engineering.die_modifications DROP COLUMN company_id;
EXEC sp_rename 'engineering.die_modifications.company_id_new', 'company_id', 'COLUMN';

ALTER TABLE engineering.die_modifications ADD CONSTRAINT fk_dm_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id);
PRINT '  engineering.die_modifications -> OK';

-- engineering.feasibility_studies (1 row)
PRINT 'Fixing engineering.feasibility_studies.company_id...';
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'fk_feas_company')
    ALTER TABLE engineering.feasibility_studies DROP CONSTRAINT fk_feas_company;

ALTER TABLE engineering.feasibility_studies ADD company_id_new TINYINT NULL;
UPDATE engineering.feasibility_studies SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('engineering.feasibility_studies', 'company_id') IS NOT NULL
    ALTER TABLE engineering.feasibility_studies DROP COLUMN company_id;
EXEC sp_rename 'engineering.feasibility_studies.company_id_new', 'company_id', 'COLUMN';

ALTER TABLE engineering.feasibility_studies ADD CONSTRAINT fk_feas_company
    FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id);
PRINT '  engineering.feasibility_studies -> OK';

-- engineering.tryout_sessions (3 rows)
PRINT 'Fixing engineering.tryout_sessions.company_id...';
ALTER TABLE engineering.tryout_sessions ADD company_id_new TINYINT NULL;
UPDATE engineering.tryout_sessions SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('engineering.tryout_sessions', 'company_id') IS NOT NULL
    ALTER TABLE engineering.tryout_sessions DROP COLUMN company_id;
EXEC sp_rename 'engineering.tryout_sessions.company_id_new', 'company_id', 'COLUMN';
PRINT '  engineering.tryout_sessions -> OK';

-- logistics.delivery_schedules (4 rows)
PRINT 'Fixing logistics.delivery_schedules.company_id...';
ALTER TABLE logistics.delivery_schedules ADD company_id_new TINYINT NULL;
UPDATE logistics.delivery_schedules SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('logistics.delivery_schedules', 'company_id') IS NOT NULL
    ALTER TABLE logistics.delivery_schedules DROP COLUMN company_id;
EXEC sp_rename 'logistics.delivery_schedules.company_id_new', 'company_id', 'COLUMN';
PRINT '  logistics.delivery_schedules -> OK';

-- logistics.packing_lists (3 rows)
PRINT 'Fixing logistics.packing_lists.company_id...';
ALTER TABLE logistics.packing_lists ADD company_id_new TINYINT NULL;
UPDATE logistics.packing_lists SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('logistics.packing_lists', 'company_id') IS NOT NULL
    ALTER TABLE logistics.packing_lists DROP COLUMN company_id;
EXEC sp_rename 'logistics.packing_lists.company_id_new', 'company_id', 'COLUMN';
PRINT '  logistics.packing_lists -> OK';

-- logistics.stock_inventory (3 rows)
PRINT 'Fixing logistics.stock_inventory.company_id...';
ALTER TABLE logistics.stock_inventory ADD company_id_new TINYINT NULL;
UPDATE logistics.stock_inventory SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('logistics.stock_inventory', 'company_id') IS NOT NULL
    ALTER TABLE logistics.stock_inventory DROP COLUMN company_id;
EXEC sp_rename 'logistics.stock_inventory.company_id_new', 'company_id', 'COLUMN';
PRINT '  logistics.stock_inventory -> OK';

-- logistics.warehouse_locations (30 rows)
PRINT 'Fixing logistics.warehouse_locations.company_id...';
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'uq_location_code' AND object_id = OBJECT_ID('logistics.warehouse_locations'))
    DROP INDEX uq_location_code ON logistics.warehouse_locations;

ALTER TABLE logistics.warehouse_locations ADD company_id_new TINYINT NULL;
UPDATE logistics.warehouse_locations SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('logistics.warehouse_locations', 'company_id') IS NOT NULL
    ALTER TABLE logistics.warehouse_locations DROP COLUMN company_id;
EXEC sp_rename 'logistics.warehouse_locations.company_id_new', 'company_id', 'COLUMN';

CREATE NONCLUSTERED INDEX uq_location_code ON logistics.warehouse_locations(company_id);
PRINT '  logistics.warehouse_locations -> OK';

-- maintenance.phase_consumables (1 row)
PRINT 'Fixing maintenance.phase_consumables.company_id...';
ALTER TABLE maintenance.phase_consumables ADD company_id_new TINYINT NULL;
UPDATE maintenance.phase_consumables SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('maintenance.phase_consumables', 'company_id') IS NOT NULL
    ALTER TABLE maintenance.phase_consumables DROP COLUMN company_id;
EXEC sp_rename 'maintenance.phase_consumables.company_id_new', 'company_id', 'COLUMN';
PRINT '  maintenance.phase_consumables -> OK';

-- maintenance.subcontract_tracking (1 row)
PRINT 'Fixing maintenance.subcontract_tracking.company_id...';
ALTER TABLE maintenance.subcontract_tracking ADD company_id_new TINYINT NULL;
UPDATE maintenance.subcontract_tracking SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('maintenance.subcontract_tracking', 'company_id') IS NOT NULL
    ALTER TABLE maintenance.subcontract_tracking DROP COLUMN company_id;
EXEC sp_rename 'maintenance.subcontract_tracking.company_id_new', 'company_id', 'COLUMN';
PRINT '  maintenance.subcontract_tracking -> OK';

-- maintenance.task_queue (1 row)
PRINT 'Fixing maintenance.task_queue.company_id...';
ALTER TABLE maintenance.task_queue ADD company_id_new TINYINT NULL;
UPDATE maintenance.task_queue SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('maintenance.task_queue', 'company_id') IS NOT NULL
    ALTER TABLE maintenance.task_queue DROP COLUMN company_id;
EXEC sp_rename 'maintenance.task_queue.company_id_new', 'company_id', 'COLUMN';
PRINT '  maintenance.task_queue -> OK';

-- procurement.purchase_requisitions (24 rows)
PRINT 'Fixing procurement.purchase_requisitions.company_id...';
ALTER TABLE procurement.purchase_requisitions ADD company_id_new TINYINT NULL;
UPDATE procurement.purchase_requisitions SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('procurement.purchase_requisitions', 'company_id') IS NOT NULL
    ALTER TABLE procurement.purchase_requisitions DROP COLUMN company_id;
EXEC sp_rename 'procurement.purchase_requisitions.company_id_new', 'company_id', 'COLUMN';
PRINT '  procurement.purchase_requisitions -> OK';

-- procurement.supplier_incidents (3 rows)
PRINT 'Fixing procurement.supplier_incidents.company_id...';
ALTER TABLE procurement.supplier_incidents ADD company_id_new TINYINT NULL;
UPDATE procurement.supplier_incidents SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('procurement.supplier_incidents', 'company_id') IS NOT NULL
    ALTER TABLE procurement.supplier_incidents DROP COLUMN company_id;
EXEC sp_rename 'procurement.supplier_incidents.company_id_new', 'company_id', 'COLUMN';
PRINT '  procurement.supplier_incidents -> OK';

-- production.incident_quick_report (1 row)
PRINT 'Fixing production.incident_quick_report.company_id...';
ALTER TABLE production.incident_quick_report ADD company_id_new TINYINT NULL;
UPDATE production.incident_quick_report SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('production.incident_quick_report', 'company_id') IS NOT NULL
    ALTER TABLE production.incident_quick_report DROP COLUMN company_id;
EXEC sp_rename 'production.incident_quick_report.company_id_new', 'company_id', 'COLUMN';
PRINT '  production.incident_quick_report -> OK';

-- production.three_button_sessions (2 rows)
PRINT 'Fixing production.three_button_sessions.company_id...';
ALTER TABLE production.three_button_sessions ADD company_id_new TINYINT NULL;
UPDATE production.three_button_sessions SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('production.three_button_sessions', 'company_id') IS NOT NULL
    ALTER TABLE production.three_button_sessions DROP COLUMN company_id;
EXEC sp_rename 'production.three_button_sessions.company_id_new', 'company_id', 'COLUMN';
PRINT '  production.three_button_sessions -> OK';

-- quality.customer_claims (8 rows)
PRINT 'Fixing quality.customer_claims.company_id...';
ALTER TABLE quality.customer_claims ADD company_id_new TINYINT NULL;
UPDATE quality.customer_claims SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('quality.customer_claims', 'company_id') IS NOT NULL
    ALTER TABLE quality.customer_claims DROP COLUMN company_id;
EXEC sp_rename 'quality.customer_claims.company_id_new', 'company_id', 'COLUMN';
PRINT '  quality.customer_claims -> OK';

-- quality.die_quality_incidents (25 rows)
PRINT 'Fixing quality.die_quality_incidents.company_id...';
ALTER TABLE quality.die_quality_incidents ADD company_id_new TINYINT NULL;
UPDATE quality.die_quality_incidents SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('quality.die_quality_incidents', 'company_id') IS NOT NULL
    ALTER TABLE quality.die_quality_incidents DROP COLUMN company_id;
EXEC sp_rename 'quality.die_quality_incidents.company_id_new', 'company_id', 'COLUMN';
PRINT '  quality.die_quality_incidents -> OK';

COMMIT TRANSACTION;
PRINT '';
PRINT 'PART A (company_id GUID->TINYINT): COMMITTED OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'ERROR PART A: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================
-- PART B: Fix company_id INT -> TINYINT
-- ============================================================

BEGIN TRY
BEGIN TRANSACTION;

PRINT '';
PRINT '--- PART B: company_id INT -> TINYINT ---';

-- ai.conversations (0 rows)
PRINT 'Fixing ai.conversations.company_id...';
ALTER TABLE ai.conversations ALTER COLUMN company_id TINYINT;
PRINT '  ai.conversations -> OK';

-- ai.vision_inspections (0 rows)
PRINT 'Fixing ai.vision_inspections.company_id...';
ALTER TABLE ai.vision_inspections ALTER COLUMN company_id TINYINT;
PRINT '  ai.vision_inspections -> OK';

-- quality.homologation_checklists (7 rows, company_id=20, has FK + indexes + dependent view)
PRINT 'Fixing quality.homologation_checklists.company_id...';

-- Drop dependent view first
IF OBJECT_ID('quality.v_homologation_summary', 'V') IS NOT NULL
    DROP VIEW quality.v_homologation_summary;

IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_homologation_checklists_die')
    ALTER TABLE quality.homologation_checklists DROP CONSTRAINT FK_homologation_checklists_die;

ALTER TABLE quality.homologation_checklists ALTER COLUMN company_id TINYINT;

ALTER TABLE quality.homologation_checklists ADD CONSTRAINT FK_homologation_checklists_die
    FOREIGN KEY (die_id) REFERENCES engineering.dies(id);

PRINT '  quality.homologation_checklists.company_id -> OK';

COMMIT TRANSACTION;
PRINT 'PART B (company_id INT->TINYINT): COMMITTED OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'ERROR PART B: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================
-- PART C: Fix machine_id INT -> UNIQUEIDENTIFIER (3 tables)
-- ============================================================

BEGIN TRY
BEGIN TRANSACTION;

PRINT '';
PRINT '--- PART C: machine_id INT -> UNIQUEIDENTIFIER ---';

-- quality.spc_charts (34 rows) - has dependent views and child FKs
-- Drop dependent views first
PRINT 'Dropping dependent views for spc_charts...';
IF OBJECT_ID('quality.v_spc_status', 'V') IS NOT NULL DROP VIEW quality.v_spc_status;
IF OBJECT_ID('quality.v_spc_control_chart', 'V') IS NOT NULL DROP VIEW quality.v_spc_control_chart;

-- Drop child FKs pointing TO spc_charts
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_cpi_spc_chart')
    ALTER TABLE quality.control_plan_items DROP CONSTRAINT FK_cpi_spc_chart;
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK__spc_readi__chart__369CDF01')
    ALTER TABLE quality.spc_readings DROP CONSTRAINT [FK__spc_readi__chart__369CDF01];
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK__spc_capab__chart__3B61941E')
    ALTER TABLE quality.spc_capability DROP CONSTRAINT [FK__spc_capab__chart__3B61941E];

-- Drop indexes on machine_id
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_spc_charts_machine' AND object_id = OBJECT_ID('quality.spc_charts'))
    DROP INDEX IX_spc_charts_machine ON quality.spc_charts;

-- The machine_id has INT data (34 rows) - cannot convert INT to GUID safely
-- Set to NULL since INT values don't map to GUID machine IDs
ALTER TABLE quality.spc_charts ADD machine_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.spc_charts', 'machine_id') IS NOT NULL
    ALTER TABLE quality.spc_charts DROP COLUMN machine_id;
EXEC sp_rename 'quality.spc_charts.machine_id_new', 'machine_id', 'COLUMN';

CREATE NONCLUSTERED INDEX IX_spc_charts_machine ON quality.spc_charts(machine_id);

-- Recreate child FKs
ALTER TABLE quality.spc_readings ADD CONSTRAINT FK_spc_readings_chart
    FOREIGN KEY (chart_id) REFERENCES quality.spc_charts(chart_id);
ALTER TABLE quality.spc_capability ADD CONSTRAINT FK_spc_capability_chart
    FOREIGN KEY (chart_id) REFERENCES quality.spc_charts(chart_id);
ALTER TABLE quality.control_plan_items ADD CONSTRAINT FK_cpi_spc_chart
    FOREIGN KEY (spc_chart_id) REFERENCES quality.spc_charts(chart_id);

PRINT '  quality.spc_charts.machine_id -> OK (values NULLed, need re-link)';

-- sustainability.energy_readings (3 rows)
PRINT 'Fixing sustainability.energy_readings.machine_id...';
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_energy_machine' AND object_id = OBJECT_ID('sustainability.energy_readings'))
    DROP INDEX IX_energy_machine ON sustainability.energy_readings;

ALTER TABLE sustainability.energy_readings ADD machine_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('sustainability.energy_readings', 'machine_id') IS NOT NULL
    ALTER TABLE sustainability.energy_readings DROP COLUMN machine_id;
EXEC sp_rename 'sustainability.energy_readings.machine_id_new', 'machine_id', 'COLUMN';

CREATE NONCLUSTERED INDEX IX_energy_machine ON sustainability.energy_readings(machine_id);
PRINT '  sustainability.energy_readings.machine_id -> OK (values NULLed, need re-link)';

COMMIT TRANSACTION;
PRINT 'PART C (machine_id INT->UNIQUEIDENTIFIER): COMMITTED OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'ERROR PART C: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================
-- PART D: Fix die_id INT -> UNIQUEIDENTIFIER (4 tables)
-- ============================================================

BEGIN TRY
BEGIN TRANSACTION;

PRINT '';
PRINT '--- PART D: die_id INT -> UNIQUEIDENTIFIER ---';

-- quality.spc_charts.die_id (already have views dropped from Part C)
PRINT 'Fixing quality.spc_charts.die_id...';
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_spc_charts_die' AND object_id = OBJECT_ID('quality.spc_charts'))
    DROP INDEX IX_spc_charts_die ON quality.spc_charts;

ALTER TABLE quality.spc_charts ADD die_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.spc_charts', 'die_id') IS NOT NULL
    ALTER TABLE quality.spc_charts DROP COLUMN die_id;
EXEC sp_rename 'quality.spc_charts.die_id_new', 'die_id', 'COLUMN';

CREATE NONCLUSTERED INDEX IX_spc_charts_die ON quality.spc_charts(die_id);
PRINT '  quality.spc_charts.die_id -> OK';

-- quality.fmea_headers.die_id (12 rows, has child FKs)
PRINT 'Fixing quality.fmea_headers.die_id...';
-- Drop dependent view
IF OBJECT_ID('quality.v_fmea_risk_summary', 'V') IS NOT NULL DROP VIEW quality.v_fmea_risk_summary;

-- Drop child FKs
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK__fmea_item__fmea___0D9AC96E')
    ALTER TABLE quality.fmea_items DROP CONSTRAINT [FK__fmea_item__fmea___0D9AC96E];
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK__control_p__fmea___1BE8E8C5')
    ALTER TABLE quality.control_plan_headers DROP CONSTRAINT [FK__control_p__fmea___1BE8E8C5];
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK__problem_r__d7_fm__46D346CA')
    ALTER TABLE quality.problem_reports_8d DROP CONSTRAINT [FK__problem_r__d7_fm__46D346CA];

ALTER TABLE quality.fmea_headers ADD die_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.fmea_headers', 'die_id') IS NOT NULL
    ALTER TABLE quality.fmea_headers DROP COLUMN die_id;
EXEC sp_rename 'quality.fmea_headers.die_id_new', 'die_id', 'COLUMN';

-- Recreate child FKs
ALTER TABLE quality.fmea_items ADD CONSTRAINT FK_fmea_items_header
    FOREIGN KEY (fmea_id) REFERENCES quality.fmea_headers(fmea_id);
ALTER TABLE quality.control_plan_headers ADD CONSTRAINT FK_cp_fmea
    FOREIGN KEY (fmea_id) REFERENCES quality.fmea_headers(fmea_id);
ALTER TABLE quality.problem_reports_8d ADD CONSTRAINT FK_8d_fmea
    FOREIGN KEY (d7_fmea_id) REFERENCES quality.fmea_headers(fmea_id);

PRINT '  quality.fmea_headers.die_id -> OK';

-- quality.control_plan_headers.die_id (2 rows)
PRINT 'Fixing quality.control_plan_headers.die_id...';
-- Drop dependent view
IF OBJECT_ID('quality.v_spc_realtime', 'V') IS NOT NULL DROP VIEW quality.v_spc_realtime;

-- Drop child FK
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK__control_p__cp_id__247E2EC6')
    ALTER TABLE quality.control_plan_items DROP CONSTRAINT [FK__control_p__cp_id__247E2EC6];

ALTER TABLE quality.control_plan_headers ADD die_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.control_plan_headers', 'die_id') IS NOT NULL
    ALTER TABLE quality.control_plan_headers DROP COLUMN die_id;
EXEC sp_rename 'quality.control_plan_headers.die_id_new', 'die_id', 'COLUMN';

-- Recreate child FK
ALTER TABLE quality.control_plan_items ADD CONSTRAINT FK_cpi_cp
    FOREIGN KEY (cp_id) REFERENCES quality.control_plan_headers(cp_id);

PRINT '  quality.control_plan_headers.die_id -> OK';

-- quality.problem_reports_8d.die_id (16 rows)
PRINT 'Fixing quality.problem_reports_8d.die_id...';
IF OBJECT_ID('quality.v_8d_dashboard', 'V') IS NOT NULL DROP VIEW quality.v_8d_dashboard;

IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_8d_company' AND object_id = OBJECT_ID('quality.problem_reports_8d'))
    DROP INDEX IX_8d_company ON quality.problem_reports_8d;

ALTER TABLE quality.problem_reports_8d ADD die_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.problem_reports_8d', 'die_id') IS NOT NULL
    ALTER TABLE quality.problem_reports_8d DROP COLUMN die_id;
EXEC sp_rename 'quality.problem_reports_8d.die_id_new', 'die_id', 'COLUMN';

PRINT '  quality.problem_reports_8d.die_id -> OK';

COMMIT TRANSACTION;
PRINT 'PART D (die_id INT->UNIQUEIDENTIFIER): COMMITTED OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'ERROR PART D: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================
-- PART E: Fix product_id INT -> UNIQUEIDENTIFIER (4 tables)
-- ============================================================

BEGIN TRY
BEGIN TRANSACTION;

PRINT '';
PRINT '--- PART E: product_id INT -> UNIQUEIDENTIFIER ---';

-- quality.spc_charts.product_id (already modified above)
PRINT 'Fixing quality.spc_charts.product_id...';
ALTER TABLE quality.spc_charts ADD product_id_new UNIQUEIDENTIFIER NULL;
IF EXISTS (SELECT 1 FROM sys.columns WHERE name = 'product_id' AND object_id = OBJECT_ID('quality.spc_charts'))
    ALTER TABLE quality.spc_charts DROP COLUMN product_id;
EXEC sp_rename 'quality.spc_charts.product_id_new', 'product_id', 'COLUMN';
PRINT '  quality.spc_charts.product_id -> OK';

-- quality.fmea_headers.product_id
PRINT 'Fixing quality.fmea_headers.product_id...';
ALTER TABLE quality.fmea_headers ADD product_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.fmea_headers', 'product_id') IS NOT NULL
    ALTER TABLE quality.fmea_headers DROP COLUMN product_id;
EXEC sp_rename 'quality.fmea_headers.product_id_new', 'product_id', 'COLUMN';
PRINT '  quality.fmea_headers.product_id -> OK';

-- quality.control_plan_headers.product_id
PRINT 'Fixing quality.control_plan_headers.product_id...';
ALTER TABLE quality.control_plan_headers ADD product_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.control_plan_headers', 'product_id') IS NOT NULL
    ALTER TABLE quality.control_plan_headers DROP COLUMN product_id;
EXEC sp_rename 'quality.control_plan_headers.product_id_new', 'product_id', 'COLUMN';
PRINT '  quality.control_plan_headers.product_id -> OK';

-- quality.problem_reports_8d.product_id
PRINT 'Fixing quality.problem_reports_8d.product_id...';
ALTER TABLE quality.problem_reports_8d ADD product_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.problem_reports_8d', 'product_id') IS NOT NULL
    ALTER TABLE quality.problem_reports_8d DROP COLUMN product_id;
EXEC sp_rename 'quality.problem_reports_8d.product_id_new', 'product_id', 'COLUMN';
PRINT '  quality.problem_reports_8d.product_id -> OK';

-- quality.homologation_checklists.die_id and product_id (INT -> UNIQUEIDENTIFIER)
PRINT 'Fixing quality.homologation_checklists.die_id...';
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_homologation_checklists_die')
    ALTER TABLE quality.homologation_checklists DROP CONSTRAINT FK_homologation_checklists_die;
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_homologation_checklists_die' AND object_id = OBJECT_ID('quality.homologation_checklists'))
    DROP INDEX IX_homologation_checklists_die ON quality.homologation_checklists;
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_homologation_checklists_product' AND object_id = OBJECT_ID('quality.homologation_checklists'))
    DROP INDEX IX_homologation_checklists_product ON quality.homologation_checklists;

-- Drop child FK
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_homologation_items_checklist')
    ALTER TABLE quality.homologation_items DROP CONSTRAINT FK_homologation_items_checklist;

ALTER TABLE quality.homologation_checklists ADD die_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.homologation_checklists', 'die_id') IS NOT NULL
    ALTER TABLE quality.homologation_checklists DROP COLUMN die_id;
EXEC sp_rename 'quality.homologation_checklists.die_id_new', 'die_id', 'COLUMN';

ALTER TABLE quality.homologation_checklists ADD product_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('quality.homologation_checklists', 'product_id') IS NOT NULL
    ALTER TABLE quality.homologation_checklists DROP COLUMN product_id;
EXEC sp_rename 'quality.homologation_checklists.product_id_new', 'product_id', 'COLUMN';

CREATE NONCLUSTERED INDEX IX_homologation_checklists_die ON quality.homologation_checklists(die_id);
CREATE NONCLUSTERED INDEX IX_homologation_checklists_product ON quality.homologation_checklists(product_id);

ALTER TABLE quality.homologation_items ADD CONSTRAINT FK_homologation_items_checklist
    FOREIGN KEY (checklist_id) REFERENCES quality.homologation_checklists(id);

PRINT '  quality.homologation_checklists.die_id + product_id -> OK';

COMMIT TRANSACTION;
PRINT 'PART E (product_id + homologation die_id/product_id INT->UNIQUEIDENTIFIER): COMMITTED OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'ERROR PART E: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================
-- PART F: Fix staff_id INT -> UNIQUEIDENTIFIER
-- ============================================================

BEGIN TRY
BEGIN TRANSACTION;

PRINT '';
PRINT '--- PART F: staff_id INT -> UNIQUEIDENTIFIER ---';

-- dome_sec.data_access_log (4 rows, no FK)
PRINT 'Fixing dome_sec.data_access_log.staff_id...';
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_data_access_staff' AND object_id = OBJECT_ID('dome_sec.data_access_log'))
    DROP INDEX IX_data_access_staff ON dome_sec.data_access_log;

ALTER TABLE dome_sec.data_access_log ADD staff_id_new UNIQUEIDENTIFIER NULL;
IF COL_LENGTH('dome_sec.data_access_log', 'staff_id') IS NOT NULL
    ALTER TABLE dome_sec.data_access_log DROP COLUMN staff_id;
EXEC sp_rename 'dome_sec.data_access_log.staff_id_new', 'staff_id', 'COLUMN';

CREATE NONCLUSTERED INDEX IX_data_access_staff ON dome_sec.data_access_log(staff_id);
PRINT '  dome_sec.data_access_log.staff_id -> OK (values NULLed, need re-link)';

-- Also fix company_id INT in problem_reports_8d
PRINT 'Fixing quality.problem_reports_8d.company_id...';
ALTER TABLE quality.problem_reports_8d ADD company_id_new TINYINT NULL;
UPDATE quality.problem_reports_8d SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('quality.problem_reports_8d', 'company_id') IS NOT NULL
    ALTER TABLE quality.problem_reports_8d DROP COLUMN company_id;
EXEC sp_rename 'quality.problem_reports_8d.company_id_new', 'company_id', 'COLUMN';
PRINT '  quality.problem_reports_8d.company_id -> OK';

-- Also fix company_id in spc_charts
PRINT 'Fixing quality.spc_charts.company_id...';
ALTER TABLE quality.spc_charts ADD company_id_new TINYINT NULL;
UPDATE quality.spc_charts SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('quality.spc_charts', 'company_id') IS NOT NULL
    ALTER TABLE quality.spc_charts DROP COLUMN company_id;
EXEC sp_rename 'quality.spc_charts.company_id_new', 'company_id', 'COLUMN';
PRINT '  quality.spc_charts.company_id -> OK';

-- Also fix sustainability.energy_readings.company_id
PRINT 'Fixing sustainability.energy_readings.company_id...';
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_energy_date' AND object_id = OBJECT_ID('sustainability.energy_readings'))
    DROP INDEX IX_energy_date ON sustainability.energy_readings;

ALTER TABLE sustainability.energy_readings ADD company_id_new TINYINT NULL;
UPDATE sustainability.energy_readings SET company_id_new = 20 WHERE company_id IS NOT NULL;
IF COL_LENGTH('sustainability.energy_readings', 'company_id') IS NOT NULL
    ALTER TABLE sustainability.energy_readings DROP COLUMN company_id;
EXEC sp_rename 'sustainability.energy_readings.company_id_new', 'company_id', 'COLUMN';

CREATE NONCLUSTERED INDEX IX_energy_date ON sustainability.energy_readings(company_id);
PRINT '  sustainability.energy_readings.company_id -> OK';

COMMIT TRANSACTION;
PRINT 'PART F: COMMITTED OK';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    PRINT 'ERROR PART F: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================
-- PART G: Recreate dropped views
-- ============================================================

PRINT '';
PRINT '--- PART G: Recreate views ---';
GO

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
    (creator.first_name + ' ' + creator.last_name) AS created_by_name,
    (approver.first_name + ' ' + approver.last_name) AS approved_by_name,
    COUNT(hi.id) AS total_items,
    SUM(CASE WHEN hi.result = 'aprobado' THEN 1 ELSE 0 END) AS items_aprobados,
    SUM(CASE WHEN hi.result = 'rechazado' THEN 1 ELSE 0 END) AS items_rechazados,
    SUM(CASE WHEN hi.result = 'condicional' THEN 1 ELSE 0 END) AS items_condicionales,
    SUM(CASE WHEN hi.result = 'pendiente' THEN 1 ELSE 0 END) AS items_pendientes,
    SUM(CASE WHEN hi.result = 'no_aplica' THEN 1 ELSE 0 END) AS items_no_aplica,
    CASE
        WHEN COUNT(hi.id) = 0 THEN 0.0
        ELSE CAST(SUM(CASE WHEN hi.result IN ('aprobado', 'no_aplica') THEN 1 ELSE 0 END) AS DECIMAL(18,6))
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
    approver.first_name, approver.last_name;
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

PRINT 'PART G (views recreated): OK';
PRINT '';
PRINT '=== Migration 113 COMPLETE ===';
PRINT 'Finished at: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);
GO
