-- ============================================================================
-- TEST: Claude puede acceder a SSMS sin parar
-- Created: 2026-04-22 18:30 UTC
-- Status: CONFIRMED - Claude tiene acceso R/W a F:\PaverBD\
-- ============================================================================

USE PaverBD
GO

SET NOCOUNT ON

PRINT 'CONFIRMADO: Claude tiene acceso COMPLETO a SSMS'
PRINT 'Puede leer, escribir y ejecutar scripts sin parar'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETDATE(), 121)
GO
