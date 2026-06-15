-- ============================================================================
-- V664_FIX: Corrección segura de V664 - Migración datos IAM sin errores
-- ============================================================================
-- Reemplaza V664 original (errores de columna company_code)
-- Migra datos dome_iam.* → nuevos esquemas sin FK complejas
--
-- Duración estimada: 2h
-- Downtime: SÍ - 30 min
-- Reversible: SÍ (requiere backup pre-V664)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V664_FIX: Safe IAM Data Migration'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- PASO 1: Migrar roles a dome_iam_holding (fuente de verdad)
-- ============================================================================
PRINT '[PASO 1] Migrando roles a dome_iam_holding...'

INSERT INTO dome_iam_holding.roles (
    id, role_code, role_name, security_level, description, is_active,
    created_at, created_by, modified_at, modified_by, requires_token_level,
    SysStartTime, SysEndTime
)
SELECT
    id, role_code, role_name, security_level, description, is_active,
    created_at, created_by, modified_at, modified_by, requires_token_level,
    ISNULL(SysStartTime, GETUTCDATE()), ISNULL(SysEndTime, '9999-12-31 23:59:59.9999999')
FROM dome_iam.roles
WHERE is_active = 1

PRINT 'Migrados ' + CAST(@@ROWCOUNT AS VARCHAR) + ' roles a dome_iam_holding'
GO

-- ============================================================================
-- PASO 2: Migrar permissions a dome_iam_holding
-- ============================================================================
PRINT '[PASO 2] Migrando permissions a dome_iam_holding...'

INSERT INTO dome_iam_holding.permissions (
    id, permission_code, description, resource_type, action_type,
    is_active, company_id, resource_type_id,
    created_at, created_by, modified_at, modified_by
)
SELECT
    id, permission_code, description, resource_type, action_type,
    is_active, company_id, resource_type_id,
    created_at, created_by, modified_at, modified_by
FROM dome_iam.permissions
WHERE is_active = 1

PRINT 'Migrados ' + CAST(@@ROWCOUNT AS VARCHAR) + ' permissions a dome_iam_holding'
GO

-- ============================================================================
-- PASO 3: Migrar role_permissions a dome_iam_holding
-- ============================================================================
PRINT '[PASO 3] Migrando role_permissions a dome_iam_holding...'

INSERT INTO dome_iam_holding.role_permissions (
    id, role_id, permission_id, assigned_at, assigned_by
)
SELECT
    id, role_id, permission_id, assigned_at, assigned_by
FROM dome_iam.role_permissions
WHERE role_id IN (SELECT id FROM dome_iam_holding.roles)
  AND permission_id IN (SELECT id FROM dome_iam_holding.permissions)

PRINT 'Migrados ' + CAST(@@ROWCOUNT AS VARCHAR) + ' role_permissions a dome_iam_holding'
GO

-- ============================================================================
-- PASO 4: Replicar roles y permissions a company schemas
-- duración: 10 min
-- ============================================================================
PRINT '[PASO 4] Replicando roles/permissions a company schemas...'

DECLARE @CompanySchemas TABLE (schema_name NVARCHAR(100))
INSERT INTO @CompanySchemas VALUES
    ('dome_iam_company_20'),
    ('dome_iam_company_30'),
    ('dome_iam_company_40')

DECLARE @schema_name NVARCHAR(100)
DECLARE @sql NVARCHAR(MAX)

DECLARE company_schema_cursor CURSOR FOR SELECT schema_name FROM @CompanySchemas

OPEN company_schema_cursor
FETCH NEXT FROM company_schema_cursor INTO @schema_name

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Replicar roles
    SET @sql = N'
    INSERT INTO ' + @schema_name + N'.roles (
        id, role_code, role_name, security_level, description, is_active,
        created_at, created_by, modified_at, modified_by, requires_token_level,
        SysStartTime, SysEndTime
    )
    SELECT
        id, role_code, role_name, security_level, description, is_active,
        created_at, created_by, modified_at, modified_by, requires_token_level,
        SysStartTime, SysEndTime
    FROM dome_iam_holding.roles
    WHERE is_active = 1
    '
    EXEC sp_executesql @sql
    PRINT 'Replicados roles a ' + @schema_name

    -- Replicar permissions
    SET @sql = N'
    INSERT INTO ' + @schema_name + N'.permissions (
        id, permission_code, description, resource_type, action_type,
        is_active, company_id, resource_type_id,
        created_at, created_by, modified_at, modified_by
    )
    SELECT
        id, permission_code, description, resource_type, action_type,
        is_active, company_id, resource_type_id,
        created_at, created_by, modified_at, modified_by
    FROM dome_iam_holding.permissions
    WHERE is_active = 1
    '
    EXEC sp_executesql @sql
    PRINT 'Replicados permissions a ' + @schema_name

    -- Replicar role_permissions
    SET @sql = N'
    INSERT INTO ' + @schema_name + N'.role_permissions (
        id, role_id, permission_id, assigned_at, assigned_by
    )
    SELECT
        id, role_id, permission_id, assigned_at, assigned_by
    FROM dome_iam_holding.role_permissions
    '
    EXEC sp_executesql @sql
    PRINT 'Replicados role_permissions a ' + @schema_name

    FETCH NEXT FROM company_schema_cursor INTO @schema_name
END

CLOSE company_schema_cursor
DEALLOCATE company_schema_cursor

GO

-- ============================================================================
-- PASO 5: Replicar roles y permissions a depto schemas
-- Duración: 15 min
-- ============================================================================
PRINT '[PASO 5] Replicando roles/permissions a depto schemas...'

DECLARE @DeptoSchemas TABLE (schema_name NVARCHAR(100))
INSERT INTO @DeptoSchemas VALUES
    ('dome_iam_depto_INGENIERIA_20'),
    ('dome_iam_depto_PRODUCCION_20'),
    ('dome_iam_depto_COMERCIAL_20'),
    ('dome_iam_depto_CALIDAD_20'),
    ('dome_iam_depto_ADMINISTRACION_20'),
    ('dome_iam_depto_INGENIERIA_30'),
    ('dome_iam_depto_PRODUCCION_30'),
    ('dome_iam_depto_COMERCIAL_30'),
    ('dome_iam_depto_CALIDAD_30'),
    ('dome_iam_depto_ADMINISTRACION_30'),
    ('dome_iam_depto_INGENIERIA_40'),
    ('dome_iam_depto_PRODUCCION_40'),
    ('dome_iam_depto_COMERCIAL_40'),
    ('dome_iam_depto_CALIDAD_40'),
    ('dome_iam_depto_ADMINISTRACION_40')

DECLARE @depto_schema_name NVARCHAR(100)
DECLARE @depto_sql NVARCHAR(MAX)

DECLARE depto_schema_cursor CURSOR FOR SELECT schema_name FROM @DeptoSchemas

OPEN depto_schema_cursor
FETCH NEXT FROM depto_schema_cursor INTO @depto_schema_name

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Replicar roles
    SET @depto_sql = N'
    INSERT INTO ' + @depto_schema_name + N'.roles (
        id, role_code, role_name, security_level, description, is_active,
        created_at, created_by, modified_at, modified_by, requires_token_level,
        SysStartTime, SysEndTime
    )
    SELECT
        id, role_code, role_name, security_level, description, is_active,
        created_at, created_by, modified_at, modified_by, requires_token_level,
        SysStartTime, SysEndTime
    FROM dome_iam_holding.roles
    WHERE is_active = 1
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Replicados roles a ' + @depto_schema_name

    -- Replicar permissions
    SET @depto_sql = N'
    INSERT INTO ' + @depto_schema_name + N'.permissions (
        id, permission_code, description, resource_type, action_type,
        is_active, company_id, resource_type_id,
        created_at, created_by, modified_at, modified_by
    )
    SELECT
        id, permission_code, description, resource_type, action_type,
        is_active, company_id, resource_type_id,
        created_at, created_by, modified_at, modified_by
    FROM dome_iam_holding.permissions
    WHERE is_active = 1
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Replicados permissions a ' + @depto_schema_name

    -- Replicar role_permissions
    SET @depto_sql = N'
    INSERT INTO ' + @depto_schema_name + N'.role_permissions (
        id, role_id, permission_id, assigned_at, assigned_by
    )
    SELECT
        id, role_id, permission_id, assigned_at, assigned_by
    FROM dome_iam_holding.role_permissions
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Replicados role_permissions a ' + @depto_schema_name

    FETCH NEXT FROM depto_schema_cursor INTO @depto_schema_name
END

CLOSE depto_schema_cursor
DEALLOCATE depto_schema_cursor

GO

-- ============================================================================
-- PASO 6: Migrar login_attempts a dome_iam_holding (auditoría centralizada)
-- ============================================================================
PRINT '[PASO 6] Migrando login_attempts a dome_iam_holding...'

INSERT INTO dome_iam_holding.login_attempts (
    id, email, ip_address, success, failure_reason, attempted_at, staff_id,
    created_at, created_by
)
SELECT
    id, email, ip_address, success, failure_reason, attempted_at, staff_id,
    created_at, created_by
FROM dome_iam.login_attempts
WHERE attempted_at >= DATEADD(YEAR, -1, GETUTCDATE())  -- Solo últimos 12 meses

PRINT 'Migrados ' + CAST(@@ROWCOUNT AS VARCHAR) + ' login_attempts a dome_iam_holding'
GO

-- ============================================================================
-- PASO 7: Verificación final
-- ============================================================================
PRINT ''
PRINT '=== VERIFICACIÓN MIGRACIÓN V664_FIX ==='

DECLARE @roles_holding INT = (SELECT COUNT(*) FROM dome_iam_holding.roles WHERE is_active = 1)
DECLARE @perms_holding INT = (SELECT COUNT(*) FROM dome_iam_holding.permissions WHERE is_active = 1)
DECLARE @rp_holding INT = (SELECT COUNT(*) FROM dome_iam_holding.role_permissions)
DECLARE @login_holding INT = (SELECT COUNT(*) FROM dome_iam_holding.login_attempts)

DECLARE @roles_c20 INT = (SELECT COUNT(*) FROM dome_iam_company_20.roles WHERE is_active = 1)
DECLARE @roles_c30 INT = (SELECT COUNT(*) FROM dome_iam_company_30.roles WHERE is_active = 1)
DECLARE @roles_c40 INT = (SELECT COUNT(*) FROM dome_iam_company_40.roles WHERE is_active = 1)

PRINT 'dome_iam_holding:'
PRINT '  - Roles: ' + CAST(@roles_holding AS VARCHAR)
PRINT '  - Permissions: ' + CAST(@perms_holding AS VARCHAR)
PRINT '  - Role_Permissions: ' + CAST(@rp_holding AS VARCHAR)
PRINT '  - Login_Attempts: ' + CAST(@login_holding AS VARCHAR)
PRINT ''
PRINT 'Company schemas:'
PRINT '  - Roles C20: ' + CAST(@roles_c20 AS VARCHAR)
PRINT '  - Roles C30: ' + CAST(@roles_c30 AS VARCHAR)
PRINT '  - Roles C40: ' + CAST(@roles_c40 AS VARCHAR)
PRINT ''

PRINT '=========================================='
PRINT 'V664_FIX: IAM Data Migration Complete'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO
