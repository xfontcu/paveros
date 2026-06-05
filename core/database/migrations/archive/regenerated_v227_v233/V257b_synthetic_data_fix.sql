SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '=== V257b: Fix datos sintéticos ===';
GO

-- BLOQUE 3a: LED devices (50 balizas, 1 por máquina activa)
PRINT 'LED devices...';
INSERT INTO visual_management.led_devices
    (device_code, device_type, machine_id, department_id, company_id,
     location_label, mqtt_topic, is_active, created_at)
SELECT TOP 50
    CONCAT(N'LED-', LEFT(m.asset_code, 30), N'-BCN'),
    'beacon_triple_check',
    m.id, m.department_id, m.company_id,
    LEFT(CONCAT(N'Beacon en ', m.name), 200),
    LEFT(CONCAT(N'led/', LEFT(m.asset_code, 30), N'/beacon'), 200),
    1, SYSUTCDATETIME()
FROM master.machines m
WHERE m.is_active = 1;
PRINT '  LED devices: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

-- BLOQUE 3b: 10 Andon events
PRINT 'Andon events...';
DECLARE @op1 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id);
DECLARE @op2 UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id DESC);

;WITH muestras AS (
    SELECT TOP 10 ROW_NUMBER() OVER (ORDER BY m.id) AS n,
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
    CONCAT(N'Andon test sintetico #', n),
    CASE n % 3 WHEN 0 THEN 'open' WHEN 1 THEN 'acknowledged' ELSE 'resolved' END,
    DATEADD(MINUTE, -CAST(n AS INT)*10, SYSUTCDATETIME()),
    CASE WHEN n % 3 IN (1,2) THEN @op2 ELSE NULL END,
    CASE WHEN n % 3 IN (1,2) THEN DATEADD(MINUTE, -CAST(n AS INT)*10+5, SYSUTCDATETIME()) ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN @op2 ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN DATEADD(MINUTE, -CAST(n AS INT)*10+15, SYSUTCDATETIME()) ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN N'Resuelto OK' ELSE NULL END
FROM muestras;
PRINT '  Andon events: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

-- BLOQUE 6a: 10 Edge AI parada events (sin CASE en parámetro EXEC)
PRINT 'Edge AI events...';
DECLARE @i INT = 1;
WHILE @i <= 10
BEGIN
    DECLARE @machine UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE is_active=1 ORDER BY NEWID());
    DECLARE @atype NVARCHAR(40) = (SELECT CASE @i % 4 WHEN 0 THEN N'vibration' WHEN 1 THEN N'acoustic' WHEN 2 THEN N'temperature' ELSE N'spindle_load' END);
    DECLARE @decision NVARCHAR(20) = (SELECT CASE @i % 3 WHEN 0 THEN N'parada_inmediata' WHEN 1 THEN N'warning' ELSE N'reduce_speed' END);
    DECLARE @score DECIMAL(7,4) = 0.6 + (@i * 0.03);
    DECLARE @latency DECIMAL(8,2) = 25 + (@i * 2);
    DECLARE @payload NVARCHAR(500) = CONCAT(N'{"rpm":', CAST(2000+@i*100 AS NVARCHAR(10)), N',"temp_c":', CAST(60+@i AS NVARCHAR(5)), N'}');

    EXEC edge_ai.sp_ingest_parada_event
        @machine_id = @machine,
        @plc_node_id = N'opcua://plc-1:4840/Spindle',
        @anomaly_type = @atype,
        @anomaly_score = @score,
        @decision = @decision,
        @latency_ms = @latency,
        @payload = @payload;
    SET @i = @i + 1;
END
PRINT '  Edge AI events: 10';
GO

-- BLOQUE 6b: 17 IoT filtered events adicionales (ya hay 3)
PRINT 'IoT filtered events adicionales...';
DECLARE @company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY name);
DECLARE @dept_prod UNIQUEIDENTIFIER = (SELECT id FROM master.departments WHERE company_id=@company AND department_code='PROD');
DECLARE @j INT = 1;
WHILE @j <= 17
BEGIN
    DECLARE @m UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE is_active=1 ORDER BY NEWID());
    DECLARE @etype NVARCHAR(40) = (SELECT CASE @j % 3 WHEN 0 THEN N'vibration' WHEN 1 THEN N'temperature' ELSE N'pressure' END);
    DECLARE @sev NVARCHAR(20) = (SELECT CASE @j % 4 WHEN 0 THEN N'critical' WHEN 1 THEN N'alert' WHEN 2 THEN N'warning' ELSE N'info' END);
    DECLARE @pay NVARCHAR(500) = CONCAT(N'{"value":', CAST(@j AS NVARCHAR(5)), N',"unit":"x"}');

    EXEC telemetry.sp_filter_iot_event
        @department_id = @dept_prod,
        @machine_id = @m,
        @event_type = @etype,
        @event_severity = @sev,
        @payload_json = @pay;
    SET @j = @j + 1;
END
PRINT '  IoT filtered: 17 adicionales';
GO

-- BLOQUE 7: 10 AI suggestions
PRINT 'AI suggestions...';
DECLARE @company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY name);
DECLARE @i INT = 1;
WHILE @i <= 10
BEGIN
    DECLARE @stype NVARCHAR(40) = (SELECT CASE @i % 5
        WHEN 0 THEN N'purchase_order' WHEN 1 THEN N'sales_quote'
        WHEN 2 THEN N'production_plan' WHEN 3 THEN N'maintenance_priority'
        ELSE N'inventory_reorder' END);
    DECLARE @conf DECIMAL(5,2) = 70 + (@i * 2);
    DECLARE @prop NVARCHAR(MAX) = CONCAT(N'{"action":"propuesta_', CAST(@i AS NVARCHAR(5)), N'","items":', CAST(@i AS NVARCHAR(5)), N'}');
    DECLARE @rationale NVARCHAR(MAX) = CONCAT(N'Sugerencia IA basada en patron historico #', CAST(@i AS NVARCHAR(5)));

    EXEC ai.sp_create_suggestion
        @suggestion_type = @stype,
        @target_entity_type = N'auto',
        @ai_model = N'PaverBD-Llama-3-8B-v1',
        @ai_confidence_pct = @conf,
        @proposal_json = @prop,
        @rationale = @rationale,
        @company_id = @company,
        @ttl_hours = 48;
    SET @i = @i + 1;
END
PRINT '  AI suggestions: 10';
GO

-- BLOQUE 8: 30 sesiones OMS con checkout_reason_id desde el INSERT
PRINT 'Sesiones OMS sinteticas con checkout_reason...';

DECLARE @reason_normal UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM production.checkout_reason_codes WHERE code = 'NORMAL_END');

DECLARE @i INT = 1;
WHILE @i <= 30
BEGIN
    DECLARE @op_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active=1 ORDER BY NEWID());
    DECLARE @machine_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE is_active=1 ORDER BY NEWID());
    DECLARE @lot_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM materials.material_lots WHERE status = 'approved' ORDER BY NEWID());
    DECLARE @wi_id UNIQUEIDENTIFIER, @wi_ver_id UNIQUEIDENTIFIER, @wi_ver_num INT;
    SELECT TOP 1
        @wi_id = ewi.id,
        @wi_ver_id = (SELECT TOP 1 id FROM engineering.work_instruction_versions WHERE instruction_id = ewi.id AND is_current=1),
        @wi_ver_num = 2
    FROM engineering.work_instructions ewi WHERE status='published' ORDER BY NEWID();

    DECLARE @comp_id UNIQUEIDENTIFIER = (SELECT company_id FROM master.machines WHERE id = @machine_id);

    INSERT INTO production.operator_machine_sessions
        (operator_id, machine_id, role, started_at, operator_checkin_at,
         ended_at, operator_checkout_at, checkout_reason_id,
         cost_allocation_pct, is_active, created_at, company_id,
         work_instruction_id, work_instruction_version_id, work_instruction_version_number,
         cnc_program_name, cnc_program_version,
         material_lot_id, parts_produced_count, parts_scrap_count,
         is_training_session, primary_time_category,
         machine_start_at, machine_end_at, signal_authoritative)
    VALUES
        (@op_id, @machine_id, 'primary',
         DATEADD(HOUR, -@i*8, SYSUTCDATETIME()),
         DATEADD(HOUR, -@i*8, SYSUTCDATETIME()),
         DATEADD(HOUR, -(@i*8)+7, SYSUTCDATETIME()),
         DATEADD(HOUR, -(@i*8)+7, SYSUTCDATETIME()),
         @reason_normal,
         100, 1, SYSUTCDATETIME(), @comp_id,
         @wi_id, @wi_ver_id, @wi_ver_num,
         CONCAT(N'CNC-MILL-', RIGHT(N'00' + CAST(@i AS NVARCHAR(5)), 3), N'.NC'),
         N'1.0',
         @lot_id, 50 + (@i * 3), @i % 5,
         CASE WHEN @i % 10 = 0 THEN 1 ELSE 0 END,
         CASE @i % 4 WHEN 0 THEN 'production' WHEN 1 THEN 'setup' WHEN 2 THEN 'maintenance' ELSE 'production' END,
         DATEADD(MINUTE, 5, DATEADD(HOUR, -@i*8, SYSUTCDATETIME())),
         DATEADD(HOUR, -(@i*8)+6, SYSUTCDATETIME()),
         1);
    SET @i = @i + 1;
END
PRINT '  Sesiones OMS: 30 con NORMAL_END';
GO

-- BLOQUE 9: heartbeats sinteticos (50 por sesion activa, ahora hay sesiones cerradas, generamos para 5 al azar)
PRINT 'Heartbeats sinteticos...';
DECLARE @sessions TABLE (id UNIQUEIDENTIFIER);
INSERT INTO @sessions
SELECT TOP 5 id FROM production.operator_machine_sessions
WHERE cnc_program_name LIKE 'CNC-MILL-%'
ORDER BY started_at DESC;

INSERT INTO production.session_heartbeats (session_id, heartbeat_at, source, signal_quality)
SELECT s.id, DATEADD(SECOND, -hb.n*15, SYSUTCDATETIME()), 'plc', 'good'
FROM @sessions s
CROSS JOIN (SELECT TOP 50 ROW_NUMBER() OVER (ORDER BY object_id) AS n FROM sys.all_objects) hb;
PRINT '  Heartbeats: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

PRINT '============================================================================';
PRINT 'V257b COMPLETADA';
PRINT '============================================================================';
GO
