-- =============================================================================
-- V631 — Crear tablas base faltantes para V615/V619 + retry sus ALTERs
-- =============================================================================
-- Director 2026-05-31: "preparar PaverOS para pasar auditorías automoción con
-- gestión recambios". V615+V619 fallaron porque las tablas base no existen.
--
-- Necesarias para IATF 16949:
--   - engineering.component_supplier_alternatives (dual sourcing §8.4.1.2)
--   - engineering.component_lifecycle_log (TPM §8.5.1.5 records 5 años)
--
-- Idempotente. Solo aditivo.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '======== V631 START ========';
GO

-- ─── F1. engineering.component_supplier_alternatives ────────────────────────
IF OBJECT_ID('engineering.component_supplier_alternatives') IS NULL
BEGIN
    CREATE TABLE engineering.component_supplier_alternatives (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        die_component_id UNIQUEIDENTIFIER NULL,
        normalized_component_id UNIQUEIDENTIFIER NULL,
        supplier_id UNIQUEIDENTIFIER NOT NULL,
        supplier_part_number NVARCHAR(100) NULL,
        is_primary BIT NOT NULL DEFAULT 0,
        unit_price_eur DECIMAL(12,2) NULL,
        currency_code CHAR(3) NOT NULL DEFAULT 'EUR',
        -- V615 columns (Hadley-Whitin lead time)
        lead_time_days_contractual INT NULL,
        lead_time_days_real_avg DECIMAL(6,2) NULL,
        lead_time_days_urgent INT NULL,
        lead_time_urgent_surcharge_pct DECIMAL(5,2) NULL,
        last_calculated_at DATETIME2(3) NULL,
        moq_units INT NULL,
        incoterm VARCHAR(6) NULL,
        is_active BIT NOT NULL DEFAULT 1,
        created_at DATETIME2(3) DEFAULT SYSUTCDATETIME(),
        CONSTRAINT FK_csa_supplier FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id),
        CONSTRAINT CK_csa_target CHECK (die_component_id IS NOT NULL OR normalized_component_id IS NOT NULL),
        CONSTRAINT CK_csa_incoterm CHECK (incoterm IS NULL OR incoterm IN ('EXW','FCA','CPT','CIP','DAP','DPU','DDP','FAS','FOB','CFR','CIF'))
    );
    PRINT '  [F1] engineering.component_supplier_alternatives creada (V615 columns inclusive)';
END
ELSE
BEGIN
    -- Tabla existe pero V615 falló — añadir columnas V615 con IF NOT EXISTS
    IF COL_LENGTH('engineering.component_supplier_alternatives','lead_time_days_real_avg') IS NULL
    BEGIN
        ALTER TABLE engineering.component_supplier_alternatives ADD
            lead_time_days_contractual INT NULL,
            lead_time_days_real_avg DECIMAL(6,2) NULL,
            lead_time_days_urgent INT NULL,
            lead_time_urgent_surcharge_pct DECIMAL(5,2) NULL,
            last_calculated_at DATETIME2(3) NULL,
            moq_units INT NULL,
            incoterm VARCHAR(6) NULL;
        PRINT '  [F1] V615 columns retroactivo agregadas';
    END
END
GO

-- ─── F2. engineering.component_lifecycle_log ────────────────────────────────
IF OBJECT_ID('engineering.component_lifecycle_log') IS NULL
BEGIN
    CREATE TABLE engineering.component_lifecycle_log (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        die_component_id UNIQUEIDENTIFIER NULL,
        component_instance_id UNIQUEIDENTIFIER NULL,
        event_type VARCHAR(30) NOT NULL,
        event_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        performed_by_staff_id UNIQUEIDENTIFIER NULL,
        notes NVARCHAR(MAX) NULL,
        -- V619 columns (intervention type IATF §8.5.1)
        intervention_type VARCHAR(25) NULL,
        intervention_priority VARCHAR(10) NULL,
        planned_duration_min INT NULL,
        actual_duration_min INT NULL,
        is_active BIT NOT NULL DEFAULT 1,
        created_at DATETIME2(3) DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_cll_target CHECK (die_component_id IS NOT NULL OR component_instance_id IS NOT NULL),
        CONSTRAINT CK_cll_intervention CHECK (intervention_type IS NULL OR intervention_type IN ('corrective','preventive','predictive','condition_based','design_change','other')),
        CONSTRAINT CK_cll_priority CHECK (intervention_priority IS NULL OR intervention_priority IN ('emergency','urgent','normal','planned'))
    );
    PRINT '  [F2] engineering.component_lifecycle_log creada (V619 columns inclusive)';
END
ELSE
BEGIN
    IF COL_LENGTH('engineering.component_lifecycle_log','intervention_type') IS NULL
    BEGIN
        ALTER TABLE engineering.component_lifecycle_log ADD
            intervention_type VARCHAR(25) NULL,
            intervention_priority VARCHAR(10) NULL,
            planned_duration_min INT NULL,
            actual_duration_min INT NULL;
        PRINT '  [F2] V619 columns retroactivo agregadas';
    END
END
GO

-- ─── F3. Invariantes V615 + V619 con category válida ────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-SUPPLIER-LT-REAL-CALCULATED')
INSERT INTO dbo.business_invariants
    (id, code, name, description, category, ers_section, biblia_reference,
     enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
VALUES (
    NEWID(), 'INV-SUPPLIER-LT-REAL-CALCULATED',
    'lead_time_days_real_avg debe estar calculado para proveedores activos',
    N'Sin LT real la formula safety stock Hadley-Whitin SS=Z*sigma*sqrt(LT) es invalida.',
    'compliance', 'BD', N'V615 Director 2026-05-31 Concilio',
    N'Todos los component_supplier_alternatives activos tienen LT real calculado.',
    N'SELECT COUNT(*) AS violations FROM engineering.component_supplier_alternatives WHERE is_active=1 AND lead_time_days_real_avg IS NULL',
    'MEDIUM', 1, SYSUTCDATETIME()
);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO')
INSERT INTO dbo.business_invariants
    (id, code, name, description, category, ers_section, biblia_reference,
     enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
VALUES (
    NEWID(), 'INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO',
    'Ratio mantenimiento preventivo >= 60% (IATF 8.5.1)',
    N'IATF 16949 8.5.1 exige predominancia mantenimiento preventivo vs correctivo.',
    'mantenimiento', 'BD', N'V619 Director 2026-05-31 IATF',
    N'En ultimos 90 dias ratio MP/total >= 60%.',
    N'SELECT CASE WHEN total=0 THEN 0 ELSE CASE WHEN preventive*1.0/total < 0.6 THEN 1 ELSE 0 END END AS violations FROM (SELECT SUM(CASE WHEN intervention_type=''preventive'' THEN 1 ELSE 0 END) AS preventive, COUNT(*) AS total FROM engineering.component_lifecycle_log WHERE event_at > DATEADD(day,-90,SYSUTCDATETIME())) t',
    'MEDIUM', 1, SYSUTCDATETIME()
);
GO

PRINT '  [F3] 2 invariantes registradas';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='631')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('631', 'V631_create_missing_tables_for_v615_v619.sql', '__V631_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V631 DONE ========';
GO
