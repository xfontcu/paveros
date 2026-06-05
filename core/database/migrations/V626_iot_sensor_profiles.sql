-- =============================================================================
-- V626 — Schema iot.* + tabla maestra iot.sensor_profiles (Concilio TOP #6)
-- =============================================================================
-- Director 2026-05-31: monitorización ISO 13374 de componentes de troquel.
-- SCHEMA: iot (nuevo — contenedor de todo el dominio IoT industrial)
-- TABLA:  iot.sensor_profiles — catálogo maestro de perfiles de sensor
--         Define tipo, rango, unidad, umbrales alarma/crítico y cumplimiento.
--         Es tabla de referencia (seed + inserts futuros), no telemetría.
-- SEED:   10 perfiles típicos utillajes:
--           4 vibración IEPE 100 mV/g (x,y,z + triaxial)
--           3 temperatura (Pt100 EN 60751 + K ANSI MC96.1 + ambiente)
--           2 presión hidráulica (250 bar + 500 bar)
--           1 deformación (strain gauge puente Wheatstone)
-- NORMA:  ISO 13374:2003 Condition monitoring and diagnostics of machines
--         ISO 10816 Vibration severity | ISO/IEC 61511 Safety Instrumented
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V626 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Schema iot (idempotente) ────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'iot')
    EXEC('CREATE SCHEMA iot AUTHORIZATION dbo');
GO
PRINT '  [F1] Schema iot OK';
GO

-- ─── F2. Tabla iot.sensor_profiles ───────────────────────────────────────────
IF OBJECT_ID('iot.sensor_profiles') IS NULL
BEGIN
    CREATE TABLE iot.sensor_profiles (
        id                      INT IDENTITY(1,1)  NOT NULL,
        code                    VARCHAR(50)        NOT NULL,   -- snake_case único, ej "vibration_accel_3axis"
        sensor_type             VARCHAR(30)        NOT NULL,   -- tipo físico
        manufacturer            VARCHAR(100)       NULL,
        model                   VARCHAR(100)       NULL,
        measurement_range_min   DECIMAL(15,6)      NULL,
        measurement_range_max   DECIMAL(15,6)      NULL,
        unit                    VARCHAR(15)        NOT NULL,   -- SI o derivada: g, °C, bar, µε, A, dB...
        accuracy_pct            DECIMAL(5,3)       NULL,       -- precisión nominal (% FS)
        sampling_rate_hz        INT                NULL        DEFAULT 1000,
        threshold_alarm_low     DECIMAL(15,6)      NULL,       -- límite inferior alarma (amarillo)
        threshold_alarm_high    DECIMAL(15,6)      NULL,       -- límite superior alarma (amarillo)
        threshold_critical_low  DECIMAL(15,6)      NULL,       -- límite inferior crítico (rojo)
        threshold_critical_high DECIMAL(15,6)      NULL,       -- límite superior crítico (rojo)
        standard_compliance     VARCHAR(200)       NULL,       -- normas aplicables separadas por coma
        is_active               BIT                NOT NULL    DEFAULT 1,
        created_at              DATETIME2(3)       NOT NULL    DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_sensor_profiles        PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_sensor_profiles_code  UNIQUE (code),
        CONSTRAINT CK_sensor_profiles_type  CHECK (sensor_type IN (
            'vibration','temperature','pressure','current',
            'strain','acoustic','optical','position','other'
        )),
        CONSTRAINT CK_sensor_profiles_range CHECK (
            measurement_range_min IS NULL
            OR measurement_range_max IS NULL
            OR measurement_range_min < measurement_range_max
        )
    );
    PRINT '  [F2] iot.sensor_profiles creada';
END
ELSE PRINT '  [F2] iot.sensor_profiles ya existía';
GO

-- ─── F3. Índice lookup por tipo ──────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_sensor_profiles_type_active'
      AND object_id = OBJECT_ID('iot.sensor_profiles')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_sensor_profiles_type_active
        ON iot.sensor_profiles(sensor_type, is_active);
    PRINT '  [F3] IX_sensor_profiles_type_active creado';
END
ELSE PRINT '  [F3] IX_sensor_profiles_type_active ya existía';
GO

-- ─── F4. Seed inicial — 10 perfiles típicos utillajes (idempotente MERGE) ────
-- Vibración IEPE 100 mV/g (norma ISO 10816 zona B < 4.5 mm/s RMS, C < 7.1 mm/s)
-- Temperatura Pt100 EN 60751 clase A ±(0.15+0.002|t|)°C
-- Presión Kistler hidráulica 0–500 bar
-- Strain gauge 350 Ω puente Wheatstone ±3000 µε

MERGE iot.sensor_profiles AS tgt
USING (VALUES
    -- ── VIBRACIÓN (4) ────────────────────────────────────────────────────────
    (
        'vibration_accel_x',
        'vibration', 'Kistler', '8702B100',
        -100.0, 100.0, 'g',
        1.0, 10000,
        0.5, 4.5, NULL, 7.1,   -- ISO 10816: amarillo >0.5g, rojo >7.1 mm/s
        'ISO 13374, ISO 10816, ICP/IEPE 100mV/g'
    ),
    (
        'vibration_accel_y',
        'vibration', 'Kistler', '8702B100',
        -100.0, 100.0, 'g',
        1.0, 10000,
        0.5, 4.5, NULL, 7.1,
        'ISO 13374, ISO 10816, ICP/IEPE 100mV/g'
    ),
    (
        'vibration_accel_z',
        'vibration', 'Kistler', '8702B100',
        -100.0, 100.0, 'g',
        1.0, 10000,
        0.5, 4.5, NULL, 7.1,
        'ISO 13374, ISO 10816, ICP/IEPE 100mV/g'
    ),
    (
        'vibration_accel_3axis',
        'vibration', 'Kistler', '8763B',
        -100.0, 100.0, 'g',
        1.0, 10000,
        0.5, 4.5, NULL, 7.1,
        'ISO 13374, ISO 10816, ICP/IEPE triaxial 100mV/g'
    ),
    -- ── TEMPERATURA (3) ──────────────────────────────────────────────────────
    (
        'temperature_pt100_surface',
        'temperature', 'Omega', 'PR-10-2-100-1/8-6-E',
        -50.0, 300.0, '°C',
        0.1, 1,
        60.0, 150.0, NULL, 200.0,   -- alarma si >150°C, crítico >200°C en utillaje
        'EN 60751:2008 Pt100 Clase A, ISO 13374'
    ),
    (
        'temperature_thermo_K',
        'temperature', 'WIKA', 'TC10-AAA-K',
        -200.0, 1260.0, '°C',
        0.75, 1,
        60.0, 200.0, NULL, 350.0,
        'ANSI MC96.1 Tipo K, IEC 60584-1'
    ),
    (
        'temperature_ambient',
        'temperature', 'Sensirion', 'SHT35-DIS',
        -40.0, 125.0, '°C',
        0.1, 1,
        5.0, 40.0, NULL, 55.0,   -- temperatura ambiente taller
        'IEC 60068-2 ambiente'
    ),
    -- ── PRESIÓN (2) ──────────────────────────────────────────────────────────
    (
        'pressure_gauge_250bar',
        'pressure', 'Kistler', '4503A250',
        0.0, 250.0, 'bar',
        0.1, 1000,
        NULL, 200.0, NULL, 240.0,
        'EN 837-1, ISO 13374, OPC UA IoT'
    ),
    (
        'pressure_gauge_500bar',
        'pressure', 'Kistler', '4503A500',
        0.0, 500.0, 'bar',
        0.1, 1000,
        NULL, 400.0, NULL, 480.0,
        'EN 837-1, ISO 13374, OPC UA IoT'
    ),
    -- ── STRAIN (1) ───────────────────────────────────────────────────────────
    (
        'strain_gauge_wheatstone',
        'strain', 'HBM', '1-LY11-6/120',
        -3000.0, 3000.0, 'µε',
        0.3, 10000,
        -1500.0, 1500.0, -2500.0, 2500.0,
        'ISO 13374, VDI/VDE 2635 puente Wheatstone 350Ω'
    )
) AS src (
    code, sensor_type, manufacturer, model,
    measurement_range_min, measurement_range_max, unit,
    accuracy_pct, sampling_rate_hz,
    threshold_alarm_low, threshold_alarm_high,
    threshold_critical_low, threshold_critical_high,
    standard_compliance
)
ON tgt.code = src.code
WHEN NOT MATCHED BY TARGET THEN
    INSERT (
        code, sensor_type, manufacturer, model,
        measurement_range_min, measurement_range_max, unit,
        accuracy_pct, sampling_rate_hz,
        threshold_alarm_low, threshold_alarm_high,
        threshold_critical_low, threshold_critical_high,
        standard_compliance
    )
    VALUES (
        src.code, src.sensor_type, src.manufacturer, src.model,
        src.measurement_range_min, src.measurement_range_max, src.unit,
        src.accuracy_pct, src.sampling_rate_hz,
        src.threshold_alarm_low, src.threshold_alarm_high,
        src.threshold_critical_low, src.threshold_critical_high,
        src.standard_compliance
    )
WHEN MATCHED THEN
    UPDATE SET
        sensor_type             = src.sensor_type,
        manufacturer            = src.manufacturer,
        model                   = src.model,
        measurement_range_min   = src.measurement_range_min,
        measurement_range_max   = src.measurement_range_max,
        unit                    = src.unit,
        accuracy_pct            = src.accuracy_pct,
        sampling_rate_hz        = src.sampling_rate_hz,
        threshold_alarm_low     = src.threshold_alarm_low,
        threshold_alarm_high    = src.threshold_alarm_high,
        threshold_critical_low  = src.threshold_critical_low,
        threshold_critical_high = src.threshold_critical_high,
        standard_compliance     = src.standard_compliance;
PRINT '  [F4] 10 sensor profiles sembrados (4 vibración · 3 temperatura · 2 presión · 1 strain)';
GO

-- ─── F5. Invariante: sensor profile activo debe tener unidad y rango definido ─
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IOT-PROFILE-UNIT-RANGE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-IOT-PROFILE-UNIT-RANGE',
        'iot.sensor_profiles activo requiere unidad y rango de medida',
        N'Todo perfil de sensor activo debe tener unidad de medida + rango mín/máx. '
        + N'Sin estos datos no pueden calcularse ni alarmas ni features ML. '
        + N'ISO 13374 §5.3 exige calibración documentada.',
        'iot',
        'BD', N'V626 Director 2026-05-31 Concilio TOP #6 ISO 13374',
        N'CHECK constraint CK_sensor_profiles_range + invariante nightly',
        N'SELECT COUNT(*) AS violations FROM iot.sensor_profiles '
        + N'WHERE is_active = 1 AND (unit IS NULL OR unit = '''' '
        + N'OR measurement_range_min IS NULL OR measurement_range_max IS NULL)',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F5] INV-IOT-PROFILE-UNIT-RANGE registrado';
END
ELSE PRINT '  [F5] INV-IOT-PROFILE-UNIT-RANGE ya existía';
GO

-- ─── F6. Registro migration_history ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '626')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '626', 'V626_iot_sensor_profiles.sql', '__V626_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V626 DONE — iot.sensor_profiles + 10 seeds + INV-IOT-PROFILE-UNIT-RANGE ════';
GO
