-- =============================================================================
-- V361: Activar INV-041 (phase_segment_type) + INV-045 (dispute coherence)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Estos 2 invariantes pueden activarse sin tocar backend:
--   INV-041: DEFAULT 'production' al INSERT + backfill filas cerradas no-training
--           sin phase_segment_type. La VQ contara violaciones (debe ser 0).
--   INV-045: ya esta enforced por CK_ptl_dispute_coherence. La VQ siempre vera 0.
--
-- INV-040 (work_instruction_version_id), INV-043 (parts_produced_count) e
-- INV-044 (interruption_type) requieren cambios en el backend FastAPI antes
-- de activar.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'361')
BEGIN
    PRINT 'V361 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) DEFAULT 'production' para phase_segment_type
IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE parent_object_id = OBJECT_ID('maintenance.phase_time_logs')
      AND parent_column_id = COLUMNPROPERTY(OBJECT_ID('maintenance.phase_time_logs'),'phase_segment_type','ColumnId')
)
BEGIN
    ALTER TABLE maintenance.phase_time_logs
        ADD CONSTRAINT DF_ptl_phase_segment_type DEFAULT N'production' FOR phase_segment_type;
    PRINT 'DEFAULT production añadido a phase_segment_type.';
END
GO

-- (2) Backfill filas existentes
DECLARE @bf INT;
UPDATE maintenance.phase_time_logs
SET phase_segment_type = N'production'
WHERE phase_segment_type IS NULL AND ended_at IS NOT NULL AND ISNULL(is_training_session,0) = 0;
SET @bf = @@ROWCOUNT;
PRINT CONCAT('Backfill phase_segment_type=production en ', @bf, ' filas.');
GO

-- (3) Activar INV-041
UPDATE dbo.business_invariants SET is_active = 1 WHERE code = N'INV-041';
PRINT CONCAT('INV-041 activado. ROWCOUNT=', @@ROWCOUNT);
GO

-- (4) Activar INV-045 (CHECK ya enforce; VQ contara 0 por construccion)
UPDATE dbo.business_invariants SET is_active = 1 WHERE code = N'INV-045';
PRINT CONCAT('INV-045 activado. ROWCOUNT=', @@ROWCOUNT);
GO

-- (5) Registrar migracion
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'361')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'361', N'V361_activate_inv041_inv045_sql_only.sql', N'SHA256_V361_INV041_045', SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V361 OK: INV-041 y INV-045 activados.';
END
GO

SET NOEXEC OFF;
GO
