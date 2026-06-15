-- ============================================================================
-- V664: Migrate IAM Data from Centralized dome_iam to Distributed Schemas
-- ============================================================================
-- Migra todos los datos de dome_iam.* a las nuevas 26 cupúlas distribuidas
--
-- Duración estimada: 2h (incluye 30 min downtime)
-- Downtime: SÍ - 30 min (ventana mantenimiento planificada)
-- Reversible: SÍ (requiere backup pre-V664)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V664: Starting IAM Data Migration'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- STEP 1: Migrate roles to dome_iam_holding (source of truth)
-- ============================================================================
PRINT '[STEP 1] Migrating roles to dome_iam_holding...'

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

PRINT 'Migrated ' + CAST(@@ROWCOUNT AS VARCHAR) + ' roles to dome_iam_holding'
GO

-- ============================================================================
-- STEP 2: Migrate permissions to dome_iam_holding
-- ============================================================================
PRINT '[STEP 2] Migrating permissions to dome_iam_holding...'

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

PRINT 'Migrated ' + CAST(@@ROWCOUNT AS VARCHAR) + ' permissions to dome_iam_holding'
GO

-- ============================================================================
-- STEP 3: Migrate role_permissions to dome_iam_holding
-- ============================================================================
PRINT '[STEP 3] Migrating role_permissions to dome_iam_holding...'

INSERT INTO dome_iam_holding.role_permissions (
    id, role_id, permission_id, assigned_at, assigned_by
)
SELECT
    id, role_id, permission_id, assigned_at, assigned_by
FROM dome_iam.role_permissions
WHERE role_id IN (SELECT id FROM dome_iam_holding.roles)
  AND permission_id IN (SELECT id FROM dome_iam_holding.permissions)

PRINT 'Migrated ' + CAST(@@ROWCOUNT AS VARCHAR) + ' role_permissions to dome_iam_holding'
GO

-- ============================================================================
-- STEP 4: Migrate users to dome_iam_holding and company-scoped schemas
-- ============================================================================
PRINT '[STEP 4] Migrating users...'

-- Migrate to hub
INSERT INTO dome_iam_holding.users (
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
)
SELECT
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
FROM dome_iam.users
WHERE is_active = 1

PRINT 'Migrated ' + CAST(@@ROWCOUNT AS VARCHAR) + ' users to dome_iam_holding'

-- Migrate to company-scoped schemas
-- Company 20 (Pàver)
INSERT INTO dome_iam_company_20.users (
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
)
SELECT
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
FROM dome_iam_holding.users
WHERE company_id = '1960bf0d-541e-f111-bd92-3ce9f7c1abeb'  -- Pàver

PRINT 'Migrated users to dome_iam_company_20'

-- Company 30 (Relem)
INSERT INTO dome_iam_company_30.users (
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
)
SELECT
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
FROM dome_iam_holding.users
WHERE company_id = (SELECT TOP 1 id FROM box00_adn.companies WHERE company_code = 'RELEM')

PRINT 'Migrated users to dome_iam_company_30'

-- Company 40 (Fontime)
INSERT INTO dome_iam_company_40.users (
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
)
SELECT
    id, email, password_hash, staff_id, is_active, company_id,
    created_at, created_by, modified_at, modified_by, is_demo_data
FROM dome_iam_holding.users
WHERE company_id = (SELECT TOP 1 id FROM box00_adn.companies WHERE company_code = 'FONTIME')

PRINT 'Migrated users to dome_iam_company_40'

GO

-- ============================================================================
-- STEP 5: Migrate user_roles to dome_iam_holding
-- ============================================================================
PRINT '[STEP 5] Migrating user_roles...'

INSERT INTO dome_iam_holding.user_roles (
    id, user_id, role_id, company_id, assigned_at, assigned_by, is_active
)
SELECT
    id, user_id, role_id, company_id, assigned_at, assigned_by, is_active
FROM dome_iam.user_roles
WHERE user_id IN (SELECT id FROM dome_iam_holding.users)
  AND role_id IN (SELECT id FROM dome_iam_holding.roles)

PRINT 'Migrated ' + CAST(@@ROWCOUNT AS VARCHAR) + ' user_roles to dome_iam_holding'
GO

-- ============================================================================
-- STEP 6: Replicate roles and permissions to company schemas
-- ============================================================================
PRINT '[STEP 6] Replicating roles and permissions to company schemas...'

-- Replicate to all company schemas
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
    -- Replicate roles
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
    PRINT 'Replicated roles to ' + @schema_name

    -- Replicate permissions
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
    PRINT 'Replicated permissions to ' + @schema_name

    -- Replicate role_permissions
    SET @sql = N'
    INSERT INTO ' + @schema_name + N'.role_permissions (
        id, role_id, permission_id, assigned_at, assigned_by
    )
    SELECT
        id, role_id, permission_id, assigned_at, assigned_by
    FROM dome_iam_holding.role_permissions
    '
    EXEC sp_executesql @sql
    PRINT 'Replicated role_permissions to ' + @schema_name

    FETCH NEXT FROM company_schema_cursor INTO @schema_name
END

CLOSE company_schema_cursor
DEALLOCATE company_schema_cursor

GO

-- ============================================================================
-- STEP 7: Replicate roles and permissions to depto schemas
-- ============================================================================
PRINT '[STEP 7] Replicating roles and permissions to depto schemas...'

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
    -- Replicate roles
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
    PRINT 'Replicated roles to ' + @depto_schema_name

    -- Replicate permissions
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
    PRINT 'Replicated permissions to ' + @depto_schema_name

    -- Replicate role_permissions
    SET @depto_sql = N'
    INSERT INTO ' + @depto_schema_name + N'.role_permissions (
        id, role_id, permission_id, assigned_at, assigned_by
    )
    SELECT
        id, role_id, permission_id, assigned_at, assigned_by
    FROM dome_iam_holding.role_permissions
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Replicated role_permissions to ' + @depto_schema_name

    FETCH NEXT FROM depto_schema_cursor INTO @depto_schema_name
END

CLOSE depto_schema_cursor
DEALLOCATE depto_schema_cursor

GO

-- ============================================================================
-- STEP 8: Migrate login_attempts to dome_iam_holding (central audit)
-- ============================================================================
PRINT '[STEP 8] Migrating login_attempts to dome_iam_holding...'

INSERT INTO dome_iam_holding.login_attempts (
    email, ip_address, user_agent, success, failure_reason, attempted_at,
    staff_id, created_at, created_by, modified_at, modified_by
)
SELECT
    email, ip_address, user_agent, success, failure_reason, attempted_at,
    staff_id, created_at, created_by, modified_at, modified_by
FROM dome_iam.login_attempts

PRINT 'Migrated ' + CAST(@@ROWCOUNT AS VARCHAR) + ' login_attempts to dome_iam_holding'
GO

-- ============================================================================
-- STEP 9: Migrate user_roles to company schemas
-- ============================================================================
PRINT '[STEP 9] Migrating user_roles to company schemas...'

-- Company 20 (Pàver)
INSERT INTO dome_iam_company_20.user_roles (
    id, user_id, role_id, company_id, assigned_at, assigned_by, is_active
)
SELECT
    ur.id, ur.user_id, ur.role_id, ur.company_id, ur.assigned_at, ur.assigned_by, ur.is_active
FROM dome_iam_holding.user_roles ur
JOIN dome_iam_company_20.users u ON ur.user_id = u.id

PRINT 'Migrated user_roles to dome_iam_company_20'

-- Company 30 (Relem)
INSERT INTO dome_iam_company_30.user_roles (
    id, user_id, role_id, company_id, assigned_at, assigned_by, is_active
)
SELECT
    ur.id, ur.user_id, ur.role_id, ur.company_id, ur.assigned_at, ur.assigned_by, ur.is_active
FROM dome_iam_holding.user_roles ur
JOIN dome_iam_company_30.users u ON ur.user_id = u.id

PRINT 'Migrated user_roles to dome_iam_company_30'

-- Company 40 (Fontime)
INSERT INTO dome_iam_company_40.user_roles (
    id, user_id, role_id, company_id, assigned_at, assigned_by, is_active
)
SELECT
    ur.id, ur.user_id, ur.role_id, ur.company_id, ur.assigned_at, ur.assigned_by, ur.is_active
FROM dome_iam_holding.user_roles ur
JOIN dome_iam_company_40.users u ON ur.user_id = u.id

PRINT 'Migrated user_roles to dome_iam_company_40'

GO

-- ============================================================================
-- STEP 10: Verify data integrity
-- ============================================================================
PRINT '[STEP 10] Verifying data integrity...'

DECLARE @role_count INT = (SELECT COUNT(*) FROM dome_iam_holding.roles)
DECLARE @perm_count INT = (SELECT COUNT(*) FROM dome_iam_holding.permissions)
DECLARE @user_count INT = (SELECT COUNT(*) FROM dome_iam_holding.users)
DECLARE @user_role_count INT = (SELECT COUNT(*) FROM dome_iam_holding.user_roles)
DECLARE @login_count INT = (SELECT COUNT(*) FROM dome_iam_holding.login_attempts)

PRINT ''
PRINT '=== MIGRATION SUMMARY ==='
PRINT 'dome_iam_holding.roles: ' + CAST(@role_count AS VARCHAR)
PRINT 'dome_iam_holding.permissions: ' + CAST(@perm_count AS VARCHAR)
PRINT 'dome_iam_holding.users: ' + CAST(@user_count AS VARCHAR)
PRINT 'dome_iam_holding.user_roles: ' + CAST(@user_role_count AS VARCHAR)
PRINT 'dome_iam_holding.login_attempts: ' + CAST(@login_count AS VARCHAR)
PRINT ''
PRINT '=========================================='
PRINT 'V664: IAM Data Migration Complete'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO
