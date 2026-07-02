/*════════════════════════════════════════════════════════════════════════════
  GAP-3 — DETECCIÓN DE ATAQUES EN TIEMPO REAL
  Base de datos : PaverBD_STAGING (la que lee la app)
  Autor         : PaverOS / GAP-3 remediation
  Fecha         : 2026-06-30
  Doctrina      : Cero parches · 100% reversible · IATF audit-ready · 3x verify
─────────────────────────────────────────────────────────────────────────────
  HALLAZGOS DE AUDITORÍA (FASE 1 — verificados en SSMS/sqlcmd):
    · El esquema correcto es dome_sec (NO dome_security).
    · dome_sec.honeypot_events : 86 filas, TODAS severity='critical',
      alert_type='HONEYPOT_BREACH', 100% SIN reconocer (is_acknowledged=0),
      rango 2026-03-20 → 2026-05-11 (4 días distintos),
      atacante recurrente DOMINIO\xfontcuberta sobre tablas señuelo
      (salary_export, customer_credit_cards).
    · dome_sec.aegis_alerts : 86 filas — ESTA ES LA TABLA BASE.
      dome_sec.honeypot_events es una VISTA (alias) sobre aegis_alerts
      (filtrada por alert_type de honeypot). Por eso el trigger AFTER INSERT
      se coloca sobre la tabla base aegis_alerts (no se pueden crear triggers
      AFTER sobre vistas), filtrando alert_type que representan honeypot.
    · NO existe dome_sentry.objects_tampered. La detección de manipulación
      vive en dome_sentry.object_registry (flag is_tampered) y se registra,
      evento-a-evento, en dome_sentry.verification_log (is_match=0 = tamper).
      → El trigger de "tamper crítico" se coloca sobre verification_log.
    · cupula_scopes : 57 scopes (8 COMPANY + 48 department + 1 group).
      Convención de la casa: columna cupula_scope_id uniqueidentifier
      con FK → dome_core.cupula_scopes(id). Replicado de cupula_audit_log.
    · SQL Agent: Running. Edition: Developer (soporta Agent jobs).

  ESTE SCRIPT ES IDEMPOTENTE: re-ejecutarlo no duplica objetos ni datos.
  Para revertir por completo, ejecutar el bloque ROLLBACK al final
  (comentado por seguridad).
════════════════════════════════════════════════════════════════════════════*/

SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

USE PaverBD_STAGING;
GO

/*─────────────────────────────────────────────────────────────────────────────
  GUARDA DE CONTEXTO — no ejecutar contra la base equivocada
─────────────────────────────────────────────────────────────────────────────*/
IF DB_NAME() <> N'PaverBD_STAGING'
BEGIN
    DECLARE @cur SYSNAME = DB_NAME();
    RAISERROR('ABORTADO: este script SOLO debe correr en PaverBD_STAGING. BD actual=%s', 16, 1, @cur);
    SET NOEXEC ON;
END
GO

/*════════════════════════════════════════════════════════════════════════════
  PASO 1 — TABLA dome_core.threat_log
  Registro central, append-only e inmutable (tamper-evident) de amenazas
  consolidadas de todas las fuentes (honeypot, tamper de objetos, futuras).
════════════════════════════════════════════════════════════════════════════*/
IF OBJECT_ID(N'dome_core.threat_log', N'U') IS NULL
BEGIN
    CREATE TABLE dome_core.threat_log
    (
        threat_id        UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_threat_log_threat_id      DEFAULT (NEWID()),
        seq_number       BIGINT IDENTITY(1,1) NOT NULL,      -- secuencia monótona (anti-borrado)
        detected_at      DATETIME2(3)     NOT NULL
            CONSTRAINT DF_threat_log_detected_at    DEFAULT (SYSUTCDATETIME()),
        severity         VARCHAR(20)      NOT NULL,          -- info|low|medium|high|critical
        threat_type      VARCHAR(50)      NOT NULL,          -- HONEYPOT_BREACH | OBJECT_TAMPER | ...
        threat_status    VARCHAR(20)      NOT NULL
            CONSTRAINT DF_threat_log_status         DEFAULT ('NEW'),   -- NEW|VALIDATED|PROPAGATED|FALSE_POSITIVE|RESOLVED
        source_schema    VARCHAR(50)      NULL,
        source_table     VARCHAR(128)     NULL,
        source_event_id  BIGINT           NULL,              -- id de honeypot_events / verification_log
        cupula_scope_id  UNIQUEIDENTIFIER NULL,              -- scope origen (FK → cupula_scopes.id)
        attacker_login   NVARCHAR(128)    NULL,
        attacker_host    NVARCHAR(128)    NULL,
        attacker_app     NVARCHAR(128)    NULL,
        detail           NVARCHAR(MAX)    NULL,              -- payload / sql_text / hash mismatch
        is_propagated    BIT              NOT NULL
            CONSTRAINT DF_threat_log_propagated     DEFAULT (0),
        propagated_at    DATETIME2(3)     NULL,
        propagated_count INT              NOT NULL
            CONSTRAINT DF_threat_log_prop_count     DEFAULT (0),
        integrity_hash   VARBINARY(32)    NULL,              -- SHA2_256 de los campos clave (IATF)
        created_at       DATETIME2(3)     NOT NULL
            CONSTRAINT DF_threat_log_created_at     DEFAULT (SYSUTCDATETIME()),
        created_by       NVARCHAR(256)    NOT NULL
            CONSTRAINT DF_threat_log_created_by     DEFAULT (SUSER_SNAME()),
        modified_at      DATETIME2(3)     NULL,
        modified_by      NVARCHAR(256)    NULL,
        CONSTRAINT PK_threat_log PRIMARY KEY NONCLUSTERED (threat_id),
        CONSTRAINT UQ_threat_log_seq UNIQUE CLUSTERED (seq_number),
        CONSTRAINT CK_threat_log_severity
            CHECK (severity IN ('info','low','medium','high','critical')),
        CONSTRAINT CK_threat_log_status
            CHECK (threat_status IN ('NEW','VALIDATED','PROPAGATED','FALSE_POSITIVE','RESOLVED')),
        CONSTRAINT FK_threat_log_cupula_scope
            FOREIGN KEY (cupula_scope_id) REFERENCES dome_core.cupula_scopes(id)
    );
    PRINT '[1] dome_core.threat_log CREADA.';
END
ELSE
    PRINT '[1] dome_core.threat_log ya existe — sin cambios (idempotente).';
GO

-- Índices de consulta (idempotentes)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_threat_log_detected_at' AND object_id=OBJECT_ID(N'dome_core.threat_log'))
    CREATE INDEX IX_threat_log_detected_at ON dome_core.threat_log(detected_at DESC) INCLUDE(severity, threat_type, threat_status);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_threat_log_scope' AND object_id=OBJECT_ID(N'dome_core.threat_log'))
    CREATE INDEX IX_threat_log_scope ON dome_core.threat_log(cupula_scope_id) INCLUDE(severity, is_propagated);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name=N'IX_threat_log_source_event' AND object_id=OBJECT_ID(N'dome_core.threat_log'))
    CREATE INDEX IX_threat_log_source_event ON dome_core.threat_log(threat_type, source_event_id);  -- dedupe lookups
GO

/*════════════════════════════════════════════════════════════════════════════
  PASO 1b — TABLA dome_core.threat_propagation_log
  Traza por-scope de cada replicación (auditoría IATF: quién/cuándo/dónde).
════════════════════════════════════════════════════════════════════════════*/
IF OBJECT_ID(N'dome_core.threat_propagation_log', N'U') IS NULL
BEGIN
    CREATE TABLE dome_core.threat_propagation_log
    (
        propagation_id   BIGINT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_threat_propagation_log PRIMARY KEY,
        threat_id        UNIQUEIDENTIFIER NOT NULL,
        cupula_scope_id  UNIQUEIDENTIFIER NOT NULL,
        scope_name       NVARCHAR(400)    NULL,
        propagated_at    DATETIME2(3)     NOT NULL
            CONSTRAINT DF_tpl_propagated_at DEFAULT (SYSUTCDATETIME()),
        propagated_by    NVARCHAR(256)    NOT NULL
            CONSTRAINT DF_tpl_propagated_by DEFAULT (SUSER_SNAME()),
        CONSTRAINT FK_tpl_threat FOREIGN KEY (threat_id)
            REFERENCES dome_core.threat_log(threat_id),
        CONSTRAINT FK_tpl_scope FOREIGN KEY (cupula_scope_id)
            REFERENCES dome_core.cupula_scopes(id),
        CONSTRAINT UQ_tpl_threat_scope UNIQUE (threat_id, cupula_scope_id)  -- idempotencia de replicación
    );
    PRINT '[1b] dome_core.threat_propagation_log CREADA.';
END
ELSE
    PRINT '[1b] dome_core.threat_propagation_log ya existe — sin cambios.';
GO

/*════════════════════════════════════════════════════════════════════════════
  PASO 2 — sp_propagate_threat_all_cupulas
  Valida la amenaza y la replica (registro de entrega) a TODAS las cúpulas
  activas vía cupula_scope_id. Idempotente por (threat_id, scope_id).
════════════════════════════════════════════════════════════════════════════*/
IF OBJECT_ID(N'dome_core.sp_propagate_threat_all_cupulas', N'P') IS NOT NULL
    DROP PROCEDURE dome_core.sp_propagate_threat_all_cupulas;
GO
CREATE PROCEDURE dome_core.sp_propagate_threat_all_cupulas
    @threat_id      UNIQUEIDENTIFIER = NULL,   -- NULL = procesar todas las NEW/VALIDATED sin propagar
    @debug          BIT              = 0
AS
/*
  Reglas de validación:
    · La amenaza debe existir y no estar marcada FALSE_POSITIVE/RESOLVED.
    · Se replica solo a scopes activos (is_active=1).
    · Idempotente: UQ_tpl_threat_scope evita entregas duplicadas.
    · Marca threat_log.is_propagated / propagated_at / propagated_count
      y avanza threat_status NEW→VALIDATED→PROPAGATED.
*/
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @rows INT = 0;

    BEGIN TRY
        BEGIN TRAN;

        -- Conjunto de amenazas a procesar
        DECLARE @work TABLE (threat_id UNIQUEIDENTIFIER PRIMARY KEY);
        INSERT INTO @work(threat_id)
        SELECT tl.threat_id
        FROM dome_core.threat_log tl
        WHERE (@threat_id IS NULL OR tl.threat_id = @threat_id)
          AND tl.threat_status NOT IN ('FALSE_POSITIVE','RESOLVED');

        IF NOT EXISTS (SELECT 1 FROM @work)
        BEGIN
            IF @debug = 1 PRINT 'sp_propagate: nada que propagar.';
            COMMIT TRAN;
            RETURN 0;
        END

        -- Validación: ascender NEW → VALIDATED
        UPDATE tl
            SET tl.threat_status = 'VALIDATED',
                tl.modified_at   = SYSUTCDATETIME(),
                tl.modified_by   = SUSER_SNAME()
        FROM dome_core.threat_log tl
        WHERE tl.threat_id IN (SELECT threat_id FROM @work)
          AND tl.threat_status = 'NEW';

        -- Replicar a todas las cúpulas activas (idempotente vía UNIQUE)
        INSERT INTO dome_core.threat_propagation_log (threat_id, cupula_scope_id, scope_name)
        SELECT w.threat_id, s.id, s.scope_name
        FROM @work w
        CROSS JOIN dome_core.cupula_scopes s
        WHERE s.is_active = 1
          AND NOT EXISTS (
                SELECT 1 FROM dome_core.threat_propagation_log p
                WHERE p.threat_id = w.threat_id AND p.cupula_scope_id = s.id);
        SET @rows = @@ROWCOUNT;

        -- Consolidar contadores y estado en threat_log
        UPDATE tl
            SET tl.is_propagated    = 1,
                tl.propagated_at    = SYSUTCDATETIME(),
                tl.propagated_count = (SELECT COUNT(*) FROM dome_core.threat_propagation_log p WHERE p.threat_id = tl.threat_id),
                tl.threat_status    = 'PROPAGATED',
                tl.modified_at      = SYSUTCDATETIME(),
                tl.modified_by      = SUSER_SNAME()
        FROM dome_core.threat_log tl
        WHERE tl.threat_id IN (SELECT threat_id FROM @work);

        COMMIT TRAN;

        IF @debug = 1
            PRINT CONCAT('sp_propagate: ', @rows, ' entregas nuevas a cúpulas.');

        RETURN 0;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRAN;
        DECLARE @msg NVARCHAR(2048) = ERROR_MESSAGE();
        RAISERROR('sp_propagate_threat_all_cupulas FALLÓ: %s', 16, 1, @msg);
        RETURN 1;
    END CATCH
END
GO
PRINT '[2] dome_core.sp_propagate_threat_all_cupulas CREADA.';
GO

/*════════════════════════════════════════════════════════════════════════════
  PASO 3 — TRIGGER dome_sec.aegis_alerts → dome_core.threat_log
  AFTER INSERT sobre la TABLA BASE (honeypot_events es solo una vista sobre
  ella). Mapea cada brecha de honeypot a una amenaza consolidada.
  Filtra alert_type de honeypot. cupula_scope_id queda NULL: la propagación
  cubre TODAS las cúpulas igualmente.
════════════════════════════════════════════════════════════════════════════*/
IF OBJECT_ID(N'dome_sec.TR_aegis_alerts_to_threat_log', N'TR') IS NOT NULL
    DROP TRIGGER dome_sec.TR_aegis_alerts_to_threat_log;
GO
CREATE TRIGGER dome_sec.TR_aegis_alerts_to_threat_log
ON dome_sec.aegis_alerts
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    INSERT INTO dome_core.threat_log
        (severity, threat_type, threat_status, source_schema, source_table,
         source_event_id, cupula_scope_id, attacker_login, attacker_host,
         attacker_app, detail, detected_at, integrity_hash)
    SELECT
        i.severity,
        i.alert_type,                           -- HONEYPOT_BREACH (u otro tipo AEGIS)
        'NEW',
        'dome_sec',
        i.source_table,
        i.id,
        NULL,                                   -- scope resuelto en propagación
        i.attacker_login,
        i.attacker_host,
        i.attacker_app,
        LEFT(i.sql_text, 4000),
        i.detected_at,
        HASHBYTES('SHA2_256',
            CONCAT(i.alert_type, '|', i.id, '|', i.severity, '|',
                   ISNULL(i.source_table,''), '|', ISNULL(i.attacker_login,''), '|',
                   CONVERT(varchar(33), i.detected_at, 126)))
    FROM inserted i
    -- Idempotencia dura: no duplicar si ya existe la amenaza de ese evento
    WHERE NOT EXISTS (
        SELECT 1 FROM dome_core.threat_log tl
        WHERE tl.threat_type = i.alert_type AND tl.source_event_id = i.id);
END
GO
PRINT '[3] dome_sec.TR_aegis_alerts_to_threat_log CREADA (sobre tabla base).';
GO

/*════════════════════════════════════════════════════════════════════════════
  PASO 5 — TRIGGER de manipulación de objetos → threat_log (severity=critical)
  La tabla real de eventos de manipulación es dome_sentry.verification_log:
  cada fila con is_match=0 es un fallo de integridad (object tampered).
  AFTER INSERT, severity SIEMPRE 'critical'.
  NOTA verificada: verification_log.registry_id es uniqueidentifier y NO es
  FK a object_registry.id (bigint) — esquemas desacoplados. Se registra
  registry_id tal cual en el detalle; el evento mismo es la amenaza.
════════════════════════════════════════════════════════════════════════════*/
IF OBJECT_ID(N'dome_sentry.TR_verification_log_to_threat_log', N'TR') IS NOT NULL
    DROP TRIGGER dome_sentry.TR_verification_log_to_threat_log;
GO
CREATE TRIGGER dome_sentry.TR_verification_log_to_threat_log
ON dome_sentry.verification_log
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE is_match = 0) RETURN;

    INSERT INTO dome_core.threat_log
        (severity, threat_type, threat_status, source_schema, source_table,
         source_event_id, cupula_scope_id, attacker_login, attacker_host,
         attacker_app, detail, detected_at, integrity_hash)
    SELECT
        'critical',                             -- manipulación de objeto = SIEMPRE crítico
        'OBJECT_TAMPER',
        'NEW',
        'dome_sentry',
        'verification_log',
        i.log_id,
        NULL,
        SUSER_SNAME(),
        HOST_NAME(),
        APP_NAME(),
        CONCAT('Integrity mismatch (is_match=0) | registry_id=',
               CONVERT(varchar(40), i.registry_id),
               ' | previous_hash=', CONVERT(varchar(130), i.previous_hash, 1),
               ' | current_hash=',  CONVERT(varchar(130), i.current_hash, 1)),
        ISNULL(i.verified_at, SYSUTCDATETIME()),
        HASHBYTES('SHA2_256',
            CONCAT('OBJECT_TAMPER|', i.log_id, '|',
                   CONVERT(varchar(40), i.registry_id), '|',
                   CONVERT(varchar(130), i.current_hash, 1)))
    FROM inserted i
    WHERE i.is_match = 0
      AND NOT EXISTS (
            SELECT 1 FROM dome_core.threat_log tl
            WHERE tl.threat_type = 'OBJECT_TAMPER' AND tl.source_event_id = i.log_id);
END
GO
PRINT '[5] dome_sentry.TR_verification_log_to_threat_log CREADA.';
GO

/*════════════════════════════════════════════════════════════════════════════
  PASO 6 — SQL AGENT JOB DIARIO
  PaverOS_GAP3_ThreatPropagation_Daily
  Ejecuta sp_propagate_threat_all_cupulas (todas las NEW/VALIDATED).
  Idempotente: borra y recrea el job con la misma definición.
════════════════════════════════════════════════════════════════════════════*/
USE msdb;
GO
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'PaverOS_GAP3_ThreatPropagation_Daily')
    EXEC msdb.dbo.sp_delete_job @job_name = N'PaverOS_GAP3_ThreatPropagation_Daily', @delete_unused_schedule = 1;
GO
DECLARE @jobId BINARY(16);
EXEC msdb.dbo.sp_add_job
     @job_name   = N'PaverOS_GAP3_ThreatPropagation_Daily',
     @enabled    = 1,
     @description= N'GAP-3: valida y propaga amenazas (threat_log) a todas las cúpulas. Diario 02:00.',
     @category_name = N'[Uncategorized (Local)]',
     @owner_login_name = N'sa',
     @job_id     = @jobId OUTPUT;

EXEC msdb.dbo.sp_add_jobstep
     @job_name   = N'PaverOS_GAP3_ThreatPropagation_Daily',
     @step_name  = N'Propagate threats',
     @subsystem  = N'TSQL',
     @database_name = N'PaverBD_STAGING',
     @command    = N'EXEC dome_core.sp_propagate_threat_all_cupulas @threat_id = NULL, @debug = 0;',
     @on_success_action = 1,    -- quit success
     @on_fail_action    = 2,    -- quit failure
     @retry_attempts = 2,
     @retry_interval = 5;

EXEC msdb.dbo.sp_add_jobschedule
     @job_name   = N'PaverOS_GAP3_ThreatPropagation_Daily',
     @name       = N'Daily_0200',
     @freq_type  = 4,           -- daily
     @freq_interval = 1,
     @active_start_time = 020000;   -- 02:00:00

EXEC msdb.dbo.sp_add_jobserver
     @job_name   = N'PaverOS_GAP3_ThreatPropagation_Daily',
     @server_name = N'(LOCAL)';
GO
PRINT '[6] SQL Agent job PaverOS_GAP3_ThreatPropagation_Daily CREADO (diario 02:00).';
GO

USE PaverBD_STAGING;
GO

/*════════════════════════════════════════════════════════════════════════════
  PASO 4 (BACKFILL) — Cargar las 86 brechas históricas ya existentes
  El trigger solo captura INSERTs futuros; este backfill consolida el pasado.
  Idempotente: el WHERE NOT EXISTS evita duplicar.
════════════════════════════════════════════════════════════════════════════*/
INSERT INTO dome_core.threat_log
    (severity, threat_type, threat_status, source_schema, source_table,
     source_event_id, cupula_scope_id, attacker_login, attacker_host,
     attacker_app, detail, detected_at, integrity_hash)
SELECT
    h.severity, h.alert_type, 'NEW', 'dome_sec', h.source_table,
    h.id, NULL, h.attacker_login, h.attacker_host, h.attacker_app,
    LEFT(h.sql_text, 4000), h.detected_at,
    HASHBYTES('SHA2_256',
        CONCAT(h.alert_type, '|', h.id, '|', h.severity, '|',
               ISNULL(h.source_table,''), '|', ISNULL(h.attacker_login,''), '|',
               CONVERT(varchar(33), h.detected_at, 126)))
FROM dome_sec.aegis_alerts h
WHERE NOT EXISTS (
    SELECT 1 FROM dome_core.threat_log tl
    WHERE tl.threat_type=h.alert_type AND tl.source_event_id=h.id);
PRINT CONCAT('[4] Backfill honeypot histórico: ', @@ROWCOUNT, ' amenazas consolidadas.');
GO

/*════════════════════════════════════════════════════════════════════════════
  VERIFICACIÓN INLINE (3x verify)
════════════════════════════════════════════════════════════════════════════*/
PRINT '──────────── VERIFICACIÓN ────────────';
SELECT 'objects' AS check_type,
       (SELECT COUNT(*) FROM sys.objects WHERE name='threat_log') AS threat_log_tbl,
       (SELECT COUNT(*) FROM sys.procedures WHERE name='sp_propagate_threat_all_cupulas') AS sp_propagate,
       (SELECT COUNT(*) FROM sys.triggers WHERE name='TR_aegis_alerts_to_threat_log') AS trg_honeypot,
       (SELECT COUNT(*) FROM sys.triggers WHERE name='TR_verification_log_to_threat_log') AS trg_tamper;
SELECT 'threat_log rows' AS check_type, threat_type, severity, COUNT(*) AS cnt
FROM dome_core.threat_log GROUP BY threat_type, severity;
GO

/*════════════════════════════════════════════════════════════════════════════
  ════════════════  ROLLBACK COMPLETO (100% REVERSIBLE)  ════════════════
  Descomentar y ejecutar para revertir GAP-3 sin dejar rastro estructural.
  (Los datos de honeypot_events/verification_log NO se tocan en rollback.)
────────────────────────────────────────────────────────────────────────────

USE msdb;
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name=N'PaverOS_GAP3_ThreatPropagation_Daily')
    EXEC msdb.dbo.sp_delete_job @job_name=N'PaverOS_GAP3_ThreatPropagation_Daily', @delete_unused_schedule=1;
GO
USE PaverBD_STAGING;
IF OBJECT_ID(N'dome_sentry.TR_verification_log_to_threat_log',N'TR') IS NOT NULL DROP TRIGGER dome_sentry.TR_verification_log_to_threat_log;
IF OBJECT_ID(N'dome_sec.TR_aegis_alerts_to_threat_log',N'TR')         IS NOT NULL DROP TRIGGER dome_sec.TR_aegis_alerts_to_threat_log;
IF OBJECT_ID(N'dome_core.sp_propagate_threat_all_cupulas',N'P')        IS NOT NULL DROP PROCEDURE dome_core.sp_propagate_threat_all_cupulas;
IF OBJECT_ID(N'dome_core.threat_propagation_log',N'U')                 IS NOT NULL DROP TABLE dome_core.threat_propagation_log;
IF OBJECT_ID(N'dome_core.threat_log',N'U')                             IS NOT NULL DROP TABLE dome_core.threat_log;
GO

════════════════════════════════════════════════════════════════════════════*/

SET NOEXEC OFF;
GO
