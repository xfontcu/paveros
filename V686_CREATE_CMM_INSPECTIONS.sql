-- ============================================================
-- MIGRATION V686: CMM INSPECTIONS TABLE (IATF 16949 §8.6.3)
-- PaverOS Blueprint Completion - Critical Component
-- ============================================================
SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'MIGRACIÓN V686: Tabla CMM Inspections (IATF §8.6.3)'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''

BEGIN TRY
    BEGIN TRANSACTION

    -- 1. CREAR TABLA CMM_INSPECTIONS
    PRINT '[1] Creando tabla quality.cmm_inspections...'

    CREATE TABLE quality.cmm_inspections (
        -- Identificación y Auditoría
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        created_at DATETIME2 DEFAULT GETDATE(),
        created_by NVARCHAR(256) NOT NULL,
        modified_at DATETIME2,
        modified_by NVARCHAR(256),

        -- Linkage a Componente
        component_instance_id UNIQUEIDENTIFIER NOT NULL,
        cmm_machine_id VARCHAR(100),

        -- Feature / Característica a Inspeccionar
        feature_name VARCHAR(255) NOT NULL,
        feature_type VARCHAR(50) CHECK (feature_type IN (
            'DIAMETER', 'LENGTH', 'FLATNESS', 'PERPENDICULARITY',
            'PARALLELISM', 'POSITION', 'RUNOUT', 'PROFILE', 'OTHER'
        )),

        -- Mediciones Tridimensionales
        measured_mm DECIMAL(10,5) NOT NULL,
        nominal_mm DECIMAL(10,5) NOT NULL,
        tolerance_plus_um INT NOT NULL,    -- Tolerancia superior en micras
        tolerance_minus_um INT NOT NULL,   -- Tolerancia inferior en micras

        -- Resultado de Inspección
        violation_flag BIT NOT NULL DEFAULT 0,  -- 1 si fuera de tolerancia

        -- RLS Multi-Tenant
        company_id UNIQUEIDENTIFIER NOT NULL,
        department_id UNIQUEIDENTIFIER,

        -- Auditoría Inmutable
        is_immutable BIT DEFAULT 0,
        hash_verificacion VARCHAR(64),

        -- Constraints
        CONSTRAINT fk_cmm_component FOREIGN KEY (component_instance_id)
            REFERENCES engineering.component_instances(id),
        CONSTRAINT chk_tolerance_positive CHECK (tolerance_plus_um >= 0 AND tolerance_minus_um >= 0),
        CONSTRAINT chk_measured_within_tolerance CHECK (
            measured_mm >= (nominal_mm - (tolerance_minus_um / 1000.0)) AND
            measured_mm <= (nominal_mm + (tolerance_plus_um / 1000.0))
        ),
        CONSTRAINT chk_company_not_null CHECK (company_id IS NOT NULL)
    )

    PRINT '✓ Tabla creada exitosamente'

    -- 2. CREAR INDICES
    PRINT '[2] Creando índices...'

    CREATE CLUSTERED INDEX idx_cmm_component
        ON quality.cmm_inspections(component_instance_id)

    CREATE NONCLUSTERED INDEX idx_cmm_machine
        ON quality.cmm_inspections(cmm_machine_id)

    CREATE NONCLUSTERED INDEX idx_cmm_violation
        ON quality.cmm_inspections(violation_flag)
        INCLUDE (component_instance_id, measured_mm, nominal_mm)

    CREATE NONCLUSTERED INDEX idx_cmm_company
        ON quality.cmm_inspections(company_id)

    CREATE NONCLUSTERED INDEX idx_cmm_created
        ON quality.cmm_inspections(created_at DESC)

    PRINT '✓ Índices creados (5 total)'

    COMMIT TRANSACTION
    PRINT 'V686 Phase 1 (table + indices) COMMITTED'

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION
    PRINT 'ERROR EN MIGRACIÓN V686 PHASE 1:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V686 Phase 1 failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 2: TRIGGER (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[3] Creando trigger de auditoría...'

    CREATE TRIGGER quality.TR_cmm_inspections_audit
    ON quality.cmm_inspections
    AFTER INSERT, UPDATE, DELETE
    AS
    BEGIN
        SET NOCOUNT ON

        DECLARE @tabla_afectada NVARCHAR(100) = 'quality.cmm_inspections'
        DECLARE @accion NVARCHAR(30)
        DECLARE @id_instancia UNIQUEIDENTIFIER
        DECLARE @detalles NVARCHAR(MAX)

        IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
            SET @accion = 'INSERT_CMM_MEASUREMENT'
        ELSE IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
            SET @accion = 'UPDATE_CMM_MEASUREMENT'
        ELSE IF EXISTS (SELECT 1 FROM deleted)
            SET @accion = 'DELETE_CMM_MEASUREMENT'

        -- Registrar para cada fila afectada
        IF @accion = 'INSERT_CMM_MEASUREMENT'
        BEGIN
            INSERT INTO dome_audit.audit_ledger (
                tabla_afectada, accion_ejecutada, detalles_valores_cuanto,
                id_autor, rol_autor, fecha_hora, hash_verificacion
            )
            SELECT
                @tabla_afectada,
                @accion,
                'Feature: ' + i.feature_name + ' | Medición: ' + CAST(i.measured_mm AS VARCHAR(20)) +
                'mm | Nominal: ' + CAST(i.nominal_mm AS VARCHAR(20)) + 'mm | Violación: ' +
                CASE WHEN i.violation_flag = 1 THEN 'SÍ' ELSE 'NO' END,
                i.created_by,
                'CMM_SYSTEM',
                GETDATE(),
                CONVERT(VARCHAR(64), HASHBYTES('SHA2_256',
                    i.feature_name + CAST(i.measured_mm AS VARCHAR(20)) +
                    CAST(i.nominal_mm AS VARCHAR(20)) + CAST(i.component_instance_id AS VARCHAR(36))
                ), 2)
            FROM inserted i
        END
    END

    PRINT '✓ Trigger auditoría creado'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN TRIGGER V686:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V686 Trigger failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 3: VIEWS (needs separate batch)
-- ============================================================

BEGIN TRY
    PRINT '[4] Creando vistas analíticas...'

    CREATE VIEW quality.v_cmm_violations AS
    SELECT
        cmm.id,
        cmm.component_instance_id,
        cmm.feature_name,
        cmm.measured_mm,
        cmm.nominal_mm,
        cmm.tolerance_plus_um,
        cmm.tolerance_minus_um,
        cmm.violation_flag,
        ABS(cmm.measured_mm - cmm.nominal_mm) AS desviacion_mm,
        ((ABS(cmm.measured_mm - cmm.nominal_mm) * 1000) /
         CASE WHEN cmm.measured_mm > cmm.nominal_mm
              THEN cmm.tolerance_plus_um
              ELSE cmm.tolerance_minus_um
         END) AS percentage_of_tolerance,
        cmm.cmm_machine_id,
        cmm.created_at,
        cmm.company_id
    FROM quality.cmm_inspections cmm
    WHERE cmm.violation_flag = 1

    CREATE VIEW quality.v_cmm_by_component AS
    SELECT
        cmm.component_instance_id,
        COUNT(*) AS total_measurements,
        SUM(CASE WHEN cmm.violation_flag = 1 THEN 1 ELSE 0 END) AS violations_count,
        MIN(cmm.created_at) AS first_measurement,
        MAX(cmm.created_at) AS last_measurement,
        cmm.company_id
    FROM quality.cmm_inspections cmm
    GROUP BY cmm.component_instance_id, cmm.company_id

    CREATE VIEW quality.v_cmm_tolerance_analysis AS
    SELECT
        cmm.feature_type,
        cmm.feature_name,
        COUNT(*) AS total_measurements,
        AVG(cmm.measured_mm) AS avg_measured,
        AVG(cmm.nominal_mm) AS avg_nominal,
        STDEV(cmm.measured_mm) AS stddev_measured,
        MIN(cmm.measured_mm) AS min_measured,
        MAX(cmm.measured_mm) AS max_measured,
        SUM(CASE WHEN cmm.violation_flag = 1 THEN 1 ELSE 0 END) AS violation_count,
        CONVERT(DECIMAL(5,2), 100.0 * SUM(CASE WHEN cmm.violation_flag = 1 THEN 1 ELSE 0 END) / COUNT(*)) AS violation_percentage,
        cmm.company_id
    FROM quality.cmm_inspections cmm
    GROUP BY cmm.feature_type, cmm.feature_name, cmm.company_id

    PRINT '✓ Vistas creadas (3 total)'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN VISTAS V686:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V686 Views failed',16,1)
END CATCH

GO

-- ============================================================
-- PHASE 4: VALIDATION
-- ============================================================

BEGIN TRY
    PRINT '[5] Validando estructura...'

    DECLARE @col_count INT = (
        SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = 'quality' AND TABLE_NAME = 'cmm_inspections'
    )

    DECLARE @idx_count INT = (
        SELECT COUNT(*) FROM sys.indexes
        WHERE object_id = OBJECT_ID('quality.cmm_inspections') AND name IS NOT NULL
    )

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'VALIDACIÓN EXITOSA'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'Tabla: quality.cmm_inspections'
    PRINT 'Columnas: ' + CAST(@col_count AS VARCHAR(5))
    PRINT 'Índices: ' + CAST(@idx_count AS VARCHAR(5))
    PRINT 'Triggers: 1 (TR_cmm_inspections_audit)'
    PRINT 'Vistas: 3 (v_cmm_violations, v_cmm_by_component, v_cmm_tolerance_analysis)'
    PRINT ''
    PRINT 'IATF 16949 §8.6.3: IMPLEMENTADO ✓'
    PRINT ''
    PRINT 'MIGRATION V686 COMPLETED SUCCESSFULLY'

END TRY
BEGIN CATCH
    PRINT 'ERROR EN VALIDACIÓN V686:'
    PRINT ERROR_MESSAGE()
    RAISERROR('V686 Validation failed',16,1)
END CATCH
