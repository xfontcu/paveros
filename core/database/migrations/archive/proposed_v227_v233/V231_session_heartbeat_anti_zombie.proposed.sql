-- MIGRATION V231: SESSION HEARTBEAT & ANTI-ZOMBIE
-- Date: 2026-05-09
-- Purpose: Implementar un sistema de heartbeat IoT para sesiones de operario-maquina
--          y un procedimiento de deteccion/cierre automatico de "sesiones zombie"
--          (sesiones con ended_at NULL que no han recibido heartbeat en el umbral
--          configurado, por defecto 30 segundos segun Biblia Mecanizados).
--          Una sesion zombie contamina los calculos de coste durante semanas
--          si no se detecta y cierra a tiempo.
--
--          DEPENDENCIAS: V228 (material_lots), V229 (work_instructions), V233 (checkout_reasons).
--          V230 (operator_checkin_at, operator_checkout_at) — misma serie, ejecutar antes.
--          Las columnas checkout_reason_id y checkout_reason_codes se asumen presentes.
--
-- Autor: PaverBD Migration System
-- Esquemas objetivo: production.session_heartbeats, production.operator_machine_sessions

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '========================================================';
PRINT 'V231 - Inicio migracion heartbeat anti-zombie';
PRINT 'Fecha: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT '========================================================';
GO

-- ============================================================
-- BLOQUE 1: CREATE TABLE production.session_heartbeats
--           Alta frecuencia: BIGINT IDENTITY, no UUID.
--           Indice clustered en (session_id, heartbeat_at DESC)
--           para lectura eficiente del ultimo heartbeat.
--
--           POLITICA DE RETENCION (documentada):
--           Esta tabla debe purgarse periodicamente. Se recomienda
--           un SQL Server Agent Job diario que elimine registros
--           con heartbeat_at < DATEADD(DAY, -90, SYSUTCDATETIME()).
--           Ejemplo:
--             DELETE TOP(50000) FROM production.session_heartbeats
--             WHERE heartbeat_at < DATEADD(DAY, -90, SYSUTCDATETIME());
--           Ejecutar en batches para no bloquear la tabla.
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.session_heartbeats', 'U') IS NULL
    BEGIN
        CREATE TABLE production.session_heartbeats (
            -- PK BIGINT IDENTITY: maxima velocidad de insercion en tabla de alta frecuencia
            id                  BIGINT        IDENTITY(1,1)   NOT NULL,

            -- FK a la sesion que emite el heartbeat
            session_id          UNIQUEIDENTIFIER               NOT NULL,

            -- Momento exacto de la senyal (UTC)
            heartbeat_at        DATETIME2      NOT NULL  DEFAULT SYSUTCDATETIME(),

            -- Origen de la senyal
            source              NVARCHAR(30)   NOT NULL,

            -- Payload opcional del dispositivo IoT/PLC (JSON libre, max 500 car.)
            -- Ejemplos: {"rpm":3000,"fuerza_N":45.2,"temp_C":68.1}
            signal_payload_json NVARCHAR(500)  NULL,

            -- Calidad de la senyal reportada por el dispositivo
            signal_quality      NVARCHAR(20)   NOT NULL  DEFAULT 'good',

            -- Restricciones
            CONSTRAINT PK_session_heartbeats
                PRIMARY KEY NONCLUSTERED (id),

            CONSTRAINT FK_session_heartbeats_session
                FOREIGN KEY (session_id)
                REFERENCES production.operator_machine_sessions (id),

            CONSTRAINT CK_session_heartbeats_source
                CHECK (source IN ('plc', 'operator_panel', 'iot_sensor', 'watchdog', 'manual')),

            CONSTRAINT CK_session_heartbeats_quality
                CHECK (signal_quality IN ('good', 'degraded', 'bad'))
        );

        -- Indice clustered en (session_id, heartbeat_at DESC):
        -- Optimiza la consulta del heartbeat mas reciente por sesion,
        -- que es la operacion mas frecuente del SP anti-zombie.
        CREATE CLUSTERED INDEX IX_session_heartbeats_session_time
            ON production.session_heartbeats (session_id, heartbeat_at DESC);

        PRINT '[OK] Tabla production.session_heartbeats creada.';
    END
    ELSE
        PRINT '[SKIP] production.session_heartbeats ya existe.';

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 1 - Crear tabla session_heartbeats.';
    THROW;
END CATCH;
GO

-- ============================================================
-- BLOQUE 2: Nuevas columnas en operator_machine_sessions
--           para soporte de heartbeat y estado zombie
-- ============================================================
BEGIN TRY

    -- last_heartbeat_at: denormalizado para evitar subquery costosa en deteccion zombie
    IF COL_LENGTH('production.operator_machine_sessions', 'last_heartbeat_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD last_heartbeat_at DATETIME2 NULL;
        PRINT '[OK] Columna last_heartbeat_at anadida.';
    END
    ELSE
        PRINT '[SKIP] last_heartbeat_at ya existe.';

    -- heartbeat_timeout_seconds: umbral configurable por sesion (Biblia: 30s por defecto)
    IF COL_LENGTH('production.operator_machine_sessions', 'heartbeat_timeout_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD heartbeat_timeout_seconds INT NOT NULL DEFAULT 30;
        PRINT '[OK] Columna heartbeat_timeout_seconds anadida (default 30s).';
    END
    ELSE
        PRINT '[SKIP] heartbeat_timeout_seconds ya existe.';

    -- is_zombie: marcado por sp_detect_and_close_zombie_sessions
    IF COL_LENGTH('production.operator_machine_sessions', 'is_zombie') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD is_zombie BIT NOT NULL DEFAULT 0;
        PRINT '[OK] Columna is_zombie anadida.';
    END
    ELSE
        PRINT '[SKIP] is_zombie ya existe.';

    -- zombie_detected_at: timestamp de cuando el SP detecto la sesion zombie
    IF COL_LENGTH('production.operator_machine_sessions', 'zombie_detected_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD zombie_detected_at DATETIME2 NULL;
        PRINT '[OK] Columna zombie_detected_at anadida.';
    END
    ELSE
        PRINT '[SKIP] zombie_detected_at ya existe.';

    -- zombie_closed_by_system: TRUE si el SP cerro la sesion automaticamente
    IF COL_LENGTH('production.operator_machine_sessions', 'zombie_closed_by_system') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD zombie_closed_by_system BIT NOT NULL DEFAULT 0;
        PRINT '[OK] Columna zombie_closed_by_system anadida.';
    END
    ELSE
        PRINT '[SKIP] zombie_closed_by_system ya existe.';

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 2 - Columnas anti-zombie en operator_machine_sessions.';
    THROW;
END CATCH;
GO

-- ============================================================
-- BLOQUE 3: Trigger AFTER INSERT en session_heartbeats
--           Actualiza last_heartbeat_at en la sesion padre
--           de forma inmediata y eficiente.
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.trg_heartbeat_update_session', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_heartbeat_update_session;

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 3a - Drop trigger trg_heartbeat_update_session.';
    THROW;
END CATCH;
GO

CREATE TRIGGER production.trg_heartbeat_update_session
ON production.session_heartbeats
AFTER INSERT
AS
/*
  Trigger: trg_heartbeat_update_session
  Evento  : AFTER INSERT en production.session_heartbeats
  Proposito: Mantener actualizado el campo denormalizado
             operator_machine_sessions.last_heartbeat_at
             con cada nueva senyal recibida.
             Usa MAX(heartbeat_at) del batch insertado para
             soportar inserciones en bloque desde el watchdog.
  Actualizado en: V231
*/
SET NOCOUNT ON;

BEGIN TRY

    UPDATE oms
    SET    oms.last_heartbeat_at = hb.max_hb
    FROM   production.operator_machine_sessions oms
    INNER JOIN (
        SELECT session_id, MAX(heartbeat_at) AS max_hb
        FROM   inserted
        GROUP BY session_id
    ) hb ON hb.session_id = oms.id
    WHERE  hb.max_hb > ISNULL(oms.last_heartbeat_at, '1900-01-01');

END TRY
BEGIN CATCH
    DECLARE @msg NVARCHAR(2048) = ERROR_MESSAGE();
    RAISERROR('[V231][trg_heartbeat_update_session] Error al actualizar last_heartbeat_at: %s', 10, 1, @msg) WITH LOG;
END CATCH;
GO

PRINT '[OK] Trigger production.trg_heartbeat_update_session creado/actualizado.';
GO

-- ============================================================
-- BLOQUE 4: MERGE checkout_reason_codes — codigo ZOMBIE_TIMEOUT
--           Idempotente: no falla si ya existe.
--           Dependencia: tabla production.checkout_reason_codes
--           creada en V233. Si no existe, este bloque falla
--           con error claro (dependencia explicita).
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.checkout_reason_codes', 'U') IS NOT NULL
    BEGIN
        MERGE production.checkout_reason_codes AS tgt
        USING (
            SELECT
                N'ZOMBIE_TIMEOUT'                           AS code,
                N'Sesion cerrada por timeout heartbeat'     AS description,
                N'other'                                    AS category,
                CAST(1 AS BIT)                              AS is_anomaly,
                CAST(0 AS BIT)                              AS requires_root_cause,
                CAST(1 AS BIT)                              AS generates_predictive_signal,
                3                                           AS severity
        ) AS src ON src.code = tgt.code
        WHEN NOT MATCHED THEN
            INSERT (code, description, category, is_anomaly, requires_root_cause,
                    generates_predictive_signal, severity)
            VALUES (src.code, src.description, src.category, src.is_anomaly,
                    src.requires_root_cause, src.generates_predictive_signal, src.severity);

        PRINT '[OK] Codigo ZOMBIE_TIMEOUT en checkout_reason_codes asegurado (MERGE).';
    END
    ELSE
    BEGIN
        PRINT '[WARN] Tabla production.checkout_reason_codes no existe (dependencia V233 pendiente).';
        PRINT '       El codigo ZOMBIE_TIMEOUT se insertara cuando V233 se haya ejecutado.';
    END

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 4 - MERGE checkout_reason_codes.';
    THROW;
END CATCH;
GO

-- ============================================================
-- BLOQUE 5: SP production.sp_detect_and_close_zombie_sessions
--           Sin parametros — disenado para ser llamado desde
--           SQL Server Agent Job cada 15 segundos.
--           Detecta, cierra y audita sesiones zombie.
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.sp_detect_and_close_zombie_sessions', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_detect_and_close_zombie_sessions;

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 5a - Drop SP sp_detect_and_close_zombie_sessions.';
    THROW;
END CATCH;
GO

CREATE PROCEDURE production.sp_detect_and_close_zombie_sessions
AS
/*
  Procedimiento: sp_detect_and_close_zombie_sessions
  Parametros   : ninguno
  Proposito    : Detectar sesiones "zombie" (abiertas sin heartbeat dentro del
                 umbral configurado) y cerrarlas preventivamente usando como
                 ended_at el ultimo heartbeat conocido.
                 Cada cierre queda registrado en compliance.audit_ledger.
  Retorna      : recuento de sesiones cerradas (@zombies_cerradas INT).
  Uso tipico   : llamar desde SQL Server Agent Job cada 15 segundos.
                 Ver comentario al final del script V231 para DDL del job.
  Actualizado en: V231
*/
SET NOCOUNT ON;

DECLARE @zombies_cerradas   INT  = 0;
DECLARE @zombie_reason_id   INT  = NULL;
DECLARE @ahora              DATETIME2 = SYSUTCDATETIME();

BEGIN TRY

    -- Obtener ID del motivo de cierre zombie (puede ser NULL si V233 no se ejecuto)
    SELECT @zombie_reason_id = id
    FROM   production.checkout_reason_codes
    WHERE  code = 'ZOMBIE_TIMEOUT';

    -- Tabla temporal para capturar las sesiones a cerrar
    -- y reutilizarlas en el INSERT de auditoria sin doble scan
    CREATE TABLE #zombies_detectadas (
        session_id          UNIQUEIDENTIFIER NOT NULL,
        operator_id         UNIQUEIDENTIFIER NOT NULL,
        machine_id          UNIQUEIDENTIFIER NOT NULL,
        last_heartbeat_at   DATETIME2        NULL,
        checkout_reason_id  INT              NULL
    );

    -- Identificar sesiones zombie:
    --   ended_at IS NULL (sesion abierta)
    --   Y (last_heartbeat_at < DATEADD(SECOND, -heartbeat_timeout_seconds, ahora)
    --      O (last_heartbeat_at IS NULL Y started_at < hace 30s))
    INSERT INTO #zombies_detectadas (session_id, operator_id, machine_id,
                                     last_heartbeat_at, checkout_reason_id)
    SELECT
        oms.id,
        oms.operator_id,
        oms.machine_id,
        oms.last_heartbeat_at,
        @zombie_reason_id
    FROM  production.operator_machine_sessions oms
    WHERE oms.ended_at   IS NULL
      AND oms.is_zombie  = 0
      AND (
            -- Caso A: hay heartbeats pero el ultimo supero el timeout
            (    oms.last_heartbeat_at IS NOT NULL
             AND oms.last_heartbeat_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
            OR
            -- Caso B: nunca hubo heartbeat y la sesion lleva mas de heartbeat_timeout_seconds abierta
            (    oms.last_heartbeat_at IS NULL
             AND oms.started_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
          );

    SET @zombies_cerradas = @@ROWCOUNT;

    IF @zombies_cerradas > 0
    BEGIN

        -- Marcar y cerrar las sesiones zombie
        UPDATE oms
        SET
            oms.is_zombie              = 1,
            oms.zombie_detected_at     = @ahora,
            oms.zombie_closed_by_system= 1,
            -- Cierre preventivo: ended_at = ultimo heartbeat conocido
            -- Si no hay heartbeat, se usa @ahora como mejor estimacion
            oms.ended_at               = ISNULL(z.last_heartbeat_at, @ahora),
            oms.operator_checkout_at   = ISNULL(z.last_heartbeat_at, @ahora),
            oms.checkout_reason_id     = z.checkout_reason_id
        FROM  production.operator_machine_sessions oms
        INNER JOIN #zombies_detectadas z ON z.session_id = oms.id;

        -- Auditar cada cierre en compliance.audit_ledger
        INSERT INTO compliance.audit_ledger (
            event_type,
            event_level,
            entity_schema,
            entity_table,
            entity_id,
            event_description,
            event_detail_json,
            recorded_at
        )
        SELECT
            'ZOMBIE_SESSION_CLOSED'                                             AS event_type,
            'WARNING'                                                           AS event_level,
            'production'                                                        AS entity_schema,
            'operator_machine_sessions'                                         AS entity_table,
            CAST(z.session_id AS NVARCHAR(36))                                  AS entity_id,
            'Sesion zombie cerrada automaticamente por timeout de heartbeat'     AS event_description,
            N'{"session_id":"'   + CAST(z.session_id AS NVARCHAR(36))
                + '","operator_id":"' + CAST(z.operator_id AS NVARCHAR(36))
                + '","machine_id":"'  + CAST(z.machine_id  AS NVARCHAR(36))
                + '","last_heartbeat_at":"'
                    + ISNULL(CONVERT(NVARCHAR(30), z.last_heartbeat_at, 126), 'null')
                + '","closed_at":"' + CONVERT(NVARCHAR(30), @ahora, 126)
                + '"}'                                                          AS event_detail_json,
            @ahora                                                              AS recorded_at
        FROM #zombies_detectadas z;

    END

    DROP TABLE #zombies_detectadas;

    -- Devolver recuento para que el Agent Job pueda loguearlo
    SELECT @zombies_cerradas AS zombies_cerradas;

    IF @zombies_cerradas > 0
        PRINT '[sp_detect_zombie] Sesiones zombie cerradas: ' + CAST(@zombies_cerradas AS NVARCHAR(10));
    ELSE
        PRINT '[sp_detect_zombie] Ninguna sesion zombie detectada.';

END TRY
BEGIN CATCH
    IF OBJECT_ID('tempdb..#zombies_detectadas') IS NOT NULL
        DROP TABLE #zombies_detectadas;
    PRINT '[ERROR] sp_detect_and_close_zombie_sessions: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '[OK] SP production.sp_detect_and_close_zombie_sessions creado/actualizado.';
GO

-- ============================================================
-- BLOQUE 6: SP production.sp_session_heartbeat
--           API publica para que PLC, panel operario,
--           sensor IoT y watchdog inserten heartbeats.
--           Detecta tambien "zombie reanimada" (sesion que
--           se habia marcado zombie y vuelve a emitir senyal).
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.sp_session_heartbeat', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_session_heartbeat;

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 6a - Drop SP sp_session_heartbeat.';
    THROW;
END CATCH;
GO

CREATE PROCEDURE production.sp_session_heartbeat
    @session_id UNIQUEIDENTIFIER,
    @source     NVARCHAR(30),
    @payload    NVARCHAR(500) = NULL,
    @quality    NVARCHAR(20)  = NULL
AS
/*
  Procedimiento: sp_session_heartbeat
  Parametros   :
    @session_id : UUID de la sesion que emite el heartbeat
    @source     : origen ('plc','operator_panel','iot_sensor','watchdog','manual')
    @payload    : JSON opcional con datos de proceso (RPM, temperatura, etc.)
    @quality    : calidad de senyal ('good','degraded','bad'). Default: 'good'
  Proposito    : Punto de entrada unico para insertar heartbeats.
                 Si la sesion estaba marcada como zombie y recibe heartbeat,
                 registra el evento "zombie reanimada" en audit_ledger.
  Uso tipico   : llamado por PLC/SCADA cada heartbeat_timeout_seconds/2 para
                 garantizar al menos 1 heartbeat por periodo de deteccion.
  Actualizado en: V231
*/
SET NOCOUNT ON;

DECLARE @is_zombie      BIT;
DECLARE @session_exists BIT = 0;
DECLARE @ahora          DATETIME2 = SYSUTCDATETIME();

BEGIN TRY

    -- Verificar existencia y estado zombie de la sesion
    SELECT @is_zombie = oms.is_zombie,
           @session_exists = 1
    FROM   production.operator_machine_sessions oms
    WHERE  oms.id = @session_id;

    IF @session_exists = 0
    BEGIN
        RAISERROR('[sp_session_heartbeat] session_id %s no existe en operator_machine_sessions.',
                  16, 1, @session_id);
        RETURN;
    END

    -- Insertar heartbeat (el trigger trg_heartbeat_update_session
    -- actualizara last_heartbeat_at automaticamente)
    INSERT INTO production.session_heartbeats
        (session_id, heartbeat_at, source, signal_payload_json, signal_quality)
    VALUES
        (@session_id, @ahora, @source, @payload, ISNULL(@quality, 'good'));

    -- Si la sesion estaba marcada zombie: "zombie reanimada"
    -- Se revierte el marcado zombie y se alerta en auditoria
    IF @is_zombie = 1
    BEGIN

        UPDATE production.operator_machine_sessions
        SET    is_zombie              = 0,
               zombie_detected_at    = NULL,
               zombie_closed_by_system = 0,
               ended_at              = NULL,       -- reabrir sesion
               operator_checkout_at  = NULL
        WHERE  id = @session_id;

        INSERT INTO compliance.audit_ledger (
            event_type,
            event_level,
            entity_schema,
            entity_table,
            entity_id,
            event_description,
            event_detail_json,
            recorded_at
        )
        VALUES (
            'ZOMBIE_SESSION_REANIMATED',
            'WARNING',
            'production',
            'operator_machine_sessions',
            CAST(@session_id AS NVARCHAR(36)),
            'Sesion zombie reanimada: ha recibido un nuevo heartbeat tras el cierre automatico',
            N'{"session_id":"' + CAST(@session_id AS NVARCHAR(36))
                + '","source":"' + @source
                + '","reanimated_at":"' + CONVERT(NVARCHAR(30), @ahora, 126)
                + '"}',
            @ahora
        );

        PRINT '[sp_session_heartbeat] ATENCION: sesion zombie reanimada - ' + CAST(@session_id AS NVARCHAR(36));

    END

END TRY
BEGIN CATCH
    PRINT '[ERROR] sp_session_heartbeat: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '[OK] SP production.sp_session_heartbeat creado/actualizado.';
GO

-- ============================================================
-- BLOQUE 7: Vista production.v_active_sessions_health
--           Dashboard de estado en tiempo real para
--           operaciones y mantenimiento predictivo.
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.v_active_sessions_health', 'V') IS NOT NULL
        DROP VIEW production.v_active_sessions_health;

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 7a - Drop vista v_active_sessions_health.';
    THROW;
END CATCH;
GO

CREATE VIEW production.v_active_sessions_health
AS
/*
  Vista: v_active_sessions_health
  Proposito: Mostrar en tiempo real el estado de todas las sesiones activas
             (ended_at IS NULL) con su salud de heartbeat.
             Pensada para dashboard de operaciones y alertas de mantenimiento
             predictivo.
  Columna status:
    HEALTHY  — sesion activa con heartbeat reciente
    STALE    — heartbeat retrasado pero por debajo del doble del timeout
    ZOMBIE   — ya marcada is_zombie=1 o sin heartbeat > 2x timeout
  Actualizada en: V231
*/
SELECT
    oms.id                                                                          AS session_id,
    s.employee_code                                                                 AS operator_code,
    s.full_name                                                                     AS operator_name,
    m.machine_code,
    m.description                                                                   AS machine_name,
    oms.started_at,
    oms.last_heartbeat_at,
    oms.heartbeat_timeout_seconds,
    oms.is_zombie,

    -- Segundos transcurridos desde el ultimo heartbeat (NULL si nunca hubo)
    DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())                       AS seconds_since_last_heartbeat,

    -- Estado de salud de la sesion
    CASE
        WHEN oms.is_zombie = 1
            THEN 'ZOMBIE'
        WHEN oms.last_heartbeat_at IS NULL
            THEN 'STALE'                    -- nunca ha emitido heartbeat
        WHEN DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())
                > (oms.heartbeat_timeout_seconds * 2)
            THEN 'ZOMBIE'                   -- perdido mas de 2 periodos => zombie inminente
        WHEN DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())
                > oms.heartbeat_timeout_seconds
            THEN 'STALE'
        ELSE 'HEALTHY'
    END                                                                             AS health_status,

    -- Minutos totales de sesion hasta ahora
    ROUND(CAST(DATEDIFF(SECOND, oms.started_at, SYSUTCDATETIME()) AS FLOAT) / 60.0, 1)
                                                                                    AS total_minutes_open,
    oms.role                                                                        AS session_role
FROM       production.operator_machine_sessions oms
INNER JOIN box00_adn.staff                      s  ON s.id  = oms.operator_id
INNER JOIN master.machines                      m  ON m.id  = oms.machine_id
WHERE  oms.ended_at IS NULL;
GO

PRINT '[OK] Vista production.v_active_sessions_health creada/actualizada.';
GO

-- ============================================================
-- RESUMEN FINAL Y NOTA SQL SERVER AGENT JOB
-- ============================================================
PRINT '';
PRINT '========================================================';
PRINT 'V231 - Migracion completada con exito.';
PRINT '--------------------------------------------------------';
PRINT 'CAMBIOS APLICADOS:';
PRINT '  + Tabla: production.session_heartbeats';
PRINT '    (retención recomendada: 90 dias, purga por batch)';
PRINT '  + 5 columnas nuevas en operator_machine_sessions';
PRINT '    (last_heartbeat_at, heartbeat_timeout_seconds,';
PRINT '     is_zombie, zombie_detected_at, zombie_closed_by_system)';
PRINT '  + Trigger: trg_heartbeat_update_session';
PRINT '  + MERGE: checkout_reason_codes ZOMBIE_TIMEOUT';
PRINT '  + SP: production.sp_detect_and_close_zombie_sessions';
PRINT '  + SP: production.sp_session_heartbeat';
PRINT '  + Vista: production.v_active_sessions_health';
PRINT '--------------------------------------------------------';
PRINT 'SQL SERVER AGENT JOB SUGERIDO (cada 15 segundos):';
PRINT '  Nombre  : PaverBD - Detect Zombie Sessions';
PRINT '  Schedule: Every 15 seconds (o minimo cada 30s)';
PRINT '  Paso    :';
PRINT '    EXEC production.sp_detect_and_close_zombie_sessions;';
PRINT '';
PRINT '  DDL de referencia del job (crear manualmente en SSMS):';
PRINT '  -------------------------------------------------------';
PRINT '  -- EXEC msdb.dbo.sp_add_job @job_name = N''PaverBD - Detect Zombie Sessions'';';
PRINT '  -- EXEC msdb.dbo.sp_add_jobstep';
PRINT '  --   @job_name = N''PaverBD - Detect Zombie Sessions'',';
PRINT '  --   @step_name = N''Detectar y cerrar sesiones zombie'',';
PRINT '  --   @subsystem = N''TSQL'',';
PRINT '  --   @database_name = N''PaverBD'',';
PRINT '  --   @command = N''EXEC production.sp_detect_and_close_zombie_sessions;'';';
PRINT '  -- EXEC msdb.dbo.sp_add_schedule';
PRINT '  --   @schedule_name = N''Cada15Segundos'',';
PRINT '  --   @freq_type = 4,         -- diario';
PRINT '  --   @freq_interval = 1,';
PRINT '  --   @freq_subday_type = 2,  -- segundos';
PRINT '  --   @freq_subday_interval = 15;';
PRINT '  -- EXEC msdb.dbo.sp_attach_schedule';
PRINT '  --   @job_name = N''PaverBD - Detect Zombie Sessions'',';
PRINT '  --   @schedule_name = N''Cada15Segundos'';';
PRINT '  -- EXEC msdb.dbo.sp_add_jobserver';
PRINT '  --   @job_name = N''PaverBD - Detect Zombie Sessions'';';
PRINT '========================================================';
PRINT 'Fin V231: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
GO
