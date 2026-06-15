-- ============================================================================
-- V665: Create IAM Schema Map for Dynamic Runtime Resolution
-- ============================================================================
-- Crea tabla dome_iam.iam_schema_map para resolver dinámicamente
-- qué schema IAM usar en runtime basado en user_id + company_id + department_id
--
-- Duración estimada: 10 min
-- Downtime: NO
-- Reversible: SÍ (DROP TABLE)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V665: Creating IAM Schema Map'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Crear tabla dome_iam.iam_schema_map
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'iam_schema_map')
BEGIN
    CREATE TABLE dome_iam.iam_schema_map (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
        -- Nivel de la cupúla (holding, company, depto)
        schema_level VARCHAR(50) NOT NULL,

        -- Identificador de la entidad (company_id, depto_id, holding_id)
        entity_id UNIQUEIDENTIFIER NOT NULL,

        -- Código de la entidad (PAVER, RELEM, INGENIERIA, etc.)
        entity_code VARCHAR(100) NOT NULL,

        -- Nombre amigable
        entity_name NVARCHAR(255) NOT NULL,

        -- Nombre exacto del schema en la BD
        target_schema_name VARCHAR(100) NOT NULL UNIQUE,

        -- ¿Está activo este mapeo?
        is_active BIT NOT NULL DEFAULT 1,

        -- Metadata
        created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        created_by UNIQUEIDENTIFIER NULL,
        modified_at DATETIME2 NULL,
        modified_by UNIQUEIDENTIFIER NULL
    )

    PRINT 'Created table dome_iam.iam_schema_map'
END
GO

-- ============================================================================
-- Crear índices para O(1) lookups
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam.iam_schema_map') AND name = 'IX_iam_schema_map_entity_id')
BEGIN
    CREATE NONCLUSTERED INDEX IX_iam_schema_map_entity_id
        ON dome_iam.iam_schema_map(entity_id)
    PRINT 'Created index IX_iam_schema_map_entity_id'
END
GO

IF NOT EXISTS (SELECT * FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam.iam_schema_map') AND name = 'IX_iam_schema_map_schema_level')
BEGIN
    CREATE NONCLUSTERED INDEX IX_iam_schema_map_schema_level
        ON dome_iam.iam_schema_map(schema_level, is_active)
    PRINT 'Created index IX_iam_schema_map_schema_level'
END
GO

IF NOT EXISTS (SELECT * FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam.iam_schema_map') AND name = 'IX_iam_schema_map_entity_code')
BEGIN
    CREATE NONCLUSTERED INDEX IX_iam_schema_map_entity_code
        ON dome_iam.iam_schema_map(entity_code)
    PRINT 'Created index IX_iam_schema_map_entity_code'
END
GO

-- ============================================================================
-- Poblar dome_iam.iam_schema_map con todos los mapeos
-- ============================================================================
PRINT 'Populating iam_schema_map with all schema entries...'
GO

-- Limpieza previa si existen
DELETE FROM dome_iam.iam_schema_map WHERE is_active = 1
GO

-- 1. Entrada para dome_iam_holding (source of truth - Director L7)
INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
VALUES (
    'holding',
    (SELECT TOP 1 id FROM box00_adn.companies WHERE company_code = 'GRUPO_PAVER'),
    'GRUPO_PAVER',
    'Grupo Pàver - Holding Central',
    'dome_iam_holding',
    1
)
PRINT 'Mapped holding: dome_iam_holding'
GO

-- 2. Entradas para companies (Gerentes L4)
-- Empresa 20: Pàver
INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
VALUES (
    'company',
    '1960bf0d-541e-f111-bd92-3ce9f7c1abeb',
    'PAVER',
    'Pàver - Empresa 20',
    'dome_iam_company_20',
    1
)
PRINT 'Mapped company 20 (Pàver): dome_iam_company_20'
GO

-- Empresa 30: Relem
INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
SELECT
    'company',
    id,
    'RELEM',
    'Relem - Empresa 30',
    'dome_iam_company_30',
    1
FROM box00_adn.companies WHERE company_code = 'RELEM'
PRINT 'Mapped company 30 (Relem): dome_iam_company_30'
GO

-- Empresa 40: Fontime
INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
SELECT
    'company',
    id,
    'FONTIME',
    'Fontime - Empresa 40',
    'dome_iam_company_40',
    1
FROM box00_adn.companies WHERE company_code = 'FONTIME'
PRINT 'Mapped company 40 (Fontime): dome_iam_company_40'
GO

-- 3. Entradas para departamentos (Operarios L1-L3)
-- Departamentos de Empresa 20 (Pàver)
DECLARE @paver_company_id UNIQUEIDENTIFIER = '1960bf0d-541e-f111-bd92-3ce9f7c1abeb'

INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
SELECT
    'depto',
    d.id,
    d.department_code,
    d.department_name + ' - Pàver',
    CASE d.department_code
        WHEN 'INGENIERIA' THEN 'dome_iam_depto_INGENIERIA_20'
        WHEN 'PRODUCCION' THEN 'dome_iam_depto_PRODUCCION_20'
        WHEN 'COMERCIAL' THEN 'dome_iam_depto_COMERCIAL_20'
        WHEN 'CALIDAD' THEN 'dome_iam_depto_CALIDAD_20'
        WHEN 'ADMINISTRACION' THEN 'dome_iam_depto_ADMINISTRACION_20'
        ELSE 'dome_iam_depto_UNKNOWN_20'
    END,
    1
FROM dome_iam.departments d
WHERE d.company_id = @paver_company_id AND d.is_active = 1

PRINT 'Mapped 5 deptos from Pàver (company 20)'
GO

-- Departamentos de Empresa 30 (Relem)
DECLARE @relem_company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE company_code = 'RELEM')

INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
SELECT
    'depto',
    d.id,
    d.department_code,
    d.department_name + ' - Relem',
    CASE d.department_code
        WHEN 'INGENIERIA' THEN 'dome_iam_depto_INGENIERIA_30'
        WHEN 'PRODUCCION' THEN 'dome_iam_depto_PRODUCCION_30'
        WHEN 'COMERCIAL' THEN 'dome_iam_depto_COMERCIAL_30'
        WHEN 'CALIDAD' THEN 'dome_iam_depto_CALIDAD_30'
        WHEN 'ADMINISTRACION' THEN 'dome_iam_depto_ADMINISTRACION_30'
        ELSE 'dome_iam_depto_UNKNOWN_30'
    END,
    1
FROM dome_iam.departments d
WHERE d.company_id = @relem_company_id AND d.is_active = 1

PRINT 'Mapped 5 deptos from Relem (company 30)'
GO

-- Departamentos de Empresa 40 (Fontime)
DECLARE @fontime_company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE company_code = 'FONTIME')

INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
SELECT
    'depto',
    d.id,
    d.department_code,
    d.department_name + ' - Fontime',
    CASE d.department_code
        WHEN 'INGENIERIA' THEN 'dome_iam_depto_INGENIERIA_40'
        WHEN 'PRODUCCION' THEN 'dome_iam_depto_PRODUCCION_40'
        WHEN 'COMERCIAL' THEN 'dome_iam_depto_COMERCIAL_40'
        WHEN 'CALIDAD' THEN 'dome_iam_depto_CALIDAD_40'
        WHEN 'ADMINISTRACION' THEN 'dome_iam_depto_ADMINISTRACION_40'
        ELSE 'dome_iam_depto_UNKNOWN_40'
    END,
    1
FROM dome_iam.departments d
WHERE d.company_id = @fontime_company_id AND d.is_active = 1

PRINT 'Mapped 5 deptos from Fontime (company 40)'
GO

-- ============================================================================
-- Crear stored procedure para resolver schema en runtime
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_get_iam_schema_name')
BEGIN
    DROP PROCEDURE dome_iam.sp_get_iam_schema_name
END
GO

CREATE PROCEDURE dome_iam.sp_get_iam_schema_name
    @entity_id UNIQUEIDENTIFIER,
    @schema_level VARCHAR(50),
    @target_schema_name NVARCHAR(100) OUTPUT,
    @entity_code VARCHAR(100) OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    SELECT TOP 1
        @target_schema_name = target_schema_name,
        @entity_code = entity_code
    FROM dome_iam.iam_schema_map
    WHERE entity_id = @entity_id
      AND schema_level = @schema_level
      AND is_active = 1

    IF @@ROWCOUNT = 0
    BEGIN
        RAISERROR('No active schema mapping found for entity %s at level %s', 16, 1, @entity_id, @schema_level)
        RETURN 1
    END

    RETURN 0
END
GO

PRINT 'Created stored procedure dome_iam.sp_get_iam_schema_name'
GO

-- ============================================================================
-- Verificación final
-- ============================================================================
DECLARE @total_mappings INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE is_active = 1)
DECLARE @holding_count INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE schema_level = 'holding' AND is_active = 1)
DECLARE @company_count INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE schema_level = 'company' AND is_active = 1)
DECLARE @depto_count INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE schema_level = 'depto' AND is_active = 1)

PRINT ''
PRINT '=== SCHEMA MAP SUMMARY ==='
PRINT 'Total Mappings: ' + CAST(@total_mappings AS VARCHAR)
PRINT '  - Holding: ' + CAST(@holding_count AS VARCHAR)
PRINT '  - Companies: ' + CAST(@company_count AS VARCHAR)
PRINT '  - Depto: ' + CAST(@depto_count AS VARCHAR)
PRINT ''
PRINT '=========================================='
PRINT 'V665: IAM Schema Map Created Successfully'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO
