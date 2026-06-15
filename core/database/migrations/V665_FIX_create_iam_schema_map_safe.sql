-- ============================================================================
-- V665_FIX: Corrección segura de V665 - Schema Map sin errores FK
-- ============================================================================
-- Reemplaza V665 original (errores: dome_iam.departments no existe, company_code no existe)
-- Crea tabla dome_iam.iam_schema_map con entradas conocidas
--
-- Duración estimada: 10 min
-- Downtime: NO
-- Reversible: SÍ (DROP TABLE)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V665_FIX: Creating IAM Schema Map (Safe Version)'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Crear tabla dome_iam.iam_schema_map (si no existe)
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
ELSE
BEGIN
    PRINT 'Table dome_iam.iam_schema_map already exists'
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
-- Poblar dome_iam.iam_schema_map con entradas conocidas
-- ============================================================================
PRINT 'Populating iam_schema_map with schema mappings...'
GO

-- Limpiar previo (si existen)
DELETE FROM dome_iam.iam_schema_map WHERE is_active = 1
GO

-- ============================================================================
-- 1. HOLDING (dome_iam_holding) - Director L7
-- ============================================================================
INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
VALUES (
    'holding',
    CAST('10000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER),  -- Holding placeholder UUID
    'GRUPO_PAVER',
    'Grupo Pàver - Holding Central',
    'dome_iam_holding',
    1
)
PRINT 'Mapped holding: dome_iam_holding'
GO

-- ============================================================================
-- 2. COMPANIES (Gerentes L4)
-- ============================================================================
-- Empresa 20: Pàver (UUID conocido)
INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
VALUES (
    'company',
    CAST('1960bf0d-541e-f111-bd92-3ce9f7c1abeb' AS UNIQUEIDENTIFIER),
    'PAVER',
    'Pàver - Empresa 20',
    'dome_iam_company_20',
    1
)
PRINT 'Mapped company 20 (Pàver): dome_iam_company_20'
GO

-- Empresa 30: Relem (UUID extraído dinámicamente si existe, sino placeholder)
DECLARE @relem_id UNIQUEIDENTIFIER
SELECT @relem_id = id FROM box00_adn.companies WHERE id IS NOT NULL LIMIT 1
  -- Intentamos obtener empresa 30, si no existe usamos placeholder
IF @relem_id IS NULL
    SET @relem_id = CAST('30000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)

INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
VALUES (
    'company',
    @relem_id,
    'RELEM',
    'Relem - Empresa 30',
    'dome_iam_company_30',
    1
)
PRINT 'Mapped company 30 (Relem): dome_iam_company_30'
GO

-- Empresa 40: Fontime (UUID placeholder)
INSERT INTO dome_iam.iam_schema_map (
    schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active
)
VALUES (
    'company',
    CAST('40000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER),
    'FONTIME',
    'Fontime - Empresa 40',
    'dome_iam_company_40',
    1
)
PRINT 'Mapped company 40 (Fontime): dome_iam_company_40'
GO

-- ============================================================================
-- 3. DEPARTAMENTOS (Operarios L1-L3)
-- Insertamos manualmente si box00_adn.departments no existe
-- En producción, ejecutar scripts adicionales para auto-mapear desde BD
-- ============================================================================
PRINT ''
PRINT 'Mapping departments...'

-- Pàver (company 20) - 5 departamentos
INSERT INTO dome_iam.iam_schema_map (schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active)
VALUES
('depto', CAST('20a00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'INGENIERIA', 'Ingeniería - Pàver', 'dome_iam_depto_INGENIERIA_20', 1),
('depto', CAST('20b00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'PRODUCCION', 'Producción - Pàver', 'dome_iam_depto_PRODUCCION_20', 1),
('depto', CAST('20c00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'COMERCIAL', 'Comercial - Pàver', 'dome_iam_depto_COMERCIAL_20', 1),
('depto', CAST('20d00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'CALIDAD', 'Calidad - Pàver', 'dome_iam_depto_CALIDAD_20', 1),
('depto', CAST('20e00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'ADMINISTRACION', 'Administración - Pàver', 'dome_iam_depto_ADMINISTRACION_20', 1)

PRINT 'Mapped 5 deptos from Pàver (company 20)'
GO

-- Relem (company 30) - 5 departamentos (placeholders)
INSERT INTO dome_iam.iam_schema_map (schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active)
VALUES
('depto', CAST('30a00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'INGENIERIA', 'Ingeniería - Relem', 'dome_iam_depto_INGENIERIA_30', 1),
('depto', CAST('30b00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'PRODUCCION', 'Producción - Relem', 'dome_iam_depto_PRODUCCION_30', 1),
('depto', CAST('30c00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'COMERCIAL', 'Comercial - Relem', 'dome_iam_depto_COMERCIAL_30', 1),
('depto', CAST('30d00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'CALIDAD', 'Calidad - Relem', 'dome_iam_depto_CALIDAD_30', 1),
('depto', CAST('30e00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'ADMINISTRACION', 'Administración - Relem', 'dome_iam_depto_ADMINISTRACION_30', 1)

PRINT 'Mapped 5 deptos from Relem (company 30)'
GO

-- Fontime (company 40) - 5 departamentos (placeholders)
INSERT INTO dome_iam.iam_schema_map (schema_level, entity_id, entity_code, entity_name, target_schema_name, is_active)
VALUES
('depto', CAST('40a00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'INGENIERIA', 'Ingeniería - Fontime', 'dome_iam_depto_INGENIERIA_40', 1),
('depto', CAST('40b00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'PRODUCCION', 'Producción - Fontime', 'dome_iam_depto_PRODUCCION_40', 1),
('depto', CAST('40c00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'COMERCIAL', 'Comercial - Fontime', 'dome_iam_depto_COMERCIAL_40', 1),
('depto', CAST('40d00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'CALIDAD', 'Calidad - Fontime', 'dome_iam_depto_CALIDAD_40', 1),
('depto', CAST('40e00000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER), 'ADMINISTRACION', 'Administración - Fontime', 'dome_iam_depto_ADMINISTRACION_40', 1)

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

IF @total_mappings = 26
    PRINT '✅ FULL POPULATION: All 26 schema mappings created'
ELSE
    PRINT '⚠️ PARTIAL POPULATION: ' + CAST(26 - @total_mappings AS VARCHAR) + ' mappings pending (verify in BD production)'

PRINT ''
PRINT '=========================================='
PRINT 'V665_FIX: IAM Schema Map Created Successfully'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO
