-- ============================================================================
-- MIGRATION V256: BD COMO SISTEMA OPERATIVO
-- Date: 2026-05-10
-- Purpose: Materializar la metafora SO en la BD. Cada concepto Linux/Unix
--          mapeado a una vista o SP para que el cliente acceda a la BD
--          como si fuera un kernel.
--
--   /proc       → v_os_proc_running       (procesos: jobs + sesiones activas)
--   /var/log    → v_os_var_log            (audit_ledger + notary unificado)
--   /etc/passwd → v_os_etc_passwd         (operarios)
--   /etc/group  → v_os_etc_group          (departamentos)
--   /etc/hosts  → v_os_etc_hosts          (empresas + maquinas)
--   /etc/services → v_os_etc_services     (catalogo SPs/APIs)
--   /dev        → v_os_dev                (devices fisicos: machines + LED + IoT)
--   /sys        → v_os_sys                (health + KPIs)
--   /tmp        → v_os_tmp                (queues nexus)
--   /etc/shadow → v_os_etc_shadow         (biometric_signatures)
--   uptime      → fn_os_uptime
--   uname       → fn_os_uname
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V256: BD COMO SISTEMA OPERATIVO';
PRINT '============================================================================';
GO

-- /etc/passwd → operarios del sistema
CREATE OR ALTER VIEW dbo.v_os_etc_passwd
AS
SELECT
    s.id                                AS uid,
    s.employee_code                     AS username,
    s.first_name + N' ' + s.last_name   AS gecos,
    s.email,
    s.company_id                        AS host_uid,
    s.department_id                     AS gid,
    s.is_active                         AS shell_active,
    s.is_anonymized                     AS anonymized,
    s.created_at                        AS created
FROM box00_adn.staff s;
GO
PRINT '  /etc/passwd → v_os_etc_passwd';
GO

-- /etc/group → departamentos
CREATE OR ALTER VIEW dbo.v_os_etc_group
AS
SELECT
    d.id                                AS gid,
    d.department_code                   AS group_name,
    d.department_name                   AS description,
    d.department_type                   AS group_type,
    d.company_id                        AS host_uid,
    (SELECT COUNT(*) FROM box00_adn.staff s WHERE s.department_id = d.id AND s.is_active = 1) AS members
FROM master.departments d
WHERE d.is_active = 1;
GO
PRINT '  /etc/group → v_os_etc_group';
GO

-- /etc/hosts → empresas + maquinas (los nodos del sistema)
CREATE OR ALTER VIEW dbo.v_os_etc_hosts
AS
SELECT 'company' AS host_type, c.id AS uid, c.name AS hostname, c.tax_id AS aliases, c.is_active
FROM box00_adn.companies c
UNION ALL
SELECT 'machine', m.id, m.asset_code, m.name, m.is_active
FROM master.machines m;
GO
PRINT '  /etc/hosts → v_os_etc_hosts (companies + machines)';
GO

-- /etc/shadow → credenciales biometricas (info reducida, sin claves)
CREATE OR ALTER VIEW dbo.v_os_etc_shadow
AS
SELECT
    bs.staff_id                         AS uid,
    bs.attestation_format               AS auth_method,
    bs.user_verified                    AS strong_auth,
    bs.sign_count                       AS auth_counter,
    bs.registered_at                    AS registered,
    bs.last_used_at                     AS last_used,
    bs.is_active                        AS active
FROM security.biometric_signatures bs;
GO
PRINT '  /etc/shadow → v_os_etc_shadow';
GO

-- /etc/services → catalogo de SPs (APIs disponibles)
CREATE OR ALTER VIEW dbo.v_os_etc_services
AS
SELECT
    s.name + N'.' + p.name              AS service_name,
    p.type_desc                         AS service_type,
    s.name                              AS namespace,
    p.create_date                       AS registered,
    p.modify_date                       AS modified
FROM sys.procedures p
INNER JOIN sys.schemas s ON s.schema_id = p.schema_id
WHERE s.name IN ('production','quality','maintenance','master','engineering',
                 'commercial','materials','rrhh','nexus','security',
                 'visual_management','telemetry','ai','edge_ai','dome_iam','dome_core');
GO
PRINT '  /etc/services → v_os_etc_services (catalogo SPs)';
GO

-- /dev → devices fisicos
CREATE OR ALTER VIEW dbo.v_os_dev
AS
SELECT 'machine' AS dev_class, m.id AS dev_id, m.asset_code AS dev_node, m.name AS description,
       m.status AS state, m.is_iot_connected AS iot_link, m.company_id AS host_uid
FROM master.machines m
UNION ALL
SELECT 'led_beacon', ld.id, ld.device_code, ld.location_label,
       (SELECT TOP 1 ls.color FROM visual_management.led_states ls
        WHERE ls.device_id = ld.id AND ls.cleared_at IS NULL ORDER BY ls.triggered_at DESC),
       ld.is_active, ld.company_id
FROM visual_management.led_devices ld
UNION ALL
SELECT 'energy_meter', mem.id, mem.meter_serial, mem.meter_type,
       CASE WHEN mem.is_active = 1 THEN 'on' ELSE 'off' END,
       mem.is_active, mem.company_id
FROM master.machine_energy_meters mem;
GO
PRINT '  /dev → v_os_dev (machines + LED + meters)';
GO

-- /tmp → colas Nexus (volátil/temporal por naturaleza)
CREATE OR ALTER VIEW dbo.v_os_tmp
AS
SELECT 'department_queue' AS queue_type,
       CAST(department_id AS NVARCHAR(36)) AS scope,
       task_type, status, priority, created_at AS queued_at
FROM nexus.department_queues
UNION ALL
SELECT 'company_queue',
       CAST(company_id AS NVARCHAR(36)),
       task_type, status, priority, created_at
FROM nexus.company_queues
UNION ALL
SELECT 'global_queue',
       'HOLDING',
       task_type, status, global_priority, created_at
FROM nexus.global_priority_queue;
GO
PRINT '  /tmp → v_os_tmp (3 colas Nexus)';
GO

-- /var/log → log unificado (audit_ledger + notary)
CREATE OR ALTER VIEW dbo.v_os_var_log
AS
SELECT 'kern.log' AS log_file, al.performed_at AS event_at,
       al.action AS event_type, al.table_name AS source,
       al.record_id AS object_id, al.performed_by AS actor,
       al.company_id AS host_uid, al.new_values AS message
FROM maintenance.audit_ledger al
UNION ALL
SELECT 'notary.log', nv.validated_at,
       nv.validation_type + N'/' + nv.validation_result, nv.entity_type,
       nv.entity_id, nv.validated_by, nv.company_id, nv.evidence_payload
FROM security.notary_validations nv
UNION ALL
SELECT 'edge.log', eai.triggered_at,
       'EDGE_AI/' + eai.decision, 'edge_ai.parada_events',
       eai.id, NULL, eai.company_id,
       CONCAT(N'{"machine":"', CAST(eai.machine_id AS NVARCHAR(36)),
              N'","anomaly":"', eai.anomaly_type,
              N'","latency_ms":', CAST(eai.decision_latency_ms AS NVARCHAR(20)), N'}')
FROM edge_ai.parada_events eai;
GO
PRINT '  /var/log → v_os_var_log (audit + notary + edge)';
GO

-- /sys → health del sistema (KPIs ejecutivos consolidados)
CREATE OR ALTER VIEW dbo.v_os_sys
AS
SELECT * FROM dbo.v_hub_central_kpis;
GO
PRINT '  /sys → v_os_sys (health/KPIs)';
GO

-- /proc → procesos en curso (sesiones activas + jobs)
CREATE OR ALTER VIEW dbo.v_os_proc_running
AS
SELECT 'session' AS proc_type,
       CAST(s.id AS NVARCHAR(36)) AS pid,
       op.first_name + N' ' + op.last_name AS user_,
       m.asset_code AS tty,
       s.started_at AS start_at,
       DATEDIFF(MINUTE, s.started_at, SYSUTCDATETIME()) AS minutes,
       'oms' AS cmd
FROM production.operator_machine_sessions s
INNER JOIN box00_adn.staff op ON op.id = s.operator_id
INNER JOIN master.machines m ON m.id = s.machine_id
WHERE s.ended_at IS NULL AND s.is_active = 1
UNION ALL
SELECT 'queue_task',
       CAST(dq.id AS NVARCHAR(36)),
       NULL, dq.task_type, dq.created_at,
       DATEDIFF(MINUTE, dq.created_at, SYSUTCDATETIME()),
       'nexus.dept_queue'
FROM nexus.department_queues dq
WHERE dq.status IN ('pending','processing');
GO
PRINT '  /proc → v_os_proc_running (sesiones + queue tasks)';
GO

-- uname -a (info del sistema)
CREATE OR ALTER FUNCTION dbo.fn_os_uname()
RETURNS TABLE
AS RETURN (
    SELECT
        N'PaverBD' AS sysname,
        @@SERVERNAME AS nodename,
        N'V256-Fractal-4.0' AS release_,
        N'2026.05.10' AS version_,
        CAST(SERVERPROPERTY('Edition') AS NVARCHAR(200)) AS machine_,
        N'Nexus-Stamping-Fractal' AS operating_system
);
GO
PRINT '  uname -a → fn_os_uname()';
GO

-- uptime
CREATE OR ALTER FUNCTION dbo.fn_os_uptime()
RETURNS DATETIME2
AS BEGIN
    DECLARE @start DATETIME;
    SELECT @start = sqlserver_start_time FROM sys.dm_os_sys_info;
    RETURN @start;
END;
GO
PRINT '  uptime → fn_os_uptime()';
GO

-- syscall: SP que devuelve la metáfora completa
CREATE OR ALTER PROCEDURE dbo.sp_os_status
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM dbo.fn_os_uname();
    SELECT dbo.fn_os_uptime() AS sql_started_at, SYSUTCDATETIME() AS now_;
    SELECT TOP 5 * FROM dbo.v_os_sys ORDER BY metric;
    SELECT 'proc_count' AS k, COUNT(*) AS v FROM dbo.v_os_proc_running
    UNION ALL SELECT 'tmp_count', COUNT(*) FROM dbo.v_os_tmp
    UNION ALL SELECT 'dev_count', COUNT(*) FROM dbo.v_os_dev
    UNION ALL SELECT 'log_24h', COUNT(*) FROM dbo.v_os_var_log WHERE event_at >= DATEADD(HOUR,-24,SYSUTCDATETIME());
END;
GO
PRINT '  sp_os_status (uname + uptime + sys + counts)';
GO

PRINT '============================================================================';
PRINT 'V256 COMPLETADA — BD as Operating System';
PRINT '  EJECUTAR: EXEC dbo.sp_os_status;';
PRINT '============================================================================';
GO
