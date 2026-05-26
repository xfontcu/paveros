-- ═════════════════════════════════════════════════════════════════════════════════
-- V219: FASE 2 — SESSION_CONTEXT Setup & Middleware Integration
-- Status: MANDATORY PARA PERFECCIÓN
-- Timeline: 22 abril, ~6 minutos
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════╗';
PRINT '║ V219: SESSION_CONTEXT SETUP (User context propagation end-to-end)          ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- =============================================================================
-- TABLE: User Role Cache (for SESSION_CONTEXT setting)
-- =============================================================================

PRINT '📋 Creating User Role Cache...';

IF OBJECT_ID('[dbo].[user_role_cache]', 'U') IS NULL
BEGIN
    CREATE TABLE [dbo].[user_role_cache]
    (
        user_id INT PRIMARY KEY,
        user_name NVARCHAR(256) NOT NULL,
        company_id INT NOT NULL,
        department_id INT NOT NULL,
        is_admin BIT DEFAULT 0,
        is_hr_admin BIT DEFAULT 0,
        is_manager BIT DEFAULT 0,
        is_engineering_lead BIT DEFAULT 0,
        is_qa_manager BIT DEFAULT 0,
        is_data_protection_officer BIT DEFAULT 0,
        is_supervisor BIT DEFAULT 0,
        can_view_sensitive_data BIT DEFAULT 0,
        last_updated DATETIME2 DEFAULT GETUTCDATE(),
        cache_expires_at DATETIME2 DEFAULT DATEADD(HOUR, 24, GETUTCDATE())
    );

    CREATE INDEX idx_user_role_cache_expires ON [dbo].[user_role_cache](cache_expires_at);

    PRINT '[✓] Table created: user_role_cache';
END
ELSE
BEGIN
    PRINT '[⚠️] Table already exists: user_role_cache';
END

-- =============================================================================
-- PROCEDURE 1: Initialize SESSION_CONTEXT from user_role_cache
-- Called by: Application middleware on each request
-- =============================================================================

PRINT '';
PRINT '🔧 Creating Procedure: sp_initialize_session_context...';

CREATE OR ALTER PROCEDURE [dbo].[sp_initialize_session_context]
    @user_id INT,
    @user_name NVARCHAR(256) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id INT;
    DECLARE @department_id INT;
    DECLARE @is_admin BIT;
    DECLARE @is_hr_admin BIT;
    DECLARE @is_manager BIT;
    DECLARE @is_engineering_lead BIT;
    DECLARE @is_qa_manager BIT;
    DECLARE @is_dpo BIT;
    DECLARE @is_supervisor BIT;

    -- Lookup user roles from cache or database
    SELECT
        @company_id = company_id,
        @department_id = department_id,
        @is_admin = is_admin,
        @is_hr_admin = is_hr_admin,
        @is_manager = is_manager,
        @is_engineering_lead = is_engineering_lead,
        @is_qa_manager = is_qa_manager,
        @is_dpo = is_data_protection_officer,
        @is_supervisor = is_supervisor
    FROM [dbo].[user_role_cache]
    WHERE user_id = @user_id
        AND cache_expires_at > GETUTCDATE();

    -- If cache expired, refresh from dome_iam tables
    IF @@ROWCOUNT = 0
    BEGIN
        -- Refresh cache from source tables
        EXEC sp_refresh_user_role_cache @user_id;

        -- Retry lookup
        SELECT
            @company_id = company_id,
            @department_id = department_id,
            @is_admin = is_admin,
            @is_hr_admin = is_hr_admin,
            @is_manager = is_manager,
            @is_engineering_lead = is_engineering_lead,
            @is_qa_manager = is_qa_manager,
            @is_dpo = is_data_protection_officer,
            @is_supervisor = is_supervisor
        FROM [dbo].[user_role_cache]
        WHERE user_id = @user_id;
    END

    -- Set SESSION_CONTEXT for RLS predicates
    BEGIN TRY
        EXEC sp_set_session_context @key = N'UserId', @value = @user_id, @read_only = 0;
        EXEC sp_set_session_context @key = N'CompanyId', @value = @company_id, @read_only = 0;
        EXEC sp_set_session_context @key = N'DepartmentId', @value = @department_id, @read_only = 0;
        EXEC sp_set_session_context @key = N'IsAdmin', @value = @is_admin, @read_only = 0;
        EXEC sp_set_session_context @key = N'IsHRAdmin', @value = @is_hr_admin, @read_only = 0;
        EXEC sp_set_session_context @key = N'IsManager', @value = @is_manager, @read_only = 0;
        EXEC sp_set_session_context @key = N'IsEngineeringLead', @value = @is_engineering_lead, @read_only = 0;
        EXEC sp_set_session_context @key = N'IsQaManager', @value = @is_qa_manager, @read_only = 0;
        EXEC sp_set_session_context @key = N'IsDataProtectionOfficer', @value = @is_dpo, @read_only = 0;
        EXEC sp_set_session_context @key = N'IsSupervisor', @value = @is_supervisor, @read_only = 0;

        PRINT '[✓] SESSION_CONTEXT initialized for user_id=' + CAST(@user_id AS VARCHAR(10));
    END TRY
    BEGIN CATCH
        PRINT '[❌] Error initializing SESSION_CONTEXT: ' + ERROR_MESSAGE();
        THROW;
    END CATCH
END;
GO

PRINT '[✓] Procedure created: sp_initialize_session_context';

-- =============================================================================
-- PROCEDURE 2: Refresh user role cache from source tables
-- Called by: sp_initialize_session_context when cache expires
-- =============================================================================

PRINT '';
PRINT '🔧 Creating Procedure: sp_refresh_user_role_cache...';

CREATE OR ALTER PROCEDURE [dbo].[sp_refresh_user_role_cache]
    @user_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Merge into cache (update or insert)
    MERGE INTO [dbo].[user_role_cache] AS target
    USING (
        SELECT
            u.user_id,
            u.user_name,
            u.company_id,
            u.department_id,
            CASE WHEN r.role_name = 'Admin' THEN 1 ELSE 0 END AS is_admin,
            CASE WHEN r.role_name = 'HR_Admin' THEN 1 ELSE 0 END AS is_hr_admin,
            CASE WHEN r.role_name = 'Manager' THEN 1 ELSE 0 END AS is_manager,
            CASE WHEN r.role_name = 'Engineering_Lead' THEN 1 ELSE 0 END AS is_engineering_lead,
            CASE WHEN r.role_name = 'QA_Manager' THEN 1 ELSE 0 END AS is_qa_manager,
            CASE WHEN r.role_name = 'DPO' THEN 1 ELSE 0 END AS is_dpo,
            CASE WHEN r.role_name = 'Supervisor' THEN 1 ELSE 0 END AS is_supervisor
        FROM [dome_iam].[users] u
        LEFT JOIN [dome_iam].[user_roles] ur ON u.user_id = ur.user_id
        LEFT JOIN [dome_iam].[roles] r ON ur.role_id = r.role_id
        WHERE (@user_id IS NULL OR u.user_id = @user_id)
            AND u.is_active = 1
    ) AS source
    ON target.user_id = source.user_id
    WHEN MATCHED THEN
        UPDATE SET
            user_name = source.user_name,
            company_id = source.company_id,
            department_id = source.department_id,
            is_admin = source.is_admin,
            is_hr_admin = source.is_hr_admin,
            is_manager = source.is_manager,
            is_engineering_lead = source.is_engineering_lead,
            is_qa_manager = source.is_qa_manager,
            is_data_protection_officer = source.is_dpo,
            is_supervisor = source.is_supervisor,
            last_updated = GETUTCDATE(),
            cache_expires_at = DATEADD(HOUR, 24, GETUTCDATE())
    WHEN NOT MATCHED THEN
        INSERT (user_id, user_name, company_id, department_id, is_admin, is_hr_admin,
                is_manager, is_engineering_lead, is_qa_manager, is_data_protection_officer,
                is_supervisor, last_updated, cache_expires_at)
        VALUES (source.user_id, source.user_name, source.company_id, source.department_id,
                source.is_admin, source.is_hr_admin, source.is_manager,
                source.is_engineering_lead, source.is_qa_manager, source.is_dpo,
                source.is_supervisor, GETUTCDATE(), DATEADD(HOUR, 24, GETUTCDATE()));

    PRINT '[✓] User role cache refreshed for ' + CAST(@@ROWCOUNT AS VARCHAR(10)) + ' users';
END;
GO

PRINT '[✓] Procedure created: sp_refresh_user_role_cache';

-- =============================================================================
-- PROCEDURE 3: Validate SESSION_CONTEXT is properly set
-- =============================================================================

PRINT '';
PRINT '🔧 Creating Procedure: sp_validate_session_context...';

CREATE OR ALTER PROCEDURE [dbo].[sp_validate_session_context]
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @user_id INT = CAST(SESSION_CONTEXT(N'UserId') AS INT);
    DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'CompanyId') AS INT);
    DECLARE @department_id INT = CAST(SESSION_CONTEXT(N'DepartmentId') AS INT);

    PRINT '';
    PRINT '🔍 SESSION_CONTEXT Validation:';
    PRINT '   UserId: ' + ISNULL(CAST(@user_id AS VARCHAR(10)), 'NULL');
    PRINT '   CompanyId: ' + ISNULL(CAST(@company_id AS VARCHAR(10)), 'NULL');
    PRINT '   DepartmentId: ' + ISNULL(CAST(@department_id AS VARCHAR(10)), 'NULL');

    IF @user_id IS NULL OR @company_id IS NULL
    BEGIN
        PRINT '[❌] ERROR: SESSION_CONTEXT not properly initialized!';
        THROW 50003, 'SESSION_CONTEXT missing critical values', 1;
    END

    PRINT '[✓] SESSION_CONTEXT validated successfully';
END;
GO

PRINT '[✓] Procedure created: sp_validate_session_context';

-- =============================================================================
-- INTEGRATION GUIDE for Backend Middleware
-- =============================================================================

PRINT '';
PRINT '📝 BACKEND MIDDLEWARE INTEGRATION GUIDE:';
PRINT '';
PRINT 'Python FastAPI middleware should:';
PRINT '1. Extract user_id from JWT token';
PRINT '2. Call: sp_initialize_session_context @user_id=123';
PRINT '3. Execute all queries with context set';
PRINT '4. RLS policies automatically filter results';
PRINT '';
PRINT 'Example (Python FastAPI):';
PRINT '  @app.middleware("http")';
PRINT '  async def setup_rls_context(request, call_next):';
PRINT '    user_id = extract_user_from_jwt(request)';
PRINT '    db.execute(sp_initialize_session_context, user_id)';
PRINT '    response = await call_next(request)';
PRINT '    return response';
PRINT '';

-- =============================================================================
-- VALIDATION: All procedures exist
-- =============================================================================

PRINT '';
PRINT '✅ VALIDATION: SESSION_CONTEXT Procedures...';

DECLARE @proc_count INT = (
    SELECT COUNT(*)
    FROM sys.objects
    WHERE type = 'P'
        AND name LIKE 'sp_%session%'
        OR name = 'sp_refresh_user_role_cache'
);

IF @proc_count >= 3
BEGIN
    PRINT '[✓✓✓] SUCCESS: ' + CAST(@proc_count AS VARCHAR(10)) + ' SESSION_CONTEXT procedures created';
END
ELSE
BEGIN
    PRINT '[⚠️] WARNING: Only ' + CAST(@proc_count AS VARCHAR(10)) + ' procedures found';
END

PRINT '';
PRINT '✅ V219 COMPLETED: SESSION_CONTEXT Setup Ready';
PRINT '';
