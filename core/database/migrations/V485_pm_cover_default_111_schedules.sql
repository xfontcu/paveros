-- =============================================================================
-- V485 — INV-PM-COVER 111 maintenance_schedules default
-- =============================================================================
-- Director 2026-05-26: 111 máquinas activas sin schedule de mantenimiento.
-- IATF 8.5.1 exige plan PM. V485 genera schedule default (180 días, preventivo,
-- prioridad 2, 60 min estimados) por máquina sin cobertura. Ingeniería puede
-- refinar parámetros luego sin perder identidad de schedule.

USE PaverBD;
GO

SET NOCOUNT ON; SET XACT_ABORT ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
GO

PRINT '════ V485 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

DECLARE @pre_violations INT, @inserted INT, @post_violations INT;

BEGIN TRANSACTION V485_pm_cover;

-- Pre-flight
SELECT @pre_violations = COUNT(*)
FROM master.machines m
WHERE m.is_active=1
  AND NOT EXISTS (SELECT 1 FROM maintenance.maintenance_schedules ms WHERE ms.target_machine_id=m.id AND ms.is_active=1);
PRINT '  [V485 PRE] Máquinas sin schedule: ' + CAST(@pre_violations AS varchar);

-- INSERT default schedules
INSERT INTO maintenance.maintenance_schedules
    (id, schedule_code, description, maintenance_section, target_type, target_machine_id,
     frequency_type, frequency_value, warning_threshold_pct, estimated_minutes, priority, task_type,
     requires_parts, is_active, company_id, created_at)
SELECT
    NEWID(),
    'SCHED-AUTO-' + LEFT(ISNULL(m.asset_code, REPLACE(CAST(m.id AS varchar(40)),'-','')),18),
    N'Mantenimiento preventivo default (generado V485) — refinar parámetros Ingeniería',
    N'general',
    'machine',
    m.id,
    'dias',
    180,             -- 6 meses
    80.00,           -- warning threshold
    60,              -- minutos
    2,               -- priority normal
    'preventivo',
    0,               -- requires_parts NO por defecto
    1,               -- is_active
    m.company_id,
    SYSUTCDATETIME()
FROM master.machines m
WHERE m.is_active=1
  AND NOT EXISTS (SELECT 1 FROM maintenance.maintenance_schedules ms WHERE ms.target_machine_id=m.id AND ms.is_active=1);

SET @inserted = @@ROWCOUNT;
PRINT '  [V485] Schedules insertados: ' + CAST(@inserted AS varchar);

-- Post-flight
SELECT @post_violations = COUNT(*)
FROM master.machines m
WHERE m.is_active=1
  AND NOT EXISTS (SELECT 1 FROM maintenance.maintenance_schedules ms WHERE ms.target_machine_id=m.id AND ms.is_active=1);
PRINT '  [V485 POST] Máquinas sin schedule: ' + CAST(@post_violations AS varchar);

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('485', 'V485_pm_cover_default_111_schedules.sql', '9B873D96A7BC1996F7FF16D4D1EDA90F8B905FE77A2214710C9B25F3C1C71A06', SYSUTCDATETIME(), SUSER_SNAME(), 1);

COMMIT TRANSACTION V485_pm_cover;
PRINT '════ V485 COMMIT ════';
GO
