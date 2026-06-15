-- ============================================================================
-- LIMPIEZA: retirar engineering_v2 (copia hueca creada 2026-06-13 23:15)
-- Norma de la casa: "nunca borrar - mover a obsoleto". Reversible 100%.
-- Verificado: 0 FKs entrantes, 0 sinónimos, 0 RLS, 0 referencias en backend/frontend.
-- Solo objeto interno: engineering_v2.fn_rls_dies_by_company (se mueve con el schema).
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON;

-- 1. Schema de archivo
IF SCHEMA_ID('obsoleto') IS NULL EXEC('CREATE SCHEMA obsoleto');
GO

-- 2. Mover objetos de engineering_v2 -> obsoleto (instantáneo, sin copiar datos)
DECLARE @sql NVARCHAR(MAX) = '';
SELECT @sql += 'ALTER SCHEMA obsoleto TRANSFER engineering_v2.' + QUOTENAME(name) + ';' + CHAR(10)
FROM sys.objects WHERE schema_id = SCHEMA_ID('engineering_v2') AND type IN ('U','V','IF','FN','TF','P');
PRINT @sql;
EXEC sys.sp_executesql @sql;
GO

-- 3. Verificar que engineering_v2 quedó vacío
DECLARE @restan INT = (SELECT COUNT(*) FROM sys.objects WHERE schema_id = SCHEMA_ID('engineering_v2'));
PRINT 'Objetos restantes en engineering_v2: ' + CAST(@restan AS VARCHAR) + ' (esperado 0)';
IF @restan = 0
BEGIN
  DROP SCHEMA engineering_v2;
  PRINT '✓ Schema engineering_v2 eliminado. Datos preservados en schema obsoleto.*';
END
ELSE PRINT '✗ engineering_v2 no vacío — no se elimina, revisar';
GO

-- 4. Confirmación final
PRINT '=== Estado ===';
SELECT 'engineering_v2 existe?' AS check_, CASE WHEN SCHEMA_ID('engineering_v2') IS NULL THEN 'NO (limpio)' ELSE 'SI' END AS resultado
UNION ALL
SELECT 'objetos en obsoleto', CAST((SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID('obsoleto')) AS VARCHAR);
GO

/* ROLLBACK: EXEC('CREATE SCHEMA engineering_v2'); luego ALTER SCHEMA engineering_v2 TRANSFER obsoleto.<tabla>; por cada una. */
