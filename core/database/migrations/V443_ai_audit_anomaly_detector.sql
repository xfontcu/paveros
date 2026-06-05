-- =============================================================================
-- V443 — AI Audit Anomaly Detector
-- Detector de anomalías sobre dbo.audit_ledger usando paverbd-experts:audit
-- =============================================================================
-- Autor   : SONNET-V443 (Claude claude-sonnet-4-6) + Concilio PaverOS
-- Fecha   : 2026-05-24
-- Biblia  : ADR-008 BD Perfecta, ADR-010 Observabilidad IA, ADR-011 Watchdog
-- Objetos : ai.audit_anomalies (tabla)
--           ai.fn_rls_audit_anomalies (función RLS FILTER+BLOCK)
--           ai.rls_audit_anomalies (security policy)
--           ai.v_audit_login_off_hours (vista detectora)
--           ai.v_audit_mass_delete (vista detectora)
--           ai.v_audit_privilege_escalation (vista detectora)
--           ai.v_audit_high_velocity (vista detectora)
--           ai.v_audit_suspicious_table (vista detectora)
--           ai.sp_scan_audit_anomalies (proc orquestador)
--           Job SQL Agent: PaverBD_AI_Audit_Anomaly_Scanner
--           INV-AUDIT-ANOM en dbo.business_invariants
-- Idempotente : SÍ — re-ejecutable sin errores
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
GO

PRINT '=== V443: AI Audit Anomaly Detector — INICIO ===';
PRINT CONVERT(nvarchar(30), SYSUTCDATETIME(), 126);
GO

-- =============================================================================
-- BLOQUE 1: Tabla ai.audit_anomalies
-- =============================================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'ai' AND t.name = 'audit_anomalies'
)
BEGIN
    PRINT '[V443] Creando tabla ai.audit_anomalies...';

    CREATE TABLE ai.audit_anomalies (
        id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_audit_anomalies_id DEFAULT (NEWSEQUENTIALID()),
        -- FK no enforced para no bloquear audit_ledger (tabla particionada, 5.5M+ rows)
        audit_event_id  BIGINT           NOT NULL,
        anomaly_type    VARCHAR(50)      NOT NULL
            CONSTRAINT CHK_audit_anomalies_type CHECK (
                anomaly_type IN (
                    'login_off_hours',
                    'mass_delete',
                    'privilege_escalation',
                    'high_velocity',
                    'suspicious_table',
                    'out_of_pattern'
                )
            ),
        severity        VARCHAR(20)      NOT NULL
            CONSTRAINT CHK_audit_anomalies_severity CHECK (
                severity IN ('low','medium','high','critical')
            ),
        score           DECIMAL(5,2)     NOT NULL
            CONSTRAINT CHK_audit_anomalies_score CHECK (score BETWEEN 0 AND 100),
        reason          NVARCHAR(1000)   NOT NULL,
        detected_at     DATETIME2        NOT NULL CONSTRAINT DF_audit_anomalies_detected_at DEFAULT (SYSUTCDATETIME()),
        reviewed_by     UNIQUEIDENTIFIER NULL,  -- FK a box00_adn.staff.id (soft, no enforced)
        reviewed_at     DATETIME2        NULL,
        verdict         VARCHAR(20)      NOT NULL
            CONSTRAINT CHK_audit_anomalies_verdict CHECK (
                verdict IN ('pending','confirmed_threat','false_positive','acknowledged')
            )
            CONSTRAINT DF_audit_anomalies_verdict DEFAULT ('pending'),
        context_json    NVARCHAR(MAX)    NULL
            CONSTRAINT CHK_audit_anomalies_context_json CHECK (
                context_json IS NULL OR ISJSON(context_json) = 1
            ),
        company_id      UNIQUEIDENTIFIER NULL,

        CONSTRAINT PK_audit_anomalies PRIMARY KEY CLUSTERED (id)
            ON [FG_AI],

        -- Unicidad idempotente: misma evento + mismo tipo = 1 registro
        CONSTRAINT UQ_audit_anomalies_event_type UNIQUE (audit_event_id, anomaly_type)
    ) ON [FG_AI];

    -- Índices de búsqueda
    CREATE INDEX IX_audit_anomalies_severity_detected
        ON ai.audit_anomalies (severity, detected_at DESC)
        ON [FG_AI];

    CREATE INDEX IX_audit_anomalies_verdict_detected
        ON ai.audit_anomalies (verdict, detected_at DESC)
        ON [FG_AI];

    CREATE INDEX IX_audit_anomalies_company_detected
        ON ai.audit_anomalies (company_id, detected_at DESC)
        ON [FG_AI];

    PRINT '[V443] Tabla ai.audit_anomalies creada OK.';
END
ELSE
BEGIN
    PRINT '[V443] Tabla ai.audit_anomalies ya existe — skip creación.';
END
GO

-- =============================================================================
-- BLOQUE 2: Función RLS para ai.audit_anomalies
-- =============================================================================
IF OBJECT_ID('ai.fn_rls_audit_anomalies', 'IF') IS NOT NULL
    DROP FUNCTION ai.fn_rls_audit_anomalies;
GO

PRINT '[V443] Creando función RLS ai.fn_rls_audit_anomalies...';
GO

CREATE FUNCTION ai.fn_rls_audit_anomalies (@company_id UNIQUEIDENTIFIER)
RETURNS TABLE WITH SCHEMABINDING
AS RETURN
    SELECT 1 AS rls_result
    WHERE
        -- Bypass para db_owner y roles administrativos
        IS_ROLEMEMBER('db_owner') = 1
        OR IS_MEMBER('rls_admin_bypass') = 1
        -- Acceso por empresa (columna company_id de la fila)
        OR (
            @company_id IS NULL  -- registros globales visibles a todos
        )
        OR (
            @company_id = TRY_CAST(SESSION_CONTEXT(N'company_id') AS UNIQUEIDENTIFIER)
        );
GO

-- =============================================================================
-- BLOQUE 3: Security Policy RLS
-- =============================================================================
IF EXISTS (
    SELECT 1 FROM sys.security_policies
    WHERE name = 'rls_audit_anomalies' AND schema_id = SCHEMA_ID('ai')
)
BEGIN
    DROP SECURITY POLICY ai.rls_audit_anomalies;
    PRINT '[V443] Security policy anterior eliminada para recrear.';
END
GO

PRINT '[V443] Creando security policy ai.rls_audit_anomalies...';
GO

CREATE SECURITY POLICY ai.rls_audit_anomalies
    ADD FILTER PREDICATE ai.fn_rls_audit_anomalies(company_id)
        ON ai.audit_anomalies,
    ADD BLOCK PREDICATE ai.fn_rls_audit_anomalies(company_id)
        ON ai.audit_anomalies AFTER INSERT,
    ADD BLOCK PREDICATE ai.fn_rls_audit_anomalies(company_id)
        ON ai.audit_anomalies AFTER UPDATE,
    ADD BLOCK PREDICATE ai.fn_rls_audit_anomalies(company_id)
        ON ai.audit_anomalies BEFORE UPDATE,
    ADD BLOCK PREDICATE ai.fn_rls_audit_anomalies(company_id)
        ON ai.audit_anomalies BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON);
GO

PRINT '[V443] Security policy ai.rls_audit_anomalies creada OK.';
GO

-- =============================================================================
-- BLOQUE 4: Vista detectora — login_off_hours
-- Login fuera de 06:00-22:00 hora Madrid (UTC+2 en verano mayo)
-- Offset: Madrid CEST = UTC+2 en mayo/junio. Usamos +2 como aproximación.
-- Horas "madrugada Madrid" 22:00-06:00 = UTC 20:00-04:00
-- =============================================================================
IF OBJECT_ID('ai.v_audit_login_off_hours', 'V') IS NOT NULL
    DROP VIEW ai.v_audit_login_off_hours;
GO

PRINT '[V443] Creando vista ai.v_audit_login_off_hours...';
GO

CREATE VIEW ai.v_audit_login_off_hours
WITH SCHEMABINDING
AS
    -- Login_attempts fuera de horario laboral (06:00-22:00 hora Madrid = UTC+2 verano)
    -- Madrid off-hours = UTC 20:00 a 04:00 (horas: 20,21,22,23,0,1,2,3)
    SELECT
        al.audit_id                                        AS audit_event_id,
        al.user_name,
        al.operation_date,
        al.schema_name,
        al.table_name,
        al.record_id,
        al.company_id,
        DATEPART(HOUR, al.operation_date)                  AS hour_utc,
        (DATEPART(HOUR, al.operation_date) + 2) % 24       AS hour_madrid,
        CAST('login_off_hours' AS VARCHAR(50))              AS anomaly_type,
        CAST('medium' AS VARCHAR(20))                       AS severity,
        CAST(55.0 AS DECIMAL(5,2))                          AS base_score,
        CAST(N'Login registrado fuera del horario laboral 06:00-22:00 (hora Madrid)'
             AS NVARCHAR(1000))                             AS reason
    FROM dbo.audit_ledger AS al
    WHERE
        al.schema_name = 'dome_iam'
        AND al.table_name = 'login_attempts'
        AND al.operation = 'INSERT'
        -- Hora Madrid fuera de [6, 22): (UTC_hour + 2) % 24 NOT IN [6..21]
        -- NOT IN: 0,1,2,3,4,5 y 22,23 → UTC: 22,23,0,1,2,3 y 20,21
        AND (DATEPART(HOUR, al.operation_date) + 2) % 24 NOT BETWEEN 6 AND 21;
GO

PRINT '[V443] Vista ai.v_audit_login_off_hours creada OK.';
GO

-- =============================================================================
-- BLOQUE 5: Vista detectora — mass_delete
-- DELETE >100 rows en <5 min mismo user
-- =============================================================================
IF OBJECT_ID('ai.v_audit_mass_delete', 'V') IS NOT NULL
    DROP VIEW ai.v_audit_mass_delete;
GO

PRINT '[V443] Creando vista ai.v_audit_mass_delete...';
GO

CREATE VIEW ai.v_audit_mass_delete
WITH SCHEMABINDING
AS
    -- Contar DELETE por user en ventana 5-min y seleccionar las ventanas con >100
    SELECT
        MIN(al.audit_id)                            AS audit_event_id,
        al.user_name,
        al.schema_name,
        al.table_name,
        al.company_id,
        -- Ventana de 5 min: truncar a bloques de 5 min
        DATEADD(MINUTE,
            (DATEDIFF(MINUTE, CAST('2000-01-01' AS DATETIME2), al.operation_date) / 5) * 5,
            CAST('2000-01-01' AS DATETIME2))        AS window_start,
        COUNT(*)                                    AS delete_count,
        CAST('mass_delete' AS VARCHAR(50))           AS anomaly_type,
        CAST('high' AS VARCHAR(20))                  AS severity,
        CAST(75.0 AS DECIMAL(5,2))                   AS base_score,
        CAST(N'Más de 100 DELETEs en menos de 5 minutos por el mismo usuario'
             AS NVARCHAR(1000))                      AS reason
    FROM dbo.audit_ledger AS al
    WHERE
        al.operation = 'DELETE'
    GROUP BY
        al.user_name,
        al.schema_name,
        al.table_name,
        al.company_id,
        DATEADD(MINUTE,
            (DATEDIFF(MINUTE, CAST('2000-01-01' AS DATETIME2), al.operation_date) / 5) * 5,
            CAST('2000-01-01' AS DATETIME2))
    HAVING COUNT(*) > 100;
GO

PRINT '[V443] Vista ai.v_audit_mass_delete creada OK.';
GO

-- =============================================================================
-- BLOQUE 6: Vista detectora — privilege_escalation
-- Modificaciones en dome_iam.roles por usuarios no-Director (non-dbo/non-Director)
-- Director = DOMINIO\xfontcuberta (único L7 real)
-- =============================================================================
IF OBJECT_ID('ai.v_audit_privilege_escalation', 'V') IS NOT NULL
    DROP VIEW ai.v_audit_privilege_escalation;
GO

PRINT '[V443] Creando vista ai.v_audit_privilege_escalation...';
GO

CREATE VIEW ai.v_audit_privilege_escalation
WITH SCHEMABINDING
AS
    SELECT
        al.audit_id                                         AS audit_event_id,
        al.user_name,
        al.operation,
        al.operation_date,
        al.schema_name,
        al.table_name,
        al.record_id,
        al.company_id,
        CAST('privilege_escalation' AS VARCHAR(50))          AS anomaly_type,
        CAST('critical' AS VARCHAR(20))                      AS severity,
        CAST(90.0 AS DECIMAL(5,2))                           AS base_score,
        CAST(N'Modificación de tabla de roles/permisos por usuario no autorizado'
             AS NVARCHAR(1000))                              AS reason
    FROM dbo.audit_ledger AS al
    WHERE
        -- Operaciones de escritura sobre tablas de control IAM
        al.operation IN ('INSERT','UPDATE','DELETE')
        AND al.schema_name = 'dome_iam'
        AND al.table_name IN ('roles', 'role_assignments', 'permissions', 'user_roles')
        -- Excluyendo el Director oficial y el usuario de sistema dbo
        AND al.user_name NOT IN ('DOMINIO\xfontcuberta', 'dbo', 'NT AUTHORITY\SYSTEM', 'sa');
GO

PRINT '[V443] Vista ai.v_audit_privilege_escalation creada OK.';
GO

-- =============================================================================
-- BLOQUE 7: Vista detectora — high_velocity
-- >500 ops/min mismo usuario (probable script o ataque automatizado)
-- =============================================================================
IF OBJECT_ID('ai.v_audit_high_velocity', 'V') IS NOT NULL
    DROP VIEW ai.v_audit_high_velocity;
GO

PRINT '[V443] Creando vista ai.v_audit_high_velocity...';
GO

CREATE VIEW ai.v_audit_high_velocity
WITH SCHEMABINDING
AS
    SELECT
        MIN(al.audit_id)                            AS audit_event_id,
        al.user_name,
        al.company_id,
        -- Ventana de 1 min
        DATEADD(MINUTE,
            DATEDIFF(MINUTE, CAST('2000-01-01' AS DATETIME2), al.operation_date),
            CAST('2000-01-01' AS DATETIME2))        AS window_start,
        COUNT(*)                                    AS ops_count,
        CAST('high_velocity' AS VARCHAR(50))         AS anomaly_type,
        CAST('high' AS VARCHAR(20))                  AS severity,
        CAST(70.0 AS DECIMAL(5,2))                   AS base_score,
        CAST(N'Más de 500 operaciones por minuto del mismo usuario (posible script automatizado)'
             AS NVARCHAR(1000))                      AS reason
    FROM dbo.audit_ledger AS al
    GROUP BY
        al.user_name,
        al.company_id,
        DATEADD(MINUTE,
            DATEDIFF(MINUTE, CAST('2000-01-01' AS DATETIME2), al.operation_date),
            CAST('2000-01-01' AS DATETIME2))
    HAVING COUNT(*) > 500;
GO

PRINT '[V443] Vista ai.v_audit_high_velocity creada OK.';
GO

-- =============================================================================
-- BLOQUE 8: Vista detectora — suspicious_table
-- Escrituras en tablas críticas del sistema por usuarios no-Director/no-dbo
-- =============================================================================
IF OBJECT_ID('ai.v_audit_suspicious_table', 'V') IS NOT NULL
    DROP VIEW ai.v_audit_suspicious_table;
GO

PRINT '[V443] Creando vista ai.v_audit_suspicious_table...';
GO

CREATE VIEW ai.v_audit_suspicious_table
WITH SCHEMABINDING
AS
    SELECT
        al.audit_id                                         AS audit_event_id,
        al.user_name,
        al.operation,
        al.operation_date,
        al.schema_name,
        al.table_name,
        al.record_id,
        al.company_id,
        CAST('suspicious_table' AS VARCHAR(50))              AS anomaly_type,
        -- Escrituras en migration_history o business_invariants = critical
        -- Escrituras en audit_ledger o dome_core = high
        CASE
            WHEN al.table_name IN ('migration_history', 'business_invariants')
                THEN CAST('critical' AS VARCHAR(20))
            WHEN al.schema_name = 'dome_core'
                THEN CAST('high' AS VARCHAR(20))
            ELSE CAST('high' AS VARCHAR(20))
        END                                                  AS severity,
        CASE
            WHEN al.table_name IN ('migration_history', 'business_invariants')
                THEN CAST(95.0 AS DECIMAL(5,2))
            ELSE CAST(80.0 AS DECIMAL(5,2))
        END                                                  AS base_score,
        CAST(N'Escritura en tabla crítica del sistema por usuario no autorizado'
             AS NVARCHAR(1000))                              AS reason
    FROM dbo.audit_ledger AS al
    WHERE
        al.operation IN ('INSERT','UPDATE','DELETE')
        -- Tablas críticas del núcleo
        AND (
            -- Metadatos de gobierno
            al.table_name IN ('migration_history', 'business_invariants', 'rls_audit_log')
            -- Schema dome_core (system_state, cupula_scopes, etc.)
            OR al.schema_name = 'dome_core'
            -- Tabla audit_ledger misma (escritura directa sospechosa)
            OR (al.schema_name = 'dbo' AND al.table_name = 'audit_ledger')
        )
        -- Excluyendo usuarios de sistema legítimos
        AND al.user_name NOT IN ('DOMINIO\xfontcuberta', 'dbo', 'NT AUTHORITY\SYSTEM', 'sa');
GO

PRINT '[V443] Vista ai.v_audit_suspicious_table creada OK.';
GO

-- =============================================================================
-- BLOQUE 9: Stored Procedure ai.sp_scan_audit_anomalies
-- =============================================================================
IF OBJECT_ID('ai.sp_scan_audit_anomalies', 'P') IS NOT NULL
    DROP PROCEDURE ai.sp_scan_audit_anomalies;
GO

PRINT '[V443] Creando procedimiento ai.sp_scan_audit_anomalies...';
GO

CREATE PROCEDURE ai.sp_scan_audit_anomalies
    @hours_back INT = 24
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET ANSI_WARNINGS ON;
    SET ARITHABORT ON;

    DECLARE @cutoff    DATETIME2  = DATEADD(HOUR, -@hours_back, SYSUTCDATETIME());
    DECLARE @scan_at   DATETIME2  = SYSUTCDATETIME();
    DECLARE @inserted_total INT   = 0;
    DECLARE @msg NVARCHAR(500);

    PRINT CONCAT('[sp_scan_audit_anomalies] Inicio scan — cutoff: ',
                 CONVERT(nvarchar(30), @cutoff, 126));

    -- -------------------------------------------------------------------------
    -- Detector 1: login_off_hours
    -- -------------------------------------------------------------------------
    BEGIN TRY
        DECLARE @n1 INT;
        INSERT INTO ai.audit_anomalies
            (audit_event_id, anomaly_type, severity, score, reason,
             detected_at, verdict, context_json, company_id)
        SELECT
            v.audit_event_id,
            v.anomaly_type,
            v.severity,
            v.base_score,
            v.reason,
            @scan_at,
            'pending',
            JSON_OBJECT(
                'user_name'   : v.user_name,
                'hour_utc'    : v.hour_utc,
                'hour_madrid' : v.hour_madrid,
                'table_name'  : v.table_name,
                'event_date'  : CONVERT(nvarchar(30), v.operation_date, 126)
            ),
            v.company_id
        FROM ai.v_audit_login_off_hours AS v
        JOIN dbo.audit_ledger AS al ON al.audit_id = v.audit_event_id
        WHERE al.operation_date >= @cutoff
        -- Idempotente: ignorar si ya existe el par (event_id, type)
        AND NOT EXISTS (
            SELECT 1 FROM ai.audit_anomalies aa
            WHERE aa.audit_event_id = v.audit_event_id
              AND aa.anomaly_type   = v.anomaly_type
        );

        SET @n1 = @@ROWCOUNT;
        SET @inserted_total += @n1;
        SET @msg = CONCAT('[sp_scan_audit_anomalies] login_off_hours: ', @n1, ' nuevas anomalías');
        PRINT @msg;
    END TRY
    BEGIN CATCH
        PRINT CONCAT('[sp_scan_audit_anomalies] ERROR detector login_off_hours: ',
                     ERROR_MESSAGE());
    END CATCH;

    -- -------------------------------------------------------------------------
    -- Detector 2: mass_delete
    -- -------------------------------------------------------------------------
    BEGIN TRY
        DECLARE @n2 INT;
        INSERT INTO ai.audit_anomalies
            (audit_event_id, anomaly_type, severity, score, reason,
             detected_at, verdict, context_json, company_id)
        SELECT
            v.audit_event_id,
            v.anomaly_type,
            v.severity,
            v.base_score,
            v.reason,
            @scan_at,
            'pending',
            JSON_OBJECT(
                'user_name'    : v.user_name,
                'delete_count' : v.delete_count,
                'window_start' : CONVERT(nvarchar(30), v.window_start, 126),
                'schema_name'  : v.schema_name,
                'table_name'   : v.table_name
            ),
            v.company_id
        FROM ai.v_audit_mass_delete AS v
        WHERE v.window_start >= @cutoff
        AND NOT EXISTS (
            SELECT 1 FROM ai.audit_anomalies aa
            WHERE aa.audit_event_id = v.audit_event_id
              AND aa.anomaly_type   = v.anomaly_type
        );

        SET @n2 = @@ROWCOUNT;
        SET @inserted_total += @n2;
        PRINT CONCAT('[sp_scan_audit_anomalies] mass_delete: ', @n2, ' nuevas anomalías');
    END TRY
    BEGIN CATCH
        PRINT CONCAT('[sp_scan_audit_anomalies] ERROR detector mass_delete: ',
                     ERROR_MESSAGE());
    END CATCH;

    -- -------------------------------------------------------------------------
    -- Detector 3: privilege_escalation
    -- -------------------------------------------------------------------------
    BEGIN TRY
        DECLARE @n3 INT;
        INSERT INTO ai.audit_anomalies
            (audit_event_id, anomaly_type, severity, score, reason,
             detected_at, verdict, context_json, company_id)
        SELECT
            v.audit_event_id,
            v.anomaly_type,
            v.severity,
            v.base_score,
            v.reason,
            @scan_at,
            'pending',
            JSON_OBJECT(
                'user_name'  : v.user_name,
                'operation'  : v.operation,
                'table_name' : v.table_name,
                'event_date' : CONVERT(nvarchar(30), v.operation_date, 126)
            ),
            v.company_id
        FROM ai.v_audit_privilege_escalation AS v
        JOIN dbo.audit_ledger AS al ON al.audit_id = v.audit_event_id
        WHERE al.operation_date >= @cutoff
        AND NOT EXISTS (
            SELECT 1 FROM ai.audit_anomalies aa
            WHERE aa.audit_event_id = v.audit_event_id
              AND aa.anomaly_type   = v.anomaly_type
        );

        SET @n3 = @@ROWCOUNT;
        SET @inserted_total += @n3;
        PRINT CONCAT('[sp_scan_audit_anomalies] privilege_escalation: ', @n3, ' nuevas anomalías');
    END TRY
    BEGIN CATCH
        PRINT CONCAT('[sp_scan_audit_anomalies] ERROR detector privilege_escalation: ',
                     ERROR_MESSAGE());
    END CATCH;

    -- -------------------------------------------------------------------------
    -- Detector 4: high_velocity
    -- -------------------------------------------------------------------------
    BEGIN TRY
        DECLARE @n4 INT;
        INSERT INTO ai.audit_anomalies
            (audit_event_id, anomaly_type, severity, score, reason,
             detected_at, verdict, context_json, company_id)
        SELECT
            v.audit_event_id,
            v.anomaly_type,
            v.severity,
            v.base_score,
            v.reason,
            @scan_at,
            'pending',
            JSON_OBJECT(
                'user_name'    : v.user_name,
                'ops_count'    : v.ops_count,
                'window_start' : CONVERT(nvarchar(30), v.window_start, 126)
            ),
            v.company_id
        FROM ai.v_audit_high_velocity AS v
        WHERE v.window_start >= @cutoff
        AND NOT EXISTS (
            SELECT 1 FROM ai.audit_anomalies aa
            WHERE aa.audit_event_id = v.audit_event_id
              AND aa.anomaly_type   = v.anomaly_type
        );

        SET @n4 = @@ROWCOUNT;
        SET @inserted_total += @n4;
        PRINT CONCAT('[sp_scan_audit_anomalies] high_velocity: ', @n4, ' nuevas anomalías');
    END TRY
    BEGIN CATCH
        PRINT CONCAT('[sp_scan_audit_anomalies] ERROR detector high_velocity: ',
                     ERROR_MESSAGE());
    END CATCH;

    -- -------------------------------------------------------------------------
    -- Detector 5: suspicious_table
    -- -------------------------------------------------------------------------
    BEGIN TRY
        DECLARE @n5 INT;
        INSERT INTO ai.audit_anomalies
            (audit_event_id, anomaly_type, severity, score, reason,
             detected_at, verdict, context_json, company_id)
        SELECT
            v.audit_event_id,
            v.anomaly_type,
            v.severity,
            v.base_score,
            v.reason,
            @scan_at,
            'pending',
            JSON_OBJECT(
                'user_name'   : v.user_name,
                'operation'   : v.operation,
                'schema_name' : v.schema_name,
                'table_name'  : v.table_name,
                'event_date'  : CONVERT(nvarchar(30), v.operation_date, 126)
            ),
            v.company_id
        FROM ai.v_audit_suspicious_table AS v
        JOIN dbo.audit_ledger AS al ON al.audit_id = v.audit_event_id
        WHERE al.operation_date >= @cutoff
        AND NOT EXISTS (
            SELECT 1 FROM ai.audit_anomalies aa
            WHERE aa.audit_event_id = v.audit_event_id
              AND aa.anomaly_type   = v.anomaly_type
        );

        SET @n5 = @@ROWCOUNT;
        SET @inserted_total += @n5;
        PRINT CONCAT('[sp_scan_audit_anomalies] suspicious_table: ', @n5, ' nuevas anomalías');
    END TRY
    BEGIN CATCH
        PRINT CONCAT('[sp_scan_audit_anomalies] ERROR detector suspicious_table: ',
                     ERROR_MESSAGE());
    END CATCH;

    -- Resumen final
    DECLARE @summary NVARCHAR(500);
    SET @summary = CONCAT(
        '[sp_scan_audit_anomalies] Scan completado. Total nuevas anomalías: ', @inserted_total,
        ' | Cutoff: ', CONVERT(nvarchar(30), @cutoff, 126)
    );
    PRINT @summary;

    -- Retornar resumen para el job
    SELECT
        @inserted_total     AS new_anomalies,
        @cutoff             AS scan_cutoff,
        @scan_at            AS scanned_at,
        (SELECT COUNT(*) FROM ai.audit_anomalies WHERE verdict = 'pending') AS total_pending,
        (SELECT COUNT(*) FROM ai.audit_anomalies WHERE severity = 'critical' AND verdict = 'pending') AS critical_pending;
END;
GO

PRINT '[V443] Procedimiento ai.sp_scan_audit_anomalies creado OK.';
GO

-- =============================================================================
-- BLOQUE 10: Job SQL Agent — PaverBD_AI_Audit_Anomaly_Scanner
-- =============================================================================
PRINT '[V443] Configurando SQL Agent Job...';
GO

-- Eliminar job anterior si existe (idempotente)
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverBD_AI_Audit_Anomaly_Scanner')
BEGIN
    EXEC msdb.dbo.sp_delete_job
        @job_name = N'PaverBD_AI_Audit_Anomaly_Scanner',
        @delete_unused_schedule = 1;
    PRINT '[V443] Job anterior eliminado para recrear.';
END
GO

BEGIN TRANSACTION;
BEGIN TRY
    -- Crear el job
    EXEC msdb.dbo.sp_add_job
        @job_name        = N'PaverBD_AI_Audit_Anomaly_Scanner',
        @enabled         = 1,
        @description     = N'V443 — Detector anomalías audit_ledger. Ejecuta ai.sp_scan_audit_anomalies(@hours_back=2) cada hora. Parte del pilar IA-Observabilidad PaverOS.',
        @category_name   = N'[Uncategorized (Local)]',
        @owner_login_name = N'sa',
        @notify_level_eventlog = 2;  -- on failure → event log

    -- Añadir step
    EXEC msdb.dbo.sp_add_jobstep
        @job_name          = N'PaverBD_AI_Audit_Anomaly_Scanner',
        @step_name         = N'Scan anomalías audit (2h ventana)',
        @step_id           = 1,
        @subsystem         = N'TSQL',
        @command           = N'
SET NOCOUNT ON;
SET XACT_ABORT ON;
EXEC ai.sp_scan_audit_anomalies @hours_back = 2;
',
        @database_name     = N'PaverBD',
        @on_success_action = 1,  -- quit with success
        @on_fail_action    = 2,  -- quit with failure
        @retry_attempts    = 1,
        @retry_interval    = 5;

    -- Añadir schedule: cada hora
    EXEC msdb.dbo.sp_add_schedule
        @schedule_name      = N'PaverBD_AI_Audit_Anomaly_Scanner_Hourly',
        @freq_type          = 4,   -- daily
        @freq_interval      = 1,
        @freq_subday_type   = 8,   -- hours
        @freq_subday_interval = 1, -- cada 1 hora
        @active_start_time  = 0,
        @active_end_time    = 235959;

    EXEC msdb.dbo.sp_attach_schedule
        @job_name      = N'PaverBD_AI_Audit_Anomaly_Scanner',
        @schedule_name = N'PaverBD_AI_Audit_Anomaly_Scanner_Hourly';

    -- Asignar al servidor local
    EXEC msdb.dbo.sp_add_jobserver
        @job_name   = N'PaverBD_AI_Audit_Anomaly_Scanner',
        @server_name = N'(local)';

    COMMIT TRANSACTION;
    PRINT '[V443] Job PaverBD_AI_Audit_Anomaly_Scanner creado OK.';
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    PRINT CONCAT('[V443] ERROR creando Job: ', ERROR_MESSAGE());
    -- No abortar la migración completa por esto — el job puede recrearse manualmente
END CATCH;
GO

-- =============================================================================
-- BLOQUE 11: Invariante INV-AUDIT-ANOM
-- Anomalías 'critical' con verdict='pending' de más de 24h = violation
-- =============================================================================
PRINT '[V443] Insertando invariante INV-AUDIT-ANOM...';
GO

IF NOT EXISTS (
    SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AUDIT-ANOM'
)
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section,
         biblia_reference, enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-AUDIT-ANOM',
        'Anomalías críticas sin revisar',
        'Ninguna anomalía de severidad critical puede permanecer sin revisión humana más de 24 horas. '
        + 'El pilar IA-Observabilidad exige HITL (Human-in-the-Loop) para decisiones críticas.',
        'security',
        'ADR-008/ADR-010',         -- VARCHAR(20) limit
        N'ADR-008.2 / ADR-010',
        'SQL Server Agent Job PaverBD_AI_Audit_Anomaly_Scanner (cada hora) + revisión manual Director',
        N'SELECT CASE WHEN COUNT(*) = 0 THEN ''PASS'' ELSE ''FAIL'' END AS status,
           COUNT(*) AS violations,
           MAX(detected_at) AS oldest_critical
         FROM ai.audit_anomalies
         WHERE severity = ''critical''
           AND verdict = ''pending''
           AND detected_at < DATEADD(HOUR, -24, SYSUTCDATETIME())',
        'critical',
        1,
        SYSUTCDATETIME()
    );
    PRINT '[V443] Invariante INV-AUDIT-ANOM insertado.';
END
ELSE
BEGIN
    PRINT '[V443] Invariante INV-AUDIT-ANOM ya existe — skip.';
END
GO

-- =============================================================================
-- BLOQUE 12: Trigger audit para ai.audit_anomalies
-- Registrar cambios en audit_ledger automáticamente
-- =============================================================================
IF OBJECT_ID('ai.trg_audit_audit_anomalies', 'TR') IS NOT NULL
    DROP TRIGGER ai.trg_audit_audit_anomalies;
GO

PRINT '[V443] Creando trigger audit para ai.audit_anomalies...';
GO

CREATE TRIGGER ai.trg_audit_audit_anomalies
ON ai.audit_anomalies
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    DECLARE @op VARCHAR(10) =
        CASE
            WHEN EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted) THEN 'UPDATE'
            WHEN EXISTS (SELECT 1 FROM inserted) THEN 'INSERT'
            ELSE 'DELETE'
        END;

    INSERT INTO dbo.audit_ledger
        (table_name, schema_name, operation, user_name, operation_date,
         old_values, new_values, company_id)
    SELECT
        'audit_anomalies',
        'ai',
        @op,
        SYSTEM_USER,
        SYSUTCDATETIME(),
        CASE WHEN @op IN ('UPDATE','DELETE')
             THEN (SELECT TOP 1
                       (SELECT d.audit_event_id, d.anomaly_type, d.severity, d.verdict, d.score
                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
                   FROM deleted d)
             ELSE NULL END,
        CASE WHEN @op IN ('UPDATE','INSERT')
             THEN (SELECT TOP 1
                       (SELECT i.audit_event_id, i.anomaly_type, i.severity, i.verdict, i.score
                        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)
                   FROM inserted i)
             ELSE NULL END,
        COALESCE(
            (SELECT TOP 1 company_id FROM inserted),
            (SELECT TOP 1 company_id FROM deleted)
        );
END;
GO

PRINT '[V443] Trigger trg_audit_audit_anomalies creado OK.';
GO

-- =============================================================================
-- BLOQUE 13: migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '443')
BEGIN
    -- id es IDENTITY INT — no insertar manualmente
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success)
    VALUES (
        '443',
        'V443_ai_audit_anomaly_detector.sql',
        CONVERT(VARCHAR(64),
            HASHBYTES('SHA2_256', N'V443_ai_audit_anomaly_detector'),
            2),
        SYSTEM_USER,
        SYSUTCDATETIME(),
        1
    );
    PRINT '[V443] migration_history insertado (version=443).';
END
ELSE
BEGIN
    PRINT '[V443] migration_history v=443 ya existe — skip.';
END
GO

-- =============================================================================
-- BLOQUE 14: Scan inicial — poblar anomalías históricas (últimas 24h)
-- =============================================================================
PRINT '[V443] Ejecutando scan inicial (24h back)...';
GO

EXEC ai.sp_scan_audit_anomalies @hours_back = 24;
GO

-- =============================================================================
-- BLOQUE 15: Verificación post-flight
-- =============================================================================
PRINT '';
PRINT '=== V443: POST-FLIGHT VERIFICATION ===';
GO

SELECT
    'ai.audit_anomalies'          AS objeto,
    'TABLE'                       AS tipo,
    CAST(COUNT(*) AS NVARCHAR(20)) AS valor
FROM ai.audit_anomalies
UNION ALL
SELECT 'INV-AUDIT-ANOM', 'INVARIANT',
    CAST(is_active AS NVARCHAR(5))
FROM dbo.business_invariants WHERE code = 'INV-AUDIT-ANOM'
UNION ALL
SELECT 'PaverBD_AI_Audit_Anomaly_Scanner', 'JOB',
    CAST(enabled AS NVARCHAR(5))
FROM msdb.dbo.sysjobs WHERE name = 'PaverBD_AI_Audit_Anomaly_Scanner'
UNION ALL
SELECT 'rls_audit_anomalies', 'RLS_POLICY',
    CAST(is_enabled AS NVARCHAR(5))
FROM sys.security_policies WHERE name = 'rls_audit_anomalies';
GO

-- Resumen por severidad
SELECT severity, verdict, COUNT(*) as n
FROM ai.audit_anomalies
GROUP BY severity, verdict
ORDER BY
    CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END,
    verdict;
GO

PRINT '=== V443: AI Audit Anomaly Detector — FIN ===';
PRINT CONVERT(nvarchar(30), SYSUTCDATETIME(), 126);
GO
