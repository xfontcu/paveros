-- =============================================================================
-- V360: Backfill estimated_source='manual' + DEFAULT + activar INV-042 (GAP-H3)
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
-- Para activar INV-042 (estimated_source en of_component_phases) necesitamos:
--   1. Backfill de filas existentes con estimated_minutes NOT NULL y estimated_source NULL.
--      Asumimos 'manual' (legacy: no sabemos el origen, lo etiquetamos honestamente).
--   2. DEFAULT 'manual' para que las inserciones futuras (que no pasen explicitamente
--      el source) queden marcadas correctamente.
--   3. UPDATE business_invariants SET is_active=1 WHERE code='INV-042'.
-- Despues sp_check_all_invariants pasara de 42 a 43.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'360')
BEGIN
    PRINT 'V360 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) Backfill estimated_source='manual' donde IS NULL Y hay estimated_minutes
DECLARE @backfilled INT;
UPDATE maintenance.of_component_phases
SET estimated_source = N'manual'
WHERE estimated_source IS NULL AND estimated_minutes IS NOT NULL;
SET @backfilled = @@ROWCOUNT;
PRINT CONCAT('Backfill: ', @backfilled, ' filas with estimated_source NULL → manual.');
GO

-- (2) DEFAULT constraint 'manual'
IF NOT EXISTS (
    SELECT 1 FROM sys.default_constraints
    WHERE parent_object_id = OBJECT_ID('maintenance.of_component_phases')
      AND parent_column_id = COLUMNPROPERTY(OBJECT_ID('maintenance.of_component_phases'),'estimated_source','ColumnId')
)
BEGIN
    ALTER TABLE maintenance.of_component_phases
        ADD CONSTRAINT DF_ofcp_estimated_source DEFAULT N'manual' FOR estimated_source;
    PRINT 'DEFAULT manual creado para estimated_source.';
END
GO

-- (3) Activar INV-042
UPDATE dbo.business_invariants
SET is_active = 1
WHERE code = N'INV-042';
PRINT CONCAT('INV-042 activado. ROWCOUNT=', @@ROWCOUNT);
GO

-- (4) Registrar migracion
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'360')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'360', N'V360_backfill_estimated_source_activate_inv042.sql', N'SHA256_V360_BACKFILL_INV042', SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V360 OK: estimated_source backfill + DEFAULT + INV-042 activado.';
END
GO

SET NOEXEC OFF;
GO
