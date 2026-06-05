-- MIGRATION V230: SESSION DUAL TIMESTAMPS (OPERATOR vs MACHINE)
-- Date: 2026-05-09
-- Purpose: Separar el instante en que el operario ficha (operator_checkin_at / operator_checkout_at)
--          del instante en que la maquina arranca/para segun senyal PLC/SCADA
--          (machine_start_at / machine_end_at).  Hoy ambos momentos se colapsan en
--          started_at / ended_at, introduciendo un sesgo sistematico de 2-5 min que
--          contamina los calculos de OEE, costes por hora-maquina y huella de carbono.
--          Esta migracion anade las nuevas columnas, hace backfill de datos existentes,
--          anade columnas calculadas persistidas, restricciones CHECK, vistas analiticas
--          y un trigger de alerta por retrasos significativos.
--
--          DEPENDENCIAS: V228 (material_lots), V229 (work_instructions), V233 (checkout_reasons)
--          Las columnas de esas migraciones se asumen presentes en tiempo de ejecucion.
--          Si no existen, los bloques IF COL_LENGTH fallaran silenciosamente.
--
-- Autor: PaverBD Migration System
-- Esquema objetivo: production.operator_machine_sessions

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '========================================================';
PRINT 'V230 - Inicio migracion dual timestamps sesion-maquina';
PRINT 'Fecha: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
PRINT '========================================================';
GO

-- ============================================================
-- BLOQUE 1: Nuevas columnas de timestamp en operator_machine_sessions
-- ============================================================
BEGIN TRY

    -- operator_checkin_at: momento en que el operario pulsa "Iniciar" en el panel
    IF COL_LENGTH('production.operator_machine_sessions', 'operator_checkin_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD operator_checkin_at DATETIME2 NULL;
        PRINT '[OK] Columna operator_checkin_at anadida.';
    END
    ELSE
        PRINT '[SKIP] operator_checkin_at ya existe.';

    -- operator_checkout_at: momento en que el operario pulsa "Finalizar"
    IF COL_LENGTH('production.operator_machine_sessions', 'operator_checkout_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD operator_checkout_at DATETIME2 NULL;
        PRINT '[OK] Columna operator_checkout_at anadida.';
    END
    ELSE
        PRINT '[SKIP] operator_checkout_at ya existe.';

    -- machine_start_at: senyal PLC — husillo arranca / programa CNC inicia
    IF COL_LENGTH('production.operator_machine_sessions', 'machine_start_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD machine_start_at DATETIME2 NULL;
        PRINT '[OK] Columna machine_start_at anadida.';
    END
    ELSE
        PRINT '[SKIP] machine_start_at ya existe.';

    -- machine_end_at: senyal PLC — husillo para / programa CNC termina
    IF COL_LENGTH('production.operator_machine_sessions', 'machine_end_at') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD machine_end_at DATETIME2 NULL;
        PRINT '[OK] Columna machine_end_at anadida.';
    END
    ELSE
        PRINT '[SKIP] machine_end_at ya existe.';

    -- plc_signal_source: URI/endpoint del que procede la senyal PLC/SCADA/OPC-UA
    -- Ejemplo: 'opcua://plc-paver-3:4840/spindle_state'
    IF COL_LENGTH('production.operator_machine_sessions', 'plc_signal_source') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD plc_signal_source NVARCHAR(50) NULL;
        PRINT '[OK] Columna plc_signal_source anadida.';
    END
    ELSE
        PRINT '[SKIP] plc_signal_source ya existe.';

    -- signal_authoritative: 1 si machine_start_at procede de sensor verificado (no entrada manual)
    IF COL_LENGTH('production.operator_machine_sessions', 'signal_authoritative') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD signal_authoritative BIT NOT NULL DEFAULT 0;
        PRINT '[OK] Columna signal_authoritative anadida.';
    END
    ELSE
        PRINT '[SKIP] signal_authoritative ya existe.';

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 1 - Nuevas columnas de timestamp.';
    THROW;
END CATCH;
GO

-- ============================================================
-- BLOQUE 2: Backfill — poblar operator_checkin/checkout con
--           los valores actuales de started_at / ended_at
--           para no romper datos historicos.
--           started_at / ended_at NO se modifican todavia
--           (deprecacion gradual, se eliminaran en V240+).
-- ============================================================
BEGIN TRY

    UPDATE production.operator_machine_sessions
    SET    operator_checkin_at = started_at
    WHERE  operator_checkin_at IS NULL
      AND  started_at           IS NOT NULL;

    PRINT '[OK] Backfill operator_checkin_at completado. Filas afectadas: '
          + CAST(@@ROWCOUNT AS NVARCHAR(20));

    UPDATE production.operator_machine_sessions
    SET    operator_checkout_at = ended_at
    WHERE  operator_checkout_at IS NULL
      AND  ended_at              IS NOT NULL;

    PRINT '[OK] Backfill operator_checkout_at completado. Filas afectadas: '
          + CAST(@@ROWCOUNT AS NVARCHAR(20));

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 2 - Backfill de timestamps.';
    THROW;
END CATCH;
GO

-- ============================================================
-- BLOQUE 3: Columnas calculadas PERSISTIDAS
--           Todas dependen de operator_checkin_at.  Se usan
--           ISNULL para manejar senyales PLC aun no recibidas.
-- ============================================================
BEGIN TRY

    -- setup_seconds: preparacion entre fichaje operario y arranque maquina
    IF COL_LENGTH('production.operator_machine_sessions', 'setup_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD setup_seconds AS
                DATEDIFF(
                    SECOND,
                    operator_checkin_at,
                    ISNULL(machine_start_at, operator_checkin_at)
                ) PERSISTED;
        PRINT '[OK] Columna calculada setup_seconds anadida.';
    END
    ELSE
        PRINT '[SKIP] setup_seconds ya existe.';

    -- productive_seconds: tiempo real con maquina activa
    IF COL_LENGTH('production.operator_machine_sessions', 'productive_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD productive_seconds AS
                DATEDIFF(
                    SECOND,
                    machine_start_at,
                    ISNULL(machine_end_at, machine_start_at)
                ) PERSISTED;
        PRINT '[OK] Columna calculada productive_seconds anadida.';
    END
    ELSE
        PRINT '[SKIP] productive_seconds ya existe.';

    -- idle_seconds: tiempo desde parada maquina hasta checkout operario
    IF COL_LENGTH('production.operator_machine_sessions', 'idle_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD idle_seconds AS
                DATEDIFF(
                    SECOND,
                    ISNULL(machine_end_at, operator_checkin_at),
                    ISNULL(operator_checkout_at, operator_checkin_at)
                ) PERSISTED;
        PRINT '[OK] Columna calculada idle_seconds anadida.';
    END
    ELSE
        PRINT '[SKIP] idle_seconds ya existe.';

    -- total_session_seconds: desde checkin hasta checkout (o ahora si sesion abierta)
    -- NOTA: SYSUTCDATETIME() hace que esta columna no sea determinista, por lo que
    --       no puede ser PERSISTED cuando operator_checkout_at es NULL.
    --       Se define como columna calculada no persistida para sesiones abiertas.
    IF COL_LENGTH('production.operator_machine_sessions', 'total_session_seconds') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD total_session_seconds AS
                DATEDIFF(
                    SECOND,
                    operator_checkin_at,
                    ISNULL(operator_checkout_at, SYSUTCDATETIME())
                );
        -- No PERSISTED: depende de SYSUTCDATETIME() para sesiones abiertas
        PRINT '[OK] Columna calculada total_session_seconds anadida (no persistida, sesiones abiertas).';
    END
    ELSE
        PRINT '[SKIP] total_session_seconds ya existe.';

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 3 - Columnas calculadas.';
    THROW;
END CATCH;
GO

-- ============================================================
-- BLOQUE 4: Restricciones CHECK para coherencia temporal
-- ============================================================
BEGIN TRY

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = 'CK_oms_checkout_gte_checkin'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD CONSTRAINT CK_oms_checkout_gte_checkin
                CHECK (operator_checkout_at IS NULL OR operator_checkout_at >= operator_checkin_at);
        PRINT '[OK] CHECK CK_oms_checkout_gte_checkin anadido.';
    END
    ELSE
        PRINT '[SKIP] CK_oms_checkout_gte_checkin ya existe.';

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = 'CK_oms_machine_start_gte_checkin'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD CONSTRAINT CK_oms_machine_start_gte_checkin
                CHECK (machine_start_at IS NULL OR machine_start_at >= operator_checkin_at);
        PRINT '[OK] CHECK CK_oms_machine_start_gte_checkin anadido.';
    END
    ELSE
        PRINT '[SKIP] CK_oms_machine_start_gte_checkin ya existe.';

    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE  name = 'CK_oms_machine_end_gte_start'
          AND  parent_object_id = OBJECT_ID('production.operator_machine_sessions')
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD CONSTRAINT CK_oms_machine_end_gte_start
                CHECK (machine_end_at IS NULL OR machine_end_at >= machine_start_at);
        PRINT '[OK] CHECK CK_oms_machine_end_gte_start anadido.';
    END
    ELSE
        PRINT '[SKIP] CK_oms_machine_end_gte_start ya existe.';

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 4 - Restricciones CHECK.';
    THROW;
END CATCH;
GO

-- ============================================================
-- BLOQUE 5: Vista production.v_session_time_breakdown
--           Desglosa cada sesion en minutos de preparacion,
--           produccion e inactividad.  Flag de alerta para
--           Mejora Continua si setup > 10 min.
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.v_session_time_breakdown', 'V') IS NOT NULL
        DROP VIEW production.v_session_time_breakdown;

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 5a - Drop vista v_session_time_breakdown.';
    THROW;
END CATCH;
GO

CREATE VIEW production.v_session_time_breakdown
AS
/*
  Vista: v_session_time_breakdown
  Proposito: Desglose temporal de cada sesion operario-maquina.
             Senyal de mejora MTM cuando setup > 10 min (setup_suspicious = 1).
  Actualizada en: V230
*/
SELECT
    oms.id                                                                  AS session_id,
    s.employee_code                                                         AS operator_code,
    s.full_name                                                             AS operator_name,
    m.machine_code,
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
    -- Un valor alto indica tiempo de formacion, ajuste o espera de material.
    -- Referencia: Metodo MTM — cada segundo de setup no productivo es mejora potencial.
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

PRINT '[OK] Vista production.v_session_time_breakdown creada/actualizada.';
GO

-- ============================================================
-- BLOQUE 6: Vista production.v_carbon_footprint_input
--           Input para modulo de sostenibilidad: distingue
--           energia productiva vs energia en espera (idle)
--           por maquina.
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.v_carbon_footprint_input', 'V') IS NOT NULL
        DROP VIEW production.v_carbon_footprint_input;

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 6a - Drop vista v_carbon_footprint_input.';
    THROW;
END CATCH;
GO

CREATE VIEW production.v_carbon_footprint_input
AS
/*
  Vista: v_carbon_footprint_input
  Proposito: Proveer al modulo de sostenibilidad los segundos de
             actividad productiva e inactividad de cada maquina,
             necesarios para calcular la huella de carbono diferenciada
             (potencia nominal activa vs potencia en standby).
  Granularidad: sesion individual.  El modulo de sostenibilidad debe
                agregar por maquina/turno/dia segun necesidad.
  Actualizada en: V230
*/
SELECT
    oms.id                                                                  AS session_id,
    oms.machine_id,
    m.machine_code,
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

    -- Si la senyal es autoritativa (sensor real) la precision del calculo CO2 es mayor
    oms.signal_authoritative,
    oms.plc_signal_source
FROM       production.operator_machine_sessions oms
INNER JOIN master.machines                      m ON m.id = oms.machine_id;
GO

PRINT '[OK] Vista production.v_carbon_footprint_input creada/actualizada.';
GO

-- ============================================================
-- BLOQUE 7: Trigger AFTER UPDATE — alerta en compliance
--           si machine_start_at llega con > 5 min de retraso
--           respecto a operator_checkin_at
-- ============================================================
BEGIN TRY

    IF OBJECT_ID('production.trg_oms_machine_start_delay_alert', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_machine_start_delay_alert;

END TRY
BEGIN CATCH
    PRINT '[ERROR] Bloque 7a - Drop trigger trg_oms_machine_start_delay_alert.';
    THROW;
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
             operario (operator_checkin_at).  Si se detecta, inserta una
             entrada de nivel WARNING en compliance.audit_ledger para que
             el equipo de Mejora Continua pueda analizar la causa raiz.
  Notas   : El trigger solo actua cuando machine_start_at pasa de NULL
             a un valor concreto (primera asignacion de senyal PLC).
  Actualizado en: V230
*/
SET NOCOUNT ON;

BEGIN TRY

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
        'MACHINE_START_DELAY'                                               AS event_type,
        'WARNING'                                                           AS event_level,
        'production'                                                        AS entity_schema,
        'operator_machine_sessions'                                         AS entity_table,
        CAST(i.id AS NVARCHAR(36))                                          AS entity_id,
        'Retraso entre check-in y arranque maquina superior a 5 min'        AS event_description,
        -- JSON minimo con datos de contexto para analisis posterior
        N'{"session_id":"' + CAST(i.id AS NVARCHAR(36))
            + '","operator_checkin_at":"' + CONVERT(NVARCHAR(30), i.operator_checkin_at, 126)
            + '","machine_start_at":"'    + CONVERT(NVARCHAR(30), i.machine_start_at, 126)
            + '","delay_seconds":'        + CAST(DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) AS NVARCHAR(10))
            + ',"machine_id":"'          + CAST(i.machine_id AS NVARCHAR(36))
            + '","operator_id":"'        + CAST(i.operator_id AS NVARCHAR(36))
            + '"}'                                                          AS event_detail_json,
        SYSUTCDATETIME()                                                    AS recorded_at
    FROM       inserted i
    INNER JOIN deleted  d ON d.id = i.id
    WHERE  d.machine_start_at IS NULL               -- solo cuando se rellena por primera vez
      AND  i.machine_start_at IS NOT NULL
      AND  i.operator_checkin_at IS NOT NULL
      AND  DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) > 300;

END TRY
BEGIN CATCH
    -- El trigger no debe bloquear la operacion principal aunque falle el log de auditoria.
    -- Se registra el error en el error log de SQL Server para diagnostico.
    DECLARE @msg NVARCHAR(2048) = ERROR_MESSAGE();
    RAISERROR('[V230][trg_oms_machine_start_delay_alert] Error al insertar en compliance.audit_ledger: %s', 10, 1, @msg) WITH LOG;
END CATCH;
GO

PRINT '[OK] Trigger production.trg_oms_machine_start_delay_alert creado/actualizado.';
GO

-- ============================================================
-- RESUMEN FINAL
-- ============================================================
PRINT '';
PRINT '========================================================';
PRINT 'V230 - Migracion completada con exito.';
PRINT '--------------------------------------------------------';
PRINT 'CAMBIOS APLICADOS:';
PRINT '  + 6 columnas nuevas en operator_machine_sessions';
PRINT '    (operator_checkin_at, operator_checkout_at,';
PRINT '     machine_start_at, machine_end_at,';
PRINT '     plc_signal_source, signal_authoritative)';
PRINT '  + Backfill: checkin/checkout <- started_at/ended_at';
PRINT '  + 4 columnas calculadas (setup_, productive_,';
PRINT '    idle_, total_session_seconds)';
PRINT '  + 3 CHECK constraints de coherencia temporal';
PRINT '  + Vista: production.v_session_time_breakdown';
PRINT '  + Vista: production.v_carbon_footprint_input';
PRINT '  + Trigger: trg_oms_machine_start_delay_alert';
PRINT '--------------------------------------------------------';
PRINT 'NOTA DE DEPRECIACION:';
PRINT '  started_at y ended_at NO se eliminan en esta version.';
PRINT '  Seguiran siendo la fuente de verdad para sistemas';
PRINT '  externos hasta V240 (prevista 2026-Q3).';
PRINT '  A partir de V240, started_at = operator_checkin_at';
PRINT '  y ended_at = operator_checkout_at seran sinonimos.';
PRINT '  Las aplicaciones deben migrar a los nuevos campos.';
PRINT '========================================================';
PRINT 'Fin V230: ' + CONVERT(NVARCHAR(30), SYSUTCDATETIME(), 126);
GO
