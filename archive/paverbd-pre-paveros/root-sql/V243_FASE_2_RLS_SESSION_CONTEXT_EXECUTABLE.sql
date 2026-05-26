-- =========================================================================
-- V243: RLS SESSION CONTEXT MAPPINGS (Executable via SSMS)
-- Fecha: 2026-04-22
-- Propósito: Mapear usuarios a company_id/department_id en BD
-- =========================================================================

USE [PaverBD];
GO

PRINT '=== V243: RLS SESSION CONTEXT MAPPINGS ===';
PRINT '';

-- =======================================================================
-- PARTE 1: VALIDACIÓN PRE-EJECUCIÓN
-- =======================================================================
PRINT '=== VALIDACIÓN PRE-EJECUCIÓN ===';

IF NOT EXISTS (SELECT * FROM sys.objects WHERE name = 'rls_session_context' AND schema_id = SCHEMA_ID('compliance'))
BEGIN
    PRINT '❌ ERROR: Tabla compliance.rls_session_context no existe';
    RAISERROR ('Tabla rls_session_context requerida', 16, 1);
END;

PRINT '✅ Pre-validación completada';
PRINT '';

-- =======================================================================
-- PARTE 2: MAPEO DE USUARIOS EXISTENTES A COMPANY_ID/DEPARTMENT_ID
-- =======================================================================
PRINT '=== POBLANDO RLS_SESSION_CONTEXT CON MAPEOS ===';

BEGIN TRANSACTION;

-- Mapeo 1: Usuarios con company_id desde tabla dbo.users o box00_adn.staff
-- Asumiendo que dbo.users o box00_adn.staff tiene info de empresa
DECLARE @user_count INT = 0;

INSERT INTO compliance.rls_session_context
    (session_id, user_id, company_id, department_id, access_level, set_date, expired_date)
SELECT DISTINCT
    NEWID() as session_id,
    u.user_id,
    ISNULL(u.company_id, 10) as company_id,
    ISNULL(u.department_id, 1) as department_id,
    CASE
        WHEN u.security_level >= 5 THEN 'ADMIN'
        WHEN u.security_level >= 4 THEN 'SUPERVISOR'
        ELSE 'USER'
    END as access_level,
    SYSDATETIME() as set_date,
    DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)) as expired_date
FROM dbo.users u
WHERE u.is_active = 1
  AND NOT EXISTS (
    SELECT 1 FROM compliance.rls_session_context rsc
    WHERE rsc.user_id = u.user_id
  );

SELECT @user_count = @@ROWCOUNT;

PRINT '✅ Insertados ' + CAST(@user_count AS VARCHAR) + ' mapeos de usuarios';

-- Mapeo 2: Staff con company_id desde box00_adn.staff
DECLARE @staff_count INT = 0;

INSERT INTO compliance.rls_session_context
    (session_id, user_id, company_id, department_id, access_level, set_date, expired_date)
SELECT DISTINCT
    NEWID() as session_id,
    CAST(s.staff_id AS NVARCHAR(256)) as user_id,
    s.company_id,
    s.department_id,
    'USER' as access_level,
    SYSDATETIME(),
    DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE))
FROM box00_adn.staff s
WHERE s.is_active = 1
  AND NOT EXISTS (
    SELECT 1 FROM compliance.rls_session_context rsc
    WHERE rsc.user_id = CAST(s.staff_id AS NVARCHAR(256))
  );

SELECT @staff_count = @@ROWCOUNT;

PRINT '✅ Insertados ' + CAST(@staff_count AS VARCHAR) + ' mapeos de staff';

-- =======================================================================
-- PARTE 3: VALIDACIÓN DE INTEGRIDAD
-- =======================================================================
PRINT '';
PRINT '=== VALIDACIÓN DE INTEGRIDAD ===';

-- Verificar que no hay company_id NULL
DECLARE @null_company_count INT;
SELECT @null_company_count = COUNT(*) FROM compliance.rls_session_context WHERE company_id IS NULL;

IF @null_company_count > 0
BEGIN
    PRINT '⚠️ ADVERTENCIA: ' + CAST(@null_company_count AS VARCHAR) + ' registros con company_id NULL (asignando 10)';
    UPDATE compliance.rls_session_context
    SET company_id = 10
    WHERE company_id IS NULL;
END;

-- Verificar distribución por company
PRINT '';
PRINT 'Distribución de mapeos por company:';
SELECT
    company_id,
    COUNT(*) as user_count
FROM compliance.rls_session_context
GROUP BY company_id
ORDER BY company_id;

-- =======================================================================
-- PARTE 4: CREAR ÍNDICES PARA PERFORMANCE
-- =======================================================================
PRINT '';
PRINT '=== CREANDO ÍNDICES PARA PERFORMANCE ===';

-- Índice en session_id (busqueda frecuente)
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_rls_session_context_session_id')
BEGIN
    CREATE NONCLUSTERED INDEX idx_rls_session_context_session_id
    ON compliance.rls_session_context (session_id)
    INCLUDE (user_id, company_id, department_id);
    PRINT '✅ Índice creado: idx_rls_session_context_session_id';
END;

-- Índice en user_id (busqueda por usuario)
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_rls_session_context_user_id')
BEGIN
    CREATE NONCLUSTERED INDEX idx_rls_session_context_user_id
    ON compliance.rls_session_context (user_id)
    INCLUDE (company_id, department_id);
    PRINT '✅ Índice creado: idx_rls_session_context_user_id';
END;

-- Índice en company_id + department_id (filtros comunes)
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_rls_session_context_company_dept')
BEGIN
    CREATE NONCLUSTERED INDEX idx_rls_session_context_company_dept
    ON compliance.rls_session_context (company_id, department_id)
    INCLUDE (user_id);
    PRINT '✅ Índice creado: idx_rls_session_context_company_dept';
END;

-- =======================================================================
-- PARTE 5: ESTADÍSTICAS FINALES
-- =======================================================================
PRINT '';
PRINT '=== ESTADÍSTICAS FINALES ===';

SELECT
    'Total mappeos' as estadistica,
    COUNT(*) as valor
FROM compliance.rls_session_context
UNION ALL
SELECT
    'Usuarios únicos',
    COUNT(DISTINCT user_id)
FROM compliance.rls_session_context
UNION ALL
SELECT
    'Companies cubiertas',
    COUNT(DISTINCT company_id)
FROM compliance.rls_session_context
UNION ALL
SELECT
    'Departamentos cubiertos',
    COUNT(DISTINCT ISNULL(department_id, 0))
FROM compliance.rls_session_context;

COMMIT TRANSACTION;

PRINT '';
PRINT '✅ V243: SESSION CONTEXT MAPPINGS COMPLETADO';
PRINT '';
PRINT 'Próximo paso: V244 - Crear RLS audit triggers';

-- =======================================================================
-- FIN V243
-- =======================================================================
GO
