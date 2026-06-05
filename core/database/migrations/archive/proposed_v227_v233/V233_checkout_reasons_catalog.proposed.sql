-- ============================================================================
-- MIGRATION V233: CATÁLOGO DE MOTIVOS DE CIERRE DE SESIÓN (Checkout Reasons)
-- Date: 2026-05-09
-- Purpose: Sustituir el campo de texto libre "notes" como único mecanismo de
--          registro de paradas por un catálogo estructurado y codificado.
--          Permite análisis estadístico de paradas, mantenimiento predictivo
--          (señales de vibración/temperatura), alertas automáticas y
--          cumplimiento IATF 16949 § 8.5.1.1 (control de procesos de
--          fabricación). Elimina el gap "checkout_reason missing" detectado
--          en auditoría interna 2026-Q1.
-- ============================================================================

USE PaverBD;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V233: CATÁLOGO DE MOTIVOS DE CIERRE DE SESIÓN';
PRINT 'Date: 2026-05-09';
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

            -- TRUE si el cierre exige ACR (Análisis de Causa Raíz) pendiente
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

            updated_at                  DATETIME2           NULL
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
-- SECCIÓN 1b: SEED de los 16 códigos iniciales (MERGE — idempotente)
-- ============================================================================

PRINT 'SECCIÓN 1b: Aplicando SEED de motivos de checkout (16 códigos)...';

BEGIN TRY
    MERGE production.checkout_reason_codes AS tgt
    USING (
        -- code | label | category | is_anomaly | requires_root_cause | generates_predictive_signal | severity
        VALUES
        -- ---- Cierres normales y planificados ----
        ('NORMAL_END',
         'Fin de jornada normal',
         'normal',   0, 0, 0, 1),

        ('BREAK_LUNCH',
         'Pausa para almuerzo / descanso',
         'planned',  0, 0, 0, 1),

        ('SHIFT_CHANGE',
         'Cambio de turno',
         'planned',  0, 0, 0, 1),

        ('OTHER_PLANNED',
         'Otra parada planificada',
         'planned',  0, 0, 0, 2),

        -- ---- Averías de máquina ----
        ('MACHINE_FAILURE_MECHANICAL',
         'Avería mecánica de máquina',
         'machine',  1, 1, 1, 4),

        ('MACHINE_FAILURE_ELECTRICAL',
         'Avería eléctrica de máquina',
         'machine',  1, 1, 1, 4),

        -- ---- Utillaje / Herramienta ----
        ('TOOL_BREAKAGE',
         'Rotura de herramienta / utillaje',
         'tooling',  1, 1, 0, 3),

        -- ---- Material ----
        ('MATERIAL_DEFECT',
         'Defecto en material de entrada',
         'material', 1, 1, 0, 3),

        -- ---- Calidad ----
        ('QUALITY_ISSUE',
         'Problema de calidad detectado en proceso',
         'quality',  1, 1, 0, 4),

        -- ---- Señales predictivas ----
        ('VIBRATION_ANOMALY',
         'Anomalía de vibración detectada',
         'machine',  1, 1, 1, 4),

        ('TEMPERATURE_ANOMALY',
         'Anomalía de temperatura detectada',
         'machine',  1, 1, 1, 4),

        -- ---- Infraestructura / IT ----
        ('POWER_OUTAGE',
         'Corte de suministro eléctrico',
         'machine',  1, 0, 0, 4),

        ('IT_ISSUE',
         'Incidencia de sistemas IT / software',
         'it',       1, 0, 0, 3),

        -- ---- Seguridad ----
        ('EMERGENCY_STOP',
         'Parada de emergencia (seta roja)',
         'safety',   1, 1, 0, 5),

        ('OPERATOR_INJURY',
         'Lesión de operario',
         'safety',   1, 1, 0, 5),

        -- ---- Otros no planificados ----
        ('OTHER_UNPLANNED',
         'Otra parada no planificada',
         'other',    1, 0, 0, 2)

    ) AS src (code, label, category, is_anomaly, requires_root_cause,
              generates_predictive_signal, severity)
    ON tgt.code = src.code

    WHEN MATCHED THEN
        UPDATE SET
            tgt.label                       = src.label,
            tgt.category                    = src.category,
            tgt.is_anomaly                  = src.is_anomaly,
            tgt.requires_root_cause         = src.requires_root_cause,
            tgt.generates_predictive_signal = src.generates_predictive_signal,
            tgt.severity                    = src.severity,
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
-- ============================================================================

PRINT 'SECCIÓN 2: Añadiendo columnas de checkout a operator_machine_sessions...';

BEGIN TRY

    -- Motivo estructurado de cierre de sesión
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'production'
          AND TABLE_NAME  = 'operator_machine_sessions'
          AND COLUMN_NAME = 'checkout_reason_id'
    )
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
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'production'
          AND TABLE_NAME  = 'operator_machine_sessions'
          AND COLUMN_NAME = 'checkout_notes'
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD checkout_notes NVARCHAR(500) NULL;

        PRINT '  [OK] Columna checkout_notes añadida.';
    END
    ELSE
        PRINT '  [OK] Columna checkout_notes ya existe.';

    -- Placeholder para ACR (tabla compliance futura)
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'production'
          AND TABLE_NAME  = 'operator_machine_sessions'
          AND COLUMN_NAME = 'root_cause_analysis_id'
    )
    BEGIN
        ALTER TABLE production.operator_machine_sessions
            ADD root_cause_analysis_id UNIQUEIDENTIFIER NULL;
            -- Sin FK por ahora: la tabla de ACR se creará en migración futura.
            -- Comentario de diseño: añadir FK cuando exista compliance.root_cause_analyses.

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

            -- Indica si el worker generó una alerta de mantenimiento a partir
            -- de esta señal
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
-- SECCIÓN 4: TRIGGER trg_oms_checkout_reason_enforcement
--            en production.operator_machine_sessions (AFTER UPDATE)
--
-- Regla 1: Si ended_at cambia de NULL a NOT NULL (cierre de sesión) y
--          checkout_reason_id IS NULL → ROLLBACK + error.
-- Regla 2: Si checkout_reason_id apunta a requires_root_cause = 1 y
--          root_cause_analysis_id IS NULL → permitir cierre + alerta
--          HIGH en compliance.audit_ledger.
-- Regla 3: Si checkout_reason_id apunta a generates_predictive_signal = 1
--          → INSERT en predictive_signals_queue.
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

    -- Solo actuar cuando ended_at cambia de NULL a NOT NULL (cierre de sesión)
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON i.id = d.id
        WHERE d.ended_at IS NULL
          AND i.ended_at IS NOT NULL
    )
        RETURN;

    -- ------------------------------------------------------------------
    -- REGLA 1: checkout_reason_id obligatorio al cerrar sesión
    -- ------------------------------------------------------------------
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON i.id = d.id
        WHERE d.ended_at IS NULL
          AND i.ended_at IS NOT NULL
          AND i.checkout_reason_id IS NULL
    )
    BEGIN
        RAISERROR(
            'No se puede cerrar una sesión de operario sin indicar el motivo de cierre (checkout_reason_id). Use el código NORMAL_END si fue un cierre normal de jornada.',
            16, 1
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ------------------------------------------------------------------
    -- REGLA 2: Si el motivo exige ACR y no tiene ACR asignado →
    --          permitir cierre + crear alerta HIGH en compliance.audit_ledger
    -- ------------------------------------------------------------------
    BEGIN TRY
        INSERT INTO compliance.audit_ledger (
            table_name,
            record_id,
            action,
            severity,
            details,
            created_at
        )
        SELECT
            'production.operator_machine_sessions'      AS table_name,
            i.id                                        AS record_id,
            'CHECKOUT_REQUIRES_ROOT_CAUSE_PENDING'      AS action,
            'HIGH'                                      AS severity,
            CONCAT(
                'Sesión cerrada con motivo que exige ACR. ',
                'checkout_reason_id=', CAST(i.checkout_reason_id AS NVARCHAR(36)),
                ' | codigo=', crc.code,
                ' | machine_id=', CAST(i.machine_id AS NVARCHAR(36)),
                ' | operator_id=', CAST(i.operator_id AS NVARCHAR(36)),
                ' | ended_at=', CONVERT(NVARCHAR(30), i.ended_at, 126)
            )                                           AS details,
            SYSUTCDATETIME()                            AS created_at
        FROM inserted i
        INNER JOIN deleted d
               ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE d.ended_at IS NULL
          AND i.ended_at IS NOT NULL
          AND crc.requires_root_cause = 1
          AND i.root_cause_analysis_id IS NULL;
    END TRY
    BEGIN CATCH
        -- El fallo en la alerta de compliance no debe abortar el cierre
        PRINT 'ADVERTENCIA: Fallo al registrar alerta ACR en compliance.audit_ledger: '
              + ERROR_MESSAGE();
    END CATCH

    -- ------------------------------------------------------------------
    -- REGLA 3: Si el motivo genera señal predictiva →
    --          INSERT en predictive_signals_queue
    -- ------------------------------------------------------------------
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
                'Señal predictiva generada automáticamente al cerrar sesión. ',
                'Código: ', crc.code,
                ' | Categoría: ', crc.category,
                ' | Severidad: ', CAST(crc.severity AS NVARCHAR(2))
            )                       AS notes
        FROM inserted i
        INNER JOIN deleted d
               ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE d.ended_at IS NULL
          AND i.ended_at IS NOT NULL
          AND crc.generates_predictive_signal = 1;
    END TRY
    BEGIN CATCH
        -- No bloqueante: la señal predictiva es un enriquecimiento, no un requisito
        PRINT 'ADVERTENCIA: Fallo al encolar señal predictiva: ' + ERROR_MESSAGE();
    END CATCH
END;
GO

PRINT '  [OK] Trigger trg_oms_checkout_reason_enforcement creado.';
GO

-- ============================================================================
-- SECCIÓN 5: VISTA production.v_checkout_reasons_dashboard
--            Estadísticas de cierres de sesión: último mes, top anomalías
-- ============================================================================

PRINT 'SECCIÓN 5: Creando vista production.v_checkout_reasons_dashboard...';

BEGIN TRY
    IF OBJECT_ID('production.v_checkout_reasons_dashboard', 'V') IS NOT NULL
        DROP VIEW production.v_checkout_reasons_dashboard;
END TRY
BEGIN CATCH
    PRINT '  [WARN] No se pudo eliminar la vista previa: ' + ERROR_MESSAGE();
END CATCH;
GO

CREATE VIEW production.v_checkout_reasons_dashboard
AS
/*
  Vista: production.v_checkout_reasons_dashboard
  Descripción: Agregados de motivos de cierre de sesión para el último mes
               natural completo. Permite análisis por categoría, severidad
               y máquina. Incluye ranking de los 10 motivos anormales más
               frecuentes ponderados por severidad.

  Filtro temporal: últimos 31 días (ventana deslizante) para alinearse con
                   los ciclos de revisión de producción y mantenimiento.
*/
WITH
-- CTE 1: Sesiones cerradas en los últimos 31 días con motivo de checkout
base AS (
    SELECT
        oms.id                          AS session_id,
        oms.machine_id,
        oms.operator_id,
        oms.ended_at,
        oms.checkout_reason_id,
        crc.code                        AS reason_code,
        crc.label                       AS reason_label,
        crc.category,
        crc.is_anomaly,
        crc.requires_root_cause,
        crc.generates_predictive_signal,
        crc.severity,
        -- Flag: sesión con ACR pendiente
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL
            THEN 1
            ELSE 0
        END                             AS acr_pending
    FROM production.operator_machine_sessions oms
    INNER JOIN production.checkout_reason_codes crc
            ON crc.id = oms.checkout_reason_id
    WHERE oms.ended_at IS NOT NULL
      AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
),

-- CTE 2: Conteo por categoría y severidad
by_category AS (
    SELECT
        category,
        severity,
        COUNT(*)                        AS total_sesiones,
        SUM(CAST(is_anomaly AS INT))    AS total_anomalias,
        SUM(acr_pending)                AS acr_pendientes,
        SUM(CAST(generates_predictive_signal AS INT)) AS senales_predictivas
    FROM base
    GROUP BY category, severity
),

-- CTE 3: Top 10 motivos anormales (por frecuencia × severidad)
top_anomalies AS (
    SELECT TOP 10
        reason_code,
        reason_label,
        category,
        severity,
        COUNT(*)                                AS ocurrencias,
        -- Ponderación: frecuencia × severidad para priorización de mantenimiento
        COUNT(*) * severity                     AS indice_prioridad,
        SUM(acr_pending)                        AS acr_pendientes,
        ROW_NUMBER() OVER (
            ORDER BY COUNT(*) * severity DESC,
                     COUNT(*) DESC
        )                                       AS ranking
    FROM base
    WHERE is_anomaly = 1
    GROUP BY reason_code, reason_label, category, severity
),

-- CTE 4: Conteo por máquina (para detectar máquinas problemáticas)
by_machine AS (
    SELECT
        machine_id,
        COUNT(*)                        AS total_cierres,
        SUM(CAST(is_anomaly AS INT))    AS cierres_anomalos,
        MAX(severity)                   AS severidad_maxima,
        SUM(acr_pending)                AS acr_pendientes
    FROM base
    GROUP BY machine_id
)

-- ============================================================
-- Resultado final: vista unificada para el dashboard
-- ============================================================
SELECT
    -- Bloque A: Resumen por categoría/severidad
    'BY_CATEGORY'                       AS bloque,
    bcat.category                       AS dimension_1,
    CAST(bcat.severity AS NVARCHAR(2))  AS dimension_2,
    NULL                                AS dimension_3,
    NULL                                AS dimension_4,
    bcat.total_sesiones,
    bcat.total_anomalias,
    bcat.acr_pendientes,
    bcat.senales_predictivas,
    NULL                                AS indice_prioridad,
    NULL                                AS ranking
FROM by_category bcat

UNION ALL

-- Bloque B: Top 10 motivos anormales
SELECT
    'TOP_ANOMALIES'                     AS bloque,
    ta.reason_code                      AS dimension_1,
    ta.reason_label                     AS dimension_2,
    ta.category                         AS dimension_3,
    CAST(ta.ranking AS NVARCHAR(3))     AS dimension_4,
    ta.ocurrencias                      AS total_sesiones,
    ta.ocurrencias                      AS total_anomalias,
    ta.acr_pendientes,
    0                                   AS senales_predictivas,
    ta.indice_prioridad,
    ta.ranking
FROM top_anomalies ta

UNION ALL

-- Bloque C: Resumen por máquina
SELECT
    'BY_MACHINE'                        AS bloque,
    CAST(bm.machine_id AS NVARCHAR(36)) AS dimension_1,
    NULL                                AS dimension_2,
    NULL                                AS dimension_3,
    NULL                                AS dimension_4,
    bm.total_cierres                    AS total_sesiones,
    bm.cierres_anomalos                 AS total_anomalias,
    bm.acr_pendientes,
    0                                   AS senales_predictivas,
    NULL                                AS indice_prioridad,
    NULL                                AS ranking
FROM by_machine bm;
GO

PRINT '  [OK] Vista production.v_checkout_reasons_dashboard creada.';
GO

-- ============================================================================
-- PRINT FINAL
-- ============================================================================

PRINT '';
PRINT '============================================================================';
PRINT 'MIGRATION V233 COMPLETADA CORRECTAMENTE';
PRINT '----------------------------------------------------------------------------';
PRINT '  Sección 1:  production.checkout_reason_codes → creada (+ 1 índice)';
PRINT '  Sección 1b: SEED de 16 códigos de checkout   → aplicado (MERGE)';
PRINT '  Sección 2:  operator_machine_sessions         → 3 columnas + 1 índice';
PRINT '  Sección 3:  production.predictive_signals_queue → creada (+ 2 índices)';
PRINT '  Sección 4:  Trigger trg_oms_checkout_reason_enforcement → creado';
PRINT '              · Bloquea cierre sin motivo (ROLLBACK)';
PRINT '              · Alerta HIGH en compliance.audit_ledger si ACR pendiente';
PRINT '              · Encola señal en predictive_signals_queue si aplica';
PRINT '  Sección 5:  Vista v_checkout_reasons_dashboard → creada (3 bloques)';
PRINT '----------------------------------------------------------------------------';
PRINT '  GAP CERRADO: "checkout_reason missing"';
PRINT '  Las paradas anormales quedan codificadas, analizables y alertables.';
PRINT '  Señales predictivas encoladas para el worker de mantenimiento.';
PRINT '============================================================================';
GO
