-- =============================================================================
-- V621 — quality.component_measurements + incertidumbre k=2 (Bloque D-E2)
-- =============================================================================
-- Metrología industrial: registro de mediciones sobre componentes de troquel
-- con incertidumbre expandida k=2 conforme GUM (Guide to the Expression of
-- Uncertainty in Measurement, JCGM 100:2008 — ISO/IEC 17025).
--
-- Schema quality ya existe (creado en sprint anterior).
-- NOTA: engineering.calibration_log no existe aún → instrument_id es
--       UNIQUEIDENTIFIER NULL sin FK (la FK se añadirá en V6xx cuando se
--       cree calibration_log). Principio PGO: no bloquear metrología por
--       ausencia de gestión de instrumentos.
--
-- quality.component_measurements:
--   - id                    : UNIQUEIDENTIFIER PK NEWSEQUENTIALID
--   - company_id            : multi-tenant
--   - die_component_id      : FK engineering.die_components
--   - component_instance_id : FK engineering.component_instances (instancia física)
--   - measurement_type      : dimensional / surface_roughness / hardness /
--                             coating_thickness / other
--   - characteristic_name   : nombre de la característica medida
--   - nominal_value         : valor nominal de diseño (NULL si no aplica)
--   - measured_value        : valor medido (instrumento)
--   - uncertainty_k2        : incertidumbre expandida k=2 (U95) GUM §4.3.6
--   - unit                  : mm / um / HRc / Ra / MPa / ...
--   - instrument_id         : FK futura engineering.calibration_log (hoy NULL-sin-FK)
--   - measured_by_staff_id  : FK box00_adn.staff (metróloga/o responsable)
--   - measured_at           : DATETIME2(3) NOT NULL
--   - in_tolerance          : BIT calculado o marcado por metróloga
--   - certificate_id        : FK futura tabla certificates
--   - notes                 : observaciones libres
--   - is_active             : soft-delete
--
-- INV-MEASUREMENT-UNCERTAINTY-K2-DECLARED:
--   Toda medición activa debe tener uncertainty_k2 > 0 (GUM obligatorio).
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V621 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Schema quality (idempotente — ya existe pero defensivo) ──────────────
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'quality')
    EXEC('CREATE SCHEMA quality AUTHORIZATION dbo');
GO
PRINT '  [F1] Schema quality verificado';
GO

-- ─── F2. Tabla quality.component_measurements ────────────────────────────────
IF OBJECT_ID('quality.component_measurements') IS NULL
BEGIN
    CREATE TABLE quality.component_measurements (
        id                    UNIQUEIDENTIFIER  NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id            UNIQUEIDENTIFIER  NOT NULL,
        die_component_id      UNIQUEIDENTIFIER  NOT NULL,
        component_instance_id UNIQUEIDENTIFIER  NULL,
        measurement_type      VARCHAR(30)       NOT NULL
            CONSTRAINT CHK_component_measurements_type
                CHECK (measurement_type IN (
                    'dimensional',        -- longitud, diámetro, conicidad, planitud...
                    'surface_roughness',  -- Ra, Rz, Rmax según ISO 4287
                    'hardness',           -- HRc, HV, HB
                    'coating_thickness',  -- TiN/TiAlN/DLC espesor (µm)
                    'other'               -- cualquier otra característica metrológica
                )),
        characteristic_name   NVARCHAR(100)     NOT NULL,  -- "Diámetro nominal Ø12h6", "Ra cara activa"
        nominal_value         DECIMAL(12,4)     NULL,       -- valor nominal diseño; NULL si es check sin nominal
        measured_value        DECIMAL(12,4)     NOT NULL,   -- valor leído en instrumento
        uncertainty_k2        DECIMAL(12,4)     NOT NULL    -- U95 incertidumbre expandida k=2 (GUM §4.3.6)
            CONSTRAINT CHK_component_measurements_uncertainty
                CHECK (uncertainty_k2 > 0),
        unit                  VARCHAR(15)       NOT NULL,   -- mm / um / HRc / Ra / MPa / N...
        -- instrument_id: sin FK hasta que engineering.calibration_log exista (V6xx)
        instrument_id         UNIQUEIDENTIFIER  NULL,       -- FK futura calibration_log.id
        measured_by_staff_id  UNIQUEIDENTIFIER  NOT NULL,
        measured_at           DATETIME2(3)      NOT NULL DEFAULT SYSUTCDATETIME(),
        in_tolerance          BIT               NULL,       -- NULL = no evaluado; 1 = en tolerancia; 0 = OOT
        certificate_id        UNIQUEIDENTIFIER  NULL,       -- FK futura quality.measurement_certificates
        notes                 NVARCHAR(500)     NULL,
        is_active             BIT               NOT NULL DEFAULT 1,
        created_at            DATETIME2(3)      NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_component_measurements
            PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_component_measurements_die_component
            FOREIGN KEY (die_component_id)
            REFERENCES engineering.die_components(id),
        CONSTRAINT FK_component_measurements_instance
            FOREIGN KEY (component_instance_id)
            REFERENCES engineering.component_instances(id),
        CONSTRAINT FK_component_measurements_staff
            FOREIGN KEY (measured_by_staff_id)
            REFERENCES box00_adn.staff(id)
    );
    PRINT '  [F2] quality.component_measurements creada';
END
ELSE PRINT '  [F2] quality.component_measurements ya existía';
GO

-- ─── F3. Índices ──────────────────────────────────────────────────────────────
-- a) Lookup por componente + tipo (consultas de historial metrológico)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_component_measurements_component_type'
      AND object_id = OBJECT_ID('quality.component_measurements')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_component_measurements_component_type
        ON quality.component_measurements(die_component_id, measurement_type, measured_at DESC)
        INCLUDE (measured_value, uncertainty_k2, in_tolerance, unit);
    PRINT '  [F3a] IX_component_measurements_component_type creado';
END

-- b) Lookup por instancia física (trazabilidad de componente serializado)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_component_measurements_instance'
      AND object_id = OBJECT_ID('quality.component_measurements')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_component_measurements_instance
        ON quality.component_measurements(component_instance_id, measured_at DESC)
        WHERE component_instance_id IS NOT NULL;
    PRINT '  [F3b] IX_component_measurements_instance creado';
END

-- c) Mediciones fuera de tolerancia (OOT) para dashboard calidad
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_component_measurements_oot'
      AND object_id = OBJECT_ID('quality.component_measurements')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_component_measurements_oot
        ON quality.component_measurements(company_id, measured_at DESC)
        INCLUDE (die_component_id, measurement_type, characteristic_name, measured_value)
        WHERE in_tolerance = 0 AND is_active = 1;
    PRINT '  [F3c] IX_component_measurements_oot creado (dashboard OOT)';
END
GO

-- ─── F4. Invariante: incertidumbre k=2 siempre declarada y > 0 ───────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MEASUREMENT-UNCERTAINTY-K2-DECLARED')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category,
         ers_section, biblia_reference,
         enforcement_mechanism, verification_query,
         violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-MEASUREMENT-UNCERTAINTY-K2-DECLARED',
        N'Toda medición de componente declara incertidumbre expandida k=2 (GUM)',
        N'quality.component_measurements.uncertainty_k2 debe ser > 0 en toda fila '
        + N'activa. La incertidumbre expandida con factor k=2 (U95) es obligatoria '
        + N'conforme GUM JCGM 100:2008 §4.3.6 e ISO/IEC 17025 §7.6. Un valor 0 '
        + N'significa que la incertidumbre no fue evaluada, lo cual invalida el '
        + N'resultado metrológico a efectos de certificación IATF 16949.',
        'calidad',
        'ISO/IEC 17025 §7.6 · GUM §4.3.6',
        N'V621 Director 2026-05-31 Bloque D-E2 Metrología PaverOS',
        N'CHECK constraint + Query nightly · Bloqueo importación si uncertainty_k2=0',
        N'SELECT COUNT(*) AS violations '
        + N'FROM quality.component_measurements '
        + N'WHERE is_active = 1 '
        + N'  AND (uncertainty_k2 IS NULL OR uncertainty_k2 <= 0)',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F4] INV-MEASUREMENT-UNCERTAINTY-K2-DECLARED registrado';
END
ELSE PRINT '  [F4] INV-MEASUREMENT-UNCERTAINTY-K2-DECLARED ya existía';
GO

-- ─── F5. Comentario de arquitectura: FK pendiente calibration_log ─────────────
-- Cuando V6xx cree engineering.calibration_log, ejecutar:
--   ALTER TABLE quality.component_measurements
--       ADD CONSTRAINT FK_component_measurements_instrument
--           FOREIGN KEY (instrument_id) REFERENCES engineering.calibration_log(id);
PRINT '  [F5] NOTA: FK instrument_id → engineering.calibration_log pendiente (V6xx)';
GO

-- ─── migration_history ────────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '621')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES
        ('621', 'V621_quality_component_measurements.sql', '__V621_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '════ V621 DONE — quality.component_measurements (k=2 GUM) + 3 índices + INV ════';
GO
