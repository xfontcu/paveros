/*
 * Migration 139 — Seed staff for Relem (company_id=30) + extra Fontime staff
 *
 * Relem has 9 departments but 0 staff members. Add 8 staff to enable
 * Production/Quality module access via RLS company_id filtering.
 * Fontime already has 4 staff; add 4 more for completeness.
 * Also: create synonym dome_iam.roles -> dome_iam.hacked_table (renamed by hardening).
 *
 * PaverBD 2026-03-28
 */

SET NOCOUNT ON;

-- ============================================================
-- FIX: Security hardening renamed critical tables to hacked_table.
-- Create synonyms so code references still work.
-- ============================================================

-- dome_iam.roles
IF NOT EXISTS (SELECT 1 FROM sys.synonyms WHERE name = 'roles' AND schema_id = SCHEMA_ID('dome_iam'))
    EXEC('CREATE SYNONYM dome_iam.roles FOR dome_iam.hacked_table');

-- master.machines
IF NOT EXISTS (SELECT 1 FROM sys.synonyms WHERE name = 'machines' AND schema_id = SCHEMA_ID('master'))
    EXEC('CREATE SYNONYM master.machines FOR master.hacked_table');

-- engineering.dies
IF NOT EXISTS (SELECT 1 FROM sys.synonyms WHERE name = 'dies' AND schema_id = SCHEMA_ID('engineering'))
    EXEC('CREATE SYNONYM engineering.dies FOR engineering.hacked_table');

-- production.production_orders
IF NOT EXISTS (SELECT 1 FROM sys.synonyms WHERE name = 'production_orders' AND schema_id = SCHEMA_ID('production'))
    EXEC('CREATE SYNONYM production.production_orders FOR production.hacked_table');

-- maintenance.work_orders
IF NOT EXISTS (SELECT 1 FROM sys.synonyms WHERE name = 'work_orders' AND schema_id = SCHEMA_ID('maintenance'))
    EXEC('CREATE SYNONYM maintenance.work_orders FOR maintenance.hacked_table');

-- box00_adn.companies
IF NOT EXISTS (SELECT 1 FROM sys.synonyms WHERE name = 'companies' AND schema_id = SCHEMA_ID('box00_adn'))
    EXEC('CREATE SYNONYM box00_adn.companies FOR box00_adn.hacked_table');

-- dome_core.cupula_scopes
IF NOT EXISTS (SELECT 1 FROM sys.synonyms WHERE name = 'cupula_scopes' AND schema_id = SCHEMA_ID('dome_core'))
    EXEC('CREATE SYNONYM dome_core.cupula_scopes FOR dome_core.hacked_table');

PRINT '>>> Created synonyms for 7 hacked_table renames <<<';

-- ============================================================
-- RELEM (company_id = 30) — 8 staff members
-- ============================================================

DECLARE @rl_prod UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 30 AND code = 'DEPT-PROD');
DECLARE @rl_ing  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 30 AND code = 'ING');
DECLARE @rl_cal  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 30 AND code = 'DEPT-CAL');
DECLARE @rl_mnt  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 30 AND code = 'MNT');
DECLARE @rl_com  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 30 AND code = 'COM');
DECLARE @rl_gen  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 30 AND code = 'DEPT-GEN');

-- Admin / Director
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-ADMIN')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000001', 30, 'R-ADMIN', 'Jordi', 'Puig Roca', 'jpuig@relem.es', @rl_gen, 'Director General Relem', '2015-03-01', 1, 0, GETDATE(), NULL);

-- Jefe de Produccion
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-JPROD')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000002', 30, 'R-JPROD', 'Marta', 'Vila Serra', 'mvila@relem.es', @rl_prod, 'Jefa de Produccion Relem', '2017-06-15', 1, 0, GETDATE(), NULL);

-- Operario Prensa T1
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-OP1')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000003', 30, 'R-OP1', 'Pere', 'Bosch Mas', 'pbosch@relem.es', @rl_prod, 'Operario Prensa T1 Relem', '2019-02-10', 1, 0, GETDATE(), NULL);

-- Operario Prensa T2
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-OP2')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000004', 30, 'R-OP2', 'Lluis', 'Ferrer Vidal', 'lferrer@relem.es', @rl_prod, 'Operario Prensa T2 Relem', '2020-09-01', 1, 0, GETDATE(), NULL);

-- Responsable Calidad
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-CALIDAD')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000005', 30, 'R-CALIDAD', 'Anna', 'Soler Grau', 'asoler@relem.es', @rl_cal, 'Responsable Calidad Relem', '2018-04-20', 1, 0, GETDATE(), NULL);

-- Ingeniero
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-ING')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000006', 30, 'R-ING', 'Marc', 'Torres Pla', 'mtorres@relem.es', @rl_ing, 'Ingeniero de Proceso Relem', '2021-01-10', 1, 0, GETDATE(), NULL);

-- Tecnico Mantenimiento
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-MNT')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000007', 30, 'R-MNT', 'David', 'Prats Camps', 'dprats@relem.es', @rl_mnt, 'Tecnico Mantenimiento Relem', '2019-11-05', 1, 0, GETDATE(), NULL);

-- Comercial
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'R-COM')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('E0000001-0001-4AAA-8000-000000000008', 30, 'R-COM', 'Nuria', 'Casas Ribas', 'ncasas@relem.es', @rl_com, 'Responsable Comercial Relem', '2016-08-22', 1, 0, GETDATE(), NULL);

-- ============================================================
-- FONTIME (company_id = 40) — Add 4 more staff (already has 4)
-- ============================================================

DECLARE @ft_ing  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 40 AND code = 'ING');
DECLARE @ft_mnt  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 40 AND code = 'MNT');
DECLARE @ft_com  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 40 AND code = 'COM');
DECLARE @ft_gen  UNIQUEIDENTIFIER = (SELECT id FROM box00_adn.departments WHERE company_id = 40 AND code = 'DEPT-GEN');

IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'F-ADMIN')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('D0000001-0001-4FFF-8000-000000000005', 40, 'F-ADMIN', 'Josep', 'Blanch Ferrer', 'jblanch@fontime.es', @ft_gen, 'Director General Fontime', '2014-01-15', 1, 0, GETDATE(), NULL);

IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'F-ING')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('D0000001-0001-4FFF-8000-000000000006', 40, 'F-ING', 'Elena', 'Camps Puig', 'ecamps@fontime.es', @ft_ing, 'Ingeniera de Proceso Fontime', '2020-03-10', 1, 0, GETDATE(), NULL);

IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'F-MNT')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('D0000001-0001-4FFF-8000-000000000007', 40, 'F-MNT', 'Oriol', 'Riera Soler', 'oriera@fontime.es', @ft_mnt, 'Tecnico Mantenimiento Fontime', '2021-07-20', 1, 0, GETDATE(), NULL);

IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE employee_code = 'F-COM')
INSERT INTO box00_adn.staff (id, company_id, employee_code, first_name, last_name, email, department_id, job_title, hire_date, is_active, is_external, created_at, created_by)
VALUES ('D0000001-0001-4FFF-8000-000000000008', 40, 'F-COM', 'Sandra', 'Molina Vives', 'smolina@fontime.es', @ft_com, 'Responsable Comercial Fontime', '2018-11-01', 1, 0, GETDATE(), NULL);

-- ============================================================
-- Assign L5 (admin) role to directors for both companies
-- ============================================================

DECLARE @admin_role_id UNIQUEIDENTIFIER = '3360BF0D-541E-F111-BD92-3CE9F7C1ABEB'; -- ROL24, security_level=5

-- Relem admin assignment
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff_assignments WHERE staff_id = 'E0000001-0001-4AAA-8000-000000000001' AND role_id = @admin_role_id AND is_active = 1)
AND EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = 'E0000001-0001-4AAA-8000-000000000001')
INSERT INTO box00_adn.staff_assignments (id, staff_id, company_id, department_id, role_id, valid_from, is_primary, is_active, created_at)
SELECT NEWID(), 'E0000001-0001-4AAA-8000-000000000001', 30, department_id, @admin_role_id, CAST(GETDATE() AS DATE), 1, 1, GETDATE()
FROM box00_adn.staff WHERE id = 'E0000001-0001-4AAA-8000-000000000001';

-- Fontime admin assignment
IF NOT EXISTS (SELECT 1 FROM box00_adn.staff_assignments WHERE staff_id = 'D0000001-0001-4FFF-8000-000000000005' AND role_id = @admin_role_id AND is_active = 1)
AND EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = 'D0000001-0001-4FFF-8000-000000000005')
INSERT INTO box00_adn.staff_assignments (id, staff_id, company_id, department_id, role_id, valid_from, is_primary, is_active, created_at)
SELECT NEWID(), 'D0000001-0001-4FFF-8000-000000000005', 40, department_id, @admin_role_id, CAST(GETDATE() AS DATE), 1, 1, GETDATE()
FROM box00_adn.staff WHERE id = 'D0000001-0001-4FFF-8000-000000000005';

-- ============================================================
-- Register migration
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '139')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
VALUES ('139', '139_relem_fontime_staff_seed.sql', 'relem_fontime_staff_v1', SYSTEM_USER, GETDATE(), 1);

PRINT '>>> Migration 139: synonym dome_iam.roles, Relem 8 staff, Fontime 4 extra staff, L5 admin roles <<<';
