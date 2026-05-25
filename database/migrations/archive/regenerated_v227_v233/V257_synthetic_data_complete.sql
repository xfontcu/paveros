-- ============================================================================
-- MIGRATION V257: Datos sinteticos completos para tests teoricos exhaustivos
-- Date: 2026-05-10
-- Purpose: Poblar STAGING con un escenario realista que permita ejecutar
--          TODOS los flujos teoricos sin necesidad de hardware ni datos reales:
--          Triple Check, ILUO, Andon, Notary, Zombie, Heartbeat, Edge AI,
--          Nexus 3 niveles, IA HITL, Vision, GDPR, RFC 3161.
--
-- Solo se ejecuta en STAGING. Productiva queda limpia.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V257: Datos sinteticos completos (STAGING)';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: 30 MATERIAL LOTS APROBADOS + 5 EN OTROS ESTADOS
-- ============================================================================
PRINT 'Bloque 1: Material lots...';

DECLARE @company_id UNIQUEIDENTIFIER, @supplier_id UNIQUEIDENTIFIER, @approver_id UNIQUEIDENTIFIER;
SELECT TOP 1 @company_id = id FROM box00_adn.companies WHERE is_active = 1 ORDER BY name;
SELECT TOP 1 @supplier_id = id FROM master.suppliers WHERE is_active = 1;
SELECT TOP 1 @approver_id = id FROM box00_adn.staff WHERE is_active = 1;

-- 30 lotes aprobados (HRC entre 55-62, espectrometria OK)
DECLARE @i INT = 1;
WHILE @i <= 30
BEGIN
    INSERT INTO materials.material_lots
        (lot_code, internal_lot_code, material_type, material_grade, supplier_id,
         company_id, reception_date, hardness_hrc, chemical_composition_json,
         spectrometry_test_date, spectrometry_passed, dimensions_specification,
         weight_kg, quantity_received, quantity_remaining, status, approved_at,
         approved_by, is_active, created_at, updated_at)
    VALUES
        (CONCAT(N'SYN-LOT-', RIGHT(N'00000' + CAST(@i AS NVARCHAR(5)), 5)),
         CONCAT(N'INT-2026-', RIGHT(N'0000' + CAST(@i AS NVARCHAR(5)), 4)),
         'steel_tool',
         CASE @i % 4 WHEN 0 THEN '1.2379' WHEN 1 THEN '1.2363' WHEN 2 THEN 'AISI D2' ELSE 'AISI A2' END,
         @supplier_id, @company_id, DATEADD(DAY, -@i, SYSUTCDATETIME()),
         55 + (@i % 8),
         CONCAT(N'{"C":', CAST(1.5 + @i*0.01 AS NVARCHAR(10)),
                N',"Cr":', CAST(11.5 + @i*0.05 AS NVARCHAR(10)),
                N',"Mo":0.8,"V":0.95}'),
         DATEADD(DAY, -@i, SYSUTCDATETIME()), 1,
         CONCAT(N'120x80x', CAST(40 + @i AS NVARCHAR(5)), N'mm'),
         32.5 + @i, 100, 100 - (@i % 30), 'approved',
         DATEADD(DAY, -@i, SYSUTCDATETIME()), @approver_id, 1,
         SYSUTCDATETIME(), SYSUTCDATETIME());
    SET @i = @i + 1;
END

-- 3 lotes pending_inspection (sin HRC)
INSERT INTO materials.material_lots
    (lot_code, internal_lot_code, material_type, material_grade, supplier_id,
     company_id, reception_date, quantity_received, quantity_remaining, status,
     is_active, created_at, updated_at)
VALUES
    (N'SYN-PEND-001', N'INT-2026-PEND01', 'steel_tool', '1.2379', @supplier_id, @company_id,
     SYSUTCDATETIME(), 50, 50, 'pending_inspection', 1, SYSUTCDATETIME(), SYSUTCDATETIME()),
    (N'SYN-PEND-002', N'INT-2026-PEND02', 'aluminum', 'AlSi9', @supplier_id, @company_id,
     SYSUTCDATETIME(), 30, 30, 'pending_inspection', 1, SYSUTCDATETIME(), SYSUTCDATETIME()),
    (N'SYN-QUAR-001', N'INT-2026-QUAR01', 'steel_tool', '1.2379', @supplier_id, @company_id,
     SYSUTCDATETIME(), 25, 25, 'quarantined', 1, SYSUTCDATETIME(), SYSUTCDATETIME());

-- 2 lotes rejected (espectrometria FAIL)
INSERT INTO materials.material_lots
    (lot_code, internal_lot_code, material_type, material_grade, supplier_id,
     company_id, reception_date, hardness_hrc, spectrometry_test_date, spectrometry_passed,
     quantity_received, quantity_remaining, status, is_active, created_at, updated_at)
VALUES
    (N'SYN-REJ-001', N'INT-2026-REJ01', 'steel_tool', '1.2379', @supplier_id, @company_id,
     SYSUTCDATETIME(), 45, SYSUTCDATETIME(), 0, 50, 50, 'rejected', 1, SYSUTCDATETIME(), SYSUTCDATETIME()),
    (N'SYN-REJ-002', N'INT-2026-REJ02', 'aluminum', 'AlSi9', @supplier_id, @company_id,
     SYSUTCDATETIME(), 25, SYSUTCDATETIME(), 0, 40, 40, 'rejected', 1, SYSUTCDATETIME(), SYSUTCDATETIME());

PRINT '  [OK] 30 lotes approved + 3 pending + 2 rejected creados';
GO

-- ============================================================================
-- BLOQUE 2: 5 WORK INSTRUCTIONS + 2 VERSIONES POR CADA UNA
-- ============================================================================
PRINT 'Bloque 2: Work instructions versionadas...';

DECLARE @company_id UNIQUEIDENTIFIER, @author_id UNIQUEIDENTIFIER, @approver_id UNIQUEIDENTIFIER;
SELECT TOP 1 @company_id = id FROM box00_adn.companies WHERE is_active = 1 ORDER BY name;
SELECT TOP 1 @author_id = id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id;
SELECT TOP 1 @approver_id = id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id DESC;

DECLARE @phase_milling UNIQUEIDENTIFIER, @phase_grinding UNIQUEIDENTIFIER;
SELECT TOP 1 @phase_milling = id FROM master.manufacturing_phase_types WHERE code IN ('rough','milling','rect') OR code LIKE N'%mill%';
SELECT TOP 1 @phase_grinding = id FROM master.manufacturing_phase_types WHERE code IN ('grind','rectif') OR code LIKE N'%grind%';

DECLARE @wi1 UNIQUEIDENTIFIER = NEWID();
DECLARE @wi2 UNIQUEIDENTIFIER = NEWID();
DECLARE @wi3 UNIQUEIDENTIFIER = NEWID();
DECLARE @wi4 UNIQUEIDENTIFIER = NEWID();
DECLARE @wi5 UNIQUEIDENTIFIER = NEWID();

INSERT INTO engineering.work_instructions
    (id, instruction_code, title, description, applies_to_entity_type,
     phase_type_id, company_id, status, is_active, created_at, created_by,
     updated_at, updated_by)
VALUES
    (@wi1, N'WI-MECH-001', N'Fresado matriz progresiva', N'Procedimiento estandar fresado matriz progresiva 15 etapas',
     'machining_template', @phase_milling, @company_id, 'published', 1,
     SYSUTCDATETIME(), @author_id, SYSUTCDATETIME(), @author_id),
    (@wi2, N'WI-MECH-002', N'Fresado punzon estampacion', N'Procedimiento estandar fresado punzon HRC 60+',
     'machining_template', @phase_milling, @company_id, 'published', 1,
     SYSUTCDATETIME(), @author_id, SYSUTCDATETIME(), @author_id),
    (@wi3, N'WI-RECT-001', N'Rectificado plano matriz', N'Rectificado plano para tolerancias <0.005mm',
     'machining_template', @phase_grinding, @company_id, 'published', 1,
     SYSUTCDATETIME(), @author_id, SYSUTCDATETIME(), @author_id),
    (@wi4, N'WI-EDM-001', N'Erosion por hilo punzon', N'EDM hilo para detalles complejos',
     'process', NULL, @company_id, 'published', 1,
     SYSUTCDATETIME(), @author_id, SYSUTCDATETIME(), @author_id),
    (@wi5, N'WI-CALI-001', N'Calibracion sondas Renishaw', N'Procedimiento calibracion sonda <24h',
     'generic', NULL, @company_id, 'draft', 1,
     SYSUTCDATETIME(), @author_id, SYSUTCDATETIME(), @author_id);

-- 2 versiones por cada WI
INSERT INTO engineering.work_instruction_versions
    (instruction_id, version_number, content_html, content_md,
     file_checksum_sha256, released_at, released_by, approved_at, approved_by,
     is_current, notes, created_at)
SELECT
    instruction_id, version_number,
    CONCAT(N'<h1>', title, N'</h1><p>Version ', CAST(version_number AS NVARCHAR(5)), N'</p>'),
    CONCAT(N'# ', title, CHAR(10), N'## Version ', CAST(version_number AS NVARCHAR(5))),
    REPLICATE('A', 64),
    DATEADD(DAY, -days_ago, SYSUTCDATETIME()),
    @author_id,
    DATEADD(DAY, -days_ago, SYSUTCDATETIME()),
    @approver_id,
    is_current,
    CONCAT(N'Notas v', CAST(version_number AS NVARCHAR(5))),
    DATEADD(DAY, -days_ago, SYSUTCDATETIME())
FROM (VALUES
    (@wi1, 1, 30, 0, N'Fresado matriz progresiva'),
    (@wi1, 2, 5,  1, N'Fresado matriz progresiva'),
    (@wi2, 1, 25, 0, N'Fresado punzon'),
    (@wi2, 2, 3,  1, N'Fresado punzon'),
    (@wi3, 1, 60, 0, N'Rectificado plano'),
    (@wi3, 2, 1,  1, N'Rectificado plano'),
    (@wi4, 1, 10, 1, N'EDM hilo'),
    (@wi5, 1, 1,  1, N'Calibracion sondas')
) AS v(instruction_id, version_number, days_ago, is_current, title);

PRINT '  [OK] 5 work_instructions + 8 versiones creadas';
GO

-- ============================================================================
-- BLOQUE 3: 100 ILUO REQUIREMENTS + 50 LEDs + andon events
-- ============================================================================
PRINT 'Bloque 3: ILUO requirements + LED devices + Andon events...';

-- ILUO requirements: para cada machine, exigir nivel L (mid) en general
INSERT INTO master.machine_iluo_requirements
    (machine_id, phase_type_id, minimum_level, is_critical, created_at, updated_at)
SELECT m.id, NULL, 'L', 0, SYSUTCDATETIME(), SYSUTCDATETIME()
FROM master.machines m WHERE m.is_active = 1 AND m.id NOT IN (
    SELECT machine_id FROM master.machine_iluo_requirements WHERE phase_type_id IS NULL
);

-- 50 LED devices (1 por máquina activa)
INSERT INTO visual_management.led_devices
    (device_code, device_type, machine_id, department_id, company_id,
     location_label, mqtt_topic, is_active, created_at)
SELECT TOP 50
    CONCAT(N'LED-', m.asset_code, N'-BEACON'),
    'beacon_triple_check',
    m.id, m.department_id, m.company_id,
    CONCAT(N'Beacon en ', m.name),
    CONCAT(N'led/', m.asset_code, N'/beacon'),
    1, SYSUTCDATETIME()
FROM master.machines m WHERE m.is_active = 1
  AND NOT EXISTS (SELECT 1 FROM visual_management.led_devices ld WHERE ld.machine_id = m.id)
ORDER BY m.name;

-- 10 Andon events (mix open/acknowledged/resolved)
DECLARE @op1 UNIQUEIDENTIFIER, @op2 UNIQUEIDENTIFIER;
SELECT TOP 1 @op1 = id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id;
SELECT TOP 1 @op2 = id FROM box00_adn.staff WHERE is_active = 1 ORDER BY id DESC;

INSERT INTO visual_management.andon_events
    (machine_id, department_id, company_id, triggered_by,
     event_category, urgency, message, status, triggered_at,
     acknowledged_by, acknowledged_at, resolved_by, resolved_at, resolution_notes)
SELECT TOP 10
    m.id, m.department_id, m.company_id, @op1,
    CASE n % 6
        WHEN 0 THEN 'machine_breakdown' WHEN 1 THEN 'quality_issue'
        WHEN 2 THEN 'material_shortage' WHEN 3 THEN 'tooling_issue'
        WHEN 4 THEN 'safety_concern' ELSE 'help_required' END,
    CASE n % 5 WHEN 0 THEN 'critical' WHEN 1 THEN 'high' WHEN 2 THEN 'medium' WHEN 3 THEN 'low' ELSE 'info' END,
    CONCAT(N'Andon test sintetico #', n),
    CASE n % 3 WHEN 0 THEN 'open' WHEN 1 THEN 'acknowledged' ELSE 'resolved' END,
    DATEADD(MINUTE, -n*10, SYSUTCDATETIME()),
    CASE WHEN n % 3 IN (1,2) THEN @op2 ELSE NULL END,
    CASE WHEN n % 3 IN (1,2) THEN DATEADD(MINUTE, -n*10+5, SYSUTCDATETIME()) ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN @op2 ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN DATEADD(MINUTE, -n*10+15, SYSUTCDATETIME()) ELSE NULL END,
    CASE WHEN n % 3 = 2 THEN N'Resuelto OK' ELSE NULL END
FROM (SELECT TOP 10 ROW_NUMBER() OVER (ORDER BY id) AS n, id FROM master.machines WHERE is_active=1) AS num
CROSS APPLY (SELECT TOP 1 m.* FROM master.machines m WHERE m.is_active=1 AND m.id = num.id) m;

PRINT '  [OK] ILUO requirements + 50 LED devices + 10 Andon events';
GO

-- ============================================================================
-- BLOQUE 4: NEXUS 3 niveles - tareas distribuidas
-- ============================================================================
PRINT 'Bloque 4: Nexus queues 3 niveles...';

DECLARE @company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY name);
DECLARE @dept_prod UNIQUEIDENTIFIER = (SELECT id FROM master.departments WHERE company_id=@company AND department_code='PROD');
DECLARE @dept_cal UNIQUEIDENTIFIER = (SELECT id FROM master.departments WHERE company_id=@company AND department_code='CAL');
DECLARE @dept_mnt UNIQUEIDENTIFIER = (SELECT id FROM master.departments WHERE company_id=@company AND department_code='MNT');

-- 30 tareas Nivel 1 (10 por departamento)
DECLARE @i INT = 1;
WHILE @i <= 10
BEGIN
    EXEC nexus.sp_enqueue_task @department_id=@dept_prod, @task_type=N'PRODUCTION_DAILY',
        @priority=5, @payload_json=N'{"shift":"morning"}';
    EXEC nexus.sp_enqueue_task @department_id=@dept_cal, @task_type=N'QUALITY_INSPECTION',
        @priority=4, @payload_json=N'{"sample":1}';
    EXEC nexus.sp_enqueue_task @department_id=@dept_mnt, @task_type=N'MAINTENANCE_PM',
        @priority=6, @payload_json=N'{"plan":"weekly"}';
    SET @i = @i + 1;
END

-- 5 cuellos botella Nivel 2
INSERT INTO nexus.company_queues
    (company_id, originating_dept_id, task_type, priority, status,
     bottleneck_detected, payload_json, cost_of_delay_eur, created_at)
VALUES
    (@company, @dept_prod, 'BOTTLENECK_BALANCE_REQUEST', 2, 'pending', 1,
     N'{"reason":"sobrecarga produccion"}', 1500, SYSUTCDATETIME()),
    (@company, @dept_cal, 'CROSS_DEPT_TRANSFER', 3, 'balancing', 1,
     N'{"reason":"calidad pendiente"}', 800, DATEADD(MINUTE, -30, SYSUTCDATETIME())),
    (@company, @dept_mnt, 'URGENT_MAINTENANCE', 1, 'pending', 1,
     N'{"reason":"averia maquina critica"}', 5000, DATEADD(HOUR, -1, SYSUTCDATETIME())),
    (@company, NULL, 'STOCK_REPLENISHMENT', 4, 'pending', 0,
     N'{"reason":"reorder normal"}', 200, SYSUTCDATETIME()),
    (@company, @dept_prod, 'OPERATOR_REASSIGNMENT', 5, 'resolved', 0,
     N'{"reason":"completado"}', 0, DATEADD(HOUR, -2, SYSUTCDATETIME()));

-- 3 tareas Nivel 3 (Holding)
INSERT INTO nexus.global_priority_queue
    (originating_company_id, hub_target, task_type, global_priority, status,
     stoppage_cost_eur_hour, margin_eur, payload_json, created_at)
VALUES
    (@company, 'matriceria', 'DIE_REPAIR_URGENT', 1, 'pending', 2500, 1200,
     N'{"die":"D-205","issue":"break"}', SYSUTCDATETIME()),
    (@company, 'gesim', 'CAPACITY_PLANNING', 3, 'scoring', 800, 500,
     N'{"horizon":"Q3"}', DATEADD(HOUR, -2, SYSUTCDATETIME())),
    (@company, 'ofertas', 'NEW_QUOTE_PRIORITY', 4, 'assigned', 1500, 3500,
     N'{"customer":"VW"}', DATEADD(HOUR, -4, SYSUTCDATETIME()));

PRINT '  [OK] 30 tareas Nivel 1 + 5 Nivel 2 + 3 Nivel 3';
GO

-- ============================================================================
-- BLOQUE 5: 15 NOTARY VALIDATIONS (cadena hash continua)
-- ============================================================================
PRINT 'Bloque 5: Notary validations + cadena SHA-256...';

DECLARE @company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY name);
DECLARE @validator UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active=1);

-- 15 validaciones HITL (mix passed/failed)
DECLARE @i INT = 1;
WHILE @i <= 15
BEGIN
    INSERT INTO security.notary_validations
        (level_scope, scope_id, entity_type, entity_id, validation_type,
         validation_result, validated_by, validation_method, evidence_payload,
         company_id)
    VALUES
        (CASE @i % 3 WHEN 0 THEN 'department' WHEN 1 THEN 'company' ELSE 'holding' END,
         @company, 'production_order', NEWID(),
         CASE @i % 4
             WHEN 0 THEN 'TRIPLE_CHECK'
             WHEN 1 THEN 'GDPR_ANONYMIZATION'
             WHEN 2 THEN 'AI_HITL_REVIEW'
             ELSE 'ANDON_HIGH_URGENCY' END,
         CASE @i % 5 WHEN 0 THEN 'failed' ELSE 'passed' END,
         @validator, 'manual',
         CONCAT(N'{"seq":', CAST(@i AS NVARCHAR(5)), N',"synthetic":true}'),
         @company);
    SET @i = @i + 1;
END

PRINT '  [OK] 15 notary validations con cadena SHA-256';
GO

-- ============================================================================
-- BLOQUE 6: 10 EDGE AI events + 20 IoT filtered events
-- ============================================================================
PRINT 'Bloque 6: Edge AI + IoT filtered...';

DECLARE @i INT = 1;
WHILE @i <= 10
BEGIN
    DECLARE @machine UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE is_active=1 ORDER BY NEWID());
    EXEC edge_ai.sp_ingest_parada_event
        @machine_id = @machine,
        @plc_node_id = N'opcua://plc-1:4840/Spindle',
        @anomaly_type = CASE @i % 4 WHEN 0 THEN 'vibration' WHEN 1 THEN 'acoustic' WHEN 2 THEN 'temperature' ELSE 'spindle_load' END,
        @anomaly_score = 0.6 + (@i * 0.03),
        @decision = CASE @i % 3 WHEN 0 THEN 'parada_inmediata' WHEN 1 THEN 'warning' ELSE 'reduce_speed' END,
        @latency_ms = 25 + (@i * 2),
        @payload = CONCAT(N'{"rpm":', CAST(2000+@i*100 AS NVARCHAR(10)), N',"temp_c":', CAST(60+@i AS NVARCHAR(5)), N'}');
    SET @i = @i + 1;
END

-- 20 IoT filtered events
DECLARE @j INT = 1;
DECLARE @company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY name);
DECLARE @dept_prod UNIQUEIDENTIFIER = (SELECT id FROM master.departments WHERE company_id=@company AND department_code='PROD');
WHILE @j <= 20
BEGIN
    DECLARE @m UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE is_active=1 ORDER BY NEWID());
    EXEC telemetry.sp_filter_iot_event
        @department_id = @dept_prod,
        @machine_id = @m,
        @event_type = CASE @j % 3 WHEN 0 THEN N'vibration' WHEN 1 THEN N'temperature' ELSE N'pressure' END,
        @event_severity = CASE @j % 4 WHEN 0 THEN N'critical' WHEN 1 THEN N'alert' WHEN 2 THEN N'warning' ELSE N'info' END,
        @payload_json = CONCAT(N'{"value":', CAST(@j AS NVARCHAR(5)), N',"unit":"x"}');
    SET @j = @j + 1;
END

PRINT '  [OK] 10 Edge AI events + 20 IoT filtered';
GO

-- ============================================================================
-- BLOQUE 7: 10 AI suggestions HITL
-- ============================================================================
PRINT 'Bloque 7: AI HITL suggestions...';

DECLARE @company UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active=1 ORDER BY name);
DECLARE @i INT = 1;
WHILE @i <= 10
BEGIN
    EXEC ai.sp_create_suggestion
        @suggestion_type = CASE @i % 5 WHEN 0 THEN N'purchase_order' WHEN 1 THEN N'sales_quote'
                                       WHEN 2 THEN N'production_plan' WHEN 3 THEN N'maintenance_priority'
                                       ELSE N'inventory_reorder' END,
        @target_entity_type = N'auto',
        @ai_model = N'PaverBD-Llama-3-8B-v1',
        @ai_confidence_pct = 70 + (@i * 2),
        @proposal_json = CONCAT(N'{"action":"propuesta_', CAST(@i AS NVARCHAR(5)), N'","items":', CAST(@i AS NVARCHAR(5)), N'}'),
        @rationale = CONCAT(N'Sugerencia IA basada en patron historico #', CAST(@i AS NVARCHAR(5))),
        @company_id = @company,
        @ttl_hours = 48;
    SET @i = @i + 1;
END

PRINT '  [OK] 10 AI suggestions creadas';
GO

-- ============================================================================
-- BLOQUE 8: 30 sesiones OMS variadas con CNC + material + work_instruction
-- ============================================================================
PRINT 'Bloque 8: Sesiones OMS sinteticas con contexto completo...';

DECLARE @op_id UNIQUEIDENTIFIER, @machine_id UNIQUEIDENTIFIER, @lot_id UNIQUEIDENTIFIER;
DECLARE @wi_id UNIQUEIDENTIFIER, @wi_ver_id UNIQUEIDENTIFIER, @wi_ver_num INT;
SELECT TOP 1 @lot_id = id FROM materials.material_lots WHERE status = 'approved' ORDER BY NEWID();

DECLARE @i INT = 1;
WHILE @i <= 30
BEGIN
    SELECT TOP 1 @op_id = id FROM box00_adn.staff WHERE is_active=1 ORDER BY NEWID();
    SELECT TOP 1 @machine_id = id FROM master.machines WHERE is_active=1 ORDER BY NEWID();
    SELECT TOP 1 @wi_id = id, @wi_ver_id = (SELECT TOP 1 id FROM engineering.work_instruction_versions WHERE instruction_id = ewi.id AND is_current=1),
                 @wi_ver_num = 2 FROM engineering.work_instructions ewi WHERE status='published' ORDER BY NEWID();

    INSERT INTO production.operator_machine_sessions
        (operator_id, machine_id, role, started_at, operator_checkin_at,
         ended_at, operator_checkout_at,
         cost_allocation_pct, is_active, created_at, company_id,
         work_instruction_id, work_instruction_version_id, work_instruction_version_number,
         cnc_program_name, cnc_program_version,
         material_lot_id, parts_produced_count, parts_scrap_count,
         is_training_session, primary_time_category, machine_start_at, machine_end_at,
         signal_authoritative)
    VALUES
        (@op_id, @machine_id, 'primary',
         DATEADD(HOUR, -@i*8, SYSUTCDATETIME()),
         DATEADD(HOUR, -@i*8, SYSUTCDATETIME()),
         DATEADD(HOUR, -(@i*8)+7, SYSUTCDATETIME()),
         DATEADD(HOUR, -(@i*8)+7, SYSUTCDATETIME()),
         100, 1, SYSUTCDATETIME(), (SELECT company_id FROM master.machines WHERE id = @machine_id),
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

PRINT '  [OK] 30 sesiones OMS con contexto completo (CNC + material + WI)';
GO

-- ============================================================================
-- BLOQUE 9: heartbeats sinteticos para 5 sesiones recientes
-- ============================================================================
PRINT 'Bloque 9: Heartbeats sinteticos...';

DECLARE @sessions TABLE (id UNIQUEIDENTIFIER);
INSERT INTO @sessions
SELECT TOP 5 id FROM production.operator_machine_sessions WHERE ended_at IS NULL ORDER BY started_at DESC;

INSERT INTO production.session_heartbeats (session_id, heartbeat_at, source, signal_quality)
SELECT s.id, DATEADD(SECOND, -hb.n*15, SYSUTCDATETIME()), 'plc', 'good'
FROM @sessions s
CROSS JOIN (SELECT TOP 50 ROW_NUMBER() OVER (ORDER BY object_id) AS n FROM sys.all_objects) hb;

PRINT '  [OK] 50 heartbeats por cada una de las 5 sesiones activas';
GO

PRINT '============================================================================';
PRINT 'V257 COMPLETADA — Datos sinteticos para tests teoricos';
PRINT '============================================================================';
GO
