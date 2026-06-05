SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
GO

-- LED devices (50 balizas, 1 por máquina)
INSERT INTO visual_management.led_devices
    (device_code, device_type, machine_id, department_id, company_id,
     location_label, mqtt_topic, is_active, created_at)
SELECT TOP 50
    CONCAT(N'LED-', LEFT(m.asset_code, 28), N'-BCN'),
    'beacon_triple_check',
    m.id, m.department_id, m.company_id,
    LEFT(CONCAT(N'Beacon en ', m.name), 200),
    LEFT(CONCAT(N'led/', LEFT(m.asset_code, 28), N'/beacon'), 200),
    1, SYSUTCDATETIME()
FROM master.machines m
WHERE m.is_active = 1
  AND NOT EXISTS (SELECT 1 FROM visual_management.led_devices ld WHERE ld.machine_id = m.id);
PRINT 'LED devices: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

-- 9 Andon events más
DECLARE @op1 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id);
DECLARE @op2 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id DESC);

;WITH muestras AS (
    SELECT TOP 9 ROW_NUMBER() OVER (ORDER BY m.id) AS n,
           m.id AS machine_id, m.department_id, m.company_id
    FROM master.machines m
    WHERE m.is_active = 1
)
INSERT INTO visual_management.andon_events
    (machine_id, department_id, company_id, triggered_by,
     event_category, urgency, message, status, triggered_at,
     acknowledged_by, acknowledged_at, resolved_by, resolved_at, resolution_notes)
SELECT
    machine_id, department_id, company_id, @op1,
    CASE n % 6
        WHEN 0 THEN 'machine_breakdown' WHEN 1 THEN 'quality_issue'
        WHEN 2 THEN 'material_shortage' WHEN 3 THEN 'tooling_issue'
        WHEN 4 THEN 'safety_concern' ELSE 'help_required' END,
    CASE n % 5 WHEN 0 THEN 'critical' WHEN 1 THEN 'high' WHEN 2 THEN 'medium' WHEN 3 THEN 'low' ELSE 'info' END,
    CONCAT(N'Andon test #', CAST(n AS NVARCHAR(5))),
    CASE n % 3 WHEN 0 THEN 'open' WHEN 1 THEN 'acknowledged' ELSE 'resolved' END,
    DATEADD(MINUTE, -CAST(n AS INT)*10, SYSUTCDATETIME()),
    CASE WHEN n % 3 IN (1,2) THEN @op2 ELSE NULL END,
    CASE WHEN n % 3 IN (1,2) THEN DATEADD(MINUTE, -CAST(n AS INT)*10+5, SYSUTCDATETIME()) ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN @op2 ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN DATEADD(MINUTE, -CAST(n AS INT)*10+15, SYSUTCDATETIME()) ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN N'Resuelto OK' ELSE NULL END
FROM muestras;
PRINT 'Andon events: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

-- Heartbeats: ahora que action es VARCHAR(60), no debería fallar
DECLARE @sessions TABLE (id UNIQUEIDENTIFIER);
INSERT INTO @sessions
SELECT TOP 5 id FROM production.operator_machine_sessions
WHERE cnc_program_name LIKE 'CNC-MILL-%'
ORDER BY started_at DESC;

INSERT INTO production.session_heartbeats (session_id, heartbeat_at, source, signal_quality)
SELECT s.id, DATEADD(SECOND, -hb.n*15, SYSUTCDATETIME()), 'plc', 'good'
FROM @sessions s
CROSS JOIN (SELECT TOP 50 ROW_NUMBER() OVER (ORDER BY object_id) AS n FROM sys.all_objects) hb;
PRINT 'Heartbeats: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO
