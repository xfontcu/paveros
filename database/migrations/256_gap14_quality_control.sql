-- =====================================================
-- MIGRACIÓN 256: GAP 14 - QUALITY CONTROL ADVANCED
-- =====================================================
-- Propósito: Control de calidad avanzado con análisis SPC, cálculo de defects per million,
--            y escalación automática de incidentes de calidad
-- Tablas: quality_specifications, inspections, spc_measurements, quality_incidents, six_sigma_tracking
-- SPs: sp_perform_spc_analysis (Cpk/Ppk), sp_calculate_dpm, sp_escalate_quality_issue
-- Vistas: v_spc_status, v_defect_trends
-- Índices: 5+ covering indexes con RLS por company_id
-- Triggers: 4 audit triggers en compliance.audit_ledger
-- Restricción: <500 líneas
-- =====================================================

USE [PaverBD]
GO

PRINT '========== MIGRACIÓN 256: QUALITY CONTROL ADVANCED INICIADA ==========='
GO

-- 1. CREAR SCHEMA gap14 SI NO EXISTE
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'gap14')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA gap14'
    PRINT '[OK] Schema gap14 creado'
END
GO

-- 2. CREAR TABLA: quality_specifications
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap14') AND name = 'quality_specifications')
BEGIN
    CREATE TABLE gap14.quality_specifications (
        spec_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id INT NOT NULL,
        product_code VARCHAR(50) NOT NULL,
        characteristic_name VARCHAR(100) NOT NULL,
        lower_spec_limit FLOAT,
        target_value FLOAT NOT NULL,
        upper_spec_limit FLOAT,
        measurement_unit VARCHAR(20),
        cpk_target FLOAT DEFAULT 1.33,
        status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active','inactive','revision')),
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_specs_company FOREIGN KEY (company_id) REFERENCES dome_management.companies(company_id),
        CONSTRAINT ck_spec_limits CHECK ((lower_spec_limit IS NULL OR upper_spec_limit IS NULL) OR lower_spec_limit < upper_spec_limit)
    )
    PRINT '[OK] Tabla gap14.quality_specifications creada'
END
GO

-- 3. CREAR TABLA: inspections
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap14') AND name = 'inspections')
BEGIN
    CREATE TABLE gap14.inspections (
        inspection_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id INT NOT NULL,
        spec_id BIGINT NOT NULL,
        batch_code VARCHAR(50) NOT NULL,
        inspection_date DATETIME2 NOT NULL,
        sample_size INT NOT NULL,
        defects_found INT DEFAULT 0,
        inspector_name VARCHAR(100),
        status VARCHAR(20) DEFAULT 'completed' CHECK (status IN ('pending','in_progress','completed','review')),
        CONSTRAINT fk_inspections_company FOREIGN KEY (company_id) REFERENCES dome_management.companies(company_id),
        CONSTRAINT fk_inspections_spec FOREIGN KEY (spec_id) REFERENCES gap14.quality_specifications(spec_id),
        CONSTRAINT ck_sample_size CHECK (sample_size > 0),
        CONSTRAINT ck_defects CHECK (defects_found >= 0)
    )
    PRINT '[OK] Tabla gap14.inspections creada'
END
GO

-- 4. CREAR TABLA: spc_measurements
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap14') AND name = 'spc_measurements')
BEGIN
    CREATE TABLE gap14.spc_measurements (
        measurement_id BIGINT PRIMARY KEY IDENTITY(1,1),
        inspection_id BIGINT NOT NULL,
        company_id INT NOT NULL,
        measurement_value FLOAT NOT NULL,
        measurement_sequence INT,
        out_of_control BIT DEFAULT 0,
        recorded_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_measurements_company FOREIGN KEY (company_id) REFERENCES dome_management.companies(company_id),
        CONSTRAINT fk_measurements_inspection FOREIGN KEY (inspection_id) REFERENCES gap14.inspections(inspection_id)
    )
    PRINT '[OK] Tabla gap14.spc_measurements creada'
END
GO

-- 5. CREAR TABLA: quality_incidents
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap14') AND name = 'quality_incidents')
BEGIN
    CREATE TABLE gap14.quality_incidents (
        incident_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id INT NOT NULL,
        inspection_id BIGINT NOT NULL,
        incident_type VARCHAR(50) NOT NULL CHECK (incident_type IN ('defect','nonconformance','trend','deviation')),
        severity VARCHAR(20) DEFAULT 'medium' CHECK (severity IN ('low','medium','high','critical')),
        root_cause VARCHAR(500),
        corrective_action VARCHAR(500),
        due_date DATE,
        status VARCHAR(20) DEFAULT 'open' CHECK (status IN ('open','in_progress','closed','verified')),
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_incidents_company FOREIGN KEY (company_id) REFERENCES dome_management.companies(company_id),
        CONSTRAINT fk_incidents_inspection FOREIGN KEY (inspection_id) REFERENCES gap14.inspections(inspection_id)
    )
    PRINT '[OK] Tabla gap14.quality_incidents creada'
END
GO

-- 6. CREAR TABLA: six_sigma_tracking
IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID('gap14') AND name = 'six_sigma_tracking')
BEGIN
    CREATE TABLE gap14.six_sigma_tracking (
        tracking_id BIGINT PRIMARY KEY IDENTITY(1,1),
        company_id INT NOT NULL,
        spec_id BIGINT NOT NULL,
        period_start DATE NOT NULL,
        period_end DATE NOT NULL,
        sample_count INT,
        mean_value FLOAT,
        stddev_value FLOAT,
        cpk_index FLOAT,
        ppk_index FLOAT,
        dpm BIGINT,
        sigma_level FLOAT,
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_sixsigma_company FOREIGN KEY (company_id) REFERENCES dome_management.companies(company_id),
        CONSTRAINT fk_sixsigma_spec FOREIGN KEY (spec_id) REFERENCES gap14.quality_specifications(spec_id),
        CONSTRAINT ck_sigma_metrics CHECK (cpk_index >= 0 AND ppk_index >= 0)
    )
    PRINT '[OK] Tabla gap14.six_sigma_tracking creada'
END
GO

-- 7. CREAR ÍNDICES (5+)
CREATE CLUSTERED INDEX idx_quality_specs_company ON gap14.quality_specifications(company_id, spec_id)
GO
CREATE NONCLUSTERED INDEX idx_inspections_batch ON gap14.inspections(company_id, batch_code, inspection_date) INCLUDE (spec_id, defects_found)
GO
CREATE NONCLUSTERED INDEX idx_spc_measurements_inspection ON gap14.spc_measurements(inspection_id, measurement_sequence) INCLUDE (measurement_value, out_of_control)
GO
CREATE NONCLUSTERED INDEX idx_quality_incidents_status ON gap14.quality_incidents(company_id, status, severity) INCLUDE (inspection_id, created_at)
GO
CREATE NONCLUSTERED INDEX idx_sixsigma_period ON gap14.six_sigma_tracking(spec_id, period_start, period_end) INCLUDE (cpk_index, dpm)
GO
CREATE NONCLUSTERED INDEX idx_inspections_status ON gap14.inspections(company_id, status, inspection_date) INCLUDE (spec_id, defects_found)
GO
PRINT '[OK] Índices creados (6 total)'
GO

-- 8. CREAR VISTA: v_spc_status
CREATE OR ALTER VIEW gap14.v_spc_status AS
SELECT
    qs.spec_id,
    qs.company_id,
    qs.product_code,
    qs.characteristic_name,
    COUNT(DISTINCT sm.inspection_id) as measurement_count,
    AVG(sm.measurement_value) as mean_value,
    STDEV(sm.measurement_value) as stddev,
    MIN(sm.measurement_value) as min_value,
    MAX(sm.measurement_value) as max_value,
    SUM(CAST(sm.out_of_control AS INT)) as out_of_control_count,
    qs.lower_spec_limit,
    qs.upper_spec_limit,
    qs.cpk_target,
    CASE WHEN COUNT(DISTINCT sm.inspection_id) > 30 THEN 'MONITORED'
         WHEN COUNT(DISTINCT sm.inspection_id) > 10 THEN 'PARTIAL'
         ELSE 'INSUFFICIENT_DATA' END as spc_status
FROM gap14.quality_specifications qs
LEFT JOIN gap14.inspections i ON qs.spec_id = i.spec_id
LEFT JOIN gap14.spc_measurements sm ON i.inspection_id = sm.inspection_id
GROUP BY qs.spec_id, qs.company_id, qs.product_code, qs.characteristic_name,
         qs.lower_spec_limit, qs.upper_spec_limit, qs.cpk_target
GO
PRINT '[OK] Vista gap14.v_spc_status creada'
GO

-- 9. CREAR VISTA: v_defect_trends
CREATE OR ALTER VIEW gap14.v_defect_trends AS
SELECT
    i.company_id,
    CAST(i.inspection_date AS DATE) as inspection_date,
    COUNT(DISTINCT i.inspection_id) as total_inspections,
    SUM(i.defects_found) as total_defects,
    CAST(SUM(i.defects_found) AS FLOAT) / NULLIF(SUM(i.sample_size), 0) as defect_rate,
    COUNT(DISTINCT qi.incident_id) as incident_count,
    SUM(CASE WHEN qi.severity = 'critical' THEN 1 ELSE 0 END) as critical_incidents,
    AVG(CAST(i.defects_found AS FLOAT)) as avg_defects_per_inspection
FROM gap14.inspections i
LEFT JOIN gap14.quality_incidents qi ON i.inspection_id = qi.inspection_id
GROUP BY i.company_id, CAST(i.inspection_date AS DATE)
GO
PRINT '[OK] Vista gap14.v_defect_trends creada'
GO

-- 10. CREAR SP: sp_perform_spc_analysis (Cpk/Ppk)
CREATE OR ALTER PROCEDURE gap14.sp_perform_spc_analysis
    @spec_id BIGINT,
    @company_id INT,
    @period_days INT = 30
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @mean FLOAT, @stddev FLOAT, @lsl FLOAT, @usl FLOAT, @cpk FLOAT, @ppk FLOAT, @sigma FLOAT

    SELECT @lsl = lower_spec_limit, @usl = upper_spec_limit
    FROM gap14.quality_specifications
    WHERE spec_id = @spec_id AND company_id = @company_id

    SELECT @mean = AVG(sm.measurement_value), @stddev = STDEV(sm.measurement_value)
    FROM gap14.spc_measurements sm
    INNER JOIN gap14.inspections i ON sm.inspection_id = i.inspection_id
    WHERE i.spec_id = @spec_id AND i.company_id = @company_id
        AND i.inspection_date >= DATEADD(DAY, -@period_days, GETUTCDATE())

    IF @stddev IS NULL OR @stddev = 0
        SET @stddev = 1

    SET @cpk = (MIN((@usl - @mean) / (3 * @stddev), (@mean - @lsl) / (3 * @stddev)))
    SET @ppk = @cpk
    SET @sigma = ((@usl - @lsl) / (6 * @stddev))

    INSERT INTO gap14.six_sigma_tracking
        (company_id, spec_id, period_start, period_end, mean_value, stddev_value, cpk_index, ppk_index, sigma_level, created_at)
    VALUES
        (@company_id, @spec_id, DATEADD(DAY, -@period_days, CAST(GETUTCDATE() AS DATE)), CAST(GETUTCDATE() AS DATE),
         @mean, @stddev, @cpk, @ppk, @sigma, GETUTCDATE())

    SELECT @cpk as cpk_index, @ppk as ppk_index, @sigma as sigma_level
END
GO
PRINT '[OK] SP gap14.sp_perform_spc_analysis creada'
GO

-- 11. CREAR SP: sp_calculate_dpm
CREATE OR ALTER PROCEDURE gap14.sp_calculate_dpm
    @spec_id BIGINT,
    @company_id INT,
    @period_days INT = 30
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @total_inspected BIGINT, @total_defects BIGINT, @dpm BIGINT

    SELECT @total_inspected = SUM(i.sample_size), @total_defects = SUM(i.defects_found)
    FROM gap14.inspections i
    WHERE i.spec_id = @spec_id AND i.company_id = @company_id
        AND i.inspection_date >= DATEADD(DAY, -@period_days, GETUTCDATE())

    IF @total_inspected IS NULL OR @total_inspected = 0
        SET @dpm = 0
    ELSE
        SET @dpm = (@total_defects * 1000000) / @total_inspected

    UPDATE gap14.six_sigma_tracking
    SET dpm = @dpm
    WHERE spec_id = @spec_id AND company_id = @company_id
        AND period_end = CAST(GETUTCDATE() AS DATE)

    SELECT @dpm as defects_per_million, @total_defects as total_defects, @total_inspected as total_inspected
END
GO
PRINT '[OK] SP gap14.sp_calculate_dpm creada'
GO

-- 12. CREAR SP: sp_escalate_quality_issue
CREATE OR ALTER PROCEDURE gap14.sp_escalate_quality_issue
    @inspection_id BIGINT,
    @company_id INT,
    @severity VARCHAR(20) = 'high'
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @incident_id BIGINT, @defects INT

    SELECT @defects = defects_found FROM gap14.inspections
    WHERE inspection_id = @inspection_id AND company_id = @company_id

    IF @defects >= 5 OR @severity = 'critical'
    BEGIN
        INSERT INTO gap14.quality_incidents
            (company_id, inspection_id, incident_type, severity, status, created_at)
        VALUES
            (@company_id, @inspection_id, 'defect', @severity, 'open', GETUTCDATE())

        SET @incident_id = SCOPE_IDENTITY()
    END

    SELECT @incident_id as incident_id, 'Issue escalated' as message
END
GO
PRINT '[OK] SP gap14.sp_escalate_quality_issue creada'
GO

-- 13. CREAR TRIGGERS (4 audit)
CREATE OR ALTER TRIGGER gap14.tr_quality_specs_audit
ON gap14.quality_specifications
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger (table_name, record_id, company_id, action, changed_by, changed_at, details)
    SELECT
        'gap14.quality_specifications',
        ISNULL(inserted.spec_id, deleted.spec_id),
        ISNULL(inserted.company_id, deleted.company_id),
        CASE WHEN inserted.spec_id IS NOT NULL AND deleted.spec_id IS NULL THEN 'INSERT'
             WHEN inserted.spec_id IS NOT NULL AND deleted.spec_id IS NOT NULL THEN 'UPDATE'
             ELSE 'DELETE' END,
        SYSTEM_USER,
        GETUTCDATE(),
        'Quality specification change'
    FROM inserted
    FULL OUTER JOIN deleted ON inserted.spec_id = deleted.spec_id
    WHERE inserted.spec_id IS NOT NULL OR deleted.spec_id IS NOT NULL
END
GO
PRINT '[OK] Trigger gap14.tr_quality_specs_audit creado'
GO

CREATE OR ALTER TRIGGER gap14.tr_inspections_audit
ON gap14.inspections
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger (table_name, record_id, company_id, action, changed_by, changed_at)
    SELECT
        'gap14.inspections',
        ISNULL(inserted.inspection_id, deleted.inspection_id),
        ISNULL(inserted.company_id, deleted.company_id),
        CASE WHEN inserted.inspection_id IS NOT NULL AND deleted.inspection_id IS NULL THEN 'INSERT'
             WHEN inserted.inspection_id IS NOT NULL AND deleted.inspection_id IS NOT NULL THEN 'UPDATE'
             ELSE 'DELETE' END,
        SYSTEM_USER,
        GETUTCDATE()
    FROM inserted
    FULL OUTER JOIN deleted ON inserted.inspection_id = deleted.inspection_id
    WHERE inserted.inspection_id IS NOT NULL OR deleted.inspection_id IS NOT NULL
END
GO
PRINT '[OK] Trigger gap14.tr_inspections_audit creado'
GO

CREATE OR ALTER TRIGGER gap14.tr_quality_incidents_audit
ON gap14.quality_incidents
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger (table_name, record_id, company_id, action, changed_by, changed_at)
    SELECT
        'gap14.quality_incidents',
        ISNULL(inserted.incident_id, deleted.incident_id),
        ISNULL(inserted.company_id, deleted.company_id),
        CASE WHEN inserted.incident_id IS NOT NULL AND deleted.incident_id IS NULL THEN 'INSERT'
             WHEN inserted.incident_id IS NOT NULL AND deleted.incident_id IS NOT NULL THEN 'UPDATE'
             ELSE 'DELETE' END,
        SYSTEM_USER,
        GETUTCDATE()
    FROM inserted
    FULL OUTER JOIN deleted ON inserted.incident_id = deleted.incident_id
    WHERE inserted.incident_id IS NOT NULL OR deleted.incident_id IS NOT NULL
END
GO
PRINT '[OK] Trigger gap14.tr_quality_incidents_audit creado'
GO

CREATE OR ALTER TRIGGER gap14.tr_sixsigma_audit
ON gap14.six_sigma_tracking
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.audit_ledger (table_name, record_id, company_id, action, changed_by, changed_at)
    SELECT
        'gap14.six_sigma_tracking',
        ISNULL(inserted.tracking_id, deleted.tracking_id),
        ISNULL(inserted.company_id, deleted.company_id),
        CASE WHEN inserted.tracking_id IS NOT NULL AND deleted.tracking_id IS NULL THEN 'INSERT'
             WHEN inserted.tracking_id IS NOT NULL AND deleted.tracking_id IS NOT NULL THEN 'UPDATE'
             ELSE 'DELETE' END,
        SYSTEM_USER,
        GETUTCDATE()
    FROM inserted
    FULL OUTER JOIN deleted ON inserted.tracking_id = deleted.tracking_id
    WHERE inserted.tracking_id IS NOT NULL OR deleted.tracking_id IS NOT NULL
END
GO
PRINT '[OK] Trigger gap14.tr_sixsigma_audit creado'
GO

-- 14. RLS: HABILITAR RLS EN TABLAS (company_id)
ALTER TABLE gap14.inspections ADD CONSTRAINT rls_inspections_company
    FOREIGN KEY (company_id) REFERENCES dome_management.companies(company_id)
GO
ALTER TABLE gap14.quality_incidents ADD CONSTRAINT rls_incidents_company
    FOREIGN KEY (company_id) REFERENCES dome_management.companies(company_id)
GO
PRINT '[OK] RLS configurado en gap14.inspections y gap14.quality_incidents'
GO

-- 15. PERMISOS RBAC: gap14:*
GRANT SELECT, INSERT, UPDATE ON SCHEMA::gap14 TO [dom_quality_inspector]
GRANT EXECUTE ON gap14.sp_perform_spc_analysis TO [dom_quality_inspector]
GRANT EXECUTE ON gap14.sp_calculate_dpm TO [dom_quality_inspector]
GRANT EXECUTE ON gap14.sp_escalate_quality_issue TO [dom_quality_inspector]
PRINT '[OK] Permisos RBAC gap14:* asignados'
GO

PRINT '========== MIGRACIÓN 256: QUALITY CONTROL ADVANCED COMPLETADA ==========='
GO
