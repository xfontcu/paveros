-- ============================================================================
-- MIGRATION V233: CATALOGO DE MOTIVOS DE CIERRE DE SESION (Checkout Reasons)
-- Fichero  : V233_checkout_reasons_catalog.sql
-- Version  : REGENERADA desde cero con esquema verificado
-- Fecha    : 2026-05-09
--
-- PROPOSITO:
--   Sustituir el campo de texto libre "notes" como unico mecanismo de registro
--   de paradas por un catalogo estructurado y codificado.
--   Permite analisis estadistico de paradas, mantenimiento predictivo
--   (senales de vibracion/temperatura), alertas automaticas y cumplimiento
--   IATF 16949 §8.5.1.1 (control de procesos de fabricacion).
--   Elimina el gap "checkout_reason missing" detectado en auditoria interna 2026-Q1.
--
-- DEPENDENCIAS:
--   - production.operator_machine_sessions (V230 o anterior)
--   - master.machines
--   - box00_adn.staff
--   - maintenance.audit_ledger (TABLA CANONICA VERIFICADA)
--
-- ORDEN DE EJECUCION:
--   V233 debe ejecutarse ANTES de V231.
--   V231 asume que checkout_reason_codes y el codigo ZOMBIE_TIMEOUT ya existen.
--
-- ESQUEMA VERIFICADO APLICADO:
--   - maintenance.audit_ledger (NO audit.audit_ledger ni compliance.audit_ledger)
--   - Columnas INSERT: (table_name, record_id, action, new_values, performed_by,
--                       performed_at, company_id, is_active, created_at, modified_at)
--   - company_id en OMS es UNIQUEIDENTIFIER NOT NULL, se pasa directamente
--   - Fallback performed_by: '00000000-0000-0000-0000-000000000000' (sistema)
--   - NO USE PaverBD; - BD destino determinada por la conexion
--   - Idempotencia: IF NOT EXISTS / IF COL_LENGTH IS NULL
--   - TRY/CATCH con THROW
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V233: CATALOGO DE MOTIVOS DE CIERRE DE SESION';
PRINT 'Fecha: 2026-05-09 | Esquema: VERIFICADO';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCION 1: TABLA production.checkout_reason_codes (catalogo)
-- ============================================================================

PRINT 'SECCION 1: Creando tabla production.checkout_reason_codes...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = N'production'
          AND TABLE_NAME   = N'checkout_reason_codes'
    )
    BEGIN
        CREATE TABLE production.checkout_reason_codes (

            -- ----------------------------------------------------------------
            -- Clave primaria
            -- ----------------------------------------------------------------
            id                          UNIQUEIDENTIFIER    NOT NULL
                                        CONSTRAINT PK_checkout_reason_codes
                                            PRIMARY KEY DEFAULT NEWSEQUENTIALID(),

            -- ----------------------------------------------------------------
            -- Codigo de negocio unico (referencia en integraciones / BI)
            -- ----------------------------------------------------------------
            code                        NVARCHAR(20)        NOT NULL
                                        CONSTRAINT UQ_crc_code UNIQUE,

            -- Etiqueta de interfaz de usuario (castellano)
            label                       NVARCHAR(200)       NOT NULL,

            -- ----------------------------------------------------------------
            -- Clasificacion
            -- ----------------------------------------------------------------
            category                    NVARCHAR(30)        NOT NULL
                                        CONSTRAINT CK_crc_category CHECK (
                                            category IN (
                                                N'normal', N'planned', N'machine',
                                                N'tooling', N'material', N'quality',
                                                N'safety', N'it', N'other'
                                            )
                                        ),

            -- TRUE si la parada es anormal (dispara alarma en tiempo real)
            is_anomaly                  BIT                 NOT NULL
                                        CONSTRAINT DF_crc_is_anomaly DEFAULT 0,

            -- TRUE si el cierre exige ACR (Analisis de Causa Raiz) pendiente.
            -- Con requires_root_cause=1 la maquina queda BLOQUEADA para nuevas
            -- sesiones hasta resolver el ACR (trigger AFTER INSERT, Seccion 4b).
            requires_root_cause         BIT                 NOT NULL
                                        CONSTRAINT DF_crc_requires_root_cause DEFAULT 0,

            -- TRUE si genera senal para mantenimiento predictivo (vibracion,
            -- temperatura u otras lecturas de sensor fuera de rango)
            generates_predictive_signal BIT                 NOT NULL
                                        CONSTRAINT DF_crc_gen_predictive DEFAULT 0,

            -- Severidad: 1 (baja) -> 5 (critica / parada de linea)
            severity                    INT                 NOT NULL
                                        CONSTRAINT DF_crc_severity DEFAULT 1
                                        CONSTRAINT CK_crc_severity CHECK (
                                            severity BETWEEN 1 AND 5
                                        ),

            is_active                   BIT                 NOT NULL
                                        CONSTRAINT DF_crc_is_active DEFAULT 1,

            -- ----------------------------------------------------------------
            -- Auditoria
            -- ----------------------------------------------------------------
            created_at                  DATETIME2           NOT NULL
                                        CONSTRAINT DF_crc_created_at DEFAULT SYSUTCDATETIME(),

            -- updated_at: usado en el MERGE del SEED para detectar ediciones manuales.
            -- Si updated_at > created_at el registro fue tocado por un humano y
            -- el MERGE lo respeta.
            updated_at                  DATETIME2           NOT NULL
                                        CONSTRAINT DF_crc_updated_at DEFAULT SYSUTCDATETIME()
        );

        -- Indice para filtros habituales en UI (solo activos, ordenados)
        CREATE INDEX IX_crc_category_active
            ON production.checkout_reason_codes (category, is_active)
            INCLUDE (code, label, severity, is_anomaly);

        PRINT '  [OK] Tabla production.checkout_reason_codes creada (+ indice).';
    END
    ELSE
        PRINT '  [OK] Tabla production.checkout_reason_codes ya existe. Sin cambios.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 1 (tabla): ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 1b: SEED de 22 codigos (MERGE idempotente, respetuoso de edicion manual)
--
-- POLITICA DE MERGE:
--   WHEN MATCHED AND target.updated_at = target.created_at
--     -> Nunca fue editado manualmente: sobrescribir con valores canonicos.
--   WHEN MATCHED AND target.is_active = 0
--     -> Fue desactivado (soft-delete): reactivar y actualizar.
--   WHEN MATCHED AND updated_at <> created_at AND is_active = 1
--     -> Edicion manual posterior: NO se sobrescribe.
--   WHEN NOT MATCHED BY TARGET -> INSERT normal.
-- ============================================================================

PRINT 'SECCION 1b: Aplicando SEED de 22 codigos de motivo de checkout...';

BEGIN TRY
    MERGE production.checkout_reason_codes AS tgt
    USING (
        -- code | label | category | is_anomaly | requires_root_cause | generates_predictive_signal | severity
        VALUES
        -- ---- Cierres normales y planificados ----
        (N'NORMAL_END',
         N'Fin de jornada normal',
         N'normal',   0, 0, 0, 1),

        (N'BREAK_LUNCH',
         N'Pausa para almuerzo / descanso',
         N'planned',  0, 0, 0, 1),

        (N'SHIFT_CHANGE',
         N'Cambio de turno',
         N'planned',  0, 0, 0, 1),

        (N'OTHER_PLANNED',
         N'Otra parada planificada',
         N'planned',  0, 0, 0, 2),

        -- Mecanizado desatendido completado sin incidencias
        (N'UNATTENDED_COMPLETED',
         N'Mecanizado desatendido completado sin incidencias',
         N'normal',   0, 0, 0, 1),

        -- Cambio de utillaje / troquel (planificado)
        (N'TOOLING_CHANGE',
         N'Cambio de utillaje o troquel (planificado)',
         N'planned',  0, 0, 0, 2),

        -- ---- Averias de maquina ----
        (N'MACHINE_FAILURE_MECHANICAL',
         N'Averia mecanica de maquina',
         N'machine',  1, 1, 1, 4),

        (N'MACHINE_FAILURE_ELECTRICAL',
         N'Averia electrica de maquina',
         N'machine',  1, 1, 1, 4),

        -- ---- Utillaje / Herramienta ----
        (N'TOOL_BREAKAGE',
         N'Rotura de herramienta / utillaje',
         N'tooling',  1, 1, 0, 3),

        -- Vida de herramienta agotada (desgaste planificado que supera el limite)
        -- generates_predictive_signal=1 para alimentar el modelo de duracion de utiles
        (N'TOOL_WEAR_LIMIT',
         N'Vida de herramienta agotada (limite de desgaste alcanzado)',
         N'tooling',  1, 0, 1, 3),

        -- ---- Material ----
        (N'MATERIAL_DEFECT',
         N'Defecto en material de entrada',
         N'material', 1, 1, 0, 3),

        -- ---- Calidad ----
        (N'QUALITY_ISSUE',
         N'Problema de calidad detectado en proceso',
         N'quality',  1, 1, 0, 4),

        -- ---- Senales predictivas ----
        (N'VIBRATION_ANOMALY',
         N'Anomalia de vibracion detectada',
         N'machine',  1, 1, 1, 4),

        (N'TEMPERATURE_ANOMALY',
         N'Anomalia de temperatura detectada',
         N'machine',  1, 1, 1, 4),

        -- ---- Infraestructura / IT ----
        (N'POWER_OUTAGE',
         N'Corte de suministro electrico',
         N'machine',  1, 0, 0, 4),

        (N'IT_ISSUE',
         N'Incidencia de sistemas IT / software',
         N'it',       1, 0, 0, 3),

        -- Programa CNC incorrecto: bloquea maquina hasta ACR completado
        (N'CNC_PROGRAM_INVALID',
         N'Parada por programa CNC incorrecto o incompatible',
         N'machine',  1, 1, 0, 4),

        -- ---- Seguridad ----
        (N'EMERGENCY_STOP',
         N'Parada de emergencia (seta roja)',
         N'safety',   1, 1, 0, 5),

        (N'OPERATOR_INJURY',
         N'Lesion de operario',
         N'safety',   1, 1, 0, 5),

        -- Parada por fallo de biometria (seguridad del operario)
        (N'BIOMETRIC_AUTH_FAILED',
         N'Parada por fallo de autenticacion biometrica del operario',
         N'safety',   1, 0, 0, 4),

        -- ---- Zombie / Heartbeat ----
        -- IMPORTANTE: ZOMBIE_TIMEOUT se siembra aqui en V233.
        -- V231 NO lo inserta; solo verifica que exista y falla si no.
        -- generates_predictive_signal=1 para detectar patrones de conectividad
        (N'ZOMBIE_TIMEOUT',
         N'Sesion cerrada automaticamente por timeout de heartbeat',
         N'other',    1, 0, 1, 3),

        -- ---- Otros no planificados ----
        (N'OTHER_UNPLANNED',
         N'Otra parada no planificada',
         N'other',    1, 0, 0, 2)

    ) AS src (code, label, category, is_anomaly, requires_root_cause,
              generates_predictive_signal, severity)
    ON tgt.code = src.code

    -- Actualizar solo si la fila NUNCA fue editada manualmente
    -- (updated_at = created_at) O si fue desactivada (soft-delete)
    WHEN MATCHED AND (
            tgt.updated_at = tgt.created_at    -- nunca editado manualmente
         OR tgt.is_active  = 0                 -- recuperar desactivado
    )
    THEN UPDATE SET
            tgt.label                       = src.label,
            tgt.category                    = src.category,
            tgt.is_anomaly                  = src.is_anomaly,
            tgt.requires_root_cause         = src.requires_root_cause,
            tgt.generates_predictive_signal = src.generates_predictive_signal,
            tgt.severity                    = src.severity,
            tgt.is_active                   = 1,
            tgt.updated_at                  = SYSUTCDATETIME()

    WHEN NOT MATCHED BY TARGET THEN
        INSERT (code, label, category, is_anomaly, requires_root_cause,
                generates_predictive_signal, severity)
        VALUES (src.code, src.label, src.category, src.is_anomaly,
                src.requires_root_cause, src.generates_predictive_signal,
                src.severity);

    PRINT '  [OK] SEED aplicado: ' + CAST(@@ROWCOUNT AS NVARCHAR(10)) + ' fila(s) afectada(s).';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 1b (SEED): ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 2: COLUMNAS EN production.operator_machine_sessions
-- Idempotencia: COL_LENGTH IS NULL antes de cada ALTER ADD.
-- ============================================================================

PRINT 'SECCION 2: Anadiendo columnas de checkout a operator_machine_sessions...';

BEGIN TRY

    -- Motivo estructurado de cierre de sesion
    IF COL_LENGTH('production.operator_machine_sessions', 'checkout_reason_id') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD checkout_reason_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_checkout_reason
                    REFERENCES production.checkout_reason_codes(id)
                    ON UPDATE NO ACTION
                    ON DELETE NO ACTION;

        PRINT '  [OK] Columna checkout_reason_id anadida.';
    END
    ELSE
        PRINT '  [SKIP] Columna checkout_reason_id ya existe.';

    -- Notas libres adicionales (complemento al codigo, opcional)
    IF COL_LENGTH('production.operator_machine_sessions', 'checkout_notes') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD checkout_notes NVARCHAR(500) NULL;

        PRINT '  [OK] Columna checkout_notes anadida.';
    END
    ELSE
        PRINT '  [SKIP] Columna checkout_notes ya existe.';

    -- Placeholder para ACR (tabla de ACR se creara en migracion futura).
    -- Sin FK por ahora: anadirla cuando exista compliance.root_cause_analyses.
    IF COL_LENGTH('production.operator_machine_sessions', 'root_cause_analysis_id') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD root_cause_analysis_id UNIQUEIDENTIFIER NULL;

        PRINT '  [OK] Columna root_cause_analysis_id anadida (placeholder ACR, sin FK).';
    END
    ELSE
        PRINT '  [SKIP] Columna root_cause_analysis_id ya existe.';

    -- Indice para dashboards de paradas por motivo
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('production.operator_machine_sessions')
          AND name = N'IX_oms_checkout_reason_id'
    )
    BEGIN
        CREATE INDEX IX_oms_checkout_reason_id
            ON production.operator_machine_sessions (checkout_reason_id)
            WHERE checkout_reason_id IS NOT NULL;

        PRINT '  [OK] Indice IX_oms_checkout_reason_id creado.';
    END
    ELSE
        PRINT '  [SKIP] Indice IX_oms_checkout_reason_id ya existe.';

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 2: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 3: TABLA production.predictive_signals_queue
-- ============================================================================

PRINT 'SECCION 3: Creando tabla production.predictive_signals_queue...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = N'production'
          AND TABLE_NAME   = N'predictive_signals_queue'
    )
    BEGIN
        CREATE TABLE production.predictive_signals_queue (

            -- ----------------------------------------------------------------
            -- Clave primaria
            -- ----------------------------------------------------------------
            id                  UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT PK_predictive_signals_queue
                                    PRIMARY KEY DEFAULT NEWSEQUENTIALID(),

            -- ----------------------------------------------------------------
            -- Origen de la senal
            -- ----------------------------------------------------------------
            session_id          UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT FK_psq_session
                                    REFERENCES production.operator_machine_sessions(id)
                                    ON UPDATE NO ACTION
                                    ON DELETE NO ACTION,

            reason_code_id      UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT FK_psq_reason_code
                                    REFERENCES production.checkout_reason_codes(id)
                                    ON UPDATE NO ACTION
                                    ON DELETE NO ACTION,

            machine_id          UNIQUEIDENTIFIER    NOT NULL
                                CONSTRAINT FK_psq_machine
                                    REFERENCES master.machines(id)
                                    ON UPDATE NO ACTION
                                    ON DELETE NO ACTION,

            -- ----------------------------------------------------------------
            -- Metadatos de la senal
            -- ----------------------------------------------------------------
            signal_timestamp    DATETIME2           NOT NULL
                                CONSTRAINT DF_psq_signal_timestamp DEFAULT SYSUTCDATETIME(),

            -- ----------------------------------------------------------------
            -- Estado de procesamiento (consumido por el worker de mantenimiento)
            -- ----------------------------------------------------------------
            is_processed        BIT                 NOT NULL
                                CONSTRAINT DF_psq_is_processed DEFAULT 0,

            processed_at        DATETIME2           NULL,

            -- Indica si el worker genero una alerta de mantenimiento
            alert_generated     BIT                 NOT NULL
                                CONSTRAINT DF_psq_alert_generated DEFAULT 0,

            notes               NVARCHAR(500)       NULL
        );

        -- Indice para el worker de mantenimiento predictivo (pendientes primero)
        CREATE INDEX IX_psq_is_processed_signal_ts
            ON production.predictive_signals_queue (is_processed, signal_timestamp)
            INCLUDE (machine_id, reason_code_id)
            WHERE is_processed = 0;

        -- Indice para historial por maquina
        CREATE INDEX IX_psq_machine_id_ts
            ON production.predictive_signals_queue (machine_id, signal_timestamp DESC);

        PRINT '  [OK] Tabla production.predictive_signals_queue creada (+ 2 indices).';
    END
    ELSE
        PRINT '  [OK] Tabla production.predictive_signals_queue ya existe. Sin cambios.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Seccion 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCION 4: TRIGGER trg_oms_checkout_reason_enforcement (AFTER UPDATE)
--            en production.operator_machine_sessions
--
-- Regla 1 (siempre): Si la sesion resultante tiene ended_at IS NOT NULL
--          pero checkout_reason_id IS NULL -> ROLLBACK + error.
--          Cubre tanto el caso de cerrar sin motivo como el de borrar el
--          motivo de una sesion ya cerrada.
--
-- Regla 2: Si el motivo exige ACR y no tiene ACR asignado ->
--          permitir cierre + alerta en maintenance.audit_ledger.
--
-- Regla 3: Si el motivo genera senal predictiva ->
--          INSERT en production.predictive_signals_queue.
--
-- VERIFICADO: INSERT en maintenance.audit_ledger con columnas canonicas.
-- ============================================================================

PRINT 'SECCION 4: Creando trigger trg_oms_checkout_reason_enforcement...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_checkout_reason_enforcement', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_checkout_reason_enforcement;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_checkout_reason_enforcement
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- ----------------------------------------------------------------
    -- REGLA 1 (siempre, no solo cuando ended_at cambia):
    -- Bloquear cualquier UPDATE que deje la sesion con ended_at NOT NULL
    -- pero checkout_reason_id NULL, independientemente del campo cambiado.
    -- Cubre: cierre sin motivo + borrado manual de checkout_reason_id.
    -- ----------------------------------------------------------------
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.ended_at IS NOT NULL
          AND i.checkout_reason_id IS NULL
    )
    BEGIN
        RAISERROR(
            N'No se puede dejar una sesion cerrada sin motivo de cierre (checkout_reason_id). '
            + N'Use NORMAL_END para cierres de jornada normales.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- REGLA 2: Si el motivo exige ACR y no tiene ACR -> alerta en
    -- maintenance.audit_ledger. No bloquea, solo registra.
    -- VERIFICADO: columnas canonicas de maintenance.audit_ledger
    -- ----------------------------------------------------------------
    BEGIN TRY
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
        SELECT
            N'production.operator_machine_sessions',
            i.id,
            N'CHECKOUT_REASON_REQUIRES_ACR_PENDING',
            CONCAT(
                N'{"checkout_reason_id":"',   CAST(i.checkout_reason_id AS NVARCHAR(36)),
                N'","reason_code":"',          crc.code,
                N'","machine_id":"',           CAST(i.machine_id        AS NVARCHAR(36)),
                N'","operator_id":"',          ISNULL(CAST(i.operator_id AS NVARCHAR(36)), N'null'),
                N'","ended_at":"',             ISNULL(CONVERT(NVARCHAR(30), i.ended_at, 126), N'null'),
                N'"}'
            ),
            ISNULL(i.operator_id,
                   CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
            SYSUTCDATETIME(),
            i.company_id,
            1,
            SYSUTCDATETIME(),
            SYSUTCDATETIME()
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.requires_root_cause = 1
          AND i.root_cause_analysis_id IS NULL;
    END TRY
    BEGIN CATCH
        -- El fallo en la alerta no aborta el cierre de sesion
        PRINT N'ADVERTENCIA: Fallo al registrar alerta ACR en maintenance.audit_ledger: '
              + ERROR_MESSAGE();
    END CATCH;

    -- ----------------------------------------------------------------
    -- REGLA 3: Si el motivo genera senal predictiva ->
    -- INSERT en production.predictive_signals_queue
    -- ----------------------------------------------------------------
    BEGIN TRY
        INSERT INTO production.predictive_signals_queue (
            session_id,
            reason_code_id,
            machine_id,
            signal_timestamp,
            notes
        )
        SELECT
            i.id,
            i.checkout_reason_id,
            i.machine_id,
            i.ended_at,
            CONCAT(
                N'Senal predictiva generada al cerrar sesion. ',
                N'Codigo: ',    crc.code,
                N' | Categoria: ', crc.category,
                N' | Severidad: ', CAST(crc.severity AS NVARCHAR(2))
            )
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.generates_predictive_signal = 1;
    END TRY
    BEGIN CATCH
        -- No bloqueante: la senal predictiva es un enriquecimiento
        PRINT N'ADVERTENCIA: Fallo al encolar senal predictiva: ' + ERROR_MESSAGE();
    END CATCH;
END;
GO

PRINT '  [OK] Trigger trg_oms_checkout_reason_enforcement creado.';
GO

-- ============================================================================
-- SECCION 4b: TRIGGER trg_oms_block_machine_acr_pending (AFTER INSERT)
--             en production.operator_machine_sessions
--
-- Biblia Mecanizados §7: una maquina NO puede reiniciarse si su ultima
-- sesion cerrada tiene un motivo con requires_root_cause=1 y todavia no
-- tiene root_cause_analysis_id asignado (ACR pendiente).
--
-- LOGICA:
--   Al insertar una nueva sesion, buscar la sesion anterior de la misma
--   machine_id ordenada por ended_at DESC. Si esa sesion tiene
--   checkout_reason -> requires_root_cause=1 y root_cause_analysis_id IS NULL
--   -> ROLLBACK + mensaje con maquina, fecha y motivo.
--
-- BYPASS:
--   SESSION_CONTEXT(N'security_level') >= 5 permite saltarse el bloqueo,
--   pero genera entrada obligatoria en maintenance.audit_ledger con accion
--   'ACR_BLOCK_BYPASSED_BY_SECURITY_LEVEL'.
-- ============================================================================

PRINT 'SECCION 4b: Creando trigger trg_oms_block_machine_acr_pending...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_block_machine_acr_pending', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_block_machine_acr_pending;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar trigger previo (4b): ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_block_machine_acr_pending
ON production.operator_machine_sessions
AFTER INSERT
AS
/*
  Trigger  : trg_oms_block_machine_acr_pending
  Evento   : AFTER INSERT en production.operator_machine_sessions
  Proposito: Implementar el BLOQUEO de reinicio de maquina cuando existe un
             ACR (Analisis de Causa Raiz) pendiente en la sesion anterior
             de esa maquina (Biblia Mecanizados §7).
  Bypass   : SESSION_CONTEXT(N'security_level') >= 5 (nivel supervisor+).
             El bypass queda registrado en maintenance.audit_ledger.
  Actualizado en: V233 (esquema verificado, maintenance.audit_ledger canonico)
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @security_level INT
          = CAST(ISNULL(SESSION_CONTEXT(N'security_level'), 0) AS INT);

    DECLARE @new_session_id  UNIQUEIDENTIFIER;
    DECLARE @machine_id      UNIQUEIDENTIFIER;
    DECLARE @operator_id     UNIQUEIDENTIFIER;
    DECLARE @company_id_ins  UNIQUEIDENTIFIER;

    DECLARE @prev_session_id   UNIQUEIDENTIFIER;
    DECLARE @prev_ended_at     DATETIME2;
    DECLARE @prev_reason_code  NVARCHAR(20);
    DECLARE @prev_reason_label NVARCHAR(200);
    DECLARE @machine_name      NVARCHAR(300);
    DECLARE @msg_blk           NVARCHAR(2000);

    -- Cursor sobre filas insertadas (soporta batch insert)
    DECLARE cur_inserted CURSOR LOCAL FAST_FORWARD FOR
        SELECT i.id, i.machine_id, i.operator_id, i.company_id
        FROM   inserted i;

    OPEN cur_inserted;
    FETCH NEXT FROM cur_inserted
        INTO @new_session_id, @machine_id, @operator_id, @company_id_ins;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @prev_session_id = NULL;

        -- Buscar la sesion anterior cerrada de la misma maquina con ACR pendiente
        SELECT TOP 1
            @prev_session_id   = oms.id,
            @prev_ended_at     = oms.ended_at,
            @prev_reason_code  = crc.code,
            @prev_reason_label = crc.label
        FROM   production.operator_machine_sessions oms
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = oms.checkout_reason_id
        WHERE  oms.machine_id             = @machine_id
          AND  oms.ended_at               IS NOT NULL
          AND  oms.id                     <> @new_session_id
          AND  crc.requires_root_cause    = 1
          AND  oms.root_cause_analysis_id IS NULL
        ORDER BY oms.ended_at DESC;

        IF @prev_session_id IS NOT NULL
        BEGIN
            -- Obtener nombre de maquina para el mensaje (VERIFICADO: columna name en master.machines)
            SELECT @machine_name = ISNULL(m.name, CAST(@machine_id AS NVARCHAR(36)))
            FROM   master.machines m
            WHERE  m.id = @machine_id;

            IF @security_level >= 5
            BEGIN
                -- --------------------------------------------------------
                -- BYPASS AUTORIZADO: registrar en maintenance.audit_ledger
                -- VERIFICADO: columnas canonicas
                -- --------------------------------------------------------
                BEGIN TRY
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
                        @new_session_id,
                        N'ACR_BLOCK_BYPASSED_BY_SECURITY_LEVEL',
                        CONCAT(
                            N'{"machine":"',        @machine_name,
                            N'","prev_session_id":"', CAST(@prev_session_id AS NVARCHAR(36)),
                            N'","prev_ended_at":"',   CONVERT(NVARCHAR(30), @prev_ended_at, 126),
                            N'","reason_code":"',     @prev_reason_code,
                            N'","security_level":',   CAST(@security_level AS NVARCHAR(5)),
                            N'}'
                        ),
                        ISNULL(@operator_id,
                               CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)),
                        SYSUTCDATETIME(),
                        @company_id_ins,
                        1,
                        SYSUTCDATETIME(),
                        SYSUTCDATETIME()
                    );
                END TRY
                BEGIN CATCH
                    PRINT N'ADVERTENCIA: Fallo al registrar bypass ACR en maintenance.audit_ledger: '
                          + ERROR_MESSAGE();
                END CATCH;
            END
            ELSE
            BEGIN
                -- --------------------------------------------------------
                -- BLOQUEO EFECTIVO: ROLLBACK + mensaje descriptivo
                -- --------------------------------------------------------
                CLOSE     cur_inserted;
                DEALLOCATE cur_inserted;

                SET @msg_blk = CONCAT(
                    N'MAQUINA BLOQUEADA POR ACR PENDIENTE. ',
                    N'Maquina: "', @machine_name, N'". ',
                    N'Ultimo cierre: ', CONVERT(NVARCHAR(30), @prev_ended_at, 126), N'. ',
                    N'Motivo: ', @prev_reason_code, N' - ', @prev_reason_label, N'. ',
                    N'Resolver el Analisis de Causa Raiz antes de iniciar nueva sesion. ',
                    N'Supervisores con security_level >= 5 pueden hacer bypass con registro obligatorio.'
                );

                RAISERROR(@msg_blk, 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END

        FETCH NEXT FROM cur_inserted
            INTO @new_session_id, @machine_id, @operator_id, @company_id_ins;
    END

    CLOSE     cur_inserted;
    DEALLOCATE cur_inserted;
END;
GO

PRINT '  [OK] Trigger trg_oms_block_machine_acr_pending creado.';
GO

-- ============================================================================
-- SECCION 5: SP production.sp_purge_processed_predictive_signals
--
-- Purga la tabla predictive_signals_queue eliminando en batches los registros
-- is_processed=1 mas antiguos del umbral de retencion (default: 30 dias).
-- Las senales no procesadas (is_processed=0) NUNCA se purgan aqui.
-- Disenado para llamarse desde SQL Server Agent Job diario (03:00 UTC).
-- ============================================================================

PRINT 'SECCION 5: Creando SP production.sp_purge_processed_predictive_signals...';

BEGIN TRY
    IF OBJECT_ID('production.sp_purge_processed_predictive_signals', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_purge_processed_predictive_signals;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar SP previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE PROCEDURE production.sp_purge_processed_predictive_signals
    @dias_retencion INT  = 30,
    @batch_size     INT  = 5000
AS
/*
  Procedimiento: production.sp_purge_processed_predictive_signals
  Parametros:
    @dias_retencion : Dias a conservar senales procesadas (default 30).
    @batch_size     : Registros eliminados por iteracion (default 5000).
  Proposito: Purgar la tabla predictive_signals_queue eliminando en batches
             los registros is_processed=1 mas antiguos del umbral de retencion,
             para evitar crecimiento indefinido de la tabla.
  Politica : Retencion 30 dias para senales procesadas.
             Senales no procesadas (is_processed=0) NUNCA se purgan aqui.
  Uso tipico: Llamar desde SQL Server Agent Job diario (03:00 UTC).
             EXEC production.sp_purge_processed_predictive_signals;
  Actualizado en: V233 (esquema verificado)
*/
SET NOCOUNT ON;

DECLARE @corte          DATETIME2 = DATEADD(DAY, -@dias_retencion, SYSUTCDATETIME());
DECLARE @total_purgadas INT       = 0;
DECLARE @batch_purgadas INT       = 1;

BEGIN TRY

    WHILE @batch_purgadas > 0
    BEGIN
        DELETE TOP (@batch_size)
        FROM   production.predictive_signals_queue
        WHERE  is_processed = 1
          AND  processed_at < @corte;

        SET @batch_purgadas = @@ROWCOUNT;
        SET @total_purgadas = @total_purgadas + @batch_purgadas;
    END

    PRINT N'[sp_purge_predictive_signals] Senales purgadas: '
          + CAST(@total_purgadas AS NVARCHAR(10))
          + N' (corte: ' + CONVERT(NVARCHAR(30), @corte, 126) + N')';

    SELECT @total_purgadas AS senales_purgadas;

END TRY
BEGIN CATCH
    PRINT N'[ERROR] sp_purge_processed_predictive_signals: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '  [OK] SP production.sp_purge_processed_predictive_signals creado.';
GO

-- ============================================================================
-- SECCION 6: 3 VISTAS BI INDEPENDIENTES
--
-- Ventana temporal: ultimos 31 dias (ventana deslizante).
--
-- Vista 1: v_checkout_reasons_by_category   - resumen por categoria y severidad
-- Vista 2: v_checkout_reasons_top_anomalies - top 10 motivos anormales ponderados
-- Vista 3: v_checkout_reasons_by_machine    - resumen por maquina con nombre
-- ============================================================================

PRINT 'SECCION 6: Creando 3 vistas BI de checkout_reasons...';

GO

-- ---- Vista 1: por categoria ----
CREATE OR ALTER VIEW production.v_checkout_reasons_by_category
AS
/*
  Vista   : production.v_checkout_reasons_by_category
  Scope   : Sesiones cerradas en los ultimos 31 dias (ventana deslizante).
  Uso BI  : Tabla dinamica de paradas por categoria de motivo y severidad.
            Permite identificar que categorias acumulan mas anomalias y ACRs.
  Actualizada en: V233 (esquema verificado)
*/
SELECT
    crc.category,
    crc.severity,
    COUNT(*)                                        AS total_sesiones,
    SUM(CAST(crc.is_anomaly AS INT))                AS total_anomalias,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                               AS acr_pendientes,
    SUM(CAST(crc.generates_predictive_signal AS INT))
                                                    AS senales_predictivas
FROM production.operator_machine_sessions oms
INNER JOIN production.checkout_reason_codes crc
        ON crc.id = oms.checkout_reason_id
WHERE oms.ended_at IS NOT NULL
  AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
GROUP BY crc.category, crc.severity;
GO

PRINT '  [OK] Vista v_checkout_reasons_by_category creada.';
GO

-- ---- Vista 2: top anomalias ----
CREATE OR ALTER VIEW production.v_checkout_reasons_top_anomalies
AS
/*
  Vista   : production.v_checkout_reasons_top_anomalies
  Scope   : Sesiones cerradas en los ultimos 31 dias. Solo motivos anormales.
  Uso BI  : Ranking de los 10 motivos de parada anormal ponderados por
            ocurrencias x severidad. Prioriza que problemas atender primero.
  Actualizada en: V233 (esquema verificado)
*/
SELECT TOP 10
    crc.code                                        AS reason_code,
    crc.label                                       AS reason_label,
    crc.category,
    crc.severity,
    COUNT(*)                                        AS ocurrencias,
    COUNT(*) * crc.severity                         AS indice_prioridad,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                               AS acr_pendientes,
    ROW_NUMBER() OVER (
        ORDER BY COUNT(*) * crc.severity DESC,
                 COUNT(*) DESC
    )                                               AS ranking
FROM production.operator_machine_sessions oms
INNER JOIN production.checkout_reason_codes crc
        ON crc.id = oms.checkout_reason_id
WHERE oms.ended_at IS NOT NULL
  AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
  AND crc.is_anomaly = 1
GROUP BY crc.code, crc.label, crc.category, crc.severity;
GO

PRINT '  [OK] Vista v_checkout_reasons_top_anomalies creada.';
GO

-- ---- Vista 3: por maquina ----
CREATE OR ALTER VIEW production.v_checkout_reasons_by_machine
AS
/*
  Vista   : production.v_checkout_reasons_by_machine
  Scope   : Sesiones cerradas en los ultimos 31 dias.
  Uso BI  : Resumen de salud por maquina: cierres totales, anomalos, severidad
            maxima y ACRs pendientes. Permite detectar maquinas problematicas.
            Incluye el nombre de maquina para evitar JOINs en el informe BI.
            VERIFICADO: columna name NVARCHAR(300) en master.machines.
  Actualizada en: V233 (esquema verificado)
*/
SELECT
    oms.machine_id,
    m.name                                          AS machine_name,
    m.asset_code                                    AS machine_asset_code,
    COUNT(*)                                        AS total_cierres,
    SUM(CAST(crc.is_anomaly AS INT))                AS cierres_anomalos,
    MAX(crc.severity)                               AS severidad_maxima,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                               AS acr_pendientes
FROM production.operator_machine_sessions oms
INNER JOIN production.checkout_reason_codes crc
        ON crc.id = oms.checkout_reason_id
INNER JOIN master.machines m
        ON m.id = oms.machine_id
WHERE oms.ended_at IS NOT NULL
  AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
GROUP BY oms.machine_id, m.name, m.asset_code;
GO

PRINT '  [OK] Vista v_checkout_reasons_by_machine creada.';
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V233 COMPLETADA CORRECTAMENTE (REGENERADA, ESQUEMA VERIFICADO)';
PRINT '----------------------------------------------------------------------------';
PRINT '  Sec. 1  : production.checkout_reason_codes      -> creada (+ indice)';
PRINT '  Sec. 1b : SEED 22 codigos de checkout           -> MERGE conserva ediciones';
PRINT '            Incluye: ZOMBIE_TIMEOUT, TOOL_WEAR_LIMIT, TOOLING_CHANGE,';
PRINT '            UNATTENDED_COMPLETED, BIOMETRIC_AUTH_FAILED, CNC_PROGRAM_INVALID';
PRINT '  Sec. 2  : operator_machine_sessions             -> 3 columnas + indice';
PRINT '            (COL_LENGTH idempotente)';
PRINT '  Sec. 3  : production.predictive_signals_queue   -> creada (+ 2 indices)';
PRINT '  Sec. 4  : Trigger trg_oms_checkout_reason_enforcement (AFTER UPDATE)';
PRINT '            Bloquea ended_at NOT NULL sin checkout_reason_id (ROLLBACK)';
PRINT '            Alerta ACR en maintenance.audit_ledger (columnas canonicas)';
PRINT '            Encola senal predictiva si crc.generates_predictive_signal=1';
PRINT '  Sec. 4b : Trigger trg_oms_block_machine_acr_pending (AFTER INSERT)';
PRINT '            Bloquea reinicio de maquina con ACR pendiente (Biblia §7)';
PRINT '            Bypass: security_level >= 5 + audit log obligatorio';
PRINT '            Auditoria en maintenance.audit_ledger (columnas canonicas)';
PRINT '  Sec. 5  : SP sp_purge_processed_predictive_signals (retencion 30 dias)';
PRINT '            Batches de 5000 registros, solo is_processed=1';
PRINT '  Sec. 6  : 3 vistas BI independientes [CREATE OR ALTER]:';
PRINT '            v_checkout_reasons_by_category';
PRINT '            v_checkout_reasons_top_anomalies (TOP 10 ponderado)';
PRINT '            v_checkout_reasons_by_machine (+ asset_code)';
PRINT '----------------------------------------------------------------------------';
PRINT '  ESQUEMA VERIFICADO:';
PRINT '    maintenance.audit_ledger (NO audit.audit_ledger, NO compliance.audit_ledger)';
PRINT '    INSERT canonico: table_name, record_id, action, new_values,';
PRINT '    performed_by, performed_at, company_id, is_active, created_at, modified_at';
PRINT '    company_id UNIQUEIDENTIFIER (OMS.company_id pasado directamente)';
PRINT '    ISNULL(operator_id, 00000000-...) para fallback sistema';
PRINT '    MERGE no sobrescribe ediciones manuales (updated_at <> created_at)';
PRINT '    NOTA: V231 debe ejecutarse DESPUES de V233 (ZOMBIE_TIMEOUT ya existe aqui).';
PRINT '============================================================================';
GO
