-- =============================================================================
-- Flyway callback: afterMigrate
-- (copia en la subcarpeta de migrations para captura por `flyway migrate`
--  cuando se invoca con flyway.locations apuntando aqui)
-- =============================================================================
-- Vease database/afterMigrate__assert_documentation_100pct.sql para detalles.
-- =============================================================================

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Flyway afterMigrate callback: documentation 100% gate ===';
GO

IF OBJECT_ID('dbo.sp_assert_documentation_100', 'P') IS NULL
BEGIN
    PRINT 'WARN: dbo.sp_assert_documentation_100 no instalada. Aplicar V278+.';
    PRINT '      Saltando gate (primera ejecucion / BD virgen).';
END
ELSE
BEGIN
    EXEC dbo.sp_assert_documentation_100 @raise_on_fail = 1, @verbose = 1;
END
GO
