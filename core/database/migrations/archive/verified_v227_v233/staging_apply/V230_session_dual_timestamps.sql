-- ============================================================================
-- MIGRATION V230: SESSION DUAL TIMESTAMPS (OPERATOR vs MACHINE)
-- Date: 2026-05-09
-- Purpose: Separar el instante en que el operario ficha (operator_checkin_at /
--          operator_checkout_at) del instante en que la maquina arranca/para
--          segun senal PLC/SCADA (machine_start_at / machine_end_at).
--          Hoy ambos momentos se colapsan en started_at / ended_at,
--          introduciendo un sesgo sistematico de 2-5 min que contamina los
--          calculos de OEE, costes por hora-maquina y huella de carbono.
-- ============================================================================
-- VERIFIED: Bloqueantes del .proposed corregidos:
--   FIX 1: audit.audit_ledger (no compliance.audit_ledger que NO existe)
--          con columnas correctas de la tabla canonica
--   FIX 2: CHECK constraints con WITH NOCHECK para no fallar con datos historicos
--   FIX 3: setup_seconds con CASE protegido contra valores negativos
--   FIX 4: plc_signal_source NVARCHAR(200) para URIs OPC-UA largas
--   FIX 5: Trigger AFTER UPDATE de sincronizacion started_at <-> operator_checkin_at
--   FIX 6: JSON con ISNULL(..., 'null') para valores NULL en timestamps
--   FIX 7: Backfill con validacion de integridad + PRINT de filas backfilleadas
--          y filas sin backfill por inconsistencia
-- ============================================================================
--
-- DEPENDENCIAS: V228 (material_lots), V229 (work_instructions), V233 (checkout_reasons)
-- Esquema objetivo: production.operator_machine_sessions

USE PaverBD_STAGING;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'V230 - Inicio migracion dual timestamps sesion-maquina';
PRINT 'Fecha: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: Nuevas columnas de timestamp en operator_machine_sessions
-- FIX 4: plc_signal_source NVARCHAR(200) (URIs OPC-UA pueden ser largas)
-- ============================================================================
PRINT 'BLOQUE 1: Anadiendo columnas de timestamp...';

BEGIN TRY

    -- operator_checkin_at: momento en que el operario pulsa "Iniciar" en el panel
    IF COL_LENGTH('production.operator_machine_sessions', 'operator_checkin_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD operator_checkin_at DATETIME2 NULL;
        PRINT '  [OK] Columna operator_checkin_at anadida.';
    END
    ELSE
        PRINT '  [SKIP] operator_checkin_at ya existe.';

    -- operator_checkout_at: momento en que el operario pulsa "Finalizar"
    IF COL_LENGTH('production.operator_machine_sessions', 'operator_checkout_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD operator_checkout_at DATETIME2 NULL;
        PRINT '  [OK] Columna operator_checkout_at anadida.';
    END
    ELSE
        PRINT '  [SKIP] operator_checkout_at ya existe.';

    -- machine_start_at: senal PLC — husillo arranca / programa CNC inicia
    IF COL_LENGTH('production.operator_machine_sessions', 'machine_start_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD machine_start_at DATETIME2 NULL;
        PRINT '  [OK] Columna machine_start_at anadida.';
    END
    ELSE
        PRINT '  [SKIP] machine_start_at ya existe.';

    -- machine_end_at: senal PLC — husillo para / programa CNC termina
    IF COL_LENGTH('production.operator_machine_sessions', 'machine_end_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD machine_end_at DATETIME2 NULL;
        PRINT '  [OK] Columna machine_end_at anadida.';
    END
    ELSE
        PRINT '  [SKIP] machine_end_at ya existe.';

    -- FIX 4: NVARCHAR(200) en lugar de NVARCHAR(50) para URIs OPC-UA largas
    -- Ejemplo: 'opcua://plc-paver-3:4840/ns=2;s=Spindle.State'
    IF COL_LENGTH('production.operator_machine_sessions', 'plc_signal_source') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD plc_signal_source NVARCHAR(200) NULL;
        PRINT '  [OK] Columna plc_signal_source anadida (NVARCHAR(200)).';
    END
    ELSE
        PRINT '  [SKIP] plc_signal_source ya existe.';

    -- signal_authoritative: 1 si machine_start_at procede de sensor verificado
    IF COL_LENGTH('production.operator_machine_sessions', 'signal_authoritative') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD signal_authoritative BIT NOT NULL DEFAULT 0;
        PRINT '  [OK] Columna signal_authoritative anadida.';
    END
    ELSE
        PRINT '  [SKIP] signal_authoritative ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 1 - Nuevas columnas de timestamp: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 2: Backfill — poblar operator_checkin/checkout con los valores
--           actuales de started_at / ended_at para no romper datos historicos.
-- FIX 7: Validacion de integridad antes del backfill:
--        Solo backfill si ended_at IS NULL OR ended_at >= started_at.
--        Reportar cuantas filas se backfillearon y cuantas quedaron sin
--        backfill por inconsistencia de datos.
-- ============================================================================
PRINT 'BLOQUE 2: Backfill de timestamps con validacion de integridad...';

BEGIN TRY

    DECLARE @filas_ok_checkin    INT = 0;
    DECLARE @filas_ok_checkout   INT = 0;
    DECLARE @filas_skip_checkin  INT = 0;
    DECLARE @filas_skip_checkout INT = 0;

    -- Contar filas que quedaran sin backfill (datos inconsistentes: ended_at < started_at)
    SELECT @filas_skip_checkin = COUNT(*)
    FROM   production.operator_machine_sessions
    WHERE  operator_checkin_at IS NULL
      AND  started_at IS NOT NULL
      AND  ended_at IS NOT NULL
      AND  ended_at < started_at;

    -- Backfill checkin: solo filas con integridad confirmada
    -- (ended_at IS NULL, o ended_at >= started_at)
    UPDATE production.operator_machine_sessions
    SET    operator_checkin_at = started_at
    WHERE  operator_checkin_at IS NULL
      AND  started_at IS NOT NULL
      AND  (ended_at IS NULL OR ended_at >= started_at);

    SET @filas_ok_checkin = @@ROWCOUNT;

    PRINT '  [OK] Backfill operator_checkin_at:';
    PRINT '       - Filas backfilleadas:  ' + CAST(@filas_ok_checkin   AS NVARCHAR(20));
    PRINT '       - Filas sin backfill (ended_at < started_at): ' + CAST(@filas_skip_checkin AS NVARCHAR(20));

    -- Contar filas checkout inconsistentes
    SELECT @filas_skip_checkout = COUNT(*)
    FROM   production.operator_machine_sessions
    WHERE  operator_checkout_at IS NULL
      AND  ended_at IS NOT NULL
      AND  started_at IS NOT NULL
      AND  ended_at < started_at;

    -- Backfill checkout: solo filas con integridad confirmada
    UPDATE production.operator_machine_sessions
    SET    operator_checkout_at = ended_at
    WHERE  operator_checkout_at IS NULL
      AND  ended_at IS NOT NULL
      AND  (started_at IS NULL OR ended_at >= started_at);

    SET @filas_ok_checkout = @@ROWCOUNT;

    PRINT '  [OK] Backfill operator_checkout_at:';
    PRINT '       - Filas backfilleadas:  ' + CAST(@filas_ok_checkout   AS NVARCHAR(20));
    PRINT '       - Filas sin backfill (ended_at < started_at): ' + CAST(@filas_skip_checkout AS NVARCHAR(20));

    IF (@filas_skip_checkin + @filas_skip_checkout) > 0
    BEGIN
        PRINT '  [WARN] Hay filas con datos temporales inconsistentes (ended_at < started_at).';
        PRINT '         Requieren revision manual. Consultar con: ';
        PRINT '         SELECT id, started_at, ended_at FROM production.operator_machine_sessions';
        PRINT '         WHERE ended_at IS NOT NULL AND ended_at < started_at;';
    END

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 2 - Backfill de timestamps: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 3: Columnas calculadas PERSISTIDAS
-- FIX 3: setup_seconds con CASE para evitar valores negativos cuando
--        machine_start_at < operator_checkin_at (senal PLC antes del fichaje).
-- ============================================================================
PRINT 'BLOQUE 3: Anadiendo columnas calculadas...';

BEGIN TRY

    -- FIX 3: setup_seconds con CASE protegido contra negativos.
    -- Si machine_start_at < operator_checkin_at (senal PLC inconsistente), retorna 0.
    -- Si alguno es NULL, retorna NULL (senal PLC aun no recibida).
    IF COL_LENGTH('production.operator_machine_sessions', 'setup_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD setup_seconds AS (
                CASE
                    WHEN machine_start_at IS NULL OR operator_checkin_at IS NULL THEN NULL
                    WHEN machine_start_at < operator_checkin_at               THEN 0
                    ELSE DATEDIFF(SECOND, operator_checkin_at, machine_start_at)
                END
            ) PERSISTED;
        PRINT '  [OK] Columna calculada setup_seconds anadida (con proteccion anti-negativo).';
    END
    ELSE
        PRINT '  [SKIP] setup_seconds ya existe.';

    -- productive_seconds: tiempo real con maquina activa
    -- NULL si alguno de los extremos falta (senal PLC incompleta)
    IF COL_LENGTH('production.operator_machine_sessions', 'productive_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD productive_seconds AS (
                CASE
                    WHEN machine_start_at IS NULL OR machine_end_at IS NULL THEN NULL
                    WHEN machine_end_at < machine_start_at                  THEN 0
                    ELSE DATEDIFF(SECOND, machine_start_at, machine_end_at)
                END
            ) PERSISTED;
        PRINT '  [OK] Columna calculada productive_seconds anadida.';
    END
    ELSE
        PRINT '  [SKIP] productive_seconds ya existe.';

    -- idle_seconds: tiempo desde parada maquina hasta checkout operario
    -- NULL si operator_checkout_at falta (sesion abierta)
    IF COL_LENGTH('production.operator_machine_sessions', 'idle_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD idle_seconds AS (
                CASE
                    WHEN operator_checkout_at IS NULL THEN NULL
                    WHEN machine_end_at IS NULL       THEN NULL
                    WHEN operator_checkout_at < machine_end_at THEN 0
                    ELSE DATEDIFF(SECOND, machine_end_at, operator_checkout_at)
                END
            ) PERSISTED;
        PRINT '  [OK] Columna calculada idle_seconds anadida.';
    END
    ELSE
        PRINT '  [SKIP] idle_seconds ya existe.';

    -- total_session_seconds: desde checkin hasta checkout (o ahora si sesion abierta)
    -- NOTA: SYSUTCDATETIME() hace no determinista cuando checkout IS NULL -> no PERSISTED
    IF COL_LENGTH('production.operator_machine_sessions', 'total_session_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD total_session_seconds AS (
                CASE
                    WHEN operator_checkin_at IS NULL THEN NULL
                    ELSE DATEDIFF(SECOND,
                             operator_checkin_at,
                             ISNULL(operator_checkout_at, SYSUTCDATETIME()))
                END
            );
        -- No PERSISTED: depende de SYSUTCDATETIME() para sesiones abiertas
        PRINT '  [OK] Columna calculada total_session_seconds anadida (no persistida).';
    END
    ELSE
        PRINT '  [SKIP] total_session_seconds ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 3 - Columnas calculadas: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 4: Restricciones CHECK para coherencia temporal
-- FIX 2: WITH NOCHECK para no validar datos historicos potencialmente corruptos.
--        Se aplica CHECK CONSTRAINT posterior para activar validacion en futuros
--        INSERT/UPDATE sin hacer ROLLBACK de la migracion por datos viejos.
-- ============================================================================
PRINT 'BLOQUE 4: Anadiendo restricciones CHECK (WITH NOCHECK)...';

BEGIN TRY

    -- CHECK: checkout >= checkin (operario no puede salir antes de entrar)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = 'CK_oms_checkout_gte_checkin'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            WITH NOCHECK
            ADD CONSTRAINT CK_oms_checkout_gte_checkin
                CHECK (operator_checkout_at IS NULL OR operator_checkout_at >= operator_checkin_at);

        -- Activar para futuros INSERT/UPDATE (no valida datos historicos existentes)
        ALTER TABLE production.operator_machine_sessions
            CHECK CONSTRAINT CK_oms_checkout_gte_checkin;

        PRINT '  [OK] CHECK CK_oms_checkout_gte_checkin anadido (NOCHECK, activo para nuevos datos).';
    END
    ELSE
        PRINT '  [SKIP] CK_oms_checkout_gte_checkin ya existe.';

    -- CHECK: machine_start >= checkin (maquina no puede arrancar antes del fichaje)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = 'CK_oms_machine_start_gte_checkin'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            WITH NOCHECK
            ADD CONSTRAINT CK_oms_machine_start_gte_checkin
                CHECK (machine_start_at IS NULL OR operator_checkin_at IS NULL
                       OR machine_start_at >= operator_checkin_at);

        ALTER TABLE production.operator_machine_sessions
            CHECK CONSTRAINT CK_oms_machine_start_gte_checkin;

        PRINT '  [OK] CHECK CK_oms_machine_start_gte_checkin anadido (NOCHECK, activo para nuevos datos).';
    END
    ELSE
        PRINT '  [SKIP] CK_oms_machine_start_gte_checkin ya existe.';

    -- CHECK: machine_end >= machine_start (maquina no puede parar antes de arrancar)
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = 'CK_oms_machine_end_gte_start'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            WITH NOCHECK
            ADD CONSTRAINT CK_oms_machine_end_gte_start
                CHECK (machine_end_at IS NULL OR machine_start_at IS NULL
                       OR machine_end_at >= machine_start_at);

        ALTER TABLE production.operator_machine_sessions
            CHECK CONSTRAINT CK_oms_machine_end_gte_start;

        PRINT '  [OK] CHECK CK_oms_machine_end_gte_start anadido (NOCHECK, activo para nuevos datos).';
    END
    ELSE
        PRINT '  [SKIP] CK_oms_machine_end_gte_start ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 4 - Restricciones CHECK: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 5: Trigger AFTER UPDATE — sincronizacion de campos legacy
-- FIX 5: Mantener coherencia entre campos legacy (started_at/ended_at) y
--        los nuevos campos (operator_checkin_at/operator_checkout_at) durante
--        el periodo de transicion hasta V240.
--        Si se actualiza uno, el otro se sincroniza automaticamente.
-- ============================================================================
PRINT 'BLOQUE 5: Creando trigger de sincronizacion legacy/new timestamps...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_sync_legacy_timestamps', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_sync_legacy_timestamps;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar el trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_sync_legacy_timestamps
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Evitar recursividad: si este trigger fue llamado desde otro trigger, salir.
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    -- Solo actuar si se actualizaron campos de timestamp relevantes
    IF NOT (
        UPDATE(started_at) OR UPDATE(ended_at)
        OR UPDATE(operator_checkin_at) OR UPDATE(operator_checkout_at)
    )
        RETURN;

    -- ------------------------------------------------------------------
    -- Sincronizacion started_at <-> operator_checkin_at
    -- ------------------------------------------------------------------

    -- Si se actualizo started_at pero NO operator_checkin_at: sincronizar checkin
    IF UPDATE(started_at) AND NOT UPDATE(operator_checkin_at)
    BEGIN
        UPDATE oms
        SET    oms.operator_checkin_at = i.started_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        INNER JOIN deleted  d ON oms.id = d.id
        WHERE  i.started_at IS NOT NULL
          AND  (oms.operator_checkin_at IS NULL
                OR oms.operator_checkin_at <> i.started_at);
    END

    -- Si se actualizo operator_checkin_at pero NO started_at: sincronizar started_at
    IF UPDATE(operator_checkin_at) AND NOT UPDATE(started_at)
    BEGIN
        UPDATE oms
        SET    oms.started_at = i.operator_checkin_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.operator_checkin_at IS NOT NULL
          AND  (oms.started_at IS NULL
                OR oms.started_at <> i.operator_checkin_at);
    END

    -- ------------------------------------------------------------------
    -- Sincronizacion ended_at <-> operator_checkout_at
    -- ------------------------------------------------------------------

    -- Si se actualizo ended_at pero NO operator_checkout_at: sincronizar checkout
    IF UPDATE(ended_at) AND NOT UPDATE(operator_checkout_at)
    BEGIN
        UPDATE oms
        SET    oms.operator_checkout_at = i.ended_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.ended_at IS NOT NULL
          AND  (oms.operator_checkout_at IS NULL
                OR oms.operator_checkout_at <> i.ended_at);
    END

    -- Si se actualizo operator_checkout_at pero NO ended_at: sincronizar ended_at
    IF UPDATE(operator_checkout_at) AND NOT UPDATE(ended_at)
    BEGIN
        UPDATE oms
        SET    oms.ended_at = i.operator_checkout_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.operator_checkout_at IS NOT NULL
          AND  (oms.ended_at IS NULL
                OR oms.ended_at <> i.operator_checkout_at);
    END
END;
GO

PRINT '  [OK] Trigger trg_oms_sync_legacy_timestamps creado.';
GO

-- ============================================================================
-- BLOQUE 6: Vista production.v_session_time_breakdown
-- ============================================================================
PRINT 'BLOQUE 6: Creando/actualizando vista v_session_time_breakdown...';

GO

CREATE OR ALTER VIEW production.v_session_time_breakdown
AS
/*
  Vista: v_session_time_breakdown
  Proposito: Desglose temporal de cada sesion operario-maquina.
             Senal de mejora MTM cuando setup > 10 min (setup_suspicious = 1).
  Actualizada en: V230
*/
SELECT
    oms.id                                                                  AS session_id,
    s.employee_code                                                         AS operator_code,
    (s.first_name + N' ' + s.last_name)                                                             AS operator_name,
    m.name,
    m.description                                                           AS machine_name,
    oms.operator_checkin_at,
    oms.operator_checkout_at,
    oms.machine_start_at,
    oms.machine_end_at,
    oms.signal_authoritative,
    oms.plc_signal_source,

    -- Minutos redondeados a 2 decimales para legibilidad en reportes
    ROUND(CAST(oms.setup_seconds       AS FLOAT) / 60.0, 2)                AS setup_minutes,
    ROUND(CAST(oms.productive_seconds  AS FLOAT) / 60.0, 2)                AS productive_minutes,
    ROUND(CAST(oms.idle_seconds        AS FLOAT) / 60.0, 2)                AS idle_minutes,
    ROUND(CAST(oms.total_session_seconds AS FLOAT) / 60.0, 2)              AS total_minutes,

    -- Sesgo bruto entre fichaje operario y arranque maquina (segundos)
    DATEDIFF(SECOND, oms.operator_checkin_at, oms.machine_start_at)        AS checkin_to_machinestart_seconds,

    -- Flag de alerta: setup > 600 s (10 minutos) => posible oportunidad MTM
    CASE
        WHEN oms.setup_seconds > 600 THEN CAST(1 AS BIT)
        ELSE                              CAST(0 AS BIT)
    END                                                                     AS setup_suspicious,

    oms.role                                                                AS session_role,
    oms.cost_allocation_pct
FROM       production.operator_machine_sessions oms
INNER JOIN box00_adn.staff                      s  ON s.id  = oms.operator_id
INNER JOIN master.machines                      m  ON m.id  = oms.machine_id;
GO

PRINT '  [OK] Vista production.v_session_time_breakdown creada/actualizada.';
GO

-- ============================================================================
-- BLOQUE 7: Vista production.v_carbon_footprint_input
-- ============================================================================
PRINT 'BLOQUE 7: Creando/actualizando vista v_carbon_footprint_input...';

GO

CREATE OR ALTER VIEW production.v_carbon_footprint_input
AS
/*
  Vista: v_carbon_footprint_input
  Proposito: Proveer al modulo de sostenibilidad los segundos de
             actividad productiva e inactividad de cada maquina,
             necesarios para calcular la huella de carbono diferenciada
             (potencia nominal activa vs potencia en standby).
  Granularidad: sesion individual. El modulo de sostenibilidad debe
                agregar por maquina/turno/dia segun necesidad.
  Actualizada en: V230
*/
SELECT
    oms.id                                                                  AS session_id,
    oms.machine_id,
    m.name,
    m.description                                                           AS machine_name,
    oms.operator_checkin_at                                                 AS session_date_ref,

    -- Segundos con maquina en marcha (consume potencia nominal)
    oms.productive_seconds,

    -- Segundos de espera post-maquina antes de checkout (consume standby)
    oms.idle_seconds,

    -- Segundos de preparacion pre-arranque (consumo tipicamente standby/bajo)
    oms.setup_seconds,

    -- Total segundos de la sesion
    oms.total_session_seconds,

    -- Si la senal es autoritativa (sensor real) la precision del calculo CO2 es mayor
    oms.signal_authoritative,
    oms.plc_signal_source
FROM       production.operator_machine_sessions oms
INNER JOIN master.machines                      m ON m.id = oms.machine_id;
GO

PRINT '  [OK] Vista production.v_carbon_footprint_input creada/actualizada.';
GO

-- ============================================================================
-- BLOQUE 8: Trigger AFTER UPDATE — alerta si machine_start_at llega con
--           > 5 min de retraso respecto a operator_checkin_at.
-- FIX 1: INSERT en audit.audit_ledger (no compliance.audit_ledger) con
--        columnas canonicas: entity_type, entity_id, action, changed_by,
--        timestamp, details, company_id.
--        company_id en audit.audit_ledger es UUID; si tenemos TINYINT en
--        sesion, se deja NULL para evitar conversion implicita erronea.
-- FIX 6: JSON con ISNULL(..., 'null') para evitar NULL silencioso en
--        construccion de cadena.
-- ============================================================================
PRINT 'BLOQUE 8: Creando trigger trg_oms_machine_start_delay_alert...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_machine_start_delay_alert', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_machine_start_delay_alert;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar el trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_machine_start_delay_alert
ON production.operator_machine_sessions
AFTER UPDATE
AS
/*
  Trigger: trg_oms_machine_start_delay_alert
  Evento  : AFTER UPDATE en production.operator_machine_sessions
  Proposito: Detectar cuando machine_start_at se registra con un retraso
             superior a 5 minutos (300 segundos) respecto al fichaje del
             operario (operator_checkin_at). Si se detecta, inserta una
             entrada WARNING en audit.audit_ledger para que el equipo de
             Mejora Continua pueda analizar la causa raiz.
  Notas   : El trigger solo actua cuando machine_start_at pasa de NULL
             a un valor concreto (primera asignacion de senal PLC).
  Actualizado en: V230
*/
SET NOCOUNT ON;

-- Evitar recursividad
IF TRIGGER_NESTLEVEL() > 1 RETURN;

BEGIN TRY

    DECLARE @session_id   UNIQUEIDENTIFIER;
    DECLARE @user_id      UNIQUEIDENTIFIER;
    DECLARE @company_id UNIQUEIDENTIFIER;
    DECLARE @json_details NVARCHAR(MAX);
    DECLARE @delay_secs   INT;

    SELECT
        @session_id   = i.id,
        @user_id      = i.operator_id,
        @company_id   = i.company_id,
        @delay_secs   = DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at),
        -- FIX 6: ISNULL(..., 'null') para que el JSON sea valido aunque haya NULLs
        @json_details = N'{"session_id":"'       + CAST(i.id AS NVARCHAR(36))
            + '","operator_checkin_at":"'         + ISNULL(CONVERT(NVARCHAR(30), i.operator_checkin_at, 126), 'null')
            + '","machine_start_at":"'            + ISNULL(CONVERT(NVARCHAR(30), i.machine_start_at,    126), 'null')
            + '","delay_seconds":'                + ISNULL(CAST(DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) AS NVARCHAR(10)), 'null')
            + ',"machine_id":"'                   + ISNULL(CAST(i.machine_id   AS NVARCHAR(36)), 'null')
            + '","operator_id":"'                 + ISNULL(CAST(i.operator_id  AS NVARCHAR(36)), 'null')
            + '","company_id":'                   + ISNULL(CAST(i.company_id   AS NVARCHAR(10)), 'null')
            + '}'
    FROM       inserted i
    INNER JOIN deleted  d ON d.id = i.id
    WHERE  d.machine_start_at IS NULL           -- solo cuando se rellena por primera vez
      AND  i.machine_start_at IS NOT NULL
      AND  i.operator_checkin_at IS NOT NULL
      AND  DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) > 300;

    -- Solo insertar si hay retraso detectado
    IF @session_id IS NOT NULL
    BEGIN
        -- FIX 1: INSERT en audit.audit_ledger (tabla canonica) con columnas correctas.
        -- company_id en audit_ledger es UUID — se deja NULL durante transicion
        -- porque la sesion almacena TINYINT y no hay conversion directa sin lookup.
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
            'operator_machine_session',
            @session_id,
            'MACHINE_START_DELAY_ALERT',
            @user_id,
            SYSUTCDATETIME(),
            @json_details,
            NULL    -- company_id UUID: NULL durante transicion TINYINT -> UUID
        );
    END

END TRY
BEGIN CATCH
    -- El trigger no debe bloquear la operacion principal aunque falle el log de auditoria.
    DECLARE @msg NVARCHAR(2048) = ERROR_MESSAGE();
    RAISERROR('[V230][trg_oms_machine_start_delay_alert] Error al insertar en audit.audit_ledger: %s', 10, 1, @msg) WITH LOG;
END CATCH;
GO

PRINT '  [OK] Trigger production.trg_oms_machine_start_delay_alert creado.';
GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '';
PRINT '============================================================================';
PRINT 'V230 - Migracion completada con exito.';
PRINT '----------------------------------------------------------------------------';
PRINT 'CAMBIOS APLICADOS:';
PRINT '  + 6 columnas nuevas en operator_machine_sessions';
PRINT '    (operator_checkin_at, operator_checkout_at,';
PRINT '     machine_start_at, machine_end_at,';
PRINT '     plc_signal_source [NVARCHAR(200)], signal_authoritative)';
PRINT '  + Backfill con validacion integridad: checkin/checkout <- started_at/ended_at';
PRINT '    Filas inconsistentes (ended_at < started_at) reportadas, no modificadas.';
PRINT '  + 4 columnas calculadas (setup_seconds [anti-negativo], productive_seconds,';
PRINT '    idle_seconds, total_session_seconds)';
PRINT '  + 3 CHECK constraints WITH NOCHECK (no fallan con datos historicos)';
PRINT '  + Trigger: trg_oms_sync_legacy_timestamps (sincronizacion started_at <-> checkin)';
PRINT '  + Vista: production.v_session_time_breakdown (CREATE OR ALTER)';
PRINT '  + Vista: production.v_carbon_footprint_input (CREATE OR ALTER)';
PRINT '  + Trigger: trg_oms_machine_start_delay_alert -> audit.audit_ledger';
PRINT '    (JSON con ISNULL, company_id NULL durante transicion TINYINT->UUID)';
PRINT '----------------------------------------------------------------------------';
PRINT 'NOTA DE DEPRECIACION:';
PRINT '  started_at y ended_at NO se eliminan en esta version.';
PRINT '  El trigger trg_oms_sync_legacy_timestamps mantiene ambos pares en sincronia.';
PRINT '  Las aplicaciones deben migrar a los nuevos campos antes de V240.';
PRINT '  A partir de V240 se eliminaran los campos legacy y el trigger de sincronia.';
PRINT '============================================================================';
PRINT 'Fin V230: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
GO
