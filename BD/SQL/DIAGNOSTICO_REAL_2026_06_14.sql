-- ============================================================================
-- DIAGNÓSTICO REAL — Verificación de estado tras FASE A + CAPA 1 (FALLIDAS)
-- Objetivo: establecer LA VERDAD del estado de la BD (protocolo triple)
-- 2026-06-14
-- ============================================================================
USE PaverBD_STAGING
GO

PRINT '====== 1. VERSIÓN SQL SERVER ======'
SELECT
  SERVERPROPERTY('ProductVersion')  AS product_version,
  SERVERPROPERTY('ProductLevel')    AS product_level,
  SERVERPROPERTY('Edition')         AS edition,
  @@VERSION                         AS full_version
GO

PRINT '====== 2. ¿QUÉ SCHEMAS EXISTEN DE VERDAD? ======'
SELECT name AS schema_name
FROM sys.schemas
WHERE name IN ('engineering','comercial','calidad','proveedores',
               'dome_iam','hr','box00_adn','production','maintenance','stock')
ORDER BY name
GO

PRINT '====== 3. ¿SE AÑADIERON LAS COLUMNAS GUID? (NULL = NO EXISTE) ======'
SELECT 'engineering.dies / die_id_guid'        AS columna, COL_LENGTH('engineering.dies','die_id_guid')          AS existe
UNION ALL SELECT 'dome_iam.users / user_id_guid',          COL_LENGTH('dome_iam.users','user_id_guid')
UNION ALL SELECT 'dome_iam.roles / role_id_guid',          COL_LENGTH('dome_iam.roles','role_id_guid')
UNION ALL SELECT 'dome_iam.permissions / permission_id_guid', COL_LENGTH('dome_iam.permissions','permission_id_guid')
UNION ALL SELECT 'box00_adn.companies / company_id_guid',  COL_LENGTH('box00_adn.companies','company_id_guid')
GO

PRINT '====== 4. ¿EXISTE LA TABLA DE TRACKING uuid_migration_log? (NULL = NO) ======'
SELECT OBJECT_ID('dbo.uuid_migration_log') AS uuid_migration_log_obj_id
GO

PRINT '====== 5. ¿SE CREARON LAS TABLAS v2 DE FASE A? (NULL = NO) ======'
SELECT 'engineering.engineering_v2' AS tabla, OBJECT_ID('engineering.engineering_v2') AS obj_id
UNION ALL SELECT 'comercial.comercial_v2',   OBJECT_ID('comercial.comercial_v2')
UNION ALL SELECT 'calidad.calidad_v2',       OBJECT_ID('calidad.calidad_v2')
UNION ALL SELECT 'proveedores.proveedores_v2', OBJECT_ID('proveedores.proveedores_v2')
UNION ALL SELECT 'dome_iam.dome_iam_v2',     OBJECT_ID('dome_iam.dome_iam_v2')
UNION ALL SELECT 'hr.hr_v2',                 OBJECT_ID('hr.hr_v2')
GO

PRINT '====== 6. TABLAS BASE CLAVE: ¿EXISTEN Y CUÁNTAS FILAS? ======'
SELECT 'engineering.dies'      AS tabla, OBJECT_ID('engineering.dies')      AS obj_id
UNION ALL SELECT 'dome_iam.users',       OBJECT_ID('dome_iam.users')
UNION ALL SELECT 'dome_iam.roles',       OBJECT_ID('dome_iam.roles')
UNION ALL SELECT 'dome_iam.permissions', OBJECT_ID('dome_iam.permissions')
UNION ALL SELECT 'box00_adn.companies',  OBJECT_ID('box00_adn.companies')
UNION ALL SELECT 'hr.employees',         OBJECT_ID('hr.employees')
UNION ALL SELECT 'comercial.orders',     OBJECT_ID('comercial.orders')
UNION ALL SELECT 'calidad.inspections',  OBJECT_ID('calidad.inspections')
UNION ALL SELECT 'proveedores.suppliers',OBJECT_ID('proveedores.suppliers')
GO

PRINT '====== 7. RLS: ¿CUÁNTAS SECURITY POLICIES DE VERDAD? ======'
SELECT COUNT(*) AS security_policies_count FROM sys.security_policies
GO

PRINT '====== DIAGNÓSTICO COMPLETO ======'
GO
