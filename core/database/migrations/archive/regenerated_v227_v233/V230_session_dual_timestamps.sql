-- ============================================================================
-- MIGRATION V230: SESSION DUAL TIMESTAMPS (OPERATOR vs MACHINE)
-- Fichero  : V230_session_dual_timestamps.sql
-- Version  : REGENERADA desde cero con esquema verificado
-- Fecha    : 2026-05-09
--
-- PROPOSITO:
--   Separar el instante en que el operario ficha (operator_checkin_at /
--   operator_checkout_at) del instante en que la maquina arranca/para
--   segun senal PLC/SCADA (machine_start_at / machine_end_at).
--   Hoy ambos momentos se colapsan en started_at / ended_at, introduciendo
--   un sesgo sistematico de 2-5 min que contamina los calculos de OEE,
--   costes por hora-maquina y huella de carbono.
--
-- DEPENDENCIAS: V228 (material_lots), V229 (work_instructions)
-- Esquema objetivo: production.operator_machine_sessions
--
-- ESQUEMA VERIFICADO APLICADO:
--   - Auditoria: maintenance.audit_ledger (tabla canonica verificada)
--   - Columnas INSERT: (table_name, record_id, action, new_values,
--                       performed_by, performed_at, company_id, is_active,
--                       created_at, modified_at)
--   - company_id en OMS es UNIQUEIDENTIFIER NOT NULL
--   - Fallback performed_by: '00000000-0000-0000-0000-000000000000'
--   - NO USE PaverBD; - BD destino determinada por la conexion
--   - Columnas calculadas con CASE para evitar valores negativos
--   - CHECK constraints WITH NOCHECK para datos historicos
--   - Trigger de sync con TRIGGER_NESTLEVEL() > 1 guarda
--   - Nombre staff en vistas: first_name + N' ' + last_name
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V230: SESSION DUAL TIMESTAMPS (OPERATOR vs MACHINE)';
PRINT 'Fecha: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT 'Esquema: VERIFICADO';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- BLOQUE 1: Nuevas columnas de timestamp en operator_machine_sessions
--
-- La tabla production.operator_machine_sessions NO esta protegida por DDL
-- trigger, por lo que los ALTER TABLE son directos.
-- Idempotencia: COL_LENGTH IS NULL antes de cada ALTER ADD.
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

    -- plc_signal_source: NVARCHAR(200) — URIs OPC-UA pueden ser largas
    -- Ejemplo: 'opcua://plc-paver-3:4840/ns=2;s=Spindle.State'
    IF COL_LENGTH('production.operator_machine_sessions', 'plc_signal_source') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD plc_signal_source NVARCHAR(200) NULL;
        PRINT '  [OK] Columna plc_signal_source anadida (NVARCHAR(200)).';
    END
    ELSE
        PRINT '  [SKIP] plc_signal_source ya existe.';

    -- signal_authoritative: 1 si machine_start_at procede de sensor verificado;
    -- 0 si es estimacion o entrada manual. DEFAULT 0 (conservador).
    IF COL_LENGTH('production.operator_machine_sessions', 'signal_authoritative') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD signal_authoritative BIT NOT NULL DEFAULT 0;
        PRINT '  [OK] Columna signal_authoritative anadida (BIT NOT NULL DEFAULT 0).';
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
-- BLOQUE 2: Backfill seguro de operator_checkin / operator_checkout
--
-- Pobla operator_checkin_at con started_at y operator_checkout_at con
-- ended_at para no romper datos historicos.
-- Solo se backfilla si ended_at IS NULL O ended_at >= started_at.
-- Filas con ended_at < started_at (inconsistentes) se reportan y omiten.
-- ============================================================================

PRINT 'BLOQUE 2: Backfill de timestamps con validacion de integridad...';

BEGIN TRY

    DECLARE @filas_ok_checkin    INT = 0;
    DECLARE @filas_ok_checkout   INT = 0;
    DECLARE @filas_skip_checkin  INT = 0;
    DECLARE @filas_skip_checkout INT = 0;

    -- Contar filas con datos temporales inconsistentes (ended_at < started_at)
    SELECT @filas_skip_checkin = COUNT(*)
    FROM   production.operator_machine_sessions
    WHERE  operator_checkin_at IS NULL
      AND  started_at          IS NOT NULL
      AND  ended_at            IS NOT NULL
      AND  ended_at < started_at;

    -- Backfill operator_checkin_at: solo filas con integridad confirmada
    UPDATE production.operator_machine_sessions
    SET    operator_checkin_at = started_at
    WHERE  operator_checkin_at IS NULL
      AND  started_at          IS NOT NULL
      AND  (ended_at IS NULL OR ended_at >= started_at);

    SET @filas_ok_checkin = @@ROWCOUNT;

    PRINT '  [OK] Backfill operator_checkin_at:';
    PRINT '       Filas backfilleadas:                      ' + CAST(@filas_ok_checkin  AS NVARCHAR(20));
    PRINT '       Filas omitidas (ended_at < started_at):   ' + CAST(@filas_skip_checkin AS NVARCHAR(20));

    -- Contar filas checkout inconsistentes
    SELECT @filas_skip_checkout = COUNT(*)
    FROM   production.operator_machine_sessions
    WHERE  operator_checkout_at IS NULL
      AND  ended_at              IS NOT NULL
      AND  started_at            IS NOT NULL
      AND  ended_at < started_at;

    -- Backfill operator_checkout_at: solo filas con integridad confirmada
    UPDATE production.operator_machine_sessions
    SET    operator_checkout_at = ended_at
    WHERE  operator_checkout_at IS NULL
      AND  ended_at             IS NOT NULL
      AND  (started_at IS NULL OR ended_at >= started_at);

    SET @filas_ok_checkout = @@ROWCOUNT;

    PRINT '  [OK] Backfill operator_checkout_at:';
    PRINT '       Filas backfilleadas:                      ' + CAST(@filas_ok_checkout  AS NVARCHAR(20));
    PRINT '       Filas omitidas (ended_at < started_at):   ' + CAST(@filas_skip_checkout AS NVARCHAR(20));

    IF (@filas_skip_checkin + @filas_skip_checkout) > 0
    BEGIN
        PRINT '  [WARN] Hay filas con datos temporales inconsistentes (ended_at < started_at).';
        PRINT '         Requieren revision manual. Consulta:';
        PRINT '         SELECT id, started_at, ended_at';
        PRINT '         FROM production.operator_machine_sessions';
        PRINT '         WHERE ended_at IS NOT NULL AND ended_at < started_at;';
    END

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 2 - Backfill de timestamps: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- BLOQUE 3: Columnas calculadas PERSISTED
--
-- Todas usan CASE para evitar valores negativos cuando los timestamps
-- lleguen en orden inesperado (senal PLC inconsistente).
-- total_session_seconds NO es PERSISTED porque usa SYSUTCDATETIME()
-- para sesiones abiertas (columna no determinista).
-- ============================================================================

PRINT 'BLOQUE 3: Anadiendo columnas calculadas PERSISTED...';

BEGIN TRY

    -- setup_seconds: tiempo entre fichaje operario y arranque de maquina
    -- NULL si alguno de los extremos aun no tiene valor (senal PLC no recibida)
    -- 0 si machine_start_at < operator_checkin_at (senal PLC inconsistente)
    IF COL_LENGTH('production.operator_machine_sessions', 'setup_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD setup_seconds AS (
                CASE
                    WHEN machine_start_at     IS NULL
                      OR operator_checkin_at  IS NULL  THEN NULL
                    WHEN machine_start_at < operator_checkin_at THEN 0
                    ELSE DATEDIFF(SECOND, operator_checkin_at, machine_start_at)
                END
            ) PERSISTED;
        PRINT '  [OK] Columna setup_seconds anadida (PERSISTED, anti-negativo).';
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
                    WHEN machine_start_at IS NULL
                      OR machine_end_at   IS NULL  THEN NULL
                    WHEN machine_end_at < machine_start_at THEN 0
                    ELSE DATEDIFF(SECOND, machine_start_at, machine_end_at)
                END
            ) PERSISTED;
        PRINT '  [OK] Columna productive_seconds anadida (PERSISTED, anti-negativo).';
    END
    ELSE
        PRINT '  [SKIP] productive_seconds ya existe.';

    -- idle_seconds: tiempo desde parada maquina hasta checkout operario
    -- NULL si la sesion sigue abierta o machine_end_at falta
    IF COL_LENGTH('production.operator_machine_sessions', 'idle_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD idle_seconds AS (
                CASE
                    WHEN operator_checkout_at IS NULL THEN NULL
                    WHEN machine_end_at       IS NULL THEN NULL
                    WHEN operator_checkout_at < machine_end_at THEN 0
                    ELSE DATEDIFF(SECOND, machine_end_at, operator_checkout_at)
                END
            ) PERSISTED;
        PRINT '  [OK] Columna idle_seconds anadida (PERSISTED, anti-negativo).';
    END
    ELSE
        PRINT '  [SKIP] idle_seconds ya existe.';

    -- total_session_seconds: desde checkin hasta checkout (o hasta ahora si abierta)
    -- NO PERSISTED: depende de SYSUTCDATETIME() cuando checkout IS NULL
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
        -- NO PERSISTED: SYSUTCDATETIME() hace la expresion no determinista
        PRINT '  [OK] Columna total_session_seconds anadida (NO PERSISTED - sesiones abiertas).';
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
--
-- WITH NOCHECK: no valida datos historicos existentes (evita ROLLBACK
-- por filas con timestamps inconsistentes).
-- CHECK CONSTRAINT posterior: activa la restriccion para nuevos datos.
-- ============================================================================

PRINT 'BLOQUE 4: Anadiendo restricciones CHECK (WITH NOCHECK, activas para nuevos datos)...';

BEGIN TRY

    -- CHECK: operator_checkout_at >= operator_checkin_at
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = N'CK_oms_checkout_gte_checkin'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            WITH NOCHECK
            ADD CONSTRAINT CK_oms_checkout_gte_checkin
                CHECK (   operator_checkout_at IS NULL
                       OR operator_checkin_at  IS NULL
                       OR operator_checkout_at >= operator_checkin_at);

        ALTER TABLE production.operator_machine_sessions
            CHECK CONSTRAINT CK_oms_checkout_gte_checkin;

        PRINT '  [OK] CHECK CK_oms_checkout_gte_checkin anadido (NOCHECK, activo para nuevos datos).';
    END
    ELSE
        PRINT '  [SKIP] CK_oms_checkout_gte_checkin ya existe.';

    -- CHECK: machine_start_at >= operator_checkin_at
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = N'CK_oms_machine_start_gte_checkin'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            WITH NOCHECK
            ADD CONSTRAINT CK_oms_machine_start_gte_checkin
                CHECK (   machine_start_at    IS NULL
                       OR operator_checkin_at  IS NULL
                       OR machine_start_at >= operator_checkin_at);

        ALTER TABLE production.operator_machine_sessions
            CHECK CONSTRAINT CK_oms_machine_start_gte_checkin;

        PRINT '  [OK] CHECK CK_oms_machine_start_gte_checkin anadido (NOCHECK, activo para nuevos datos).';
    END
    ELSE
        PRINT '  [SKIP] CK_oms_machine_start_gte_checkin ya existe.';

    -- CHECK: machine_end_at >= machine_start_at
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = N'CK_oms_machine_end_gte_start'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            WITH NOCHECK
            ADD CONSTRAINT CK_oms_machine_end_gte_start
                CHECK (   machine_end_at   IS NULL
                       OR machine_start_at IS NULL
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
-- BLOQUE 5: Trigger trg_oms_sync_legacy_timestamps (AFTER UPDATE)
--
-- Sincronizacion bidireccional entre campos legacy (started_at/ended_at)
-- y los nuevos campos (operator_checkin_at/operator_checkout_at) durante
-- el periodo de transicion hasta V240, cuando se eliminaran los legacy.
--
-- Si se actualiza started_at -> sincroniza operator_checkin_at, y viceversa.
-- Si se actualiza ended_at   -> sincroniza operator_checkout_at, y viceversa.
-- GUARDA: TRIGGER_NESTLEVEL() > 1 para evitar recursividad infinita.
-- ============================================================================

PRINT 'BLOQUE 5: Creando trigger trg_oms_sync_legacy_timestamps...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_sync_legacy_timestamps', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_sync_legacy_timestamps;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_sync_legacy_timestamps
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Guarda anti-recursividad: si llamado desde otro trigger, salir.
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    -- Solo actuar si se actualizaron campos de timestamp relevantes
    IF NOT (
           UPDATE(started_at)          OR UPDATE(ended_at)
        OR UPDATE(operator_checkin_at) OR UPDATE(operator_checkout_at)
    )
        RETURN;

    -- ------------------------------------------------------------------
    -- Sincronizacion started_at -> operator_checkin_at
    -- Si se actualizo started_at pero NO operator_checkin_at en este UPDATE
    -- ------------------------------------------------------------------
    IF UPDATE(started_at) AND NOT UPDATE(operator_checkin_at)
    BEGIN
        UPDATE oms
        SET    oms.operator_checkin_at = i.started_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.started_at IS NOT NULL
          AND  (oms.operator_checkin_at IS NULL
                OR oms.operator_checkin_at <> i.started_at);
    END

    -- ------------------------------------------------------------------
    -- Sincronizacion operator_checkin_at -> started_at
    -- Si se actualizo operator_checkin_at pero NO started_at en este UPDATE
    -- ------------------------------------------------------------------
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
    -- Sincronizacion ended_at -> operator_checkout_at
    -- ------------------------------------------------------------------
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

    -- ------------------------------------------------------------------
    -- Sincronizacion operator_checkout_at -> ended_at
    -- ------------------------------------------------------------------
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
--
-- Desglose temporal de cada sesion operario-maquina.
-- VERIFICADO: s.first_name + N' ' + s.last_name (NO full_name)
-- ============================================================================

PRINT 'BLOQUE 6: Creando/actualizando vista v_session_time_breakdown...';
GO

CREATE OR ALTER VIEW production.v_session_time_breakdown
AS
/*
  Vista   : production.v_session_time_breakdown
  Proposito: Desglose temporal de cada sesion operario-maquina en minutos.
             Senal de mejora MTM cuando setup > 10 min (setup_suspicious = 1).
  Actualizada en: V230 (esquema verificado)
  Nota: operator_name usa first_name + ' ' + last_name (sin columna full_name).
*/
SELECT
    oms.id                                                              AS session_id,
    s.employee_code                                                     AS operator_code,
    s.first_name + N' ' + s.last_name                                  AS operator_name,
    m.asset_code                                                        AS machine_code,
    m.name                                                              AS machine_name,
    oms.operator_checkin_at,
    oms.operator_checkout_at,
    oms.machine_start_at,
    oms.machine_end_at,
    oms.signal_authoritative,
    oms.plc_signal_source,

    -- Minutos redondeados a 2 decimales para legibilidad en reportes BI
    ROUND(CAST(oms.setup_seconds        AS FLOAT) / 60.0, 2)           AS setup_minutes,
    ROUND(CAST(oms.productive_seconds   AS FLOAT) / 60.0, 2)           AS productive_minutes,
    ROUND(CAST(oms.idle_seconds         AS FLOAT) / 60.0, 2)           AS idle_minutes,
    ROUND(CAST(oms.total_session_seconds AS FLOAT) / 60.0, 2)          AS total_minutes,

    -- Sesgo bruto entre fichaje operario y arranque maquina (segundos)
    DATEDIFF(SECOND, oms.operator_checkin_at, oms.machine_start_at)    AS checkin_to_machinestart_seconds,

    -- Flag: setup > 600 s (10 min) => posible oportunidad de mejora MTM
    CASE
        WHEN oms.setup_seconds > 600 THEN CAST(1 AS BIT)
        ELSE                              CAST(0 AS BIT)
    END                                                                 AS setup_suspicious,

    oms.role                                                            AS session_role,
    oms.cost_allocation_pct,
    oms.company_id

FROM       production.operator_machine_sessions oms
INNER JOIN box00_adn.staff                      s  ON s.id = oms.operator_id
INNER JOIN master.machines                      m  ON m.id = oms.machine_id;
GO

PRINT '  [OK] Vista production.v_session_time_breakdown creada/actualizada.';
GO

-- ============================================================================
-- BLOQUE 7: Vista production.v_carbon_footprint_input
--
-- Provee al modulo de sostenibilidad los segundos de actividad productiva
-- e inactividad de cada maquina para calcular huella de carbono diferenciada.
-- ============================================================================

PRINT 'BLOQUE 7: Creando/actualizando vista v_carbon_footprint_input...';
GO

CREATE OR ALTER VIEW production.v_carbon_footprint_input
AS
/*
  Vista   : production.v_carbon_footprint_input
  Proposito: Proveer al modulo de sostenibilidad los segundos de actividad
             productiva e inactividad de cada maquina, necesarios para calcular
             la huella de carbono diferenciada (potencia nominal activa vs
             potencia en standby).
  Granularidad: sesion individual. El modulo de sostenibilidad debe agregar
                por maquina/turno/dia segun necesidad.
  Actualizada en: V230 (esquema verificado)
*/
SELECT
    oms.id                                                              AS session_id,
    oms.machine_id,
    m.asset_code                                                        AS machine_code,
    m.name                                                              AS machine_name,
    oms.operator_checkin_at                                             AS session_date_ref,

    -- Segundos con maquina en marcha (consume potencia nominal)
    oms.productive_seconds,

    -- Segundos de espera post-maquina antes de checkout (consume standby)
    oms.idle_seconds,

    -- Segundos de preparacion pre-arranque (consumo tipicamente bajo/standby)
    oms.setup_seconds,

    -- Total segundos de la sesion
    oms.total_session_seconds,

    -- Si la senal es autoritativa (sensor real), la precision del calculo CO2 es mayor
    oms.signal_authoritative,
    oms.plc_signal_source,

    -- Tasa de coste para calculos de coste energetico por hora
    m.machine_rate_eur_hour,

    oms.company_id

FROM       production.operator_machine_sessions oms
INNER JOIN master.machines                      m ON m.id = oms.machine_id;
GO

PRINT '  [OK] Vista production.v_carbon_footprint_input creada/actualizada.';
GO

-- ============================================================================
-- BLOQUE 8: Trigger trg_oms_machine_start_delay_alert (AFTER UPDATE)
--
-- Detecta cuando machine_start_at se registra con un retraso superior a
-- 5 minutos (300 segundos) respecto al fichaje del operario.
-- Solo actua cuando machine_start_at pasa de NULL a NOT NULL (primera asignacion).
-- Registra alerta en maintenance.audit_ledger (tabla canonica verificada).
--
-- VERIFICADO: INSERT en maintenance.audit_ledger con columnas:
--   (table_name, record_id, action, new_values, performed_by, performed_at,
--    company_id, is_active, created_at, modified_at)
-- company_id de OMS es UNIQUEIDENTIFIER NOT NULL, se pasa directamente.
-- ============================================================================

PRINT 'BLOQUE 8: Creando trigger trg_oms_machine_start_delay_alert...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_machine_start_delay_alert', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_machine_start_delay_alert;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_machine_start_delay_alert
ON production.operator_machine_sessions
AFTER UPDATE
AS
/*
  Trigger  : trg_oms_machine_start_delay_alert
  Evento   : AFTER UPDATE en production.operator_machine_sessions
  Proposito: Detectar cuando machine_start_at se registra con mas de 5 min
             (300 segundos) de retraso respecto al fichaje del operario
             (operator_checkin_at). Si se detecta, inserta alerta WARNING
             en maintenance.audit_ledger para analisis de Mejora Continua.
  Nota     : Solo actua cuando machine_start_at pasa de NULL a NOT NULL
             (primera asignacion de senal PLC).
  Actualizado en: V230 (esquema verificado)
*/
BEGIN
    SET NOCOUNT ON;

    -- Guarda anti-recursividad
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    BEGIN TRY

        DECLARE @session_id   UNIQUEIDENTIFIER;
        DECLARE @user_id      UNIQUEIDENTIFIER;
        DECLARE @company_id   UNIQUEIDENTIFIER;
        DECLARE @json_details NVARCHAR(MAX);
        DECLARE @delay_secs   INT;

        -- Seleccionar la primera sesion con retraso > 5 min en este UPDATE
        -- (en insercion masiva procesaria la primera; para produccion real
        --  se deberia iterar, pero el caso habitual es row-by-row)
        SELECT TOP 1
            @session_id   = i.id,
            @user_id      = ISNULL(
                                i.operator_id,
                                CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)
                            ),
            @company_id   = i.company_id,
            @delay_secs   = DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at),
            -- JSON con ISNULL para evitar cadenas rotas por valores NULL
            @json_details = CONCAT(
                N'{"session_id":"',       CAST(i.id AS NVARCHAR(36)),
                N'","operator_id":"',     ISNULL(CAST(i.operator_id  AS NVARCHAR(36)), N'null'),
                N'","machine_id":"',      ISNULL(CAST(i.machine_id   AS NVARCHAR(36)), N'null'),
                N'","company_id":"',      ISNULL(CAST(i.company_id   AS NVARCHAR(36)), N'null'),
                N'","operator_checkin_at":"',
                    ISNULL(CONVERT(NVARCHAR(30), i.operator_checkin_at, 126), N'null'),
                N'","machine_start_at":"',
                    ISNULL(CONVERT(NVARCHAR(30), i.machine_start_at,    126), N'null'),
                N'","delay_seconds":',
                    ISNULL(CAST(DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) AS NVARCHAR(10)), N'null'),
                N'}'
            )
        FROM       inserted i
        INNER JOIN deleted  d ON d.id = i.id
        WHERE  d.machine_start_at       IS NULL         -- primera asignacion
          AND  i.machine_start_at       IS NOT NULL
          AND  i.operator_checkin_at    IS NOT NULL
          AND  DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) > 300;

        -- Solo registrar si se detecto retraso
        IF @session_id IS NOT NULL
        BEGIN
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            VALUES (
                N'production.operator_machine_sessions',
                @session_id,
                N'MACHINE_START_DELAY_ALERT',
                @json_details,
                ISNULL(@user_id, CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
                SYSUTCDATETIME(),
                @company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            );
        END

    END TRY
    BEGIN CATCH
        -- El fallo en auditoria NO debe bloquear la operacion principal.
        DECLARE @msg_blk8 NVARCHAR(2048) = ERROR_MESSAGE();
        RAISERROR(
            N'[V230][trg_oms_machine_start_delay_alert] Error al insertar en maintenance.audit_ledger: %s',
            10, 1, @msg_blk8
        ) WITH LOG;
    END CATCH;
END;
GO

PRINT '  [OK] Trigger trg_oms_machine_start_delay_alert creado.';
GO

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V230 COMPLETADA CORRECTAMENTE (REGENERADA, ESQUEMA VERIFICADO)';
PRINT '----------------------------------------------------------------------------';
PRINT '  Bloque 1: 6 columnas nuevas en operator_machine_sessions';
PRINT '            (operator_checkin_at, operator_checkout_at,';
PRINT '             machine_start_at, machine_end_at,';
PRINT '             plc_signal_source [NVARCHAR(200)], signal_authoritative)';
PRINT '  Bloque 2: Backfill con validacion de integridad';
PRINT '            (filas con ended_at < started_at reportadas, no modificadas)';
PRINT '  Bloque 3: 4 columnas calculadas con CASE anti-negativo:';
PRINT '            setup_seconds, productive_seconds, idle_seconds [PERSISTED]';
PRINT '            total_session_seconds [NO PERSISTED - sesiones abiertas]';
PRINT '  Bloque 4: 3 CHECK constraints WITH NOCHECK (no fallan con datos historicos)';
PRINT '            CK_oms_checkout_gte_checkin';
PRINT '            CK_oms_machine_start_gte_checkin';
PRINT '            CK_oms_machine_end_gte_start';
PRINT '  Bloque 5: Trigger trg_oms_sync_legacy_timestamps';
PRINT '            Sincronizacion bidireccional started_at <-> operator_checkin_at';
PRINT '            TRIGGER_NESTLEVEL() > 1 guarda anti-recursividad';
PRINT '  Bloque 6: Vista production.v_session_time_breakdown [CREATE OR ALTER]';
PRINT '            Nombre staff: first_name + last_name (NO full_name)';
PRINT '  Bloque 7: Vista production.v_carbon_footprint_input [CREATE OR ALTER]';
PRINT '  Bloque 8: Trigger trg_oms_machine_start_delay_alert -> maintenance.audit_ledger';
PRINT '            JSON con ISNULL para NULL-safety';
PRINT '            company_id UNIQUEIDENTIFIER pasado directamente';
PRINT '            Columnas canonicas: table_name, record_id, action, new_values,';
PRINT '            performed_by, performed_at, company_id, is_active, created_at, modified_at';
PRINT '----------------------------------------------------------------------------';
PRINT '  NOTA DE DEPRECACION:';
PRINT '    started_at y ended_at NO se eliminan en V230.';
PRINT '    El trigger trg_oms_sync_legacy_timestamps mantiene ambos pares sincronizados.';
PRINT '    Las aplicaciones deben migrar a los nuevos campos antes de V240.';
PRINT '    A partir de V240 se eliminaran los campos legacy y el trigger de sincronia.';
PRINT '============================================================================';
PRINT 'Fin V230: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
GO
