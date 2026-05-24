-- MIGRATION 218: Maintenance Schedule View Fix
-- PROMPT 8: Mantenimiento Preventivo - consolidate schedule views
-- Created: 2026-04-19

USE PaverBD;

-- Step 1: Create consolidated schedule view if not exists
IF NOT EXISTS (
    SELECT * FROM sys.views
    WHERE object_id = OBJECT_ID('maintenance.v_maintenance_schedule_consolidated')
)
BEGIN
    EXEC sp_executesql N'
    CREATE VIEW maintenance.v_maintenance_schedule_consolidated AS
    SELECT
      ms.id,
      ms.machine_id,
      m.name as machine_name,
      ms.schedule_type,
      ms.interval_days,
      ms.last_execution_date,
      ms.next_due_date,
      CAST(DATEDIFF(DAY, CAST(GETUTCDATE() AS DATE), CAST(ms.next_due_date AS DATE)) AS INT) as days_until_due,
      CASE
        WHEN GETUTCDATE() > ms.next_due_date THEN 1
        ELSE 0
      END as is_overdue,
      ms.is_active,
      ms.company_id
    FROM maintenance.maintenance_schedules ms
    LEFT JOIN engineering.machines m ON ms.machine_id = m.id
    WHERE ms.is_active = 1
    ';

    PRINT 'Consolidated schedule view created';
END

-- Step 2: Create critical alert view
IF NOT EXISTS (
    SELECT * FROM sys.views
    WHERE object_id = OBJECT_ID('maintenance.v_schedule_alerts_due')
)
BEGIN
    EXEC sp_executesql N'
    CREATE VIEW maintenance.v_schedule_alerts_due AS
    SELECT
      id,
      machine_id,
      machine_name,
      schedule_type,
      days_until_due,
      is_overdue,
      company_id
    FROM maintenance.v_maintenance_schedule_consolidated
    WHERE days_until_due <= 3 OR is_overdue = 1
    ';

    PRINT 'Alerts view created';
END

PRINT 'MIGRATION 218 COMPLETED: Schedule views consolidated';
