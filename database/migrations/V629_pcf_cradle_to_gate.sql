-- =============================================================================
-- V629 — PCF cradle-to-gate en engineering.die_components (TOP #10 ISO 14067)
-- =============================================================================
-- Director 2026-05-31: huella de carbono de producto por componente de troquel.
-- Implementa Concilio TOP #10 "Sostenibilidad ISO 14067 PCF declarado".
--
-- ALTER: engineering.die_components (tabla temporal — usa sys.dm_exec_sessions
--   para verificar; NO es SYSTEM_VERSIONED según V628 check, ALTER seguro)
--
-- CAMPOS AÑADIDOS:
--   pcf_carbon_kg_cradle_to_gate  — kg CO2eq por unidad fabricada (ISO 14067 §6.3.3)
--   pcf_method                    — metodología de cálculo aplicada
--   pcf_data_source               — origen del dato PCF (EPD proveedor, cálculo, proxy)
--   pcf_calculated_at             — fecha cálculo / declaración para trazabilidad
--   epd_document_id               — FK futura a tabla epd_library (añadida en V630)
--   recycled_content_pct          — % contenido reciclado (materia prima) EN 15804 §6.3.5
--   recyclability_pct_eol         — % reciclabilidad fin de vida (EoL) ISO 14067 §6.4
--   embodied_energy_mj_per_unit   — energía embebida MJ/unidad (complementa PCF)
--   water_footprint_m3            — huella hídrica m3/unidad ISO 14046 (opcional)
--
-- NOTA ARQUITECTÓNICA: die_components es tabla temporal (system-versioned).
--   Los ALTER ADD de columnas NULL son seguros en tablas temporales SQL Server 2016+.
--   La columna epd_document_id se deja sin FK hasta que V630 cree epd_library.
--
-- INV: INV-COMP-PCF-DECLARED-IF-HIGH-VOLUME (advisory compliance)
--
-- NORMA: ISO 14067:2018 — Carbon footprint of products
--         EN 15804:2012+A2:2019 — EPD for construction products
--         GHG Protocol Product Standard 2011
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V629 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. pcf_carbon_kg_cradle_to_gate ────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'pcf_carbon_kg_cradle_to_gate'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD pcf_carbon_kg_cradle_to_gate DECIMAL(10,3) NULL;
    PRINT '  [F1] pcf_carbon_kg_cradle_to_gate añadida';
END
ELSE PRINT '  [F1] pcf_carbon_kg_cradle_to_gate ya existía';
GO

-- ─── F2. pcf_method ──────────────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'pcf_method'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD pcf_method VARCHAR(20) NULL
            CONSTRAINT CK_dc_pcf_method CHECK (
                pcf_method IN ('ISO_14067','EN_15804','sector_specific','calculated','proxy')
                OR pcf_method IS NULL
            );
    PRINT '  [F2] pcf_method añadida';
END
ELSE PRINT '  [F2] pcf_method ya existía';
GO

-- ─── F3. pcf_data_source ─────────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'pcf_data_source'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD pcf_data_source VARCHAR(20) NULL
            CONSTRAINT CK_dc_pcf_data_source CHECK (
                pcf_data_source IN ('supplier_epd','calculated','proxy','industry_avg')
                OR pcf_data_source IS NULL
            );
    PRINT '  [F3] pcf_data_source añadida';
END
ELSE PRINT '  [F3] pcf_data_source ya existía';
GO

-- ─── F4. pcf_calculated_at ───────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'pcf_calculated_at'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD pcf_calculated_at DATETIME2(3) NULL;
    PRINT '  [F4] pcf_calculated_at añadida';
END
ELSE PRINT '  [F4] pcf_calculated_at ya existía';
GO

-- ─── F5. epd_document_id (sin FK hasta V630 cree epd_library) ────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'epd_document_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD epd_document_id UNIQUEIDENTIFIER NULL;
        -- FK se añadirá en V630 tras crear master.epd_library
    PRINT '  [F5] epd_document_id añadida (FK pendiente V630)';
END
ELSE PRINT '  [F5] epd_document_id ya existía';
GO

-- ─── F6. recycled_content_pct ────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'recycled_content_pct'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD recycled_content_pct DECIMAL(5,2) NULL
            CONSTRAINT CK_dc_recycled_pct CHECK (
                recycled_content_pct BETWEEN 0 AND 100
                OR recycled_content_pct IS NULL
            );
    PRINT '  [F6] recycled_content_pct añadida';
END
ELSE PRINT '  [F6] recycled_content_pct ya existía';
GO

-- ─── F7. recyclability_pct_eol ───────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'recyclability_pct_eol'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD recyclability_pct_eol DECIMAL(5,2) NULL
            CONSTRAINT CK_dc_recyclability_eol CHECK (
                recyclability_pct_eol BETWEEN 0 AND 100
                OR recyclability_pct_eol IS NULL
            );
    PRINT '  [F7] recyclability_pct_eol añadida (EoL)';
END
ELSE PRINT '  [F7] recyclability_pct_eol ya existía';
GO

-- ─── F8. embodied_energy_mj_per_unit ─────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'embodied_energy_mj_per_unit'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD embodied_energy_mj_per_unit DECIMAL(10,3) NULL;
    PRINT '  [F8] embodied_energy_mj_per_unit añadida';
END
ELSE PRINT '  [F8] embodied_energy_mj_per_unit ya existía';
GO

-- ─── F9. water_footprint_m3 ───────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'water_footprint_m3'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD water_footprint_m3 DECIMAL(10,3) NULL;
    PRINT '  [F9] water_footprint_m3 añadida (ISO 14046)';
END
ELSE PRINT '  [F9] water_footprint_m3 ya existía';
GO

-- ─── F10. Índice para queries de sostenibilidad y reporting PCF ───────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_pcf'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_pcf
        ON engineering.die_components(pcf_method, pcf_data_source)
        INCLUDE (pcf_carbon_kg_cradle_to_gate, pcf_calculated_at, mass_kg)
        WHERE pcf_carbon_kg_cradle_to_gate IS NOT NULL;
    PRINT '  [F10] IX_die_components_pcf creado';
END
ELSE PRINT '  [F10] IX_die_components_pcf ya existía';
GO

-- ─── F11. Invariante advisory: PCF declarado si componente > umbral volumen ───
-- "High volume" = quantity >= 10 o mass_kg >= 1 (componente significativo).
-- Advisory no bloquea producción pero alimenta informe ISO 14067 §7.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-PCF-DECLARED-IF-HIGH-VOLUME')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-PCF-DECLARED-IF-HIGH-VOLUME',
        'Componentes de alto volumen/masa sin PCF declarado',
        N'Componentes activos con quantity >= 10 unidades por troquel O mass_kg >= 1 '
        + N'deben tener pcf_carbon_kg_cradle_to_gate declarado. '
        + N'Según ISO 14067 §6.3.3 el PCF debe cubrir >95% de la masa del producto. '
        + N'Los componentes de alto consumo (tornillería masiva, placas base) '
        + N'dominan la huella total del troquel. '
        + N'Advisory — no bloquea pero genera aviso en informe PCF Export.',
        'compliance',
        'BD', N'V629 Director 2026-05-31 Concilio TOP #10 ISO 14067:2018 §6.3.3',
        N'Invariante nightly + PCF Export worker',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components dc '
        + N'WHERE dc.is_active = 1 '
        + N'  AND (dc.quantity >= 10 OR dc.mass_kg >= 1) '
        + N'  AND dc.pcf_carbon_kg_cradle_to_gate IS NULL',
        'LOW', 1, SYSUTCDATETIME()
    );
    PRINT '  [F11] INV-COMP-PCF-DECLARED-IF-HIGH-VOLUME registrado';
END
ELSE PRINT '  [F11] INV-COMP-PCF-DECLARED-IF-HIGH-VOLUME ya existía';
GO

-- ─── F12. Registro migration_history ─────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '629')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '629', 'V629_pcf_cradle_to_gate.sql', '__V629_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V629 DONE — 9 columnas PCF ISO 14067 en die_components + INV-COMP-PCF-DECLARED-IF-HIGH-VOLUME ════';
GO
