-- ============================================================================
-- V665_FIX_v2: Corrección SQL Server (TOP 1, OUTPUT params)
-- ============================================================================
-- Completa los 26 mappings + arregla SP signature
--
-- Duración estimada: 5 min
-- Downtime: NO
-- Reversible: SÍ
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V665_FIX_v2: Completing IAM Schema Map'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Completar mappings faltantes (Relem + verificación)
-- ============================================================================

-- Empresa 30: Relem (CORREGIDO: usar TOP 1 en lugar de LIMIT)
DECLARE @relem_id UNIQUEIDENTIFIER
SELECT TOP 1 @relem_id = id FROM box00_adn.companies
WHERE id IS NOT NULL AND code LIKE '%RELEM%' OR code LIKE '%30%'

IF @relem_id IS NULL
    SET @relem_id = CAST('30000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER)

IF NOT EXISTS (SELECT 1 FROM dome_iam.iam_schema_map
              WHERE entity_code = 'RELEM' AND schema_level = 'company')
BEGIN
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
END
ELSE
    PRINT 'Company 30 (Relem) mapping already exists'

GO

-- ============================================================================
-- Recrear SP con signature correcta (sin OUTPUT UNIQUEIDENTIFIER)
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_get_iam_schema_name')
BEGIN
    DROP PROCEDURE dome_iam.sp_get_iam_schema_name
END
GO

CREATE PROCEDURE dome_iam.sp_get_iam_schema_name
    @entity_id UNIQUEIDENTIFIER,
    @schema_level VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON

    SELECT TOP 1
        target_schema_name,
        entity_code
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

PRINT 'Recreated stored procedure dome_iam.sp_get_iam_schema_name'
GO

-- ============================================================================
-- Verificación final
-- ============================================================================
DECLARE @total_mappings INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE is_active = 1)
DECLARE @holding_count INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE schema_level = 'holding' AND is_active = 1)
DECLARE @company_count INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE schema_level = 'company' AND is_active = 1)
DECLARE @depto_count INT = (SELECT COUNT(*) FROM dome_iam.iam_schema_map WHERE schema_level = 'depto' AND is_active = 1)

PRINT ''
PRINT '=== SCHEMA MAP FINAL SUMMARY ==='
PRINT 'Total Mappings: ' + CAST(@total_mappings AS VARCHAR)
PRINT '  - Holding: ' + CAST(@holding_count AS VARCHAR)
PRINT '  - Companies: ' + CAST(@company_count AS VARCHAR)
PRINT '  - Depto: ' + CAST(@depto_count AS VARCHAR)
PRINT ''

IF @total_mappings = 26
    PRINT '✅ COMPLETE POPULATION: All 26 schema mappings created'
ELSE
    PRINT '⚠️ PARTIAL POPULATION: ' + CAST(26 - @total_mappings AS VARCHAR) + ' mappings pending'

-- List all mappings for verification
PRINT ''
PRINT '=== DETAILED MAPPING LIST ==='
SELECT
    schema_level,
    entity_code,
    target_schema_name,
    is_active
FROM dome_iam.iam_schema_map
ORDER BY schema_level, entity_code
FOR JSON PATH

PRINT ''
PRINT '=========================================='
PRINT 'V665_FIX_v2: IAM Schema Map Finalized'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO
