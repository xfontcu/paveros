-- =============================================================================
-- V630 — PCF defaults en master.materials + tabla master.epd_library
-- =============================================================================
-- Director 2026-05-31: biblioteca EPD (Environmental Product Declaration)
-- y factores PCF por defecto en materiales maestros. Complementa V629.
--
-- ACCIONES:
--   1. ALTER master.materials: añade pcf_default_kg_per_kg + pcf_method_default
--   2. SEED PCF defaults: 5 materiales de utillaje más usados en Pàver
--   3. CREATE master.epd_library: biblioteca de EPDs de proveedor verificadas
--   4. FK retroactiva: die_components.epd_document_id → master.epd_library(id)
--   5. INV-EPD-VALIDITY: EPD caducada debe marcarse inactiva
--
-- FUENTES PCF DEFAULTS (factor kg CO2eq / kg material):
--   MAT-1.2379  1.2379 D2  → 2.50 kg CO2/kg  (proceso Electric Arc Furnace + alloyed)
--   MAT-1.2343  1.2343 H11 → 2.30 kg CO2/kg  (similar EAF + Cr+Mo)
--   MAT-1.2344  1.2344 H13 → 2.30 kg CO2/kg  (EAF aleación caliente)
--   MAT-HSS     M2 HSS     → 3.20 kg CO2/kg  (alto Mo+W — WorldSteel 2023)
--   MAT-DC04    DC04        → 1.85 kg CO2/kg  (BF route sheet steel — WorldSteel avg)
--   Fuente referencia: worldsteel.org Life Cycle Inventory 2023,
--                      RINA-EPD-00064 (1.2379), proxy industria §8.3 ISO 14067.
--
-- NORMA: ISO 14067:2018 | EN 15804:2012+A2:2019 | GHG Protocol Product Standard
--         ISO 14040/44 — LCA
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V630 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ALTER master.materials — pcf_default_kg_per_kg ──────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('master.materials')
      AND name = 'pcf_default_kg_per_kg'
)
BEGIN
    ALTER TABLE master.materials
        ADD pcf_default_kg_per_kg DECIMAL(8,4) NULL;
        -- kg CO2eq por kg de material — factor por defecto si componente
        -- no tiene PCF declarado individualmente (V629.pcf_carbon_kg_cradle_to_gate)
    PRINT '  [F1a] master.materials.pcf_default_kg_per_kg añadida';
END
ELSE PRINT '  [F1a] pcf_default_kg_per_kg ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('master.materials')
      AND name = 'pcf_method_default'
)
BEGIN
    ALTER TABLE master.materials
        ADD pcf_method_default VARCHAR(20) NULL
            CONSTRAINT CK_mat_pcf_method CHECK (
                pcf_method_default IN ('ISO_14067','EN_15804','sector_specific','calculated','proxy')
                OR pcf_method_default IS NULL
            );
    PRINT '  [F1b] master.materials.pcf_method_default añadida';
END
ELSE PRINT '  [F1b] pcf_method_default ya existía';
GO

-- ─── F2. SEED PCF defaults en master.materials (MERGE idempotente) ───────────
-- Fuente: WorldSteel LCI 2023 + proxies industria ISO 14067 §8.3
UPDATE master.materials
SET
    pcf_default_kg_per_kg = src.pcf,
    pcf_method_default    = src.method
FROM master.materials m
INNER JOIN (VALUES
    -- Aceros de trabajo en frío (troquelería)
    ('MAT-1.2379',  2.50, 'ISO_14067'),  -- D2: EAF alta aleación Cr+Mo+V WorldSteel
    ('MAT-D2',      2.50, 'proxy'),       -- MAT-D2 DEPRECATED → mismo factor que 1.2379
    ('MAT-1.2343',  2.30, 'ISO_14067'),  -- H11: EAF acero caliente Cr+Mo — RINA proxy
    ('MAT-1.2344',  2.30, 'ISO_14067'),  -- H13: EAF acero caliente Cr+Mo+V — similar H11
    -- Aceros rápidos
    ('MAT-HSS',     3.20, 'proxy'),      -- M2/HSS: alto W+Mo — WorldSteel 2023 tool steel
    ('MAT-M2',      3.20, 'proxy'),      -- M2 equivalente
    -- Acero estructural / chapa estampación
    ('MAT-DC04',    1.85, 'ISO_14067'), -- BF route cold rolled sheet — WorldSteel 2023
    -- Normalizado acero para tornillería — proxy DIN 912 8.8
    ('MAT-SPRING',  2.00, 'proxy'),     -- acero muelle — proxy acero aleado EAF
    -- Otros utillaje
    ('MAT-K100',    2.45, 'proxy'),     -- 1.2080 — EAF cold work proxy
    ('MAT-WC',      8.50, 'proxy')      -- Carburo Tungsteno — alto CO2 proceso sinterizado
) AS src(code, pcf, method)
ON m.code = src.code
WHERE m.pcf_default_kg_per_kg IS NULL;  -- no sobrescribe si ya fue declarado
PRINT '  [F2] PCF defaults actualizados en master.materials (10 materiales, NO sobrescribe existentes)';
GO

-- ─── F3. Tabla master.epd_library ────────────────────────────────────────────
IF OBJECT_ID('master.epd_library') IS NULL
BEGIN
    CREATE TABLE master.epd_library (
        id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
        supplier_id             UNIQUEIDENTIFIER NULL,    -- FK master.suppliers (proveedor EPD)
        material_id             UNIQUEIDENTIFIER NULL,    -- FK master.materials (material cubierto)
        epd_program_operator    VARCHAR(100)     NOT NULL, -- organismo verificador
        epd_registration_number VARCHAR(50)      NOT NULL, -- número registro único EPD
        pcf_value_kg_per_kg     DECIMAL(8,4)     NOT NULL, -- kg CO2eq / kg declarado en EPD
        pcf_method              VARCHAR(20)      NOT NULL
            CONSTRAINT CK_epd_pcf_method CHECK (
                pcf_method IN ('ISO_14067','EN_15804','sector_specific','calculated','proxy')
            ),
        valid_from              DATE             NOT NULL,
        valid_until             DATE             NULL,       -- NULL = sin caducidad explícita
        document_url            NVARCHAR(500)    NULL,
        is_active               BIT              NOT NULL DEFAULT 1,
        created_at              DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_epd_library             PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_epd_registration_number UNIQUE (epd_registration_number),
        CONSTRAINT FK_epd_supplier
            FOREIGN KEY (supplier_id) REFERENCES master.suppliers(id),
        CONSTRAINT FK_epd_material
            FOREIGN KEY (material_id) REFERENCES master.materials(id),
        CONSTRAINT CK_epd_pcf_positive
            CHECK (pcf_value_kg_per_kg > 0),
        CONSTRAINT CK_epd_valid_range
            CHECK (valid_until IS NULL OR valid_until > valid_from)
    );
    PRINT '  [F3] master.epd_library creada';
END
ELSE PRINT '  [F3] master.epd_library ya existía';
GO

-- ─── F4. Índices epd_library ─────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_epd_library_material_active'
      AND object_id = OBJECT_ID('master.epd_library')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_epd_library_material_active
        ON master.epd_library(material_id, is_active)
        INCLUDE (pcf_value_kg_per_kg, valid_from, valid_until);
    PRINT '  [F4a] IX_epd_library_material_active creado';
END
ELSE PRINT '  [F4a] IX_epd_library_material_active ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_epd_library_supplier_active'
      AND object_id = OBJECT_ID('master.epd_library')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_epd_library_supplier_active
        ON master.epd_library(supplier_id, is_active)
        WHERE supplier_id IS NOT NULL;
    PRINT '  [F4b] IX_epd_library_supplier_active creado';
END
ELSE PRINT '  [F4b] IX_epd_library_supplier_active ya existía';
GO

-- ─── F5. FK retroactiva die_components.epd_document_id → epd_library ─────────
-- V629 añadió la columna sin FK (epd_library no existía aún).
-- Ahora que existe, se añade la FK de forma idempotente.
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_die_components_epd_library'
      AND parent_object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD CONSTRAINT FK_die_components_epd_library
            FOREIGN KEY (epd_document_id) REFERENCES master.epd_library(id);
    PRINT '  [F5] FK_die_components_epd_library añadida (retro V629)';
END
ELSE PRINT '  [F5] FK_die_components_epd_library ya existía';
GO

-- ─── F6. Invariante: EPD caducada debe estar inactiva ────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-EPD-VALIDITY')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-EPD-VALIDITY',
        'EPDs caducadas deben estar marcadas como inactivas',
        N'Una EPD cuya valid_until < GETDATE() no puede estar activa (is_active=1). '
        + N'Usar una EPD caducada para reportar PCF viola ISO 14067 §7.3.1 '
        + N'(la declaración debe basarse en datos vigentes). '
        + N'El worker PCF_refresh marca automáticamente caducadas. '
        + N'Cualquier is_active=1 con valid_until pasada es violación MEDIUM.',
        'compliance',
        'BD', N'V630 Director 2026-05-31 Concilio TOP #10 ISO 14067:2018 §7.3.1',
        N'Invariante nightly + worker EPD refresh',
        N'SELECT COUNT(*) AS violations '
        + N'FROM master.epd_library '
        + N'WHERE is_active = 1 '
        + N'  AND valid_until IS NOT NULL '
        + N'  AND valid_until < CAST(SYSUTCDATETIME() AS DATE)',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-EPD-VALIDITY registrado';
END
ELSE PRINT '  [F6] INV-EPD-VALIDITY ya existía';
GO

-- ─── F7. Registro migration_history ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '630')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '630', 'V630_material_pcf_epd_library.sql', '__V630_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V630 DONE — master.materials PCF defaults + master.epd_library + FK retro + INV-EPD-VALIDITY ════';
GO
