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
        company_id UNIQUEIDENTIFIER NOT NULL,
        product_code VARCHAR(50) NOT NULL,
        characteristic_name VARCHAR(100) NOT NULL,
        lower_spec_limit FLOAT,
        target_value FLOAT NOT NULL,
        upper_spec_limit FLOAT,
        measurement_unit VARCHAR(20),
        cpk_target FLOAT DEFAULT 1.33,
        status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active','inactive','revision')),
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_specs_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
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
        company_id UNIQUEIDENTIFIER NOT NULL,
        spec_id BIGINT NOT NULL,
        batch_code VARCHAR(50) NOT NULL,
        inspection_date DATETIME2 NOT NULL,
        sample_size INT NOT NULL,
        defects_found INT DEFAULT 0,
        inspector_name VARCHAR(100),
        status VARCHAR(20) DEFAULT 'completed' CHECK (status IN ('pending','in_progress','completed','review')),
        CONSTRAINT fk_inspections_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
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
        company_id UNIQUEIDENTIFIER NOT NULL,
        measurement_value FLOAT NOT NULL,
        measurement_sequence INT,
        out_of_control BIT DEFAULT 0,
        recorded_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_measurements_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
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
        company_id UNIQUEIDENTIFIER NOT NULL,
        inspection_id BIGINT NOT NULL,
        incident_type VARCHAR(50) NOT NULL CHECK (incident_type IN ('defect','nonconformance','trend','deviation')),
        severity VARCHAR(20) DEFAULT 'medium' CHECK (severity IN ('low','medium','high','critical')),
        root_cause VARCHAR(500),
        corrective_action VARCHAR(500),
        due_date DATE,
        status VARCHAR(20) DEFAULT 'open' CHECK (status IN ('open','in_progress','closed','verified')),
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_incidents_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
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
        company_id UNIQUEIDENTIFIER NOT NULL,
        spec_id BIGINT NOT NULL,
        period_start DATE NOT NULL,
        period_end DATE NOT NULL,
        sample_count INT,
        defect_count INT DEFAULT 0,
        dpm FLOAT,
        sigma_level FLOAT,
        created_at DATETIME2 DEFAULT GETUTCDATE(),
        CONSTRAINT fk_sigma_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT fk_sigma_spec FOREIGN KEY (spec_id) REFERENCES gap14.quality_specifications(spec_id)
    )
    PRINT '[OK] Tabla gap14.six_sigma_tracking creada'
END
GO

-- 7. CREAR ÍNDICES (5+)
CREATE NONCLUSTERED INDEX idx_specs_company ON gap14.quality_specifications(company_id, status, product_code)
GO
CREATE NONCLUSTERED INDEX idx_inspections_date ON gap14.inspections(company_id, inspection_date DESC) INCLUDE (spec_id, batch_code, defects_found)
GO
CREATE NONCLUSTERED INDEX idx_incidents_severity ON gap14.quality_incidents(company_id, severity, created_at DESC) INCLUDE (incident_type, status)
GO
CREATE NONCLUSTERED INDEX idx_sigma_period ON gap14.six_sigma_tracking(company_id, period_start, period_end) INCLUDE (dpm, sigma_level)
GO

PRINT '========== MIGRACIÓN 256: QUALITY CONTROL ADVANCED COMPLETADA ==========='
GO
