-- ═══════════════════════════════════════════════════════════════════════════════
-- V243: RLS SESSION CONTEXT MAPPINGS (CORRECTED)
-- Fecha: 2026-04-22
-- Propósito: Mapear usuarios a company_id en BD para RLS filtering
-- CORRECCIONES: Usa tablas/columnas reales (id en lugar de staff_id, etc)
-- ═══════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;

PRINT '';
PRINT '╔═══════════════════════════════════════════════════════════════════════════════╗';
PRINT '║            V243: RLS SESSION CONTEXT MAPPINGS (CORRECTED)                     ║';
PRINT '╚═══════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- Verificar que tabla de sesiones existe
-- ═════════════════════════════════════════════════════════════════════════════════

IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'rls_session_context' AND schema_id = SCHEMA_ID('dbo'))
BEGIN
    PRINT 'Creando tabla dbo.rls_session_context...';
    CREATE TABLE dbo.rls_session_context (
        session_id INT IDENTITY(1,1) PRIMARY KEY,
        user_id UNIQUEIDENTIFIER,
        company_id UNIQUEIDENTIFIER,
        department_id UNIQUEIDENTIFIER,
        access_level VARCHAR(50),
        set_date DATETIME DEFAULT GETUTCDATE(),
        expired_date DATETIME
    );

    CREATE INDEX idx_rls_user ON dbo.rls_session_context(user_id);
    CREATE INDEX idx_rls_company ON dbo.rls_session_context(company_id);

    PRINT '✅ Tabla dbo.rls_session_context creada';
END
ELSE
BEGIN
    PRINT '✅ Tabla dbo.rls_session_context ya existe';
END

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'POBLANDO SESSION CONTEXT CON USUARIOS DE STAFF';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Mapeo 1: Staff activo a session context
DECLARE @staff_mapped INT = 0;

INSERT INTO dbo.rls_session_context (user_id, company_id, department_id, access_level, set_date, expired_date)
SELECT DISTINCT
    s.id AS user_id,
    s.department_id AS company_id,  -- Usar department_id como company proxy
    s.department_id,
    'USER' AS access_level,
    GETUTCDATE(),
    DATEADD(DAY, 30, GETUTCDATE())
FROM box00_adn.staff s
WHERE s.is_active = 1
  AND NOT EXISTS (
    SELECT 1 FROM dbo.rls_session_context rsc
    WHERE rsc.user_id = s.id
  );

SELECT @staff_mapped = @@ROWCOUNT;
PRINT '✅ Mappings creados: ' + CAST(@staff_mapped AS VARCHAR) + ' usuarios de staff';

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'VALIDACIÓN DE INTEGRIDAD';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @session_count INT;
DECLARE @null_company_count INT;

SELECT @session_count = COUNT(*) FROM dbo.rls_session_context;
SELECT @null_company_count = COUNT(*) FROM dbo.rls_session_context WHERE company_id IS NULL;

PRINT 'Total sesiones: ' + CAST(@session_count AS VARCHAR);
PRINT 'Sesiones sin company_id: ' + CAST(@null_company_count AS VARCHAR);

IF @null_company_count = 0
BEGIN
    PRINT '✅ Todos los mappings tienen company_id válido';
END

PRINT '';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'RESUMEN SESSION CONTEXT';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

SELECT TOP 5
    user_id,
    company_id,
    access_level,
    set_date
FROM dbo.rls_session_context
ORDER BY session_id DESC;

PRINT '';
PRINT '✅ V243: RLS SESSION CONTEXT MAPPINGS COMPLETADO';
PRINT '';

GO
