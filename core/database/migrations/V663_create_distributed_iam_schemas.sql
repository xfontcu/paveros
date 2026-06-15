-- ============================================================================
-- V663: Create Distributed IAM Schemas (Enjambre Departamental)
-- ============================================================================
-- Crea 26 esquemas IAM distribuidos (1 holding + 3 companies + 22 depto)
-- Source of Truth: dome_iam_holding (hub)
-- Cajas: dome_iam_company_XX y dome_iam_depto_CODIGO_XX
--
-- Duración estimada: 30 min
-- Downtime: NO
-- Reversible: SÍ (DROP SCHEMA)
-- ============================================================================

USE [PaverBD]
GO

-- Crear esquema central de Holding (Director L7)
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_holding')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_holding'
    PRINT 'Created schema: dome_iam_holding'
END
GO

-- Crear esquemas de Company (Gerentes L4)
-- Empresa 20: Pàver
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_company_20')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_company_20'
    PRINT 'Created schema: dome_iam_company_20'
END
GO

-- Empresa 30: Relem
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_company_30')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_company_30'
    PRINT 'Created schema: dome_iam_company_30'
END
GO

-- Empresa 40: Fontime
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_company_40')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_company_40'
    PRINT 'Created schema: dome_iam_company_40'
END
GO

-- Crear esquemas de Depto para Empresa 20 (Pàver) - 5 deptos
-- INGENIERIA
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_INGENIERIA_20')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_INGENIERIA_20'
    PRINT 'Created schema: dome_iam_depto_INGENIERIA_20'
END
GO

-- PRODUCCION
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_PRODUCCION_20')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_PRODUCCION_20'
    PRINT 'Created schema: dome_iam_depto_PRODUCCION_20'
END
GO

-- COMERCIAL
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_COMERCIAL_20')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_COMERCIAL_20'
    PRINT 'Created schema: dome_iam_depto_COMERCIAL_20'
END
GO

-- CALIDAD
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_CALIDAD_20')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_CALIDAD_20'
    PRINT 'Created schema: dome_iam_depto_CALIDAD_20'
END
GO

-- ADMINISTRACION
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_ADMINISTRACION_20')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_ADMINISTRACION_20'
    PRINT 'Created schema: dome_iam_depto_ADMINISTRACION_20'
END
GO

-- Crear esquemas de Depto para Empresa 30 (Relem) - 5 deptos
-- INGENIERIA
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_INGENIERIA_30')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_INGENIERIA_30'
    PRINT 'Created schema: dome_iam_depto_INGENIERIA_30'
END
GO

-- PRODUCCION
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_PRODUCCION_30')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_PRODUCCION_30'
    PRINT 'Created schema: dome_iam_depto_PRODUCCION_30'
END
GO

-- COMERCIAL
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_COMERCIAL_30')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_COMERCIAL_30'
    PRINT 'Created schema: dome_iam_depto_COMERCIAL_30'
END
GO

-- CALIDAD
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_CALIDAD_30')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_CALIDAD_30'
    PRINT 'Created schema: dome_iam_depto_CALIDAD_30'
END
GO

-- ADMINISTRACION
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_ADMINISTRACION_30')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_ADMINISTRACION_30'
    PRINT 'Created schema: dome_iam_depto_ADMINISTRACION_30'
END
GO

-- Crear esquemas de Depto para Empresa 40 (Fontime) - 5 deptos
-- INGENIERIA
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_INGENIERIA_40')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_INGENIERIA_40'
    PRINT 'Created schema: dome_iam_depto_INGENIERIA_40'
END
GO

-- PRODUCCION
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_PRODUCCION_40')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_PRODUCCION_40'
    PRINT 'Created schema: dome_iam_depto_PRODUCCION_40'
END
GO

-- COMERCIAL
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_COMERCIAL_40')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_COMERCIAL_40'
    PRINT 'Created schema: dome_iam_depto_COMERCIAL_40'
END
GO

-- CALIDAD
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_CALIDAD_40')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_CALIDAD_40'
    PRINT 'Created schema: dome_iam_depto_CALIDAD_40'
END
GO

-- ADMINISTRACION
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'dome_iam_depto_ADMINISTRACION_40')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA dome_iam_depto_ADMINISTRACION_40'
    PRINT 'Created schema: dome_iam_depto_ADMINISTRACION_40'
END
GO

-- ============================================================================
-- Crear tablas base en dome_iam_holding (Source of Truth)
-- ============================================================================

-- Tabla: dome_iam_holding.roles (copia de dome_iam.roles)
CREATE TABLE dome_iam_holding.roles (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    role_code VARCHAR(50) NOT NULL UNIQUE,
    role_name NVARCHAR(255) NOT NULL,
    security_level TINYINT NOT NULL DEFAULT 1,
    description NVARCHAR(MAX) NULL,
    is_active BIT NOT NULL DEFAULT 1,
    created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    created_by UNIQUEIDENTIFIER NULL,
    modified_at DATETIME2 NULL,
    modified_by UNIQUEIDENTIFIER NULL,
    requires_token_level NVARCHAR(50) NULL,
    -- Temporal table columns
    SysStartTime DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    SysEndTime DATETIME2 NOT NULL DEFAULT '9999-12-31 23:59:59.9999999'
)
GO

-- Tabla: dome_iam_holding.permissions
CREATE TABLE dome_iam_holding.permissions (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    permission_code VARCHAR(100) NOT NULL UNIQUE,
    description NVARCHAR(MAX) NULL,
    resource_type VARCHAR(50) NULL,
    action_type VARCHAR(50) NOT NULL,
    is_active BIT NOT NULL DEFAULT 1,
    company_id UNIQUEIDENTIFIER NULL,
    resource_type_id UNIQUEIDENTIFIER NULL,
    created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    created_by UNIQUEIDENTIFIER NULL,
    modified_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    modified_by UNIQUEIDENTIFIER NULL
)
GO

-- Tabla: dome_iam_holding.role_permissions
CREATE TABLE dome_iam_holding.role_permissions (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    role_id UNIQUEIDENTIFIER NOT NULL,
    permission_id UNIQUEIDENTIFIER NOT NULL,
    assigned_at DATETIME2 NULL,
    assigned_by UNIQUEIDENTIFIER NULL,
    FOREIGN KEY (role_id) REFERENCES dome_iam_holding.roles(id),
    FOREIGN KEY (permission_id) REFERENCES dome_iam_holding.permissions(id),
    UNIQUE (role_id, permission_id)
)
GO

-- Tabla: dome_iam_holding.users (copia de dome_iam.users)
CREATE TABLE dome_iam_holding.users (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    email NVARCHAR(255) NOT NULL UNIQUE,
    password_hash VARBINARY(MAX) NOT NULL,
    staff_id UNIQUEIDENTIFIER NULL,
    is_active BIT NOT NULL DEFAULT 1,
    company_id UNIQUEIDENTIFIER NOT NULL,
    created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    created_by NVARCHAR(255) NULL,
    modified_at DATETIME2 NULL,
    modified_by NVARCHAR(255) NULL,
    is_demo_data BIT NOT NULL DEFAULT 0
)
GO

-- Tabla: dome_iam_holding.user_roles
CREATE TABLE dome_iam_holding.user_roles (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    user_id UNIQUEIDENTIFIER NOT NULL,
    role_id UNIQUEIDENTIFIER NOT NULL,
    company_id UNIQUEIDENTIFIER NOT NULL,
    assigned_at DATETIME2 NULL,
    assigned_by UNIQUEIDENTIFIER NULL,
    is_active BIT NULL DEFAULT 1,
    FOREIGN KEY (user_id) REFERENCES dome_iam_holding.users(id),
    FOREIGN KEY (role_id) REFERENCES dome_iam_holding.roles(id)
)
GO

-- Tabla: dome_iam_holding.login_attempts (auditoría centralizada)
CREATE TABLE dome_iam_holding.login_attempts (
    id BIGINT NOT NULL PRIMARY KEY IDENTITY(1,1),
    email VARCHAR(255) NOT NULL,
    ip_address VARCHAR(45) NULL,
    user_agent VARCHAR(MAX) NULL,
    success BIT NOT NULL,
    failure_reason VARCHAR(255) NULL,
    attempted_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    staff_id UNIQUEIDENTIFIER NULL,
    created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    created_by NVARCHAR(255) NULL,
    modified_at DATETIME2 NULL,
    modified_by NVARCHAR(255) NULL
)
GO

-- Tabla: dome_iam_holding.delegations (cascada de autoridad Director→Gerente→Supervisor)
CREATE TABLE dome_iam_holding.delegations (
    id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
    delegator_user_id UNIQUEIDENTIFIER NOT NULL,
    delegatee_user_id UNIQUEIDENTIFIER NOT NULL,
    delegator_token_level VARCHAR(50) NOT NULL,
    delegatee_token_level VARCHAR(50) NOT NULL,
    scope_company_id UNIQUEIDENTIFIER NULL,
    scope_department_id UNIQUEIDENTIFIER NULL,
    valid_from DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    valid_until DATETIME2 NOT NULL,
    is_active BIT NOT NULL DEFAULT 1,
    created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    created_by UNIQUEIDENTIFIER NOT NULL,
    modified_at DATETIME2 NULL,
    modified_by UNIQUEIDENTIFIER NULL,
    FOREIGN KEY (delegator_user_id) REFERENCES dome_iam_holding.users(id),
    FOREIGN KEY (delegatee_user_id) REFERENCES dome_iam_holding.users(id)
)
GO

-- Crear índices en dome_iam_holding
CREATE NONCLUSTERED INDEX IX_dome_iam_holding_roles_code ON dome_iam_holding.roles(role_code)
GO
CREATE NONCLUSTERED INDEX IX_dome_iam_holding_permissions_code ON dome_iam_holding.permissions(permission_code)
GO
CREATE NONCLUSTERED INDEX IX_dome_iam_holding_users_email ON dome_iam_holding.users(email)
GO
CREATE NONCLUSTERED INDEX IX_dome_iam_holding_users_company ON dome_iam_holding.users(company_id)
GO
CREATE NONCLUSTERED INDEX IX_dome_iam_holding_login_attempts_email ON dome_iam_holding.login_attempts(email, attempted_at)
GO
CREATE NONCLUSTERED INDEX IX_dome_iam_holding_delegations_active ON dome_iam_holding.delegations(is_active, valid_from, valid_until)
GO

-- ============================================================================
-- Crear tablas base en dome_iam_company_XX (copias locales de company)
-- ============================================================================

-- Script generator para las 3 companies
DECLARE @CompanySchemas TABLE (company_id INT, schema_name NVARCHAR(100))
INSERT INTO @CompanySchemas VALUES (20, 'dome_iam_company_20'), (30, 'dome_iam_company_30'), (40, 'dome_iam_company_40')

DECLARE @company_id INT
DECLARE @schema_name NVARCHAR(100)
DECLARE @sql NVARCHAR(MAX)

DECLARE company_cursor CURSOR FOR SELECT company_id, schema_name FROM @CompanySchemas

OPEN company_cursor
FETCH NEXT FROM company_cursor INTO @company_id, @schema_name

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Create roles table
    SET @sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @schema_name + ''' AND name = ''roles'')
    BEGIN
        CREATE TABLE ' + @schema_name + N'.roles (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            role_code VARCHAR(50) NOT NULL UNIQUE,
            role_name NVARCHAR(255) NOT NULL,
            security_level TINYINT NOT NULL DEFAULT 1,
            description NVARCHAR(MAX) NULL,
            is_active BIT NOT NULL DEFAULT 1,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by UNIQUEIDENTIFIER NULL,
            modified_at DATETIME2 NULL,
            modified_by UNIQUEIDENTIFIER NULL,
            requires_token_level NVARCHAR(50) NULL,
            SysStartTime DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            SysEndTime DATETIME2 NOT NULL DEFAULT ''9999-12-31 23:59:59.9999999''
        )
    END
    '
    EXEC sp_executesql @sql
    PRINT 'Created roles table in ' + @schema_name

    -- Create permissions table
    SET @sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @schema_name + ''' AND name = ''permissions'')
    BEGIN
        CREATE TABLE ' + @schema_name + N'.permissions (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            permission_code VARCHAR(100) NOT NULL UNIQUE,
            description NVARCHAR(MAX) NULL,
            resource_type VARCHAR(50) NULL,
            action_type VARCHAR(50) NOT NULL,
            is_active BIT NOT NULL DEFAULT 1,
            company_id UNIQUEIDENTIFIER NULL,
            resource_type_id UNIQUEIDENTIFIER NULL,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by UNIQUEIDENTIFIER NULL,
            modified_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            modified_by UNIQUEIDENTIFIER NULL
        )
    END
    '
    EXEC sp_executesql @sql
    PRINT 'Created permissions table in ' + @schema_name

    -- Create role_permissions table
    SET @sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @schema_name + ''' AND name = ''role_permissions'')
    BEGIN
        CREATE TABLE ' + @schema_name + N'.role_permissions (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            role_id UNIQUEIDENTIFIER NOT NULL,
            permission_id UNIQUEIDENTIFIER NOT NULL,
            assigned_at DATETIME2 NULL,
            assigned_by UNIQUEIDENTIFIER NULL,
            FOREIGN KEY (role_id) REFERENCES ' + @schema_name + N'.roles(id),
            FOREIGN KEY (permission_id) REFERENCES ' + @schema_name + N'.permissions(id),
            UNIQUE (role_id, permission_id)
        )
    END
    '
    EXEC sp_executesql @sql
    PRINT 'Created role_permissions table in ' + @schema_name

    -- Create users table
    SET @sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @schema_name + ''' AND name = ''users'')
    BEGIN
        CREATE TABLE ' + @schema_name + N'.users (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            email NVARCHAR(255) NOT NULL UNIQUE,
            password_hash VARBINARY(MAX) NOT NULL,
            staff_id UNIQUEIDENTIFIER NULL,
            is_active BIT NOT NULL DEFAULT 1,
            company_id UNIQUEIDENTIFIER NOT NULL,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by NVARCHAR(255) NULL,
            modified_at DATETIME2 NULL,
            modified_by NVARCHAR(255) NULL,
            is_demo_data BIT NOT NULL DEFAULT 0
        )
    END
    '
    EXEC sp_executesql @sql
    PRINT 'Created users table in ' + @schema_name

    -- Create user_roles table
    SET @sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @schema_name + ''' AND name = ''user_roles'')
    BEGIN
        CREATE TABLE ' + @schema_name + N'.user_roles (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            user_id UNIQUEIDENTIFIER NOT NULL,
            role_id UNIQUEIDENTIFIER NOT NULL,
            company_id UNIQUEIDENTIFIER NOT NULL,
            assigned_at DATETIME2 NULL,
            assigned_by UNIQUEIDENTIFIER NULL,
            is_active BIT NULL DEFAULT 1,
            FOREIGN KEY (user_id) REFERENCES ' + @schema_name + N'.users(id),
            FOREIGN KEY (role_id) REFERENCES ' + @schema_name + N'.roles(id)
        )
    END
    '
    EXEC sp_executesql @sql
    PRINT 'Created user_roles table in ' + @schema_name

    -- Create login_attempts table
    SET @sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @schema_name + ''' AND name = ''login_attempts'')
    BEGIN
        CREATE TABLE ' + @schema_name + N'.login_attempts (
            id BIGINT NOT NULL PRIMARY KEY IDENTITY(1,1),
            email VARCHAR(255) NOT NULL,
            ip_address VARCHAR(45) NULL,
            user_agent VARCHAR(MAX) NULL,
            success BIT NOT NULL,
            failure_reason VARCHAR(255) NULL,
            attempted_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            staff_id UNIQUEIDENTIFIER NULL,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by NVARCHAR(255) NULL,
            modified_at DATETIME2 NULL,
            modified_by NVARCHAR(255) NULL
        )
    END
    '
    EXEC sp_executesql @sql
    PRINT 'Created login_attempts table in ' + @schema_name

    -- Create indices
    SET @sql = N'
    CREATE NONCLUSTERED INDEX IX_' + @schema_name + N'_roles_code ON ' + @schema_name + N'.roles(role_code);
    CREATE NONCLUSTERED INDEX IX_' + @schema_name + N'_permissions_code ON ' + @schema_name + N'.permissions(permission_code);
    CREATE NONCLUSTERED INDEX IX_' + @schema_name + N'_users_email ON ' + @schema_name + N'.users(email);
    CREATE NONCLUSTERED INDEX IX_' + @schema_name + N'_login_attempts_email ON ' + @schema_name + N'.login_attempts(email, attempted_at);
    '
    EXEC sp_executesql @sql
    PRINT 'Created indices in ' + @schema_name

    FETCH NEXT FROM company_cursor INTO @company_id, @schema_name
END

CLOSE company_cursor
DEALLOCATE company_cursor

GO

-- ============================================================================
-- Crear tablas base en dome_iam_depto_CODIGO_XX (copias locales de depto)
-- ============================================================================

DECLARE @DeptoSchemas TABLE (depto_code VARCHAR(50), depto_name NVARCHAR(100), company_id INT, schema_name NVARCHAR(100))
INSERT INTO @DeptoSchemas VALUES
    ('INGENIERIA', 'Ingeniería', 20, 'dome_iam_depto_INGENIERIA_20'),
    ('PRODUCCION', 'Producción', 20, 'dome_iam_depto_PRODUCCION_20'),
    ('COMERCIAL', 'Comercial', 20, 'dome_iam_depto_COMERCIAL_20'),
    ('CALIDAD', 'Calidad', 20, 'dome_iam_depto_CALIDAD_20'),
    ('ADMINISTRACION', 'Administración', 20, 'dome_iam_depto_ADMINISTRACION_20'),
    ('INGENIERIA', 'Ingeniería', 30, 'dome_iam_depto_INGENIERIA_30'),
    ('PRODUCCION', 'Producción', 30, 'dome_iam_depto_PRODUCCION_30'),
    ('COMERCIAL', 'Comercial', 30, 'dome_iam_depto_COMERCIAL_30'),
    ('CALIDAD', 'Calidad', 30, 'dome_iam_depto_CALIDAD_30'),
    ('ADMINISTRACION', 'Administración', 30, 'dome_iam_depto_ADMINISTRACION_30'),
    ('INGENIERIA', 'Ingeniería', 40, 'dome_iam_depto_INGENIERIA_40'),
    ('PRODUCCION', 'Producción', 40, 'dome_iam_depto_PRODUCCION_40'),
    ('COMERCIAL', 'Comercial', 40, 'dome_iam_depto_COMERCIAL_40'),
    ('CALIDAD', 'Calidad', 40, 'dome_iam_depto_CALIDAD_40'),
    ('ADMINISTRACION', 'Administración', 40, 'dome_iam_depto_ADMINISTRACION_40')

DECLARE @depto_code VARCHAR(50)
DECLARE @depto_name NVARCHAR(100)
DECLARE @depto_company_id INT
DECLARE @depto_schema_name NVARCHAR(100)
DECLARE @depto_sql NVARCHAR(MAX)

DECLARE depto_cursor CURSOR FOR SELECT depto_code, depto_name, company_id, schema_name FROM @DeptoSchemas

OPEN depto_cursor
FETCH NEXT FROM depto_cursor INTO @depto_code, @depto_name, @depto_company_id, @depto_schema_name

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Create roles table
    SET @depto_sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @depto_schema_name + ''' AND name = ''roles'')
    BEGIN
        CREATE TABLE ' + @depto_schema_name + N'.roles (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            role_code VARCHAR(50) NOT NULL UNIQUE,
            role_name NVARCHAR(255) NOT NULL,
            security_level TINYINT NOT NULL DEFAULT 1,
            description NVARCHAR(MAX) NULL,
            is_active BIT NOT NULL DEFAULT 1,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by UNIQUEIDENTIFIER NULL,
            modified_at DATETIME2 NULL,
            modified_by UNIQUEIDENTIFIER NULL,
            requires_token_level NVARCHAR(50) NULL,
            SysStartTime DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            SysEndTime DATETIME2 NOT NULL DEFAULT ''9999-12-31 23:59:59.9999999''
        )
    END
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Created roles table in ' + @depto_schema_name

    -- Create permissions table
    SET @depto_sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @depto_schema_name + ''' AND name = ''permissions'')
    BEGIN
        CREATE TABLE ' + @depto_schema_name + N'.permissions (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            permission_code VARCHAR(100) NOT NULL UNIQUE,
            description NVARCHAR(MAX) NULL,
            resource_type VARCHAR(50) NULL,
            action_type VARCHAR(50) NOT NULL,
            is_active BIT NOT NULL DEFAULT 1,
            company_id UNIQUEIDENTIFIER NULL,
            resource_type_id UNIQUEIDENTIFIER NULL,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by UNIQUEIDENTIFIER NULL,
            modified_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            modified_by UNIQUEIDENTIFIER NULL
        )
    END
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Created permissions table in ' + @depto_schema_name

    -- Create role_permissions table
    SET @depto_sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @depto_schema_name + ''' AND name = ''role_permissions'')
    BEGIN
        CREATE TABLE ' + @depto_schema_name + N'.role_permissions (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            role_id UNIQUEIDENTIFIER NOT NULL,
            permission_id UNIQUEIDENTIFIER NOT NULL,
            assigned_at DATETIME2 NULL,
            assigned_by UNIQUEIDENTIFIER NULL,
            FOREIGN KEY (role_id) REFERENCES ' + @depto_schema_name + N'.roles(id),
            FOREIGN KEY (permission_id) REFERENCES ' + @depto_schema_name + N'.permissions(id),
            UNIQUE (role_id, permission_id)
        )
    END
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Created role_permissions table in ' + @depto_schema_name

    -- Create users table
    SET @depto_sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @depto_schema_name + ''' AND name = ''users'')
    BEGIN
        CREATE TABLE ' + @depto_schema_name + N'.users (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            email NVARCHAR(255) NOT NULL UNIQUE,
            password_hash VARBINARY(MAX) NOT NULL,
            staff_id UNIQUEIDENTIFIER NULL,
            is_active BIT NOT NULL DEFAULT 1,
            company_id UNIQUEIDENTIFIER NOT NULL,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by NVARCHAR(255) NULL,
            modified_at DATETIME2 NULL,
            modified_by NVARCHAR(255) NULL,
            is_demo_data BIT NOT NULL DEFAULT 0
        )
    END
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Created users table in ' + @depto_schema_name

    -- Create user_roles table
    SET @depto_sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @depto_schema_name + ''' AND name = ''user_roles'')
    BEGIN
        CREATE TABLE ' + @depto_schema_name + N'.user_roles (
            id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),
            user_id UNIQUEIDENTIFIER NOT NULL,
            role_id UNIQUEIDENTIFIER NOT NULL,
            company_id UNIQUEIDENTIFIER NOT NULL,
            assigned_at DATETIME2 NULL,
            assigned_by UNIQUEIDENTIFIER NULL,
            is_active BIT NULL DEFAULT 1,
            FOREIGN KEY (user_id) REFERENCES ' + @depto_schema_name + N'.users(id),
            FOREIGN KEY (role_id) REFERENCES ' + @depto_schema_name + N'.roles(id)
        )
    END
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Created user_roles table in ' + @depto_schema_name

    -- Create login_attempts table
    SET @depto_sql = N'
    IF NOT EXISTS (SELECT * FROM sys.tables WHERE SCHEMA_NAME(schema_id) = ''' + @depto_schema_name + ''' AND name = ''login_attempts'')
    BEGIN
        CREATE TABLE ' + @depto_schema_name + N'.login_attempts (
            id BIGINT NOT NULL PRIMARY KEY IDENTITY(1,1),
            email VARCHAR(255) NOT NULL,
            ip_address VARCHAR(45) NULL,
            user_agent VARCHAR(MAX) NULL,
            success BIT NOT NULL,
            failure_reason VARCHAR(255) NULL,
            attempted_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            staff_id UNIQUEIDENTIFIER NULL,
            created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
            created_by NVARCHAR(255) NULL,
            modified_at DATETIME2 NULL,
            modified_by NVARCHAR(255) NULL
        )
    END
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Created login_attempts table in ' + @depto_schema_name

    -- Create indices
    SET @depto_sql = N'
    CREATE NONCLUSTERED INDEX IX_' + REPLACE(@depto_schema_name, '.', '_') + N'_roles_code ON ' + @depto_schema_name + N'.roles(role_code);
    CREATE NONCLUSTERED INDEX IX_' + REPLACE(@depto_schema_name, '.', '_') + N'_permissions_code ON ' + @depto_schema_name + N'.permissions(permission_code);
    CREATE NONCLUSTERED INDEX IX_' + REPLACE(@depto_schema_name, '.', '_') + N'_users_email ON ' + @depto_schema_name + N'.users(email);
    CREATE NONCLUSTERED INDEX IX_' + REPLACE(@depto_schema_name, '.', '_') + N'_login_attempts_email ON ' + @depto_schema_name + N'.login_attempts(email, attempted_at);
    '
    EXEC sp_executesql @depto_sql
    PRINT 'Created indices in ' + @depto_schema_name

    FETCH NEXT FROM depto_cursor INTO @depto_code, @depto_name, @depto_company_id, @depto_schema_name
END

CLOSE depto_cursor
DEALLOCATE depto_cursor

GO

PRINT '=========================================='
PRINT 'V663: All schemas and tables created'
PRINT '=========================================='
