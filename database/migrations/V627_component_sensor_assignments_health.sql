-- =============================================================================
-- V627 — iot.component_sensor_assignments + health score en component_instances
-- =============================================================================
-- Director 2026-05-31: asignación de sensores a componentes físicos de troquel
-- y campo de health score en instancias.
--
-- TABLA NUEVA: iot.component_sensor_assignments
--   Registra qué sensor (perfil + número serie) está montado en qué componente.
--   Target dual: die_component_id (definición) O component_instance_id (físico).
--   CHECK garantiza que al menos uno de los dos no es NULL.
--   La asignación a instancia es la más útil para IoT en tiempo real
--   (instancia física = componente instalado en troquel activo).
--
-- ALTER: engineering.component_instances
--   + health_score_0_100   → score 0-100 calculado por workers IA
--   + health_score_method  → trazabilidad del método de cálculo
--   + health_score_updated_at / confidence → para auditoría y umbrales
--
-- INV: INV-IOT-SENSOR-ACTIVE-DATA (sensor activo con last_data > 24h es alerta)
--
-- NORMA: ISO 13374:2003 §6 — Data acquisition and signal processing
--         ISO 17359 — Condition monitoring and diagnostics of machines
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V627 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. Tabla iot.component_sensor_assignments ───────────────────────────────
IF OBJECT_ID('iot.component_sensor_assignments') IS NULL
BEGIN
    CREATE TABLE iot.component_sensor_assignments (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        company_id              UNIQUEIDENTIFIER NOT NULL,      -- RLS multi-tenant
        die_component_id        UNIQUEIDENTIFIER NULL,          -- FK a definición componente
        component_instance_id   UNIQUEIDENTIFIER NULL,          -- FK a instancia física
        sensor_profile_id       INT              NOT NULL,      -- FK a iot.sensor_profiles
        sensor_serial_number    VARCHAR(50)      NOT NULL,      -- número serie hardware
        mount_position          NVARCHAR(200)    NULL,          -- descripción posición física
        mount_orientation       VARCHAR(20)      NULL,          -- orientación montaje
        assigned_at             DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        is_active               BIT              NOT NULL DEFAULT 1,
        last_data_received_at   DATETIME2(3)     NULL,          -- actualizado por worker IoT ingest
        CONSTRAINT PK_component_sensor_assignments
            PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_csa_die_component
            FOREIGN KEY (die_component_id)
            REFERENCES engineering.die_components(id),
        CONSTRAINT FK_csa_component_instance
            FOREIGN KEY (component_instance_id)
            REFERENCES engineering.component_instances(id),
        CONSTRAINT FK_csa_sensor_profile
            FOREIGN KEY (sensor_profile_id)
            REFERENCES iot.sensor_profiles(id),
        CONSTRAINT CK_csa_target
            CHECK (die_component_id IS NOT NULL OR component_instance_id IS NOT NULL),
        CONSTRAINT CK_csa_orientation
            CHECK (mount_orientation IN ('axial','radial','tangential','other') OR mount_orientation IS NULL)
    );
    PRINT '  [F1] iot.component_sensor_assignments creada';
END
ELSE PRINT '  [F1] iot.component_sensor_assignments ya existía';
GO

-- ─── F2. Índices de búsqueda frecuente ───────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_csa_component_instance_active'
      AND object_id = OBJECT_ID('iot.component_sensor_assignments')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_csa_component_instance_active
        ON iot.component_sensor_assignments(component_instance_id, is_active)
        INCLUDE (sensor_profile_id, last_data_received_at)
        WHERE component_instance_id IS NOT NULL;
    PRINT '  [F2a] IX_csa_component_instance_active creado';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_csa_die_component_active'
      AND object_id = OBJECT_ID('iot.component_sensor_assignments')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_csa_die_component_active
        ON iot.component_sensor_assignments(die_component_id, is_active)
        INCLUDE (sensor_profile_id, last_data_received_at)
        WHERE die_component_id IS NOT NULL;
    PRINT '  [F2b] IX_csa_die_component_active creado';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_csa_company_active'
      AND object_id = OBJECT_ID('iot.component_sensor_assignments')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_csa_company_active
        ON iot.component_sensor_assignments(company_id, is_active, last_data_received_at);
    PRINT '  [F2c] IX_csa_company_active creado';
END;
GO

-- ─── F3. ALTER engineering.component_instances — health score fields ──────────
-- NOTA: component_instances NO es tabla temporal, ALTER seguro sin SYSTEM_TIME
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'health_score_0_100'
)
BEGIN
    ALTER TABLE engineering.component_instances
        ADD health_score_0_100 TINYINT NULL
            CONSTRAINT CK_ci_health_score CHECK (health_score_0_100 BETWEEN 0 AND 100);
    PRINT '  [F3a] engineering.component_instances.health_score_0_100 añadida';
END
ELSE PRINT '  [F3a] health_score_0_100 ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'health_score_method'
)
BEGIN
    ALTER TABLE engineering.component_instances
        ADD health_score_method VARCHAR(20) NULL
            CONSTRAINT CK_ci_health_method CHECK (
                health_score_method IN ('manual','rule_based','ml_model','sensor_fusion')
                OR health_score_method IS NULL
            );
    PRINT '  [F3b] engineering.component_instances.health_score_method añadida';
END
ELSE PRINT '  [F3b] health_score_method ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'health_score_updated_at'
)
BEGIN
    ALTER TABLE engineering.component_instances
        ADD health_score_updated_at DATETIME2(3) NULL;
    PRINT '  [F3c] engineering.component_instances.health_score_updated_at añadida';
END
ELSE PRINT '  [F3c] health_score_updated_at ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_instances')
      AND name = 'health_score_confidence'
)
BEGIN
    ALTER TABLE engineering.component_instances
        ADD health_score_confidence DECIMAL(5,4) NULL
            CONSTRAINT CK_ci_health_conf CHECK (
                health_score_confidence BETWEEN 0 AND 1
                OR health_score_confidence IS NULL
            );
    PRINT '  [F3d] engineering.component_instances.health_score_confidence añadida';
END
ELSE PRINT '  [F3d] health_score_confidence ya existía';
GO

-- ─── F4. Índice health_score para queries de alertas rápidas ─────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_component_instances_health'
      AND object_id = OBJECT_ID('engineering.component_instances')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_component_instances_health
        ON engineering.component_instances(health_score_0_100, is_active)
        INCLUDE (company_id, health_score_method, health_score_updated_at)
        WHERE health_score_0_100 IS NOT NULL;
    PRINT '  [F4] IX_component_instances_health creado';
END
ELSE PRINT '  [F4] IX_component_instances_health ya existía';
GO

-- ─── F5. Invariante: sensor activo debe tener data < 24 h ────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IOT-SENSOR-ACTIVE-DATA')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-IOT-SENSOR-ACTIVE-DATA',
        'Sensor IoT activo sin datos en últimas 24 h',
        N'Toda asignación sensor-componente activa debe registrar '
        + N'last_data_received_at dentro de las últimas 24 horas. '
        + N'Un sensor sin data puede indicar desconexión, fallo hardware '
        + N'o brecha en el pipeline OPC-UA. ISO 13374 §6.2 exige continuidad '
        + N'de la cadena de adquisición. Advisory — no bloquea operación '
        + N'pero dispara alerta en dashboard IoT.',
        'iot',
        'BD', N'V627 Director 2026-05-31 Concilio TOP #6 ISO 13374',
        N'Invariante nightly + worker IoT monitoring',
        N'SELECT COUNT(*) AS violations '
        + N'FROM iot.component_sensor_assignments '
        + N'WHERE is_active = 1 '
        + N'  AND (last_data_received_at IS NULL '
        + N'    OR last_data_received_at < DATEADD(HOUR, -24, SYSUTCDATETIME()))',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
    PRINT '  [F5] INV-IOT-SENSOR-ACTIVE-DATA registrado';
END
ELSE PRINT '  [F5] INV-IOT-SENSOR-ACTIVE-DATA ya existía';
GO

-- ─── F6. Registro migration_history ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '627')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '627', 'V627_component_sensor_assignments_health.sql', '__V627_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V627 DONE — iot.component_sensor_assignments + health score + INV-IOT-SENSOR-ACTIVE-DATA ════';
GO
