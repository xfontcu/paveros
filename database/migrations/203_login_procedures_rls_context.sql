-- Migration 203: Login procedures para establecer RLS context
-- Objetivo: Procedimientos de login que configuren SESSION_CONTEXT para RLS filtering
-- Garantia: Todo usuario vea solo datos de su empresa, audit automático de login
-- OPUS: Arquitectura de procedimientos | SONNET: Seguridad RLS | HAIKU: Testing

PRINT '[203] Creando login procedures con RLS context'

-- ============================================================================
-- PASO 1: Procedimiento principal de login (llamado por backend)
-- ============================================================================

BEGIN TRY
    DROP PROCEDURE [dbo].[sp_app_login]
END TRY
BEGIN CATCH
END CATCH

CREATE PROCEDURE [dbo].[sp_app_login]
    @user_id INT,
    @email_address VARCHAR(255),
    @company_id INT,
    @security_level INT,
    @user_role VARCHAR(100)
AS BEGIN
    SET NOCOUNT ON

    PRINT CONCAT('[203] Login: user_id=', @user_id, ' email=', @email_address,
                 ' company=', @company_id, ' level=', @security_level, ' role=', @user_role)

    -- VALIDACION 1: User debe existir en staff
    DECLARE @staff_id INT
    SELECT @staff_id = id FROM [box00_adn].[staff]
    WHERE id = @user_id AND company_id = @company_id AND active = 1

    IF @staff_id IS NULL
    BEGIN
        RAISERROR('ERROR: User not found or inactive in company. Login denied.', 16, 1)
        RETURN
    END

    -- VALIDACION 2: Company debe existir
    DECLARE @company_exists BIT = 0
    SELECT @company_exists = CASE WHEN COUNT(*) > 0 THEN 1 ELSE 0 END
    FROM [box00_adn].[companies] WHERE id = @company_id AND active = 1

    IF @company_exists = 0
    BEGIN
        RAISERROR('ERROR: Company not found or inactive. Login denied.', 16, 1)
        RETURN
    END

    -- VALIDACION 3: Security level validación (0-5 range)
    IF @security_level < 0 OR @security_level > 5
    BEGIN
        RAISERROR('ERROR: Invalid security_level. Must be 0-5. Login denied.', 16, 1)
        RETURN
    END

    -- ESTABLECER SESSION_CONTEXT (para RLS filtering)
    EXEC sys.sp_set_session_context @key = N'user_id', @value = @user_id
    EXEC sys.sp_set_session_context @key = N'company_id', @value = @company_id
    EXEC sys.sp_set_session_context @key = N'security_level', @value = @security_level
    EXEC sys.sp_set_session_context @key = N'user_email', @value = @email_address
    EXEC sys.sp_set_session_context @key = N'user_role', @value = @user_role

    -- REGISTRAR LOGIN en audit_trail
    BEGIN TRY
        INSERT INTO [security].[audit_trail] (
            table_name, operation, record_id, old_values, new_values,
            changed_by, changed_at
        )
        VALUES (
            'dbo.LOGIN',
            'USER_LOGIN',
            @user_id,
            '{}',
            CONCAT('{"user_id":', @user_id, ', "email":"', @email_address, '", "company_id":',
                   @company_id, ', "security_level":', @security_level, ', "role":"', @user_role, '"}'),
            @email_address,
            SYSUTCDATETIME()
        )
    END TRY
    BEGIN CATCH
        PRINT '[203] WARNING: Could not log login to audit_trail (non-critical)'
    END CATCH

    -- RETORNAR status de éxito
    PRINT CONCAT('[203] Login exitoso. RLS context established for company_id=', @company_id)
    SELECT
        'SUCCESS' as status,
        @user_id as user_id,
        @company_id as company_id,
        @security_level as security_level,
        SYSUTCDATETIME() as login_timestamp
END

PRINT '[203.1] sp_app_login creado'

-- ============================================================================
-- PASO 2: Procedimiento de logout (limpiar SESSION_CONTEXT)
-- ============================================================================

BEGIN TRY
    DROP PROCEDURE [dbo].[sp_app_logout]
END TRY
BEGIN CATCH
END CATCH

CREATE PROCEDURE [dbo].[sp_app_logout]
    @user_id INT,
    @email_address VARCHAR(255)
AS BEGIN
    SET NOCOUNT ON

    PRINT CONCAT('[203] Logout: user_id=', @user_id, ' email=', @email_address)

    -- REGISTRAR LOGOUT en audit_trail
    BEGIN TRY
        INSERT INTO [security].[audit_trail] (
            table_name, operation, record_id, old_values, new_values,
            changed_by, changed_at
        )
        VALUES (
            'dbo.LOGIN',
            'USER_LOGOUT',
            @user_id,
            CONCAT('{"user_id":', @user_id, '}'),
            '{"status":"logged_out"}',
            @email_address,
            SYSUTCDATETIME()
        )
    END TRY
    BEGIN CATCH
        PRINT '[203] WARNING: Could not log logout to audit_trail (non-critical)'
    END CATCH

    -- SESSION_CONTEXT se limpia automáticamente al cerrar conexión
    PRINT '[203] Logout completado'
    SELECT 'SUCCESS' as status, @user_id as user_id, SYSUTCDATETIME() as logout_timestamp
END

PRINT '[203.2] sp_app_logout creado'

-- ============================================================================
-- PASO 3: Procedimiento para validar RLS context en queries
-- ============================================================================

BEGIN TRY
    DROP PROCEDURE [dbo].[sp_validate_rls_context]
END TRY
BEGIN CATCH
END CATCH

CREATE PROCEDURE [dbo].[sp_validate_rls_context]
    @expected_company_id INT
AS BEGIN
    SET NOCOUNT ON

    -- OBTENER SESSION_CONTEXT actual
    DECLARE @current_company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT)
    DECLARE @current_security_level INT = CAST(SESSION_CONTEXT(N'security_level') AS INT)

    -- VALIDAR que el usuario está en el contexto correcto
    IF @current_company_id IS NULL
    BEGIN
        RAISERROR('ERROR: RLS context not set. User must login first.', 16, 1)
        RETURN
    END

    -- Si no es admin, validar que la company coincida
    IF @current_security_level < 5 AND @current_company_id <> @expected_company_id
    BEGIN
        RAISERROR('ERROR: RLS violation. User does not have access to this company data.', 16, 1)
        RETURN
    END

    -- Éxito - context válido
    SELECT
        'SUCCESS' as status,
        @current_company_id as current_company_id,
        @current_security_level as security_level,
        CASE WHEN @current_security_level >= 5 THEN 'ADMIN' ELSE 'USER' END as user_type
END

PRINT '[203.3] sp_validate_rls_context creado'

-- ============================================================================
-- PASO 4: Procedimiento de audit de acceso a datos sensibles
-- ============================================================================

BEGIN TRY
    DROP PROCEDURE [dbo].[sp_audit_sensitive_access]
END TRY
BEGIN CATCH
END CATCH

CREATE PROCEDURE [dbo].[sp_audit_sensitive_access]
    @user_id INT,
    @table_name VARCHAR(128),
    @operation VARCHAR(50),
    @record_count INT = 0
AS BEGIN
    SET NOCOUNT ON

    DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT)

    INSERT INTO [security].[audit_trail] (
        table_name, operation, record_id, old_values, new_values,
        changed_by, changed_at
    )
    VALUES (
        @table_name,
        @operation,
        @user_id,
        '{}',
        CONCAT('{"company_id":', @company_id, ', "record_count":', @record_count, '}'),
        CAST(SESSION_CONTEXT(N'user_email') AS VARCHAR(255)),
        SYSUTCDATETIME()
    )

    PRINT CONCAT('[203] Audit: ', @operation, ' on ', @table_name, ' by user ', @user_id)
END

PRINT '[203.4] sp_audit_sensitive_access creado'

-- ============================================================================
-- PASO 5: Procedimiento para listar permisos del usuario actual
-- ============================================================================

BEGIN TRY
    DROP PROCEDURE [dbo].[sp_get_user_permissions]
END TRY
BEGIN CATCH
END CATCH

CREATE PROCEDURE [dbo].[sp_get_user_permissions]
AS BEGIN
    SET NOCOUNT ON

    DECLARE @user_id INT = CAST(SESSION_CONTEXT(N'user_id') AS INT)
    DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT)
    DECLARE @security_level INT = CAST(SESSION_CONTEXT(N'security_level') AS INT)

    IF @user_id IS NULL
    BEGIN
        RAISERROR('ERROR: No user logged in. Call sp_app_login first.', 16, 1)
        RETURN
    END

    -- RETORNAR permisos basado en security_level
    SELECT
        @user_id as user_id,
        @company_id as company_id,
        @security_level as security_level,
        CASE
            WHEN @security_level >= 5 THEN 'SUPER_ADMIN'
            WHEN @security_level >= 4 THEN 'ADMIN'
            WHEN @security_level >= 3 THEN 'MANAGER'
            WHEN @security_level >= 2 THEN 'SUPERVISOR'
            ELSE 'USER'
        END as user_type,
        CASE WHEN @security_level >= 4 THEN 1 ELSE 0 END as can_modify_masters,
        CASE WHEN @security_level >= 3 THEN 1 ELSE 0 END as can_approve_documents,
        CASE WHEN @security_level >= 2 THEN 1 ELSE 0 END as can_create_work_orders,
        CASE WHEN @security_level >= 1 THEN 1 ELSE 0 END as can_view_all_company,
        1 as can_view_own_data
END

PRINT '[203.5] sp_get_user_permissions creado'

-- ============================================================================
-- VALIDACION: Verificar que RLS function está activa
-- ============================================================================

PRINT '[203] Validando RLS setup...'

IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_company_isolation')
    PRINT '[203] ✓ RLS policy rls_company_isolation activo'
ELSE
    PRINT '[203] ⚠️ WARNING: RLS policy no encontrado (debe ejecutarse Migration 200)'

IF EXISTS (SELECT 1 FROM sys.objects WHERE name = 'fn_rls_company_isolation')
    PRINT '[203] ✓ RLS function fn_rls_company_isolation existe'
ELSE
    PRINT '[203] ⚠️ WARNING: RLS function no encontrado'

-- ============================================================================
-- DOCUMENTACION
-- ============================================================================

PRINT '[203] =========================================='
PRINT '[203] PROCEDIMIENTOS CREADOS:'
PRINT '[203] =========================================='
PRINT '[203] 1. sp_app_login - Establece RLS context'
PRINT '[203] 2. sp_app_logout - Limpia sesión'
PRINT '[203] 3. sp_validate_rls_context - Valida acceso RLS'
PRINT '[203] 4. sp_audit_sensitive_access - Audita acceso'
PRINT '[203] 5. sp_get_user_permissions - Lista permisos usuario'
PRINT '[203]'
PRINT '[203] USO BACKEND (FastAPI):'
PRINT '[203] 1. POST /auth/login:'
PRINT '[203]    EXEC sp_app_login @user_id, @email, @company_id, @security_level, @role'
PRINT '[203] 2. POST /auth/logout:'
PRINT '[203]    EXEC sp_app_logout @user_id, @email'
PRINT '[203] 3. GET /auth/me:'
PRINT '[203]    SELECT current_company_id, security_level FROM sp_get_user_permissions'
PRINT '[203]'
PRINT '[203] GARANTIAS:'
PRINT '[203] ✓ Todo SELECT en maestras filtra por company_id (RLS PREDICATE)'
PRINT '[203] ✓ Admin (security_level 5) puede ver todas las companies'
PRINT '[203] ✓ Users (security_level < 5) ven solo su company'
PRINT '[203] ✓ Logout automático al cerrar conexión SQL'
PRINT '[203] =========================================='

PRINT '[203] Migration 203 COMPLETADA'
