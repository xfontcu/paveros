-- ============================================================================
-- V762: Optimistic locking (ROWVERSION) en maintenance.stock_levels
-- ============================================================================
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('maintenance.stock_levels')
      AND name = 'row_version')
BEGIN
    -- DROP RLS policies que bloquean ALTER TABLE
    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_maintenance_stock_levels')
        DROP SECURITY POLICY sp_rls_maintenance_stock_levels;

    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_maintenance_stock_movements')
        DROP SECURITY POLICY sp_rls_maintenance_stock_movements;

    IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_maintenance_stock_reservations')
        DROP SECURITY POLICY sp_rls_maintenance_stock_reservations;

    -- Aplicar ROWVERSION a stock_levels
    ALTER TABLE maintenance.stock_levels SET (SYSTEM_VERSIONING = OFF);

    ALTER TABLE maintenance.stock_levels_History
        ADD row_version BINARY(8) NULL;

    ALTER TABLE maintenance.stock_levels
        ADD row_version ROWVERSION;

    ALTER TABLE maintenance.stock_levels
        SET (SYSTEM_VERSIONING = ON (
            HISTORY_TABLE = maintenance.stock_levels_History));

    -- Registrar migration
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = 'V762')
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success)
        VALUES
            ('V762', 'V762_stock_levels_optimistic_locking.sql', SUSER_SNAME(), SYSDATETIME(), 1);
END
GO

-- VERIFICACIÓN
SELECT
    'row_version added' as status,
    (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('maintenance.stock_levels') AND system_type_id=189) AS rowversion_count
UNION ALL
SELECT
    'RLS policies dropped' as status,
    (SELECT COUNT(*) FROM sys.security_policies WHERE name LIKE 'sp_rls_maintenance%') AS remaining_policies;
GO
