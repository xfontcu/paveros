-- =============================================================================
-- V628 — iot.telemetry_raw (ingest IoT) + ai.component_features (ML features)
-- =============================================================================
-- Director 2026-05-31: pipeline completo datos → features para mantenimiento
-- predictivo (Remaining Useful Life) de componentes troquel.
--
-- TABLA 1: iot.telemetry_raw
--   Alta cardinalidad (>1M rows/día en planta activa). Diseñada para:
--   · Ingesta directa desde gateway OPC-UA o MQTT bridge
--   · quality_code OPC-UA estándar (0=bad, 100=good, intermedio=uncertain)
--   · Índice DESC en timestamp_utc para queries "últimas N lecturas"
--   · Índice en sensor_assignment_id para JOIN con assignments
--   Nota arquitectónica: si la BD crece >50M rows considerar partition by month
--   en una migración posterior (ADR recomendado antes de PROD con hardware H3).
--
-- TABLA 2: ai.component_features
--   Features materializadas calculadas por worker Python (worker_iot_features.py)
--   en ventanas 1h / 24h / 7d. Alimenta:
--   · Modelo ML de RUL (Remaining Useful Life) strokes P10/P50/P90
--   · Dashboard salud taller (heat map por posición troquel)
--   · Re-entrenamiento federado en Hub (ADR-025 enjambre)
--
-- NORMA: ISO 13374:2003 §6-7 — Acquisition, signal processing, feature extraction
--         ISO 17359 — General guidelines for condition monitoring
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V628 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Tabla iot.telemetry_raw ─────────────────────────────────────────────
IF OBJECT_ID('iot.telemetry_raw') IS NULL
BEGIN
    CREATE TABLE iot.telemetry_raw (
        id                    BIGINT IDENTITY(1,1) NOT NULL,
        sensor_assignment_id  UNIQUEIDENTIFIER     NOT NULL,   -- FK iot.component_sensor_assignments
        timestamp_utc         DATETIME2(3)         NOT NULL,   -- UTC siempre, conversión en frontend
        value_numeric         DECIMAL(15,6)        NOT NULL,   -- valor bruto en unidad del perfil
        quality_code          TINYINT              NOT NULL DEFAULT 100,
            -- OPC UA quality codes: 0=Bad, 64=Uncertain, 100=Good
            -- Valores 0-100 usados como proxy simplificado del modelo OPC-UA
        CONSTRAINT PK_telemetry_raw PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_telemetry_raw_assignment
            FOREIGN KEY (sensor_assignment_id)
            REFERENCES iot.component_sensor_assignments(id),
        CONSTRAINT CK_telemetry_raw_quality
            CHECK (quality_code BETWEEN 0 AND 100)
    );
    PRINT '  [F1] iot.telemetry_raw creada';
END
ELSE PRINT '  [F1] iot.telemetry_raw ya existía';
GO

-- ─── F2. Índices telemetry_raw ───────────────────────────────────────────────
-- Índice principal: queries "últimas N lecturas de un sensor en ventana temporal"
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_telemetry_raw_assignment_time_desc'
      AND object_id = OBJECT_ID('iot.telemetry_raw')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_telemetry_raw_assignment_time_desc
        ON iot.telemetry_raw(sensor_assignment_id, timestamp_utc DESC)
        INCLUDE (value_numeric, quality_code);
    PRINT '  [F2a] IX_telemetry_raw_assignment_time_desc creado';
END
ELSE PRINT '  [F2a] IX_telemetry_raw_assignment_time_desc ya existía';
GO

-- Índice temporal puro para queries de barrido por ventana de tiempo
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_telemetry_raw_timestamp_desc'
      AND object_id = OBJECT_ID('iot.telemetry_raw')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_telemetry_raw_timestamp_desc
        ON iot.telemetry_raw(timestamp_utc DESC)
        INCLUDE (sensor_assignment_id, value_numeric, quality_code);
    PRINT '  [F2b] IX_telemetry_raw_timestamp_desc creado';
END
ELSE PRINT '  [F2b] IX_telemetry_raw_timestamp_desc ya existía';
GO

-- ─── F3. Tabla ai.component_features ─────────────────────────────────────────
-- Schema ai ya existe (V465+), tabla nueva
IF OBJECT_ID('ai.component_features') IS NULL
BEGIN
    CREATE TABLE ai.component_features (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        component_instance_id   UNIQUEIDENTIFIER NOT NULL,  -- FK engineering.component_instances
        computed_at             DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        window_hours            INT              NOT NULL,  -- 1, 24 o 168 (7d)
        -- ── Features de vibración (ISO 10816 RMS) ─────────────────────────
        vibration_rms_mean      DECIMAL(12,6)    NULL,     -- g RMS medio en ventana
        vibration_rms_max       DECIMAL(12,6)    NULL,     -- g RMS pico en ventana
        vibration_rms_std       DECIMAL(12,6)    NULL,     -- desviación estándar RMS
        -- ── Features de temperatura ───────────────────────────────────────
        temperature_mean        DECIMAL(8,3)     NULL,     -- °C media
        temperature_max         DECIMAL(8,3)     NULL,     -- °C máximo
        -- ── Features de presión / anomalías ──────────────────────────────
        pressure_anomaly_count  INT              NULL,     -- nº lecturas fuera de threshold_alarm
        -- ── Features eléctricas ───────────────────────────────────────────
        current_draw_mean       DECIMAL(10,4)    NULL,     -- A media (si sensor corriente disponible)
        -- ── Features operativas troquel ───────────────────────────────────
        strokes_in_window       INT              NULL,     -- golpes en la ventana (de die_wear_counters)
        -- ── Predicciones RUL (Remaining Useful Life) ──────────────────────
        rul_strokes_p50         INT              NULL,     -- mediana golpes restantes hasta fin de vida
        rul_strokes_p10         INT              NULL,     -- percentil 10 (pesimista) — dispara alerta
        rul_strokes_p90         INT              NULL,     -- percentil 90 (optimista)
        prediction_confidence   DECIMAL(5,4)     NULL,     -- confianza 0–1 del modelo
        model_version           VARCHAR(50)      NULL,     -- versión modelo IA que generó la predicción
        CONSTRAINT PK_component_features PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_cf_component_instance
            FOREIGN KEY (component_instance_id)
            REFERENCES engineering.component_instances(id),
        CONSTRAINT CK_cf_window_hours
            CHECK (window_hours IN (1, 24, 168)),
        CONSTRAINT CK_cf_rul_coherence
            CHECK (
                rul_strokes_p10 IS NULL OR rul_strokes_p50 IS NULL OR rul_strokes_p90 IS NULL
                OR (rul_strokes_p10 <= rul_strokes_p50 AND rul_strokes_p50 <= rul_strokes_p90)
            ),
        CONSTRAINT CK_cf_confidence
            CHECK (prediction_confidence BETWEEN 0 AND 1 OR prediction_confidence IS NULL)
    );
    PRINT '  [F3] ai.component_features creada';
END
ELSE PRINT '  [F3] ai.component_features ya existía';
GO

-- ─── F4. Índices ai.component_features ───────────────────────────────────────
-- Query principal: "últimas features de cada instancia por ventana"
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_cf_instance_window_computed'
      AND object_id = OBJECT_ID('ai.component_features')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_cf_instance_window_computed
        ON ai.component_features(component_instance_id, window_hours, computed_at DESC)
        INCLUDE (rul_strokes_p50, rul_strokes_p10, prediction_confidence, model_version);
    PRINT '  [F4a] IX_cf_instance_window_computed creado';
END
ELSE PRINT '  [F4a] IX_cf_instance_window_computed ya existía';
GO

-- Query de alertas: instancias con RUL bajo en ventana 24h
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_cf_rul_alert'
      AND object_id = OBJECT_ID('ai.component_features')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_cf_rul_alert
        ON ai.component_features(window_hours, rul_strokes_p10, computed_at DESC)
        INCLUDE (component_instance_id, rul_strokes_p50, prediction_confidence)
        WHERE rul_strokes_p10 IS NOT NULL;
    PRINT '  [F4b] IX_cf_rul_alert creado';
END
ELSE PRINT '  [F4b] IX_cf_rul_alert ya existía';
GO

-- ─── F5. Invariante: features ML no deben quedar obsoletas > 48 h ────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IOT-FEATURES-FRESH')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-IOT-FEATURES-FRESH',
        'ai.component_features no debe tener registros obsoletos > 48 h',
        N'Las features ML de instancias activas con sensores asignados deben '
        + N'actualizarse al menos cada 48 horas. Features obsoletas implican '
        + N'que el worker IoT está caído o el pipeline ingest ha fallado. '
        + N'Un RUL calculado hace >48h no es fiable para decisiones de recambio. '
        + N'Advisory — no bloquea operación pero genera alerta en ai.norm_alerts.',
        'iot',
        'BD', N'V628 Director 2026-05-31 Concilio TOP #6 ISO 13374 predictive',
        N'Invariante nightly',
        N'SELECT COUNT(DISTINCT ci.id) AS violations '
        + N'FROM engineering.component_instances ci '
        + N'INNER JOIN iot.component_sensor_assignments csa '
        + N'    ON csa.component_instance_id = ci.id AND csa.is_active = 1 '
        + N'WHERE ci.is_active = 1 '
        + N'  AND NOT EXISTS ('
        + N'    SELECT 1 FROM ai.component_features cf '
        + N'    WHERE cf.component_instance_id = ci.id '
        + N'      AND cf.window_hours = 24 '
        + N'      AND cf.computed_at >= DATEADD(HOUR, -48, SYSUTCDATETIME())'
        + N'  )',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
    PRINT '  [F5] INV-IOT-FEATURES-FRESH registrado';
END
ELSE PRINT '  [F5] INV-IOT-FEATURES-FRESH ya existía';
GO

-- ─── F6. Registro migration_history ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '628')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '628', 'V628_iot_telemetry_ai_features.sql', '__V628_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V628 DONE — iot.telemetry_raw + ai.component_features + INV-IOT-FEATURES-FRESH ════';
GO
