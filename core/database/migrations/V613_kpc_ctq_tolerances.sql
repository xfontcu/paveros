-- =============================================================================
-- V613 — KPC/CTQ Tolerances en engineering.die_components (TOP #1 Concilio)
-- =============================================================================
-- Concilio TOP #1: características clave de producto (KPC) y características
-- clave de control (KCC) sin tolerancias geométricas persistidas en BD.
-- IATF 16949 §8.3.3.1 — características especiales deben estar documentadas
-- con valor nominal, tolerancias y método de medida trazable.
--
-- COLUMNAS AÑADIDAS a engineering.die_components:
--   nominal_value          — valor nominal de la característica (mm / N·m / etc.)
--   tolerance_plus_um      — tolerancia positiva en micras (±0 → dos columnas)
--   tolerance_minus_um     — tolerancia negativa en micras (siempre positiva)
--   characteristic_class   — KPC (Key Product Characteristic) / KCC / STD
--   tolerance_method       — bilateral / unilateral / limit
--   gd_t_callout           — referencia ISO 1101 GD&T (p.ej. "⊙ Ø0.05 A")
--   surface_finish_ra_um   — rugosidad superficial Ra (µm)
--
-- ÍNDICE FILTRADO: IX_die_components_kpc — sólo filas KPC (≈5-15% del total)
-- INVARIANTE: INV-COMP-KPC-TOLERANCE-COMPLETE — si KPC → nominal+tol NOT NULL
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V613 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. nominal_value ───────────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'nominal_value'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD nominal_value DECIMAL(12,4) NULL;
    PRINT '  [F1] nominal_value añadida';
END
ELSE PRINT '  [F1] nominal_value ya existía';
GO

-- ─── F2. tolerance_plus_um ───────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'tolerance_plus_um'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD tolerance_plus_um INT NULL;
    PRINT '  [F2] tolerance_plus_um añadida';
END
ELSE PRINT '  [F2] tolerance_plus_um ya existía';
GO

-- ─── F3. tolerance_minus_um ──────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'tolerance_minus_um'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD tolerance_minus_um INT NULL;
    PRINT '  [F3] tolerance_minus_um añadida';
END
ELSE PRINT '  [F3] tolerance_minus_um ya existía';
GO

-- ─── F4. characteristic_class ────────────────────────────────────────────────
-- KPC = Key Product Characteristic (impacta seguridad/función final pieza)
-- KCC = Key Control Characteristic (impacta proceso/troquel)
-- STD = estándar (sin designación especial)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'characteristic_class'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD characteristic_class VARCHAR(10) NULL
            CONSTRAINT CK_die_components_char_class
                CHECK (characteristic_class IN ('KPC','KCC','STD'));
    PRINT '  [F4] characteristic_class añadida (CK KPC/KCC/STD)';
END
ELSE PRINT '  [F4] characteristic_class ya existía';
GO

-- ─── F5. tolerance_method ────────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'tolerance_method'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD tolerance_method VARCHAR(15) NULL
            CONSTRAINT CK_die_components_tol_method
                CHECK (tolerance_method IN ('bilateral','unilateral','limit'));
    PRINT '  [F5] tolerance_method añadida (CK bilateral/unilateral/limit)';
END
ELSE PRINT '  [F5] tolerance_method ya existía';
GO

-- ─── F6. gd_t_callout ────────────────────────────────────────────────────────
-- Referencia ISO 1101:2017 GD&T, p.ej. "⊙ Ø0.05 A" o "⊤ 0.02 A-B"
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'gd_t_callout'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD gd_t_callout NVARCHAR(100) NULL;
    PRINT '  [F6] gd_t_callout añadida (ISO 1101 GD&T)';
END
ELSE PRINT '  [F6] gd_t_callout ya existía';
GO

-- ─── F7. surface_finish_ra_um ────────────────────────────────────────────────
-- Rugosidad Ra en micrómetros (ISO 4287). Ej: 0.8, 1.6, 3.2
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'surface_finish_ra_um'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD surface_finish_ra_um DECIMAL(6,3) NULL;
    PRINT '  [F7] surface_finish_ra_um añadida (Ra ISO 4287)';
END
ELSE PRINT '  [F7] surface_finish_ra_um ya existía';
GO

-- ─── F8. Índice filtrado KPC ─────────────────────────────────────────────────
-- Sólo indexa filas KPC (~5-15% según Concilio). Optimiza queries de
-- plan de control y MSA que filtran por characteristic_class='KPC'
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_kpc'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_kpc
        ON engineering.die_components(characteristic_class, nominal_value)
        INCLUDE (tolerance_plus_um, tolerance_minus_um, tolerance_method, gd_t_callout)
        WHERE characteristic_class = 'KPC';
    PRINT '  [F8] IX_die_components_kpc (filtered WHERE KPC) creado';
END
ELSE PRINT '  [F8] IX_die_components_kpc ya existía';
GO

-- ─── F9. Invariante de negocio ───────────────────────────────────────────────
-- IATF 16949 §8.3.3.1: toda KPC debe tener nominal + tolerancias definidas.
-- Sin ello no se puede generar plan de control ni hoja MSA válida.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-KPC-TOLERANCE-COMPLETE')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-KPC-TOLERANCE-COMPLETE',
        'KPC siempre con nominal + tolerancias definidas',
        N'Todo componente de troquel clasificado como KPC (Key Product Characteristic) '
        + N'debe tener nominal_value, tolerance_plus_um y tolerance_minus_um NOT NULL. '
        + N'Requisito IATF 16949 §8.3.3.1 — características especiales documentadas.',
        'calidad',
        'BD',
        N'V613 Director 2026-05-31 · Concilio TOP #1 · IATF 16949 §8.3.3.1',
        N'Invariante nightly + validación frontend ComponentNew al guardar KPC.',
        N'SELECT COUNT(*) AS violations FROM engineering.die_components '
        + N'WHERE characteristic_class = ''KPC'' '
        + N'AND (nominal_value IS NULL OR tolerance_plus_um IS NULL OR tolerance_minus_um IS NULL)',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F9] INV-COMP-KPC-TOLERANCE-COMPLETE registrado (calidad)';
END
ELSE PRINT '  [F9] INV-COMP-KPC-TOLERANCE-COMPLETE ya existía';
GO

-- ─── Registro migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '613')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '613', 'V613_kpc_ctq_tolerances.sql', '__V613_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V613 DONE — KPC/CTQ tolerances + IX_die_components_kpc + INV ════';
GO
