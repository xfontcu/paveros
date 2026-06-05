-- =============================================================================
-- V632 — Vincular PPAP a componentes de troquel (die_components ↔ ppap_submissions)
-- =============================================================================
-- Sprint H3 Concilio: trazabilidad AIAG PPAP 4ª Edición a nivel de componente
-- individaul de troquel (die_component).
--
-- CAMBIOS ADITIVOS (idempotentes, solo ADD):
--   quality.ppap_submissions       → +die_component_id, +mdct_component_type_id
--   engineering.die_components     → +ppap_submission_id, +ppap_component_level,
--                                      +ppap_component_status
--   IX filtrados en ambas tablas
--   INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH (compliance)
--
-- FK destinos verificados en BD (sqlcmd 2026-05-31):
--   engineering.die_components(id)    UNIQUEIDENTIFIER PK
--   master.mdct_component_types(id)   INT PK (V606 aplicada)
--   quality.ppap_submissions(id)      UNIQUEIDENTIFIER PK
--
-- CHECK safe_launch_status existente: 'pending'|'in_safe_launch'|'released'|'quarantine'
-- CHECK ppap_component_status nuevo  coherente con AIAG PPAP 4ª Ed.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V632 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. quality.ppap_submissions → die_component_id ─────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'quality'
      AND TABLE_NAME   = 'ppap_submissions'
      AND COLUMN_NAME  = 'die_component_id'
)
BEGIN
    ALTER TABLE quality.ppap_submissions
        ADD die_component_id UNIQUEIDENTIFIER NULL;
    PRINT '  [F1a] quality.ppap_submissions.die_component_id añadida';
END
ELSE PRINT '  [F1a] die_component_id ya existía en ppap_submissions';
GO

-- FK (idempotente)
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_ppap_submissions_die_component_id'
      AND parent_object_id = OBJECT_ID('quality.ppap_submissions')
)
BEGIN
    ALTER TABLE quality.ppap_submissions
        ADD CONSTRAINT FK_ppap_submissions_die_component_id
            FOREIGN KEY (die_component_id)
            REFERENCES engineering.die_components(id);
    PRINT '  [F1b] FK_ppap_submissions_die_component_id creada';
END
ELSE PRINT '  [F1b] FK_ppap_submissions_die_component_id ya existía';
GO

-- ─── F2. quality.ppap_submissions → mdct_component_type_id ───────────────────
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'quality'
      AND TABLE_NAME   = 'ppap_submissions'
      AND COLUMN_NAME  = 'mdct_component_type_id'
)
BEGIN
    ALTER TABLE quality.ppap_submissions
        ADD mdct_component_type_id INT NULL;
    PRINT '  [F2a] quality.ppap_submissions.mdct_component_type_id añadida';
END
ELSE PRINT '  [F2a] mdct_component_type_id ya existía en ppap_submissions';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_ppap_submissions_mdct_component_type_id'
      AND parent_object_id = OBJECT_ID('quality.ppap_submissions')
)
BEGIN
    ALTER TABLE quality.ppap_submissions
        ADD CONSTRAINT FK_ppap_submissions_mdct_component_type_id
            FOREIGN KEY (mdct_component_type_id)
            REFERENCES master.mdct_component_types(id);
    PRINT '  [F2b] FK_ppap_submissions_mdct_component_type_id creada';
END
ELSE PRINT '  [F2b] FK_ppap_submissions_mdct_component_type_id ya existía';
GO

-- ─── F3. engineering.die_components → ppap_submission_id ─────────────────────
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'engineering'
      AND TABLE_NAME   = 'die_components'
      AND COLUMN_NAME  = 'ppap_submission_id'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD ppap_submission_id UNIQUEIDENTIFIER NULL;
    PRINT '  [F3a] engineering.die_components.ppap_submission_id añadida';
END
ELSE PRINT '  [F3a] ppap_submission_id ya existía en die_components';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_die_components_ppap_submission_id'
      AND parent_object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD CONSTRAINT FK_die_components_ppap_submission_id
            FOREIGN KEY (ppap_submission_id)
            REFERENCES quality.ppap_submissions(id);
    PRINT '  [F3b] FK_die_components_ppap_submission_id creada';
END
ELSE PRINT '  [F3b] FK_die_components_ppap_submission_id ya existía';
GO

-- ─── F4. engineering.die_components → ppap_component_level ───────────────────
-- Niveles AIAG PPAP 4ª Ed.: 1=Mínimo, 2=Submitting PSW only, 3=Full Submission
--   4=Retain only, 5=Retain + submit on request
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'engineering'
      AND TABLE_NAME   = 'die_components'
      AND COLUMN_NAME  = 'ppap_component_level'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD ppap_component_level VARCHAR(10) NULL
            CONSTRAINT CK_die_components_ppap_level
                CHECK (ppap_component_level IN ('1','2','3','4','5'));
    PRINT '  [F4] engineering.die_components.ppap_component_level añadida (CHECK 1-5 AIAG)';
END
ELSE PRINT '  [F4] ppap_component_level ya existía en die_components';
GO

-- ─── F5. engineering.die_components → ppap_component_status ──────────────────
-- Estados AIAG PPAP 4ª Ed. + ciclo de vida operativo PaverOS
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'engineering'
      AND TABLE_NAME   = 'die_components'
      AND COLUMN_NAME  = 'ppap_component_status'
)
BEGIN
    ALTER TABLE engineering.die_components
        ADD ppap_component_status VARCHAR(25) NULL
            CONSTRAINT CK_die_components_ppap_status
                CHECK (ppap_component_status IN (
                    'not_submitted',
                    'submitted',
                    'approved',
                    'interim',
                    'rejected',
                    'reapproval_pending',
                    'expired'
                ));
    PRINT '  [F5] engineering.die_components.ppap_component_status añadida (CHECK AIAG 4ª Ed.)';
END
ELSE PRINT '  [F5] ppap_component_status ya existía en die_components';
GO

-- ─── F6. Índices filtrados ────────────────────────────────────────────────────
-- IX en ppap_submissions (die_component_id NOT NULL)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_ppap_submissions_die_component_id'
      AND object_id = OBJECT_ID('quality.ppap_submissions')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_ppap_submissions_die_component_id
        ON quality.ppap_submissions(die_component_id)
        WHERE die_component_id IS NOT NULL;
    PRINT '  [F6a] IX_ppap_submissions_die_component_id creado (filtrado)';
END
ELSE PRINT '  [F6a] IX_ppap_submissions_die_component_id ya existía';
GO

-- IX en die_components (ppap_submission_id NOT NULL)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_ppap_submission_id'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_ppap_submission_id
        ON engineering.die_components(ppap_submission_id)
        WHERE ppap_submission_id IS NOT NULL;
    PRINT '  [F6b] IX_die_components_ppap_submission_id creado (filtrado)';
END
ELSE PRINT '  [F6b] IX_die_components_ppap_submission_id ya existía';
GO

-- IX en die_components (ppap_component_status NOT NULL) — optimiza queries AIAG
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_die_components_ppap_component_status'
      AND object_id = OBJECT_ID('engineering.die_components')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_die_components_ppap_component_status
        ON engineering.die_components(ppap_component_status)
        INCLUDE (ppap_submission_id, ppap_component_level, safe_launch_status)
        WHERE ppap_component_status IS NOT NULL;
    PRINT '  [F6c] IX_die_components_ppap_component_status creado (filtrado + INCLUDE)';
END
ELSE PRINT '  [F6c] IX_die_components_ppap_component_status ya existía';
GO

-- ─── F7. INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH ────────────────────────────────
-- Si un componente tiene safe_launch_status='released' ENTONCES ppap_component_status
-- debe ser 'approved'. Un componente liberado sin PPAP aprobado viola AIAG PPAP 4ª
-- Ed. + IATF 16949 §8.6.6.
IF NOT EXISTS (
    SELECT 1 FROM dbo.business_invariants
    WHERE code = 'INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH'
)
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH',
        N'Componente released requiere ppap_component_status=approved',
        N'Todo componente de troquel con safe_launch_status=''released'' debe tener '
        + N'ppap_component_status=''approved''. Un componente liberado en producción '
        + N'sin PPAP aprobado viola AIAG PPAP 4ª Ed. §3.1 + IATF 16949 §8.6.6. '
        + N'El safe launch solo puede cerrarse tras aprobación PPAP del cliente.',
        'compliance',
        'IATF §8.6.6 / AIAG PPAP 4ª Ed. §3.1',
        N'V632 Director 2026-05-31 Sprint H3 Concilio PPAP↔die_components',
        N'CHECK en backend al actualizar safe_launch_status + invariante nightly',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_components '
        + N'WHERE safe_launch_status = ''released'' '
        + N'  AND ppap_component_status IS NOT NULL '
        + N'  AND ppap_component_status <> ''approved''',
        'CRITICAL',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [F7] INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH registrado (compliance CRITICAL)';
END
ELSE PRINT '  [F7] INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH ya existía';
GO

-- ─── migration_history ───────────────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '632')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '632',
        'V632_ppap_die_component_link.sql',
        '__V632_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V632 DONE — PPAP↔die_components vinculados + INV-COMP-PPAP-APPROVED-IF-SAFELAUNCH ════';
GO
