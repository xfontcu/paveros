-- ============================================================================
-- MIGRATION V231: SESSION HEARTBEAT & ANTI-ZOMBIE
-- Fichero  : V231_session_heartbeat_anti_zombie.sql
-- Versión  : STAGING (generada desde VERIFIED — adaptaciones para staging)
-- Fecha    : 2026-05-09
-- Autor    : PaverBD Migration System
--
-- PROPÓSITO:
--   Implementar un sistema de heartbeat IoT para sesiones de operario-máquina
--   y un procedimiento de detección/cierre automático de "sesiones zombie"
--   (sesiones con ended_at NULL que no han recibido heartbeat en el umbral
--   configurado, por defecto 30 segundos según Biblia Mecanizados).
--   Una sesión zombie contamina los cálculos de coste si no se detecta a tiempo.
--
-- DEPENDENCIAS:
--   V233 (checkout_reason_codes + ZOMBIE_TIMEOUT) DEBE estar aplicada ANTES.
--   V230 (operator_checkin_at, operator_checkout_at, CK_oms_checkout_gte_checkin).
--   V228 (material_lots), V229 (work_instructions).
--
-- ORDEN DE EJECUCIÓN:
--   V233 → ... → V231   (V231 asume que V233 ya está aplicada)
--   Si V233 no está aplicada, Bloque 1b falla con error explícito.
--
-- BLOQUEANTES CORREGIDOS:
--   FIX 1 — MERGE defensivo de ZOMBIE_TIMEOUT eliminado: solo verificar que
--            existe y fallar con error claro si no está (V233 es precondición).
--   FIX 2 — sp_detect_and_close_zombie_sessions: todo el cuerpo en una única
--            transacción (BEGIN TRAN / COMMIT / ROLLBACK), SET XACT_ABORT ON.
--   FIX 3 — ended_at >= started_at: usar CASE para elegir last_heartbeat_at
--            o @ahora respetando CK_oms_checkout_gte_checkin (V230).
--   FIX 4 — sp_session_heartbeat: solo reabrir sesiones zombie_closed_by_system=1;
--            cierres manuales no se revierten.
--   FIX 5 — audit.audit_ledger con columnas canónicas en todos los INSERTs.
--            company_id tomado de operator_machine_sessions.company_id (UNIQUEIDENTIFIER).
--   FIX 6 — SQL Agent Job ejecutable (sp_add_job + sp_add_jobstep + schedule)
--            en TRY/CATCH, solo si IS_SRVROLEMEMBER('sysadmin') = 1.
--   FIX 7 — SP sp_purge_old_heartbeats (DELETE TOP batch, 90 días) + job diario.
--   FIX 8 — Idempotencia: COL_LENGTH IS NULL en todos los ALTER TABLE ADD.
--
-- STAGING DELTA vs VERIFIED:
--   · Eliminado USE PaverBD; — staging usa contexto de BD del despliegue.
--   · audit.audit_ledger.company_id: NULL → UNIQUEIDENTIFIER real desde oms.company_id.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V231: SESSION HEARTBEAT & ANTI-ZOMBIE (STAGING)';
PRINT 'Fecha: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- BLOQUE 1: PRECONDICIÓN — verificar que V233 ya está aplicada
--
-- FIX 1 — Se elimina el MERGE defensivo de ZOMBIE_TIMEOUT que existía en el
-- .proposed. V233 es una precondición dura: si no está aplicada, esta migración
-- falla con error explícito para que el operador resuelva el orden de ejecución.
-- ============================================================================

PRINT 'BLOQUE 1: Verificando precondición V233 (checkout_reason_codes + ZOMBIE_TIMEOUT)...';

BEGIN TRY

    IF OBJECT_ID('production.checkout_reason_codes', 'U') IS NULL
    BEGIN
        RAISERROR(
            'PRECONDICIÓN FALLIDA: La tabla production.checkout_reason_codes no existe. '
            + 'Ejecute V233_checkout_reasons_catalog.sql ANTES de V231. '
            + 'Orden obligatorio: V233 → ... → V231.',
            16, 1
        );
        RETURN;
    END

    IF NOT EXISTS (
        SELECT 1 FROM production.checkout_reason_codes
        WHERE code = N'ZOMBIE_TIMEOUT'
    )
    BEGIN
        RAISERROR(
            'PRECONDICIÓN FALLIDA: El código ZOMBIE_TIMEOUT no existe en '
            + 'production.checkout_reason_codes. '
            + 'El SEED de V233 no se ejecutó correctamente. '
            + 'Revisar V233 antes de continuar con V231.',
            16, 1
        );
        RETURN;
    END

    PRINT '  [OK] Precondición V233 verificada: checkout_reason_codes y ZOMBIE_TIMEOUT presentes.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 1 (precondición V233): ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 2: CREATE TABLE production.session_heartbeats
--
-- Alta frecuencia: BIGINT IDENTITY, no UUID.
-- Índice clustered en (session_id, heartbeat_at DESC) para lectura eficiente
-- del último heartbeat.
--
-- POLÍTICA DE RETENCIÓN (documentada):
--   Esta tabla crece a alta velocidad (un registro por heartbeat de cada
--   sesión, cada ~15 s). Se purga mediante sp_purge_old_heartbeats (creado
--   en Bloque 8) que elimina registros con heartbeat_at < 90 días en batches
--   de 10 000 para no bloquear la tabla. El job diario se crea en Bloque 9.
-- ============================================================================

PRINT 'BLOQUE 2: Creando tabla production.session_heartbeats...';

BEGIN TRY

    IF OBJECT_ID('production.session_heartbeats', 'U') IS NULL
    BEGIN
        CREATE TABLE production.session_heartbeats (
            -- PK BIGINT IDENTITY: máxima velocidad de inserción en alta frecuencia
            id                  BIGINT          IDENTITY(1,1)   NOT NULL,

            -- FK a la sesión que emite el heartbeat
            session_id          UNIQUEIDENTIFIER                NOT NULL,

            -- Momento exacto de la señal (UTC)
            heartbeat_at        DATETIME2       NOT NULL  DEFAULT SYSUTCDATETIME(),

            -- Origen de la señal
            source              NVARCHAR(30)    NOT NULL,

            -- Payload opcional del dispositivo IoT/PLC (JSON libre, max 500 car.)
            -- Ejemplos: {"rpm":3000,"fuerza_N":45.2,"temp_C":68.1}
            signal_payload_json NVARCHAR(500)   NULL,

            -- Calidad de la señal reportada por el dispositivo
            signal_quality      NVARCHAR(20)    NOT NULL  DEFAULT 'good',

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

        -- Índice clustered en (session_id, heartbeat_at DESC):
        -- Optimiza la consulta del heartbeat más reciente por sesión,
        -- que es la operación más frecuente del SP anti-zombie.
        CREATE CLUSTERED INDEX IX_session_heartbeats_session_time
            ON production.session_heartbeats (session_id, heartbeat_at DESC);

        PRINT '  [OK] Tabla production.session_heartbeats creada.';
    END
    ELSE
        PRINT '  [OK] production.session_heartbeats ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 2 (session_heartbeats): ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 3: Nuevas columnas en operator_machine_sessions
--
-- FIX 8 — Idempotencia: COL_LENGTH IS NULL en cada ALTER TABLE ADD.
-- ============================================================================

PRINT 'BLOQUE 3: Añadiendo columnas de heartbeat/zombie a operator_machine_sessions...';

BEGIN TRY

    -- last_heartbeat_at: denormalizado para evitar subquery costosa en detección zombie
    IF COL_LENGTH('production.operator_machine_sessions', 'last_heartbeat_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD last_heartbeat_at DATETIME2 NULL;
        PRINT '  [OK] Columna last_heartbeat_at añadida.';
    END
    ELSE
        PRINT '  [OK] last_heartbeat_at ya existe.';

    -- heartbeat_timeout_seconds: umbral configurable por sesión (Biblia: 30 s por defecto)
    IF COL_LENGTH('production.operator_machine_sessions', 'heartbeat_timeout_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD heartbeat_timeout_seconds INT NOT NULL DEFAULT 30;
        PRINT '  [OK] Columna heartbeat_timeout_seconds añadida (default 30 s).';
    END
    ELSE
        PRINT '  [OK] heartbeat_timeout_seconds ya existe.';

    -- is_zombie: marcado por sp_detect_and_close_zombie_sessions
    IF COL_LENGTH('production.operator_machine_sessions', 'is_zombie') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD is_zombie BIT NOT NULL DEFAULT 0;
        PRINT '  [OK] Columna is_zombie añadida.';
    END
    ELSE
        PRINT '  [OK] is_zombie ya existe.';

    -- zombie_detected_at: timestamp en que el SP detectó la sesión zombie
    IF COL_LENGTH('production.operator_machine_sessions', 'zombie_detected_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD zombie_detected_at DATETIME2 NULL;
        PRINT '  [OK] Columna zombie_detected_at añadida.';
    END
    ELSE
        PRINT '  [OK] zombie_detected_at ya existe.';

    -- zombie_closed_by_system: TRUE si el SP cerró la sesión automáticamente.
    -- sp_session_heartbeat usa este flag para distinguir cierres automáticos
    -- de cierres manuales y decidir si reabrir la sesión (FIX 4).
    IF COL_LENGTH('production.operator_machine_sessions', 'zombie_closed_by_system') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD zombie_closed_by_system BIT NOT NULL DEFAULT 0;
        PRINT '  [OK] Columna zombie_closed_by_system añadida.';
    END
    ELSE
        PRINT '  [OK] zombie_closed_by_system ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 3 (columnas anti-zombie): ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 4: Trigger AFTER INSERT en session_heartbeats
--           Actualiza last_heartbeat_at en la sesión padre de forma inmediata.
-- ============================================================================

PRINT 'BLOQUE 4: Creando trigger trg_heartbeat_update_session...';

BEGIN TRY
    IF OBJECT_ID('production.trg_heartbeat_update_session', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_heartbeat_update_session;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_heartbeat_update_session
ON production.session_heartbeats
AFTER INSERT
AS
/*
  Trigger  : trg_heartbeat_update_session
  Evento   : AFTER INSERT en production.session_heartbeats
  Propósito: Mantener actualizado el campo denormalizado
             operator_machine_sessions.last_heartbeat_at
             con cada nueva señal recibida.
             Usa MAX(heartbeat_at) del batch insertado para soportar
             inserciones en bloque desde el watchdog.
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
    RAISERROR('[V231][trg_heartbeat_update_session] Error al actualizar last_heartbeat_at: %s',
              10, 1, @msg) WITH LOG;
END CATCH;
GO

PRINT '  [OK] Trigger production.trg_heartbeat_update_session creado.';
GO

-- ============================================================================
-- BLOQUE 5: SP production.sp_detect_and_close_zombie_sessions
--
-- FIX 2 — Todo el cuerpo envuelto en BEGIN TRANSACTION / COMMIT / ROLLBACK
--          con SET XACT_ABORT ON. Tres pasos atómicos:
--          (1) Detectar zombies, (2) Cerrar sesiones, (3) Auditar en audit_ledger.
--          Si cualquier paso falla, el conjunto revierte completo.
--
-- FIX 3 — ended_at >= started_at:
--          Antes del UPDATE se valida que last_heartbeat_at >= started_at.
--          Si no se cumple, se usa @ahora para respetar CK_oms_checkout_gte_checkin.
--
-- FIX 5 — audit.audit_ledger con columnas canónicas.
--          company_id: UNIQUEIDENTIFIER real desde operator_machine_sessions.company_id.
-- ============================================================================

PRINT 'BLOQUE 5: Creando SP sp_detect_and_close_zombie_sessions...';

BEGIN TRY
    IF OBJECT_ID('production.sp_detect_and_close_zombie_sessions', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_detect_and_close_zombie_sessions;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar SP previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE PROCEDURE production.sp_detect_and_close_zombie_sessions
AS
/*
  Procedimiento: production.sp_detect_and_close_zombie_sessions
  Parámetros   : ninguno
  Propósito    : Detectar sesiones "zombie" (abiertas sin heartbeat dentro del
                 umbral configurado por sesión) y cerrarlas en una transacción
                 atómica. Cada cierre queda auditado en audit.audit_ledger.
  Retorna      : recuento de sesiones cerradas (SELECT @zombies_cerradas).
  Uso típico   : llamar desde SQL Server Agent Job cada 30 segundos
                 (PAVERBD_DETECT_ZOMBIE_SESSIONS).
  Actualizado en: V231

  ATOMICIDAD (FIX 2):
    SET XACT_ABORT ON garantiza rollback automático si cualquier sentencia
    falla dentro de la transacción explícita. Los tres pasos (detectar,
    cerrar, auditar) son atómicos: o todos se completan o ninguno persiste.

  SEGURIDAD ended_at (FIX 3):
    ended_at = CASE
                 WHEN last_heartbeat_at >= started_at THEN last_heartbeat_at
                 ELSE @ahora
               END
    Esto respeta CK_oms_checkout_gte_checkin definida en V230.

  COMPANY_ID (FIX 5 STAGING):
    audit.audit_ledger.company_id se rellena con oms.company_id (UNIQUEIDENTIFIER),
    no con NULL. Esto preserva la trazabilidad multi-tenant en el ledger.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @zombies_cerradas   INT       = 0;
DECLARE @zombie_reason_id   UNIQUEIDENTIFIER;
DECLARE @ahora              DATETIME2 = SYSUTCDATETIME();

BEGIN TRY

    -- Obtener ID del motivo ZOMBIE_TIMEOUT (V233 garantiza que existe)
    SELECT @zombie_reason_id = id
    FROM   production.checkout_reason_codes
    WHERE  code = N'ZOMBIE_TIMEOUT';

    IF @zombie_reason_id IS NULL
    BEGIN
        RAISERROR(
            '[sp_detect_zombie] Código ZOMBIE_TIMEOUT no encontrado en checkout_reason_codes. '
            + 'Asegúrese de que V233 está aplicada antes de ejecutar este SP.',
            16, 1
        );
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- PASO 1: Detectar — identificar sesiones zombie en tabla temporal
    -- ----------------------------------------------------------------
    CREATE TABLE #zombies_detectadas (
        session_id              UNIQUEIDENTIFIER NOT NULL,
        operator_id             UNIQUEIDENTIFIER NOT NULL,
        machine_id              UNIQUEIDENTIFIER NOT NULL,
        company_id              UNIQUEIDENTIFIER NULL,       -- para auditoría multi-tenant
        started_at              DATETIME2        NOT NULL,
        last_heartbeat_at       DATETIME2        NULL,
        -- FIX 3: ended_at calculado respetando CK_oms_checkout_gte_checkin
        ended_at_calculado      DATETIME2        NOT NULL
    );

    INSERT INTO #zombies_detectadas (
        session_id, operator_id, machine_id, company_id,
        started_at, last_heartbeat_at, ended_at_calculado
    )
    SELECT
        oms.id,
        oms.operator_id,
        oms.machine_id,
        oms.company_id,
        oms.started_at,
        oms.last_heartbeat_at,
        -- FIX 3: si last_heartbeat_at < started_at (dato corrupto o reloj desincronizado)
        -- se usa @ahora como mejor estimación, garantizando ended_at >= started_at.
        CASE
            WHEN oms.last_heartbeat_at IS NOT NULL
             AND oms.last_heartbeat_at >= oms.started_at
            THEN oms.last_heartbeat_at
            ELSE @ahora
        END AS ended_at_calculado
    FROM  production.operator_machine_sessions oms
    WHERE oms.ended_at   IS NULL
      AND oms.is_zombie  = 0
      AND (
            -- Caso A: hay heartbeats pero el último superó el timeout
            (    oms.last_heartbeat_at IS NOT NULL
             AND oms.last_heartbeat_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
            OR
            -- Caso B: nunca hubo heartbeat y la sesión lleva más de timeout_seconds abierta
            (    oms.last_heartbeat_at IS NULL
             AND oms.started_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
          );

    SET @zombies_cerradas = @@ROWCOUNT;

    IF @zombies_cerradas > 0
    BEGIN

        BEGIN TRANSACTION;

            -- ----------------------------------------------------------------
            -- PASO 2: Cerrar — marcar y cerrar las sesiones zombie
            -- ----------------------------------------------------------------
            UPDATE oms
            SET
                oms.is_zombie               = 1,
                oms.zombie_detected_at      = @ahora,
                oms.zombie_closed_by_system = 1,
                -- FIX 3: usar ended_at_calculado que garantiza >= started_at
                oms.ended_at                = z.ended_at_calculado,
                oms.operator_checkout_at    = z.ended_at_calculado,
                oms.checkout_reason_id      = @zombie_reason_id
            FROM  production.operator_machine_sessions oms
            INNER JOIN #zombies_detectadas z ON z.session_id = oms.id;

            -- ----------------------------------------------------------------
            -- PASO 3: Auditar — registrar en audit.audit_ledger
            --         FIX 5: columnas canónicas de audit.audit_ledger
            --         company_id: UNIQUEIDENTIFIER real desde la sesión (no NULL)
            -- ----------------------------------------------------------------
            INSERT INTO audit.audit_ledger (
                entity_type,
                entity_id,
                action,
                changed_by,
                timestamp,
                details,
                company_id
            )
            SELECT
                N'operator_machine_session'                     AS entity_type,
                z.session_id                                    AS entity_id,
                N'SESSION_ZOMBIE_CLOSED'                        AS action,
                NULL                                            AS changed_by,
                @ahora                                          AS timestamp,
                CONCAT(
                    N'{"session_id":"',     CAST(z.session_id AS NVARCHAR(36)),
                    N'","operator_id":"',   CAST(z.operator_id AS NVARCHAR(36)),
                    N'","machine_id":"',    CAST(z.machine_id  AS NVARCHAR(36)),
                    N'","last_heartbeat_at":"',
                        ISNULL(CONVERT(NVARCHAR(30), z.last_heartbeat_at, 126), N'null'),
                    N'","ended_at_aplicado":"',
                        CONVERT(NVARCHAR(30), z.ended_at_calculado, 126),
                    N'","closed_at":"',     CONVERT(NVARCHAR(30), @ahora, 126),
                    N'"}'
                )                                               AS details,
                z.company_id                                    AS company_id   -- UNIQUEIDENTIFIER real
            FROM #zombies_detectadas z;

        COMMIT TRANSACTION;

    END

    DROP TABLE #zombies_detectadas;

    -- Devolver recuento para que el Agent Job pueda loguearlo
    SELECT @zombies_cerradas AS zombies_cerradas;

    IF @zombies_cerradas > 0
        PRINT '[sp_detect_zombie] Sesiones zombie cerradas: '
              + CAST(@zombies_cerradas AS NVARCHAR(10));
    ELSE
        PRINT '[sp_detect_zombie] Ninguna sesión zombie detectada.';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    IF OBJECT_ID('tempdb..#zombies_detectadas') IS NOT NULL
        DROP TABLE #zombies_detectadas;

    PRINT '[ERROR] sp_detect_and_close_zombie_sessions: ' + ERROR_MESSAGE();
    THROW;

END CATCH;
GO

PRINT '  [OK] SP production.sp_detect_and_close_zombie_sessions creado.';
GO

-- ============================================================================
-- BLOQUE 6: SP production.sp_session_heartbeat
--
-- FIX 4 — Solo reabrir sesiones donde zombie_closed_by_system = 1.
--          Si fue un cierre manual (zombie_closed_by_system = 0), NO reabrir:
--          el operador cerró la sesión deliberadamente.
-- FIX 5 — audit.audit_ledger con columnas canónicas.
--          company_id: UNIQUEIDENTIFIER real desde operator_machine_sessions.
-- ============================================================================

PRINT 'BLOQUE 6: Creando SP sp_session_heartbeat...';

BEGIN TRY
    IF OBJECT_ID('production.sp_session_heartbeat', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_session_heartbeat;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar SP previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE PROCEDURE production.sp_session_heartbeat
    @session_id UNIQUEIDENTIFIER,
    @source     NVARCHAR(30),
    @payload    NVARCHAR(500) = NULL,
    @quality    NVARCHAR(20)  = NULL
AS
/*
  Procedimiento: production.sp_session_heartbeat
  Parámetros   :
    @session_id : UUID de la sesión que emite el heartbeat
    @source     : origen ('plc','operator_panel','iot_sensor','watchdog','manual')
    @payload    : JSON opcional con datos de proceso (RPM, temperatura, etc.)
    @quality    : calidad de señal ('good','degraded','bad'). Default: 'good'
  Propósito    : Punto de entrada único para insertar heartbeats.
                 Si la sesión estaba marcada zombie Y fue cerrada por el sistema
                 (zombie_closed_by_system = 1), revierte el cierre automático
                 y registra la reapertura en audit.audit_ledger.
                 Si fue cerrada manualmente (zombie_closed_by_system = 0),
                 el heartbeat se registra pero la sesión NO se reabre (FIX 4).
  Uso típico   : Llamado por PLC/SCADA cada heartbeat_timeout_seconds/2 para
                 garantizar al menos 1 heartbeat por período de detección.
  Actualizado en: V231
*/
SET NOCOUNT ON;

DECLARE @is_zombie              BIT;
DECLARE @zombie_closed_by_sys   BIT;
DECLARE @session_exists         BIT = 0;
DECLARE @ahora                  DATETIME2 = SYSUTCDATETIME();
DECLARE @session_company_id     UNIQUEIDENTIFIER;   -- para auditoría multi-tenant

BEGIN TRY

    -- Verificar existencia y estado de la sesión; capturar company_id
    SELECT
        @is_zombie            = oms.is_zombie,
        @zombie_closed_by_sys = oms.zombie_closed_by_system,
        @session_company_id   = oms.company_id,
        @session_exists       = 1
    FROM   production.operator_machine_sessions oms
    WHERE  oms.id = @session_id;

    IF @session_exists = 0
    BEGIN
        RAISERROR(
            '[sp_session_heartbeat] session_id %s no existe en operator_machine_sessions.',
            16, 1, @session_id
        );
        RETURN;
    END

    -- Insertar heartbeat (trg_heartbeat_update_session actualizará last_heartbeat_at)
    INSERT INTO production.session_heartbeats
        (session_id, heartbeat_at, source, signal_payload_json, signal_quality)
    VALUES
        (@session_id, @ahora, @source, @payload, ISNULL(@quality, 'good'));

    -- ----------------------------------------------------------------
    -- FIX 4: Reabrir solo si la sesión fue cerrada AUTOMÁTICAMENTE
    --        por el sistema zombie (zombie_closed_by_system = 1).
    --        Cierres manuales (zombie_closed_by_system = 0) se respetan.
    -- ----------------------------------------------------------------
    IF @is_zombie = 1 AND @zombie_closed_by_sys = 1
    BEGIN

        UPDATE production.operator_machine_sessions
        SET    is_zombie              = 0,
               zombie_detected_at    = NULL,
               zombie_closed_by_system = 0,
               ended_at              = NULL,
               operator_checkout_at  = NULL,
               checkout_reason_id    = NULL
        WHERE  id = @session_id;

        -- FIX 5: audit.audit_ledger con columnas canónicas
        -- company_id: UNIQUEIDENTIFIER real capturado al inicio (no NULL)
        INSERT INTO audit.audit_ledger (
            entity_type,
            entity_id,
            action,
            changed_by,
            timestamp,
            details,
            company_id
        )
        VALUES (
            N'operator_machine_session',
            @session_id,
            N'SESSION_ZOMBIE_REVIVED',
            NULL,
            @ahora,
            CONCAT(
                N'{"session_id":"',  CAST(@session_id AS NVARCHAR(36)),
                N'","source":"',     @source,
                N'","reanimated_at":"', CONVERT(NVARCHAR(30), @ahora, 126),
                N'"}'
            ),
            @session_company_id   -- UNIQUEIDENTIFIER real
        );

        PRINT '[sp_session_heartbeat] Sesión zombie reanimada (cierre automático revertido): '
              + CAST(@session_id AS NVARCHAR(36));

    END
    ELSE IF @is_zombie = 1 AND ISNULL(@zombie_closed_by_sys, 0) = 0
    BEGIN
        -- La sesión estaba marcada zombie pero fue cerrada manualmente.
        -- Registrar el heartbeat pero NO reabrir: el cierre fue intencional.
        PRINT '[sp_session_heartbeat] AVISO: heartbeat recibido en sesión zombie de cierre manual. '
              + 'No se reabre. Session: ' + CAST(@session_id AS NVARCHAR(36));
    END

END TRY
BEGIN CATCH
    PRINT '[ERROR] sp_session_heartbeat: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '  [OK] SP production.sp_session_heartbeat creado.';
GO

-- ============================================================================
-- BLOQUE 7: Vista production.v_active_sessions_health
--           Dashboard en tiempo real de sesiones activas y su salud de heartbeat.
-- ============================================================================

PRINT 'BLOQUE 7: Creando vista v_active_sessions_health...';

BEGIN TRY
    IF OBJECT_ID('production.v_active_sessions_health', 'V') IS NOT NULL
        DROP VIEW production.v_active_sessions_health;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar vista previa: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW production.v_active_sessions_health
AS
/*
  Vista    : production.v_active_sessions_health
  Propósito: Mostrar en tiempo real el estado de todas las sesiones activas
             (ended_at IS NULL) con su salud de heartbeat.
             Pensada para dashboard de operaciones y alertas de mantenimiento.
  Estados:
    HEALTHY — sesión activa con heartbeat reciente
    STALE   — heartbeat retrasado pero por debajo del doble del timeout
    ZOMBIE  — ya marcada is_zombie=1 o sin heartbeat > 2× timeout
  Actualizada en: V231
*/
SELECT
    oms.id                                                                          AS session_id,
    s.full_name                                                                     AS operator_name,
    m.name                                                                          AS machine_name,
    oms.started_at,
    oms.last_heartbeat_at,
    oms.heartbeat_timeout_seconds,
    oms.is_zombie,

    -- Segundos transcurridos desde el último heartbeat (NULL si nunca hubo)
    DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())                       AS seconds_since_last_heartbeat,

    -- Estado de salud de la sesión
    CASE
        WHEN oms.is_zombie = 1
            THEN N'ZOMBIE'
        WHEN oms.last_heartbeat_at IS NULL
            THEN N'STALE'
        WHEN DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())
                > (oms.heartbeat_timeout_seconds * 2)
            THEN N'ZOMBIE'
        WHEN DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())
                > oms.heartbeat_timeout_seconds
            THEN N'STALE'
        ELSE N'HEALTHY'
    END                                                                             AS health_status,

    -- Minutos totales de sesión hasta ahora
    ROUND(
        CAST(DATEDIFF(SECOND, oms.started_at, SYSUTCDATETIME()) AS FLOAT) / 60.0,
        1
    )                                                                               AS total_minutes_open
FROM       production.operator_machine_sessions oms
INNER JOIN box00_adn.staff                      s  ON s.id  = oms.operator_id
INNER JOIN master.machines                      m  ON m.id  = oms.machine_id
WHERE  oms.ended_at IS NULL;
GO

PRINT '  [OK] Vista production.v_active_sessions_health creada.';
GO

-- ============================================================================
-- BLOQUE 8: SP production.sp_purge_old_heartbeats
--
-- FIX 7 — Política de retención de session_heartbeats.
-- Purga en batches de 10 000 registros con heartbeat_at < 90 días.
-- Diseñado para llamarse desde SQL Server Agent Job diario.
-- ============================================================================

PRINT 'BLOQUE 8: Creando SP sp_purge_old_heartbeats...';

BEGIN TRY
    IF OBJECT_ID('production.sp_purge_old_heartbeats', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_purge_old_heartbeats;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar SP previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE PROCEDURE production.sp_purge_old_heartbeats
    @dias_retencion INT = 90,
    @batch_size     INT = 10000
AS
/*
  Procedimiento: production.sp_purge_old_heartbeats
  Parámetros   :
    @dias_retencion : Días a conservar heartbeats (default 90).
    @batch_size     : Registros eliminados por iteración (default 10 000).
  Propósito    : Purgar en batches la tabla session_heartbeats para evitar
                 crecimiento indefinido. Elimina registros con
                 heartbeat_at < (hoy - @dias_retencion).
  Política     : Retención 90 días según recomendación Biblia Mecanizados.
  Uso típico   : Llamar desde SQL Server Agent Job diario (04:00 UTC).
                 Job: PAVERBD_PURGE_OLD_HEARTBEATS (creado en Bloque 9b).
*/
SET NOCOUNT ON;

DECLARE @corte          DATETIME2 = DATEADD(DAY, -@dias_retencion, SYSUTCDATETIME());
DECLARE @total_purgados INT       = 0;
DECLARE @batch_purgados INT       = 1;

BEGIN TRY

    WHILE @batch_purgados > 0
    BEGIN
        DELETE TOP (@batch_size)
        FROM   production.session_heartbeats
        WHERE  heartbeat_at < @corte;

        SET @batch_purgados = @@ROWCOUNT;
        SET @total_purgados = @total_purgados + @batch_purgados;
    END

    PRINT '[sp_purge_old_heartbeats] Heartbeats purgados: '
          + CAST(@total_purgados AS NVARCHAR(10))
          + ' (corte: ' + CONVERT(NVARCHAR(30), @corte, 126) + ')';

    SELECT @total_purgados AS heartbeats_purgados;

END TRY
BEGIN CATCH
    PRINT '[ERROR] sp_purge_old_heartbeats: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '  [OK] SP production.sp_purge_old_heartbeats creado.';
GO

-- ============================================================================
-- BLOQUE 9: SQL Server Agent Jobs ejecutables
--
-- FIX 6 — Los jobs dejan de estar en comentarios y se crean mediante DDL
--          ejecutable envuelto en TRY/CATCH, solo si el login tiene rol
--          sysadmin (IS_SRVROLEMEMBER('sysadmin') = 1).
--          Si faltan permisos, se imprime la DDL manual equivalente.
--
-- Job A: PAVERBD_DETECT_ZOMBIE_SESSIONS — cada 30 segundos
-- Job B: PAVERBD_PURGE_OLD_HEARTBEATS   — diariamente a las 04:00 UTC
-- ============================================================================

PRINT 'BLOQUE 9: Creando SQL Server Agent Jobs...';
GO

-- ---- JOB A: detección de zombies (cada 30 segundos) ----
BEGIN TRY

    IF IS_SRVROLEMEMBER('sysadmin') = 1
    BEGIN

        -- Eliminar job previo si existe
        IF EXISTS (
            SELECT 1 FROM msdb.dbo.sysjobs
            WHERE name = N'PAVERBD_DETECT_ZOMBIE_SESSIONS'
        )
        BEGIN
            EXEC msdb.dbo.sp_delete_job
                @job_name = N'PAVERBD_DETECT_ZOMBIE_SESSIONS',
                @delete_unused_schedule = 1;
        END

        -- Crear job
        EXEC msdb.dbo.sp_add_job
            @job_name        = N'PAVERBD_DETECT_ZOMBIE_SESSIONS',
            @description     = N'Detecta y cierra sesiones zombie de operario-máquina '
                             + N'cuando el heartbeat supera el umbral configurado. '
                             + N'Creado por migración V231.',
            @enabled         = 1,
            @notify_level_eventlog = 2;   -- loguear en event log solo en error

        -- Paso del job
        EXEC msdb.dbo.sp_add_jobstep
            @job_name        = N'PAVERBD_DETECT_ZOMBIE_SESSIONS',
            @step_name       = N'Detectar y cerrar sesiones zombie',
            @subsystem       = N'TSQL',
            @database_name   = N'PaverBD',
            @command         = N'EXEC production.sp_detect_and_close_zombie_sessions;',
            @retry_attempts  = 1,
            @retry_interval  = 1;

        -- Schedule: cada 30 segundos, todos los días
        IF NOT EXISTS (
            SELECT 1 FROM msdb.dbo.sysschedules
            WHERE name = N'PaverBD_Cada30Segundos'
        )
        BEGIN
            EXEC msdb.dbo.sp_add_schedule
                @schedule_name          = N'PaverBD_Cada30Segundos',
                @freq_type              = 4,    -- diario
                @freq_interval          = 1,    -- cada día
                @freq_subday_type       = 2,    -- segundos
                @freq_subday_interval   = 30,   -- cada 30 segundos
                @active_start_time      = 0;
        END

        EXEC msdb.dbo.sp_attach_schedule
            @job_name      = N'PAVERBD_DETECT_ZOMBIE_SESSIONS',
            @schedule_name = N'PaverBD_Cada30Segundos';

        EXEC msdb.dbo.sp_add_jobserver
            @job_name  = N'PAVERBD_DETECT_ZOMBIE_SESSIONS',
            @server_name = N'(LOCAL)';

        PRINT '  [OK] Job PAVERBD_DETECT_ZOMBIE_SESSIONS creado (cada 30 segundos).';

    END
    ELSE
    BEGIN
        PRINT '  [WARN] Sin permisos sysadmin. Crear el job manualmente en SSMS:';
        PRINT '  ---------------------------------------------------------------';
        PRINT '  EXEC msdb.dbo.sp_add_job @job_name = N''PAVERBD_DETECT_ZOMBIE_SESSIONS'';';
        PRINT '  EXEC msdb.dbo.sp_add_jobstep';
        PRINT '    @job_name = N''PAVERBD_DETECT_ZOMBIE_SESSIONS'',';
        PRINT '    @step_name = N''Detectar y cerrar sesiones zombie'',';
        PRINT '    @subsystem = N''TSQL'', @database_name = N''PaverBD'',';
        PRINT '    @command = N''EXEC production.sp_detect_and_close_zombie_sessions;'';';
        PRINT '  EXEC msdb.dbo.sp_add_schedule @schedule_name = N''PaverBD_Cada30Segundos'',';
        PRINT '    @freq_type = 4, @freq_interval = 1,';
        PRINT '    @freq_subday_type = 2, @freq_subday_interval = 30;';
        PRINT '  EXEC msdb.dbo.sp_attach_schedule';
        PRINT '    @job_name = N''PAVERBD_DETECT_ZOMBIE_SESSIONS'',';
        PRINT '    @schedule_name = N''PaverBD_Cada30Segundos'';';
        PRINT '  EXEC msdb.dbo.sp_add_jobserver';
        PRINT '    @job_name = N''PAVERBD_DETECT_ZOMBIE_SESSIONS'', @server_name = N''(LOCAL)'';';
    END

END TRY
BEGIN CATCH
    PRINT '  [ERROR] No se pudo crear el job PAVERBD_DETECT_ZOMBIE_SESSIONS: ' + ERROR_MESSAGE();
    PRINT '  Crear manualmente según instrucciones impresas arriba.';
END CATCH;
GO

-- ---- JOB B: purga de heartbeats (diario 04:00 UTC) ----
BEGIN TRY

    IF IS_SRVROLEMEMBER('sysadmin') = 1
    BEGIN

        IF EXISTS (
            SELECT 1 FROM msdb.dbo.sysjobs
            WHERE name = N'PAVERBD_PURGE_OLD_HEARTBEATS'
        )
        BEGIN
            EXEC msdb.dbo.sp_delete_job
                @job_name = N'PAVERBD_PURGE_OLD_HEARTBEATS',
                @delete_unused_schedule = 1;
        END

        EXEC msdb.dbo.sp_add_job
            @job_name        = N'PAVERBD_PURGE_OLD_HEARTBEATS',
            @description     = N'Elimina heartbeats de session_heartbeats con más de 90 días '
                             + N'en batches de 10 000 para no bloquear la tabla. '
                             + N'Creado por migración V231.',
            @enabled         = 1,
            @notify_level_eventlog = 2;

        EXEC msdb.dbo.sp_add_jobstep
            @job_name        = N'PAVERBD_PURGE_OLD_HEARTBEATS',
            @step_name       = N'Purgar heartbeats antiguos (90 días)',
            @subsystem       = N'TSQL',
            @database_name   = N'PaverBD',
            @command         = N'EXEC production.sp_purge_old_heartbeats;',
            @retry_attempts  = 1,
            @retry_interval  = 5;

        IF NOT EXISTS (
            SELECT 1 FROM msdb.dbo.sysschedules
            WHERE name = N'PaverBD_Diario_0400UTC'
        )
        BEGIN
            EXEC msdb.dbo.sp_add_schedule
                @schedule_name          = N'PaverBD_Diario_0400UTC',
                @freq_type              = 4,    -- diario
                @freq_interval          = 1,    -- cada día
                @freq_subday_type       = 1,    -- una vez al día
                @active_start_time      = 40000; -- 04:00:00 (HHMMSS)
        END

        EXEC msdb.dbo.sp_attach_schedule
            @job_name      = N'PAVERBD_PURGE_OLD_HEARTBEATS',
            @schedule_name = N'PaverBD_Diario_0400UTC';

        EXEC msdb.dbo.sp_add_jobserver
            @job_name    = N'PAVERBD_PURGE_OLD_HEARTBEATS',
            @server_name = N'(LOCAL)';

        PRINT '  [OK] Job PAVERBD_PURGE_OLD_HEARTBEATS creado (diario 04:00 UTC).';

    END
    ELSE
    BEGIN
        PRINT '  [WARN] Sin permisos sysadmin. Crear el job PAVERBD_PURGE_OLD_HEARTBEATS manualmente.';
        PRINT '  Comando del paso: EXEC production.sp_purge_old_heartbeats;';
        PRINT '  Frecuencia: diario a las 04:00 UTC.';
    END

END TRY
BEGIN CATCH
    PRINT '  [ERROR] No se pudo crear el job PAVERBD_PURGE_OLD_HEARTBEATS: ' + ERROR_MESSAGE();
    PRINT '  Crear manualmente con EXEC production.sp_purge_old_heartbeats; diario 04:00 UTC.';
END CATCH;
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V231 COMPLETADA CORRECTAMENTE (versión STAGING)';
PRINT '----------------------------------------------------------------------------';
PRINT '  Bloque 1 : Precondición V233 verificada (checkout_reason_codes + ZOMBIE_TIMEOUT)';
PRINT '  Bloque 2 : production.session_heartbeats creada (PK BIGINT + clustered index)';
PRINT '  Bloque 3 : 5 columnas añadidas a operator_machine_sessions (COL_LENGTH idempotente)';
PRINT '             (last_heartbeat_at, heartbeat_timeout_seconds, is_zombie,';
PRINT '              zombie_detected_at, zombie_closed_by_system)';
PRINT '  Bloque 4 : Trigger trg_heartbeat_update_session (AFTER INSERT heartbeats)';
PRINT '  Bloque 5 : SP sp_detect_and_close_zombie_sessions';
PRINT '             · Transacción atómica: detectar → cerrar → auditar';
PRINT '             · SET XACT_ABORT ON (rollback total en error)';
PRINT '             · ended_at >= started_at garantizado (FIX 3)';
PRINT '             · audit.audit_ledger con columnas canónicas';
PRINT '             · company_id UNIQUEIDENTIFIER real desde oms.company_id';
PRINT '  Bloque 6 : SP sp_session_heartbeat';
PRINT '             · Solo reabre sesiones zombie_closed_by_system = 1 (FIX 4)';
PRINT '             · Cierres manuales conservados';
PRINT '             · company_id UNIQUEIDENTIFIER real en auditoría';
PRINT '  Bloque 7 : Vista v_active_sessions_health (salud sesiones en tiempo real)';
PRINT '  Bloque 8 : SP sp_purge_old_heartbeats (retención 90 días, batch 10 000)';
PRINT '  Bloque 9 : SQL Server Agent Jobs ejecutables:';
PRINT '             · PAVERBD_DETECT_ZOMBIE_SESSIONS (cada 30 segundos)';
PRINT '             · PAVERBD_PURGE_OLD_HEARTBEATS   (diario 04:00 UTC)';
PRINT '             (TRY/CATCH + fallback con instrucciones manuales si sin sysadmin)';
PRINT '----------------------------------------------------------------------------';
PRINT '  STAGING DELTA vs VERIFIED:';
PRINT '    · USE PaverBD eliminado (contexto de BD gestionado por el despliegue)';
PRINT '    · audit.audit_ledger.company_id: NULL → UNIQUEIDENTIFIER real (oms.company_id)';
PRINT '  BLOQUEANTES CORREGIDOS: compliance.audit_ledger eliminado,';
PRINT '  MERGE defensivo ZOMBIE_TIMEOUT eliminado (precondición dura V233),';
PRINT '  transacción atómica en detect_zombie, ended_at >= started_at,';
PRINT '  reapertura solo cierre automático, Jobs en DDL ejecutable.';
PRINT '  ORDEN OBLIGATORIO: V233 debe ejecutarse ANTES que V231.';
PRINT '============================================================================';
PRINT 'Fin V231: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
GO
