-- =============================================================================
-- V624 — CBAM Carbon Border Adjustment Mechanism (EU 2023/956)
-- =============================================================================
-- CONTEXTO LEGAL:
--   · Reglamento UE 2023/956 establece el CBAM (Carbon Border Adjustment
--     Mechanism) para evitar "carbon leakage": importadores UE deben
--     declarar y pagar por emisiones embebidas en bienes de Annex I
--     procedentes de países sin precio carbono equivalente UE-ETS.
--   · FASE TRANSITORIA: oct 2023 – dic 2025 (solo declaración, sin pago).
--   · FASE DEFINITIVA: desde 1 enero 2026 (pago certificados CBAM obligatorio).
--   · BIENES CBAM Annex I: cemento, electricidad, fertilizantes, hidrógeno,
--     hierro y acero, aluminio — DIRECTAMENTE relevante para aceros tooling
--     importados de países no-ETS (China, India, Rusia, Turquía, etc.).
--   · OBLIGACIÓN IMPORTADOR: declaración trimestral + certificados CBAM
--     equivalentes a CO2 embebido. Penalización: 100 €/ton CO2 no declarado.
--
-- TABLAS MODIFICADAS:
--   · ALTER engineering.die_components — 5 columnas CBAM
--
-- INVARIANTE:
--   · INV-COMP-CBAM-NON-EU-DECLARED (advisory MEDIUM) — componentes con
--     acero de origen no-UE sin datos CBAM declarados.
--
-- SOLO ADITIVO. CERO DROP. Idempotente completo.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
USE PaverBD;
GO

PRINT '════ V624 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. ALTER engineering.die_components — columnas CBAM ────────────────────
-- 5 columnas idempotentes para trazabilidad CBAM desde 1 enero 2026.
-- Cada ALTER en bloque IF NOT EXISTS independiente (sprints paralelos safe).

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'cbam_applicable'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD cbam_applicable BIT NOT NULL
            CONSTRAINT DF_dc_cbam_applicable DEFAULT 0;
    -- 1 = el componente usa acero/aluminio importado de país sin ETS equivalente.
    -- Determina si el importador debe declarar emissions embebidas a CBAM Registry EU.
    -- Países actualmente fuera de scope ETS equivalente: CN, IN, RU, TR, UA, BR, etc.
    PRINT '  [F1a] engineering.die_components.cbam_applicable añadida';
END
ELSE PRINT '  [F1a] cbam_applicable ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'cbam_embedded_carbon_kg'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD cbam_embedded_carbon_kg DECIMAL(10,3) NULL;
    -- kg CO2 equivalente por kg de material (emisiones embebidas).
    -- Fuente: Declaración proveedor / valores por defecto CBAM Implementing Regulation.
    -- Referencia: acero convencional ~1.8-2.5 kg CO2/kg, EAF ~0.4-0.8 kg CO2/kg.
    -- Precisión 3 decimales: suficiente para declaraciones trimestrales CBAM.
    PRINT '  [F1b] engineering.die_components.cbam_embedded_carbon_kg añadida';
END
ELSE PRINT '  [F1b] cbam_embedded_carbon_kg ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'cbam_country_origin'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD cbam_country_origin CHAR(2) NULL;
    -- ISO 3166-1 alpha-2: país de origen del material para declaración CBAM.
    -- Distinto de supplier country (distribuidor puede ser EU pero material de CN).
    -- NULL = no determinado / componente no aplica CBAM.
    PRINT '  [F1c] engineering.die_components.cbam_country_origin añadida';
END
ELSE PRINT '  [F1c] cbam_country_origin ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'cbam_quarterly_declaration_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD cbam_quarterly_declaration_id UNIQUEIDENTIFIER NULL;
    -- FK futura a tabla compliance.cbam_declarations (declaración trimestral agregada).
    -- NULL = pendiente de incluir en declaración o no aplica.
    -- Un componente puede cambiar de declaración en distintos trimestres.
    PRINT '  [F1d] engineering.die_components.cbam_quarterly_declaration_id añadida (FK futura)';
END
ELSE PRINT '  [F1d] cbam_quarterly_declaration_id ya existía';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components') AND name = 'cbam_certificate_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD cbam_certificate_id NVARCHAR(50) NULL;
    -- ID del certificado CBAM en el EU CBAM Registry (portal oficial EU).
    -- Formato: alfanumérico, hasta 50 chars según especificación EU Registry 2024.
    -- NULL = pendiente obtención certificado o componente no aplica.
    PRINT '  [F1e] engineering.die_components.cbam_certificate_id añadida';
END
ELSE PRINT '  [F1e] cbam_certificate_id ya existía';
GO

-- ─── F2. Índice para auditoría CBAM aplicable sin declarar ───────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_cbam_applicable'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_cbam_applicable
        ON engineering.die_components(cbam_applicable, cbam_quarterly_declaration_id)
        INCLUDE (cbam_country_origin, cbam_embedded_carbon_kg, cbam_certificate_id)
        WHERE cbam_applicable = 1;
    -- Índice filtrado: solo componentes sujetos a CBAM — base para declaraciones trimestrales.
    PRINT '  [F2] IX_die_components_cbam_applicable creado (filtrado cbam_applicable=1)';
END
GO

-- ─── F3. Invariante INV-COMP-CBAM-NON-EU-DECLARED ────────────────────────────
-- Componentes con acero no-UE sin datos CBAM registrados.
-- Vigente desde 1 enero 2026 — penalización 100 €/ton CO2 no declarado.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-CBAM-NON-EU-DECLARED')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-CBAM-NON-EU-DECLARED',
        N'Componentes con acero importado no-UE sin declaración CBAM (EU 2023/956)',
        N'Desde 1 enero 2026, los componentes de troquel fabricados con acero '
        + N'importado de países no-ETS (cbam_applicable=1) deben tener '
        + N'cbam_embedded_carbon_kg y cbam_quarterly_declaration_id registrados. '
        + N'Penalización UE: 100 EUR/ton CO2 no declarado. '
        + N'Afecta principalmente aceros CN/IN/RU/TR en tooling de bajo coste.',
        'compliance',
        'EU 2023/956 Art. 6 CBAM',
        N'V624 Director 2026-05-31 — CBAM en vigor enero 2026 (fase definitiva)',
        N'Advisory MEDIUM — declaración trimestral acumulada (Q1/Q2/Q3/Q4)',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components dc '
        + N'WHERE dc.is_active = 1 '
        + N'  AND dc.is_demo_data = 0 '
        + N'  AND dc.cbam_applicable = 1 '
        + N'  AND (dc.cbam_embedded_carbon_kg IS NULL '
        + N'       OR dc.cbam_quarterly_declaration_id IS NULL)',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
    PRINT '  [F3] INV-COMP-CBAM-NON-EU-DECLARED registrado (advisory compliance MEDIUM)';
END
ELSE PRINT '  [F3] INV-COMP-CBAM-NON-EU-DECLARED ya existía';
GO

-- ─── F4. migration_history ────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '624')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '624', 'V624_cbam_carbon_border.sql', '__V624_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V624 DONE — 5 cols CBAM en die_components + INV-COMP-CBAM-NON-EU-DECLARED ════';
GO
