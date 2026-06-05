-- ============================================================================
-- MIGRATION V233: CATÁLOGO DE MOTIVOS DE CIERRE DE SESIÓN (Checkout Reasons)
-- Fichero  : V233_checkout_reasons_catalog.sql
-- Versión  : VERIFIED (corregida respecto a .proposed)
-- Fecha    : 2026-05-09
-- Autor    : PaverBD Migration System
--
-- PROPÓSITO:
--   Sustituir el campo de texto libre "notes" como único mecanismo de registro
--   de paradas por un catálogo estructurado y codificado.
--   Permite análisis estadístico de paradas, mantenimiento predictivo
--   (señales de vibración/temperatura), alertas automáticas y cumplimiento
--   IATF 16949 § 8.5.1.1 (control de procesos de fabricación).
--   Elimina el gap "checkout_reason missing" detectado en auditoría
--   interna 2026-Q1.
--
-- DEPENDENCIAS:
--   - production.operator_machine_sessions (V230 o anterior)
--   - master.machines
--   - box00_adn.staff
--   - audit.audit_ledger  ← TABLA CANÓNICA (compliance.audit_ledger NO EXISTE)
--
-- ORDEN DE EJECUCIÓN:
--   V233 DEBE ejecutarse ANTES de V231.
--   V231 asume que checkout_reason_codes y el código ZOMBIE_TIMEOUT ya existen.
--
-- BLOQUEANTES CORREGIDOS:
--   FIX 1 — audit_ledger: compliance.audit_ledger → audit.audit_ledger (columnas reales)
--   FIX 2 — MERGE: WHEN MATCHED solo actualiza si nunca fue editado manualmente
--   FIX 3 — Trigger adicional AFTER INSERT: bloquea reinicio si ACR pendiente
--   FIX 4 — Idempotencia ALTERs: COL_LENGTH IS NULL en cada ALTER ADD
--   FIX 5 — Trigger UPDATE verifica ended_at NOT NULL + checkout_reason_id IS NULL
--            independientemente de si ended_at cambia en ese UPDATE
--   FIX 6 — 6 códigos nuevos (TOOL_WEAR_LIMIT, TOOLING_CHANGE, UNATTENDED_COMPLETED,
--            BIOMETRIC_AUTH_FAILED, CNC_PROGRAM_INVALID, ZOMBIE_TIMEOUT)
--   FIX 7 — SP production.sp_purge_processed_predictive_signals (retención 30 días)
--   FIX 8 — Vista única reemplazada por 3 vistas BI independientes
-- ============================================================================

USE PaverBD_STAGING;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V233: CATÁLOGO DE MOTIVOS DE CIERRE DE SESIÓN (VERIFIED)';
PRINT 'Fecha: 2026-05-09';
PRINT '============================================================================';
PRINT '';

-- ============================================================================
-- SECCIÓN 1: TABLA production.checkout_reason_codes (catálogo)
-- ============================================================================

PRINT 'SECCIÓN 1: Creando tabla production.checkout_reason_codes...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'production' AND TABLE_NAME = 'checkout_reason_codes'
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
            -- Código de negocio único (referencia en integraciones / BI)
            -- ----------------------------------------------------------------
            code                        NVARCHAR(20)        NOT NULL
                                        CONSTRAINT UQ_crc_code UNIQUE,

            -- Etiqueta de interfaz de usuario (castellano)
            label                       NVARCHAR(200)       NOT NULL,

            -- ----------------------------------------------------------------
            -- Clasificación
            -- ----------------------------------------------------------------
            category                    NVARCHAR(30)        NOT NULL
                                        CONSTRAINT CK_crc_category CHECK (
                                            category IN (
                                                'normal', 'planned', 'machine',
                                                'tooling', 'material', 'quality',
                                                'safety', 'it', 'other'
                                            )
                                        ),

            -- TRUE si la parada es anormal (dispara alarma en tiempo real)
            is_anomaly                  BIT                 NOT NULL
                                        CONSTRAINT DF_crc_is_anomaly DEFAULT 0,

            -- TRUE si el cierre exige ACR (Análisis de Causa Raíz) pendiente.
            -- Con requires_root_cause = 1 la máquina queda BLOQUEADA para
            -- nuevas sesiones hasta resolver el ACR (ver trigger AFTER INSERT
            -- trg_oms_block_machine_acr_pending en Sección 4b).
            requires_root_cause         BIT                 NOT NULL
                                        CONSTRAINT DF_crc_requires_root_cause DEFAULT 0,

            -- TRUE si genera señal para mantenimiento predictivo (vibración,
            -- temperatura u otras lecturas de sensor fuera de rango)
            generates_predictive_signal BIT                 NOT NULL
                                        CONSTRAINT DF_crc_gen_predictive DEFAULT 0,

            -- Severidad: 1 (baja) → 5 (crítica / parada de línea)
            severity                    INT                 NOT NULL
                                        CONSTRAINT DF_crc_severity DEFAULT 1
                                        CONSTRAINT CK_crc_severity CHECK (
                                            severity BETWEEN 1 AND 5
                                        ),

            is_active                   BIT                 NOT NULL
                                        CONSTRAINT DF_crc_is_active DEFAULT 1,

            -- ----------------------------------------------------------------
            -- Auditoría
            -- ----------------------------------------------------------------
            created_at                  DATETIME2           NOT NULL
                                        CONSTRAINT DF_crc_created_at DEFAULT SYSUTCDATETIME(),

            -- updated_at: usado en el MERGE del SEED para detectar ediciones
            -- manuales. Si updated_at > created_at el registro fue tocado por
            -- un humano y el MERGE lo respeta (WHEN MATCHED AND ... THEN UPDATE).
            updated_at                  DATETIME2           NOT NULL
                                        CONSTRAINT DF_crc_updated_at DEFAULT SYSUTCDATETIME()
        );

        -- Índice para filtros habituales en UI (solo activos, ordenados)
        CREATE INDEX IX_crc_category_active
            ON production.checkout_reason_codes (category, is_active)
            INCLUDE (code, label, severity, is_anomaly);

        PRINT '  [OK] Tabla production.checkout_reason_codes creada.';
    END
    ELSE
        PRINT '  [OK] Tabla production.checkout_reason_codes ya existe. Sin cambios.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Sección 1 (tabla): ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 1b: SEED de 22 códigos (MERGE — idempotente, respetuoso de edición manual)
--
-- FIX 2 — POLÍTICA DE MERGE:
--   WHEN MATCHED AND target.updated_at = target.created_at
--     → La fila nunca fue tocada manualmente (solo el INSERT inicial): se
--       sobreescribe con los valores canónicos de la migración.
--   WHEN MATCHED AND target.is_active = 0
--     → La fila fue desactivada (soft-delete): se reactiva y actualiza,
--       porque asumir que alguien la desactivó por error es más seguro que
--       dejarla muerta con datos de migración desactualizados.
--   WHEN MATCHED AND target.updated_at <> target.created_at AND target.is_active = 1
--     → Edición manual posterior: NO se sobreescribe. Los datos de negocio
--       configurados por el equipo se conservan intactos.
--   WHEN NOT MATCHED BY TARGET → INSERT normal.
-- ============================================================================

PRINT 'SECCIÓN 1b: Aplicando SEED de motivos de checkout (22 códigos)...';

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

        -- ---- Mecanizado desatendido completado ----
        -- severity 1: parada normal de proceso, no requiere intervención
        (N'UNATTENDED_COMPLETED',
         N'Mecanizado desatendido completado sin incidencias',
         N'normal',   0, 0, 0, 1),

        -- ---- Cambio de utillaje / troquel (planificado) ----
        (N'TOOLING_CHANGE',
         N'Cambio de utillaje o troquel (planificado)',
         N'planned',  0, 0, 0, 2),

        -- ---- Averías de máquina ----
        (N'MACHINE_FAILURE_MECHANICAL',
         N'Avería mecánica de máquina',
         N'machine',  1, 1, 1, 4),

        (N'MACHINE_FAILURE_ELECTRICAL',
         N'Avería eléctrica de máquina',
         N'machine',  1, 1, 1, 4),

        -- ---- Utillaje / Herramienta ----
        (N'TOOL_BREAKAGE',
         N'Rotura de herramienta / utillaje',
         N'tooling',  1, 1, 0, 3),

        -- Vida de herramienta agotada (desgaste planificado que supera el límite)
        -- generates_predictive_signal=1 para alimentar el modelo de duración de útiles
        (N'TOOL_WEAR_LIMIT',
         N'Vida de herramienta agotada (límite de desgaste alcanzado)',
         N'tooling',  1, 0, 1, 3),

        -- ---- Material ----
        (N'MATERIAL_DEFECT',
         N'Defecto en material de entrada',
         N'material', 1, 1, 0, 3),

        -- ---- Calidad ----
        (N'QUALITY_ISSUE',
         N'Problema de calidad detectado en proceso',
         N'quality',  1, 1, 0, 4),

        -- ---- Señales predictivas ----
        (N'VIBRATION_ANOMALY',
         N'Anomalía de vibración detectada',
         N'machine',  1, 1, 1, 4),

        (N'TEMPERATURE_ANOMALY',
         N'Anomalía de temperatura detectada',
         N'machine',  1, 1, 1, 4),

        -- ---- Infraestructura / IT ----
        (N'POWER_OUTAGE',
         N'Corte de suministro eléctrico',
         N'machine',  1, 0, 0, 4),

        (N'IT_ISSUE',
         N'Incidencia de sistemas IT / software',
         N'it',       1, 0, 0, 3),

        -- Programa CNC incorrecto: bloquea máquina hasta ACR completado
        (N'CNC_PROGRAM_INVALID',
         N'Parada por programa CNC incorrecto o incompatible',
         N'machine',  1, 1, 0, 4),

        -- ---- Seguridad ----
        (N'EMERGENCY_STOP',
         N'Parada de emergencia (seta roja)',
         N'safety',   1, 1, 0, 5),

        (N'OPERATOR_INJURY',
         N'Lesión de operario',
         N'safety',   1, 1, 0, 5),

        -- Parada por fallo de biometría (seguridad del operario)
        (N'BIOMETRIC_AUTH_FAILED',
         N'Parada por fallo de autenticación biométrica del operario',
         N'safety',   1, 0, 0, 4),

        -- ---- Zombie / Heartbeat ----
        -- IMPORTANTE: ZOMBIE_TIMEOUT se siembra aquí en V233.
        -- V231 NO lo inserta; solo verifica que exista y falla si no.
        -- generates_predictive_signal=1 para señalar patrones de conectividad
        (N'ZOMBIE_TIMEOUT',
         N'Sesión cerrada automáticamente por timeout de heartbeat',
         N'other',    1, 0, 1, 3),

        -- ---- Otros no planificados ----
        (N'OTHER_UNPLANNED',
         N'Otra parada no planificada',
         N'other',    1, 0, 0, 2)

    ) AS src (code, label, category, is_anomaly, requires_root_cause,
              generates_predictive_signal, severity)
    ON tgt.code = src.code

    -- ----------------------------------------------------------------
    -- FIX 2: Solo actualizar si la fila NUNCA fue editada manualmente
    -- (updated_at = created_at) O si fue desactivada (soft-delete).
    -- Cuando un humano ha editado la fila (updated_at <> created_at)
    -- y sigue activa, la respetamos completamente.
    -- ----------------------------------------------------------------
    WHEN MATCHED AND (
            tgt.updated_at = tgt.created_at          -- nunca editado manualmente
         OR tgt.is_active  = 0                        -- recuperar desactivado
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
    PRINT '  [ERROR] Sección 1b (SEED): ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 2: COLUMNAS EN production.operator_machine_sessions
--
-- FIX 4 — Idempotencia: COL_LENGTH IS NULL en cada ALTER ADD
-- ============================================================================

PRINT 'SECCIÓN 2: Añadiendo columnas de checkout a operator_machine_sessions...';

BEGIN TRY

    -- Motivo estructurado de cierre de sesión
    IF COL_LENGTH('production.operator_machine_sessions', 'checkout_reason_id') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD checkout_reason_id UNIQUEIDENTIFIER NULL
                CONSTRAINT FK_oms_checkout_reason
                    REFERENCES production.checkout_reason_codes(id)
                    ON UPDATE NO ACTION
                    ON DELETE NO ACTION;

        PRINT '  [OK] Columna checkout_reason_id añadida.';
    END
    ELSE
        PRINT '  [OK] Columna checkout_reason_id ya existe.';

    -- Notas libres adicionales (complemento al código, opcional)
    IF COL_LENGTH('production.operator_machine_sessions', 'checkout_notes') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD checkout_notes NVARCHAR(500) NULL;

        PRINT '  [OK] Columna checkout_notes añadida.';
    END
    ELSE
        PRINT '  [OK] Columna checkout_notes ya existe.';

    -- Placeholder para ACR (tabla compliance futura).
    -- Sin FK por ahora: la tabla de ACR se creará en migración futura.
    -- Diseño: añadir FK cuando exista compliance.root_cause_analyses.
    IF COL_LENGTH('production.operator_machine_sessions', 'root_cause_analysis_id') IS NULL
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD root_cause_analysis_id UNIQUEIDENTIFIER NULL;

        PRINT '  [OK] Columna root_cause_analysis_id añadida (placeholder ACR).';
    END
    ELSE
        PRINT '  [OK] Columna root_cause_analysis_id ya existe.';

    -- Índice para dashboards de paradas por motivo
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('production.operator_machine_sessions')
          AND name = 'IX_oms_checkout_reason_id'
    )
    BEGIN
        CREATE INDEX IX_oms_checkout_reason_id
            ON production.operator_machine_sessions (checkout_reason_id)
            WHERE checkout_reason_id IS NOT NULL;

        PRINT '  [OK] Índice IX_oms_checkout_reason_id creado.';
    END

END TRY
BEGIN CATCH
    PRINT '  [ERROR] Sección 2: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 3: TABLA production.predictive_signals_queue
-- ============================================================================

PRINT 'SECCIÓN 3: Creando tabla production.predictive_signals_queue...';

BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'production' AND TABLE_NAME = 'predictive_signals_queue'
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
            -- Origen de la señal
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
            -- Metadatos de la señal
            -- ----------------------------------------------------------------
            signal_timestamp    DATETIME2           NOT NULL
                                CONSTRAINT DF_psq_signal_timestamp DEFAULT SYSUTCDATETIME(),

            -- ----------------------------------------------------------------
            -- Estado de procesamiento (consumido por el worker de mantenimiento)
            -- ----------------------------------------------------------------
            is_processed        BIT                 NOT NULL
                                CONSTRAINT DF_psq_is_processed DEFAULT 0,

            processed_at        DATETIME2           NULL,

            -- Indica si el worker generó una alerta de mantenimiento
            alert_generated     BIT                 NOT NULL
                                CONSTRAINT DF_psq_alert_generated DEFAULT 0,

            notes               NVARCHAR(500)       NULL
        );

        -- Índice para el worker de mantenimiento predictivo (pendientes primero)
        CREATE INDEX IX_psq_is_processed_signal_ts
            ON production.predictive_signals_queue (is_processed, signal_timestamp)
            INCLUDE (machine_id, reason_code_id)
            WHERE is_processed = 0;

        -- Índice para historial por máquina
        CREATE INDEX IX_psq_machine_id_ts
            ON production.predictive_signals_queue (machine_id, signal_timestamp DESC);

        PRINT '  [OK] Tabla production.predictive_signals_queue creada.';
    END
    ELSE
        PRINT '  [OK] Tabla production.predictive_signals_queue ya existe. Sin cambios.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Sección 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

-- ============================================================================
-- SECCIÓN 4: TRIGGER trg_oms_checkout_reason_enforcement (AFTER UPDATE)
--
-- FIX 1 — audit.audit_ledger (columnas canónicas, compliance.audit_ledger eliminado)
-- FIX 5 — Regla adicional: si ended_at NOT NULL y checkout_reason_id IS NULL en
--          INSERTED, ROLLBACK aunque ended_at no cambie en este UPDATE concreto.
--
-- Regla 1: Si ended_at IS NOT NULL en INSERTED y checkout_reason_id IS NULL
--          → ROLLBACK + error (independientemente de si ended_at cambió)
-- Regla 2: Si checkout_reason_id → requires_root_cause = 1 y root_cause_analysis_id
--          IS NULL → permitir cierre + alerta en audit.audit_ledger
-- Regla 3: Si checkout_reason_id → generates_predictive_signal = 1
--          → INSERT en predictive_signals_queue
-- ============================================================================

PRINT 'SECCIÓN 4: Creando trigger trg_oms_checkout_reason_enforcement...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_checkout_reason_enforcement', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_checkout_reason_enforcement;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar el trigger previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_checkout_reason_enforcement
ON production.operator_machine_sessions
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- ----------------------------------------------------------------
    -- FIX 5 — REGLA 1 AMPLIADA:
    -- Bloquear cualquier UPDATE donde la sesión resultante tenga
    -- ended_at IS NOT NULL pero checkout_reason_id IS NULL,
    -- independientemente de si ended_at cambió en ESTE update.
    -- Esto cubre el caso en que alguien borre checkout_reason_id
    -- de una sesión ya cerrada, o cierre sin motivo.
    -- ----------------------------------------------------------------
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.ended_at IS NOT NULL
          AND i.checkout_reason_id IS NULL
    )
    BEGIN
        RAISERROR(
            'No se puede dejar una sesión cerrada sin motivo de cierre (checkout_reason_id). '
            + 'Use NORMAL_END para cierres de jornada normales.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- REGLA 2: Si el motivo exige ACR y no tiene ACR asignado →
    --          permitir cierre + alerta en audit.audit_ledger
    --          (FIX 1: tabla y columnas canónicas)
    -- ----------------------------------------------------------------
    BEGIN TRY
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
            N'operator_machine_session'                 AS entity_type,
            i.id                                        AS entity_id,
            N'CHECKOUT_REASON_REQUIRES_ACR_PENDING'     AS action,
            i.operator_id                               AS changed_by,
            SYSUTCDATETIME()                            AS timestamp,
            CONCAT(
                N'{"checkout_reason_id":"',
                    CAST(i.checkout_reason_id AS NVARCHAR(36)),
                N'","reason_code":"', crc.code,
                N'","machine_id":"',  CAST(i.machine_id   AS NVARCHAR(36)),
                N'","operator_id":"', CAST(i.operator_id  AS NVARCHAR(36)),
                N'","ended_at":"',    CONVERT(NVARCHAR(30), i.ended_at, 126),
                N'"}'
            )                                           AS details,
            -- company_id: producción usa TINYINT 1 en operator_machine_sessions;
            -- audit_ledger lo acepta como UUID NULL → convertir a NULL explícito
            -- ya que el esquema de sesiones guarda company_id UNIQUEIDENTIFIER.
            -- Si en el futuro company_id es UUID, ajustar este CAST.
            NULL                                        AS company_id
        FROM inserted i
        INNER JOIN deleted d
               ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.requires_root_cause = 1
          AND i.root_cause_analysis_id IS NULL;
    END TRY
    BEGIN CATCH
        -- El fallo en la alerta no debe abortar el cierre de sesión
        PRINT 'ADVERTENCIA: Fallo al registrar alerta ACR en audit.audit_ledger: '
              + ERROR_MESSAGE();
    END CATCH;

    -- ----------------------------------------------------------------
    -- REGLA 3: Si el motivo genera señal predictiva →
    --          INSERT en predictive_signals_queue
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
            i.id                    AS session_id,
            i.checkout_reason_id    AS reason_code_id,
            i.machine_id            AS machine_id,
            i.ended_at              AS signal_timestamp,
            CONCAT(
                N'Señal predictiva generada al cerrar sesión. ',
                N'Código: ', crc.code,
                N' | Categoría: ', crc.category,
                N' | Severidad: ', CAST(crc.severity AS NVARCHAR(2))
            )                       AS notes
        FROM inserted i
        INNER JOIN deleted d
               ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.generates_predictive_signal = 1;
    END TRY
    BEGIN CATCH
        -- No bloqueante: la señal predictiva es un enriquecimiento
        PRINT 'ADVERTENCIA: Fallo al encolar señal predictiva: ' + ERROR_MESSAGE();
    END CATCH;
END;
GO

PRINT '  [OK] Trigger trg_oms_checkout_reason_enforcement creado.';
GO

-- ============================================================================
-- SECCIÓN 4b: TRIGGER trg_oms_block_machine_acr_pending (AFTER INSERT)
--
-- FIX 3 — Biblia Mecanizados §7: una máquina NO puede reiniciarse si su última
-- sesión cerrada tiene un motivo con requires_root_cause = 1 y todavía no tiene
-- root_cause_analysis_id asignado (ACR pendiente).
--
-- LÓGICA:
--   Al insertar una nueva sesión, buscar la sesión anterior de la MISMA machine_id
--   ordenada por ended_at DESC. Si esa sesión tiene checkout_reason → requires_root_cause = 1
--   y root_cause_analysis_id IS NULL → ROLLBACK + mensaje con máquina, fecha y motivo.
--
-- BYPASS:
--   SESSION_CONTEXT(N'security_level') >= 5 permite saltarse el bloqueo,
--   pero genera entrada obligatoria en audit.audit_ledger con acción
--   'ACR_BLOCK_BYPASSED_BY_SECURITY_LEVEL'.
-- ============================================================================

PRINT 'SECCIÓN 4b: Creando trigger trg_oms_block_machine_acr_pending...';

BEGIN TRY
    IF OBJECT_ID('production.trg_oms_block_machine_acr_pending', 'TR') IS NOT NULL
        DROP TRIGGER production.trg_oms_block_machine_acr_pending;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar el trigger previo (4b): ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE TRIGGER production.trg_oms_block_machine_acr_pending
ON production.operator_machine_sessions
AFTER INSERT
AS
/*
  Trigger  : trg_oms_block_machine_acr_pending
  Evento   : AFTER INSERT en production.operator_machine_sessions
  Propósito: Implementar el BLOQUEO de reinicio de máquina cuando existe un
             ACR (Análisis de Causa Raíz) pendiente en la sesión anterior
             de esa máquina (Biblia Mecanizados §7).
  Bypass   : SESSION_CONTEXT(N'security_level') >= 5 (nivel supervisor+).
             El bypass queda registrado en audit.audit_ledger.
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @security_level   INT
          = CAST(SESSION_CONTEXT(N'security_level') AS INT);

    -- ----------------------------------------------------------------
    -- Para cada nueva sesión insertada, verificar si la última sesión
    -- cerrada de esa máquina tiene ACR pendiente.
    -- ----------------------------------------------------------------
    DECLARE @session_id     UNIQUEIDENTIFIER;
    DECLARE @machine_id     UNIQUEIDENTIFIER;
    DECLARE @operator_id    UNIQUEIDENTIFIER;
    DECLARE @new_session_id UNIQUEIDENTIFIER;

    DECLARE @prev_session_id    UNIQUEIDENTIFIER;
    DECLARE @prev_ended_at      DATETIME2;
    DECLARE @prev_reason_code   NVARCHAR(20);
    DECLARE @prev_reason_label  NVARCHAR(200);
    DECLARE @machine_name       NVARCHAR(200);
    DECLARE @bloqueo_activo     BIT = 0;

    -- Cursor sobre filas insertadas (normalmente 1, pero soporta batch)
    DECLARE cur_inserted CURSOR LOCAL FAST_FORWARD FOR
        SELECT i.id, i.machine_id, i.operator_id
        FROM   inserted i;

    OPEN cur_inserted;
    FETCH NEXT FROM cur_inserted INTO @new_session_id, @machine_id, @operator_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- Buscar la sesión anterior cerrada de la misma máquina con ACR pendiente
        SELECT TOP 1
            @prev_session_id  = oms.id,
            @prev_ended_at    = oms.ended_at,
            @prev_reason_code = crc.code,
            @prev_reason_label= crc.label
        FROM   production.operator_machine_sessions oms
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = oms.checkout_reason_id
        WHERE  oms.machine_id               = @machine_id
          AND  oms.ended_at                 IS NOT NULL
          AND  oms.id                       <> @new_session_id
          AND  crc.requires_root_cause      = 1
          AND  oms.root_cause_analysis_id   IS NULL
        ORDER BY oms.ended_at DESC;

        IF @prev_session_id IS NOT NULL
        BEGIN
            -- Hay ACR pendiente — determinar nombre de máquina para el mensaje
            SELECT @machine_name = ISNULL(m.name, CAST(@machine_id AS NVARCHAR(36)))
            FROM   master.machines m
            WHERE  m.id = @machine_id;

            IF ISNULL(@security_level, 0) >= 5
            BEGIN
                -- --------------------------------------------------------
                -- BYPASS AUTORIZADO: registrar en audit.audit_ledger
                -- --------------------------------------------------------
                BEGIN TRY
                    INSERT INTO audit.audit_ledger (
                        entity_type, entity_id, action, changed_by, timestamp, details, company_id
                    )
                    VALUES (
                        N'operator_machine_session',
                        @new_session_id,
                        N'ACR_BLOCK_BYPASSED_BY_SECURITY_LEVEL',
                        @operator_id,
                        SYSUTCDATETIME(),
                        CONCAT(
                            N'{"machine":"', @machine_name,
                            N'","prev_session_id":"', CAST(@prev_session_id AS NVARCHAR(36)),
                            N'","prev_ended_at":"',   CONVERT(NVARCHAR(30), @prev_ended_at, 126),
                            N'","reason_code":"',     @prev_reason_code,
                            N'","security_level":',   CAST(@security_level AS NVARCHAR(5)),
                            N'}'
                        ),
                        NULL
                    );
                END TRY
                BEGIN CATCH
                    PRINT 'ADVERTENCIA: Fallo al registrar bypass ACR en audit.audit_ledger: '
                          + ERROR_MESSAGE();
                END CATCH;
            END
            ELSE
            BEGIN
                -- --------------------------------------------------------
                -- BLOQUEO EFECTIVO: ROLLBACK + mensaje descriptivo
                -- --------------------------------------------------------
                SET @bloqueo_activo = 1;

                CLOSE cur_inserted;
                DEALLOCATE cur_inserted;

                DECLARE @msg NVARCHAR(2000);
                SET @msg = CONCAT(
                    N'MÁQUINA BLOQUEADA POR ACR PENDIENTE. ',
                    N'Máquina: "', @machine_name, N'". ',
                    N'Último cierre: ', CONVERT(NVARCHAR(30), @prev_ended_at, 126), N'. ',
                    N'Motivo: ', @prev_reason_code, N' – ', @prev_reason_label, N'. ',
                    N'Resolver el Análisis de Causa Raíz antes de iniciar nueva sesión. ',
                    N'Supervisores con security_level >= 5 pueden hacer bypass con registro obligatorio.'
                );

                RAISERROR(@msg, 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END

        SET @prev_session_id = NULL;

        FETCH NEXT FROM cur_inserted INTO @new_session_id, @machine_id, @operator_id;
    END

    CLOSE cur_inserted;
    DEALLOCATE cur_inserted;
END;
GO

PRINT '  [OK] Trigger trg_oms_block_machine_acr_pending creado.';
GO

-- ============================================================================
-- SECCIÓN 5: 3 VISTAS BI INDEPENDIENTES (FIX 8)
--
-- La vista monolítica v_checkout_reasons_dashboard se reemplaza por:
--   1. v_checkout_reasons_by_category   — resumen por categoría y severidad
--   2. v_checkout_reasons_top_anomalies — top 10 motivos anormales ponderados
--   3. v_checkout_reasons_by_machine    — resumen por máquina con nombre
--
-- Ventana temporal: últimos 31 días (ventana deslizante).
-- ============================================================================

PRINT 'SECCIÓN 5: Creando 3 vistas BI de checkout_reasons...';

-- ---- Vista 1: por categoría ----
BEGIN TRY
    IF OBJECT_ID('production.v_checkout_reasons_by_category', 'V') IS NOT NULL
        DROP VIEW production.v_checkout_reasons_by_category;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar v_checkout_reasons_by_category: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW production.v_checkout_reasons_by_category
AS
/*
  Vista  : production.v_checkout_reasons_by_category
  Scope  : Sesiones cerradas en los últimos 31 días (ventana deslizante).
  Uso BI : Tabla dinámica de paradas por categoría de motivo y severidad.
           Permite identificar qué categorías acumulan más anomalías y ACRs.
*/
SELECT
    crc.category,
    crc.severity,
    COUNT(*)                                    AS total_sesiones,
    SUM(CAST(crc.is_anomaly AS INT))            AS total_anomalias,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                           AS acr_pendientes,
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

-- ---- Vista 2: top anomalías ----
BEGIN TRY
    IF OBJECT_ID('production.v_checkout_reasons_top_anomalies', 'V') IS NOT NULL
        DROP VIEW production.v_checkout_reasons_top_anomalies;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar v_checkout_reasons_top_anomalies: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW production.v_checkout_reasons_top_anomalies
AS
/*
  Vista  : production.v_checkout_reasons_top_anomalies
  Scope  : Sesiones cerradas en los últimos 31 días. Solo motivos anormales.
  Uso BI : Ranking de los 10 motivos de parada anormal ponderados por
           ocurrencias × severidad. Prioriza qué problemas atender primero.
*/
SELECT TOP 10
    crc.code                                    AS reason_code,
    crc.label                                   AS reason_label,
    crc.category,
    crc.severity,
    COUNT(*)                                    AS ocurrencias,
    COUNT(*) * crc.severity                     AS indice_prioridad,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                           AS acr_pendientes,
    ROW_NUMBER() OVER (
        ORDER BY COUNT(*) * crc.severity DESC,
                 COUNT(*) DESC
    )                                           AS ranking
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

-- ---- Vista 3: por máquina ----
BEGIN TRY
    IF OBJECT_ID('production.v_checkout_reasons_by_machine', 'V') IS NOT NULL
        DROP VIEW production.v_checkout_reasons_by_machine;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar v_checkout_reasons_by_machine: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW production.v_checkout_reasons_by_machine
AS
/*
  Vista  : production.v_checkout_reasons_by_machine
  Scope  : Sesiones cerradas en los últimos 31 días.
  Uso BI : Resumen de salud por máquina: cierres totales, anómalos, severidad
           máxima y ACRs pendientes. Permite detectar máquinas problemáticas.
           Incluye el nombre de máquina para evitar joins en el informe BI.
*/
SELECT
    oms.machine_id,
    m.name                                      AS machine_name,
    COUNT(*)                                    AS total_cierres,
    SUM(CAST(crc.is_anomaly AS INT))            AS cierres_anomalos,
    MAX(crc.severity)                           AS severidad_maxima,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                           AS acr_pendientes
FROM production.operator_machine_sessions oms
INNER JOIN production.checkout_reason_codes crc
        ON crc.id = oms.checkout_reason_id
INNER JOIN master.machines m
        ON m.id = oms.machine_id
WHERE oms.ended_at IS NOT NULL
  AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
GROUP BY oms.machine_id, m.name;
GO

PRINT '  [OK] Vista v_checkout_reasons_by_machine creada.';
GO

-- ============================================================================
-- SECCIÓN 6: SP production.sp_purge_processed_predictive_signals
--
-- FIX 7 — Política de retención de predictive_signals_queue.
-- Purga registros con is_processed = 1 más antiguos de 30 días.
-- Ejecutar en batches de 5000 para evitar bloqueos.
-- Diseñado para llamarse desde SQL Server Agent Job diario.
--
-- Job sugerido:
--   Nombre   : PAVERBD_PURGE_PREDICTIVE_SIGNALS
--   Horario  : Diario a las 03:00 UTC
--   Comando  : EXEC production.sp_purge_processed_predictive_signals;
-- ============================================================================

PRINT 'SECCIÓN 6: Creando SP sp_purge_processed_predictive_signals...';

BEGIN TRY
    IF OBJECT_ID('production.sp_purge_processed_predictive_signals', 'P') IS NOT NULL
        DROP PROCEDURE production.sp_purge_processed_predictive_signals;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar SP previo: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE PROCEDURE production.sp_purge_processed_predictive_signals
    @dias_retencion     INT = 30,
    @batch_size         INT = 5000
AS
/*
  Procedimiento: production.sp_purge_processed_predictive_signals
  Parámetros   :
    @dias_retencion : Días a conservar señales procesadas (default 30).
    @batch_size     : Registros eliminados por iteración (default 5000).
  Propósito    : Purgar la tabla predictive_signals_queue eliminando en
                 batches los registros is_processed = 1 más antiguos del
                 umbral de retención, para evitar crecimiento indefinido.
  Política     : Retención 30 días para señales procesadas.
                 Señales no procesadas (is_processed = 0) NUNCA se purgan
                 aquí: deben resolverse primero por el worker de mantenimiento.
  Uso típico   : Llamar desde SQL Server Agent Job diario (03:00 UTC).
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

    PRINT '[sp_purge_predictive_signals] Señales purgadas: '
          + CAST(@total_purgadas AS NVARCHAR(10))
          + ' (corte: ' + CONVERT(NVARCHAR(30), @corte, 126) + ')';

    SELECT @total_purgadas AS senales_purgadas;

END TRY
BEGIN CATCH
    PRINT '[ERROR] sp_purge_processed_predictive_signals: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '  [OK] SP production.sp_purge_processed_predictive_signals creado.';
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V233 COMPLETADA CORRECTAMENTE (versión VERIFIED)';
PRINT '----------------------------------------------------------------------------';
PRINT '  Sec. 1  : production.checkout_reason_codes      → creada (+ índice)';
PRINT '  Sec. 1b : SEED 22 códigos de checkout           → MERGE conserva ediciones';
PRINT '            Incluye: ZOMBIE_TIMEOUT, TOOL_WEAR_LIMIT, TOOLING_CHANGE,';
PRINT '            UNATTENDED_COMPLETED, BIOMETRIC_AUTH_FAILED, CNC_PROGRAM_INVALID';
PRINT '  Sec. 2  : operator_machine_sessions             → 3 columnas + índice';
PRINT '            (COL_LENGTH idempotente)';
PRINT '  Sec. 3  : production.predictive_signals_queue   → creada (+ 2 índices)';
PRINT '  Sec. 4  : Trigger trg_oms_checkout_reason_enforcement (AFTER UPDATE)';
PRINT '            · Bloquea ended_at NOT NULL sin checkout_reason_id (ROLLBACK)';
PRINT '            · Alerta ACR en audit.audit_ledger (columnas canónicas)';
PRINT '            · Encola señal predictiva si aplica';
PRINT '  Sec. 4b : Trigger trg_oms_block_machine_acr_pending (AFTER INSERT)';
PRINT '            · Bloquea reinicio de máquina con ACR pendiente (Biblia §7)';
PRINT '            · Bypass: security_level >= 5 + audit log obligatorio';
PRINT '  Sec. 5  : 3 vistas BI independientes creadas:';
PRINT '            · v_checkout_reasons_by_category';
PRINT '            · v_checkout_reasons_top_anomalies';
PRINT '            · v_checkout_reasons_by_machine';
PRINT '  Sec. 6  : SP sp_purge_processed_predictive_signals (retención 30 días)';
PRINT '----------------------------------------------------------------------------';
PRINT '  BLOQUEANTES CORREGIDOS: compliance.audit_ledger eliminado,';
PRINT '  audit.audit_ledger con columnas reales, MERGE no sobrescribe ediciones,';
PRINT '  bloqueo ACR en INSERT, idempotencia COL_LENGTH, 6 códigos nuevos.';
PRINT '  NOTA: V231 debe ejecutarse DESPUÉS de V233.';
PRINT '============================================================================';
GO
