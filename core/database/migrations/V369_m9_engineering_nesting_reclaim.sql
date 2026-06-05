-- =============================================================================
-- V369: M9 — Tabla engineering.nesting_reclaim + tipo fase 'reclaim'
-- =============================================================================
-- Cierra GAP-M9 (Exp.9 Logistica): "Retal valioso post-Nesting (F105 RECLAIM)
-- sin tabla dedicada para gestion de inventario, valor estimado y estado."
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'369')
BEGIN
    PRINT 'V369 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) Tabla engineering.nesting_reclaim
IF OBJECT_ID('engineering.nesting_reclaim', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.nesting_reclaim (
        id                      UNIQUEIDENTIFIER NOT NULL
                                CONSTRAINT DF_nr_id DEFAULT NEWSEQUENTIALID(),
        strip_design_id         UNIQUEIDENTIFIER NOT NULL,
        of_component_phase_id   UNIQUEIDENTIFIER NULL,
        reclaim_code            VARCHAR(30) NOT NULL,
        material_grade          VARCHAR(50) NULL,
        dimensions_mm_json      NVARCHAR(500) NULL,
        weight_kg               DECIMAL(10,3) NULL,
        estimated_value_eur     DECIMAL(12,2) NULL,
        status                  VARCHAR(20) NOT NULL
                                CONSTRAINT DF_nr_status DEFAULT 'AVAILABLE',
        location_bin            VARCHAR(30) NULL,
        notes                   NVARCHAR(500) NULL,
        is_active               BIT NOT NULL
                                CONSTRAINT DF_nr_is_active DEFAULT 1,
        created_at              DATETIME2(0) NOT NULL
                                CONSTRAINT DF_nr_created_at DEFAULT SYSUTCDATETIME(),
        created_by              NVARCHAR(100) NULL,
        modified_at             DATETIME2(0) NULL,
        modified_by             NVARCHAR(100) NULL,
        company_id              UNIQUEIDENTIFIER NOT NULL,
        CONSTRAINT PK_nesting_reclaim PRIMARY KEY (id),
        CONSTRAINT FK_nr_strip_design FOREIGN KEY (strip_design_id)
            REFERENCES engineering.strip_designs(id),
        CONSTRAINT FK_nr_phase FOREIGN KEY (of_component_phase_id)
            REFERENCES maintenance.of_component_phases(id),
        CONSTRAINT FK_nr_company FOREIGN KEY (company_id)
            REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_nr_status CHECK (status IN ('AVAILABLE','RESERVED','CONSUMED','SCRAPPED','EXPIRED')),
        CONSTRAINT CK_nr_weight CHECK (weight_kg IS NULL OR weight_kg >= 0),
        CONSTRAINT CK_nr_value CHECK (estimated_value_eur IS NULL OR estimated_value_eur >= 0),
        CONSTRAINT CK_nr_json CHECK (dimensions_mm_json IS NULL OR ISJSON(dimensions_mm_json) = 1),
        CONSTRAINT UQ_nr_reclaim_code UNIQUE (reclaim_code, company_id)
    );
    PRINT 'Tabla engineering.nesting_reclaim creada.';
END
ELSE
    PRINT 'Tabla engineering.nesting_reclaim ya existe.';
GO

-- (2) Indices
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('engineering.nesting_reclaim') AND name='IX_nr_strip_design')
    CREATE INDEX IX_nr_strip_design ON engineering.nesting_reclaim(strip_design_id) WHERE is_active=1;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID('engineering.nesting_reclaim') AND name='IX_nr_status_company')
    CREATE INDEX IX_nr_status_company ON engineering.nesting_reclaim(status, company_id) INCLUDE (estimated_value_eur, weight_kg) WHERE is_active=1;
GO

-- (3) Documentación
EXEC sys.sp_addextendedproperty
    @name=N'MS_Description',
    @value=N'Catálogo de retal valioso recuperado tras nesting (Exp.9 - Logistica JIT). Cada fila representa una pieza reutilizable de material noble que tras la operación F105 RECLAIM queda disponible para futura asignación. Cierra GAP-M9 del Concilio 45 expertos.',
    @level0type=N'SCHEMA', @level0name=N'engineering',
    @level1type=N'TABLE', @level1name=N'nesting_reclaim';
GO

-- (4) Tipo de fase 'reclaim' en master.manufacturing_phase_types
IF NOT EXISTS (SELECT 1 FROM master.manufacturing_phase_types WHERE code = 'reclaim')
BEGIN
    INSERT INTO master.manufacturing_phase_types
        (id, code, name, description, default_sequence, is_subcontractable, is_active,
         machine_rate_eur_hour, can_overlap, machine_time_pct, created_at, modified_at)
    VALUES (
        NEWID(),
        'reclaim',
        N'Recuperacion de Retal Nesting (F105)',
        N'Fase de gestion de retal valioso post-nesting. Inventario en engineering.nesting_reclaim.',
        105,
        0,
        1,
        0,
        0,
        0,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    );
    PRINT 'Tipo de fase reclaim creado.';
END
ELSE
    PRINT 'Tipo de fase reclaim ya existe.';
GO

-- (5) INV-054
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-054')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-054', N'Retal valioso post-Nesting',
            N'engineering.nesting_reclaim debe existir con FKs trusted a strip_designs, of_component_phases y companies. Tipo de fase reclaim debe estar activo. Cierra GAP-M9 (Exp.9 Logistica).',
            N'compliance', N'GAP-M9', N'Concilio 45 expertos', N'tabla + fks',
            N'SELECT CASE WHEN OBJECT_ID(''engineering.nesting_reclaim'',''U'') IS NULL THEN 1 ELSE 0 END + CASE WHEN (SELECT COUNT(*) FROM sys.foreign_keys WHERE name IN (''FK_nr_strip_design'',''FK_nr_phase'',''FK_nr_company'') AND is_not_trusted=0) = 3 THEN 0 ELSE 1 END + CASE WHEN EXISTS (SELECT 1 FROM master.manufacturing_phase_types WHERE code=''reclaim'' AND is_active=1) THEN 0 ELSE 1 END',
            N'medium', 1);
GO

PRINT 'INV-054 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'369')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'369', N'V369_m9_engineering_nesting_reclaim.sql', N'SHA256_V369_M9',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V369 OK: nesting_reclaim + tipo reclaim + INV-054.';
END
GO

SET NOEXEC OFF;
GO
