-- =============================================================================
-- V614 — Safe Launch Status en engineering.die_components (TOP #2 Concilio)
-- =============================================================================
-- Concilio TOP #2: IATF 16949 §8.3.4.4 — Safe Launch (SL) obligatorio para
-- piezas nuevas o modificadas. Componentes de troquel NEW/REVISED deben pasar
-- por un período de vigilancia aumentada antes de considerarse "released".
--
-- ESTADOS:
--   pending        — diseñado, pendiente aprobación SL
--   in_safe_launch — en período de vigilancia aumentada (frecuencia inspección ×3)
--   released       — SL completado, aprobado por staff responsable
--   quarantine     — suspendido por no-conformidad durante o después del SL
--
-- APROBACIÓN: safe_launch_approved_by_staff_id + _approved_at NOT NULL
--             cuando status = 'released' (INV-COMP-SAFELAUNCH-APPROVED)
--
-- COLUMNAS AÑADIDAS a engineering.die_components:
--   safe_launch_status                — estado actual SL (DEFAULT 'released'
--                                        para retrocompatibilidad BD existente)
--   safe_launch_approved_by_staff_id  — FK box00_adn.staff
--   safe_launch_approved_at           — timestamp HITL aprobación
--   safe_launch_until_date            — fecha vencimiento período vigilancia
--   safe_launch_notes                 — observaciones / criterios de salida SL
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V614 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. safe_launch_status ──────────────────────────────────────────────────
-- DEFAULT 'released' para retrocompatibilidad: todos los componentes existentes
-- se consideran ya en producción normal. Solo nuevos pasan por pending→SL.
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'safe_launch_status'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD safe_launch_status VARCHAR(20) NOT NULL
            CONSTRAINT DF_die_components_safe_launch_status DEFAULT 'released'
            CONSTRAINT CK_die_components_safe_launch_status
                CHECK (safe_launch_status IN ('pending','in_safe_launch','released','quarantine'));
    PRINT '  [F1] safe_launch_status añadida (DEFAULT released, CK 4 estados)';
END
ELSE PRINT '  [F1] safe_launch_status ya existía';
GO

-- ─── F2. safe_launch_approved_by_staff_id ────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'safe_launch_approved_by_staff_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD safe_launch_approved_by_staff_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_die_components_sl_approved_by
                REFERENCES box00_adn.staff(id);
    PRINT '  [F2] safe_launch_approved_by_staff_id añadida (FK staff)';
END
ELSE PRINT '  [F2] safe_launch_approved_by_staff_id ya existía';
GO

-- ─── F3. safe_launch_approved_at ─────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'safe_launch_approved_at'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD safe_launch_approved_at DATETIME2(3) NULL;
    PRINT '  [F3] safe_launch_approved_at añadida';
END
ELSE PRINT '  [F3] safe_launch_approved_at ya existía';
GO

-- ─── F4. safe_launch_until_date ──────────────────────────────────────────────
-- Fecha hasta la que el componente está en vigilancia SL.
-- NULL = sin límite temporal (quarantine) o ya released.
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'safe_launch_until_date'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD safe_launch_until_date DATE NULL;
    PRINT '  [F4] safe_launch_until_date añadida';
END
ELSE PRINT '  [F4] safe_launch_until_date ya existía';
GO

-- ─── F5. safe_launch_notes ───────────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.die_components')
      AND name = 'safe_launch_notes'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD safe_launch_notes NVARCHAR(500) NULL;
    PRINT '  [F5] safe_launch_notes añadida';
END
ELSE PRINT '  [F5] safe_launch_notes ya existía';
GO

-- ─── F6. Índice para alertas SL activos y vencimientos ───────────────────────
-- Usado por worker de alertas: componentes en safe_launch con fecha de vencimiento
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_safe_launch_active'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_safe_launch_active
        ON engineering.die_components(safe_launch_status, safe_launch_until_date)
        INCLUDE (safe_launch_approved_by_staff_id, safe_launch_approved_at)
        WHERE safe_launch_status IN ('pending', 'in_safe_launch', 'quarantine');
    PRINT '  [F6] IX_die_components_safe_launch_active (filtered) creado';
END
ELSE PRINT '  [F6] IX_die_components_safe_launch_active ya existía';
GO

-- ─── F7. Invariante de negocio ───────────────────────────────────────────────
-- IATF §8.3.4.4: "released" sin aprobador → violación. El SL debe tener
-- trazabilidad humana (HITL): quién aprobó y cuándo.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-SAFELAUNCH-APPROVED')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-SAFELAUNCH-APPROVED',
        'Safe Launch released requiere aprobador y timestamp',
        N'Todo componente de troquel con safe_launch_status = ''released'' debe tener '
        + N'safe_launch_approved_by_staff_id NOT NULL y safe_launch_approved_at NOT NULL. '
        + N'IATF 16949 §8.3.4.4 — trazabilidad HITL obligatoria para salida de Safe Launch.',
        'compliance',
        'BD',
        N'V614 Director 2026-05-31 · Concilio TOP #2 · IATF 16949 §8.3.4.4',
        N'Invariante nightly + trigger preventivo en UPDATE safe_launch_status.',
        N'SELECT COUNT(*) AS violations FROM engineering.die_components '
        + N'WHERE safe_launch_status = ''released'' '
        + N'AND (safe_launch_approved_by_staff_id IS NULL OR safe_launch_approved_at IS NULL)',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT '  [F7] INV-COMP-SAFELAUNCH-APPROVED registrado (compliance)';
END
ELSE PRINT '  [F7] INV-COMP-SAFELAUNCH-APPROVED ya existía';
GO

-- ─── Registro migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '614')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '614', 'V614_safe_launch_status.sql', '__V614_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V614 DONE — safe_launch_status + FK staff + IX_sl_active + INV ════';
GO
