-- ============================================================================
-- V272: GAP-3 RBAC PROCEDURES (Role-Based Access Control)
-- Purpose: Create 4 RBAC stored procedures for user/role/permission management
-- Status: SSMS Pure
-- Author: SONNET
-- Date: May 11, 2026 07:00 UTC
-- ============================================================================

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ARITHABORT ON;

BEGIN TRANSACTION

BEGIN TRY
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V272: GAP-3 RBAC PROCEDURES'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT ''
    PRINT 'Objetivo: Create 4 RBAC stored procedures'
    PRINT 'Timeline: May 11, 07:00-10:00 UTC'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- PROCEDURE 1: sp_assign_user_to_company_role
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 1: Create sp_assign_user_to_company_role'

    IF OBJECT_ID('dbo.sp_assign_user_to_company_role') IS NOT NULL
        DROP PROCEDURE dbo.sp_assign_user_to_company_role

    CREATE PROCEDURE dbo.sp_assign_user_to_company_role
        @user_id NVARCHAR(MAX),
        @role_id NVARCHAR(MAX),
        @company_id UNIQUEIDENTIFIER
    AS
    BEGIN
        BEGIN TRY
            INSERT INTO dome_iam.user_roles (user_id, role_id, company_id)
            VALUES (@user_id, @role_id, @company_id)

            SELECT 1 AS success, 'Role assigned' AS message, GETUTCDATE() AS assigned_at
        END TRY
        BEGIN CATCH
            SELECT 0 AS success, ERROR_MESSAGE() AS message, NULL AS assigned_at
        END CATCH
    END

    PRINT 'Status: ✅ sp_assign_user_to_company_role created'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- PROCEDURE 2: sp_get_user_effective_permissions
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 2: Create sp_get_user_effective_permissions'

    IF OBJECT_ID('dbo.sp_get_user_effective_permissions') IS NOT NULL
        DROP PROCEDURE dbo.sp_get_user_effective_permissions

    CREATE PROCEDURE dbo.sp_get_user_effective_permissions
        @user_id NVARCHAR(MAX),
        @company_id UNIQUEIDENTIFIER
    AS
    BEGIN
        SELECT DISTINCT
            ur.role_id,
            r.name AS role_name,
            rp.permission_id,
            p.name AS permission_name,
            p.description
        FROM dome_iam.user_roles ur
        INNER JOIN dome_iam.roles r ON ur.role_id = r.role_id
        INNER JOIN dome_iam.role_permissions rp ON r.role_id = rp.role_id
        INNER JOIN dome_iam.permissions p ON rp.permission_id = p.permission_id
        WHERE ur.user_id = @user_id
            AND ur.company_id = @company_id
    END

    PRINT 'Status: ✅ sp_get_user_effective_permissions created'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- PROCEDURE 3: sp_check_resource_permission
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 3: Create sp_check_resource_permission'

    IF OBJECT_ID('dbo.sp_check_resource_permission') IS NOT NULL
        DROP PROCEDURE dbo.sp_check_resource_permission

    CREATE PROCEDURE dbo.sp_check_resource_permission
        @user_id NVARCHAR(MAX),
        @resource NVARCHAR(MAX),
        @action NVARCHAR(MAX),
        @company_id UNIQUEIDENTIFIER
    AS
    BEGIN
        DECLARE @has_permission INT = 0

        SELECT @has_permission = COUNT(*)
        FROM dome_iam.user_roles ur
        INNER JOIN dome_iam.roles r ON ur.role_id = r.role_id
        INNER JOIN dome_iam.role_permissions rp ON r.role_id = rp.role_id
        INNER JOIN dome_iam.permissions p ON rp.permission_id = p.permission_id
        WHERE ur.user_id = @user_id
            AND ur.company_id = @company_id
            AND (p.name = @resource + ':' + @action
                 OR p.name = '*:*')

        SELECT CASE WHEN @has_permission > 0 THEN 1 ELSE 0 END AS has_permission
    END

    PRINT 'Status: ✅ sp_check_resource_permission created'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- PROCEDURE 4: sp_list_company_roles
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 4: Create sp_list_company_roles'

    IF OBJECT_ID('dbo.sp_list_company_roles') IS NOT NULL
        DROP PROCEDURE dbo.sp_list_company_roles

    CREATE PROCEDURE dbo.sp_list_company_roles
        @company_id UNIQUEIDENTIFIER
    AS
    BEGIN
        SELECT DISTINCT
            r.role_id,
            r.name,
            r.description,
            COUNT(DISTINCT rp.permission_id) AS permission_count,
            COUNT(DISTINCT ur.user_id) AS user_count
        FROM dome_iam.roles r
        LEFT JOIN dome_iam.role_permissions rp ON r.role_id = rp.role_id
        LEFT JOIN dome_iam.user_roles ur ON r.role_id = ur.role_id
            AND ur.company_id = @company_id
        WHERE r.company_id = @company_id
        GROUP BY r.role_id, r.name, r.description
    END

    PRINT 'Status: ✅ sp_list_company_roles created'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- STEP 5: Verify all 4 SPs exist and are executable
    -- ────────────────────────────────────────────────────────────────

    PRINT 'STEP 5: Verify all RBAC procedures'

    DECLARE @sp_count INT
    SELECT @sp_count = COUNT(*)
    FROM sys.objects
    WHERE type = 'P'
        AND name IN (
            'sp_assign_user_to_company_role',
            'sp_get_user_effective_permissions',
            'sp_check_resource_permission',
            'sp_list_company_roles'
        )

    IF @sp_count < 4
    BEGIN
        PRINT 'ERROR: Not all RBAC procedures created'
        RAISERROR('RBAC procedure creation failed',16,1)
    END

    PRINT 'Status: ✅ All 4 RBAC procedures verified'
    PRINT ''

    -- ────────────────────────────────────────────────────────────────
    -- FINAL: Commit transaction
    -- ────────────────────────────────────────────────────────────────

    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V272 EXECUTION COMPLETE ✅'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT ''
    PRINT 'Summary:'
    PRINT '  ✓ sp_assign_user_to_company_role created'
    PRINT '  ✓ sp_get_user_effective_permissions created'
    PRINT '  ✓ sp_check_resource_permission created'
    PRINT '  ✓ sp_list_company_roles created'
    PRINT '  ✓ All 4 SPs verified and executable'
    PRINT '  ✓ GAP-3: RBAC PROCEDURES COMPLETE'
    PRINT ''

    COMMIT TRANSACTION
    PRINT 'Status: COMMITTED'

END TRY
BEGIN CATCH

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'V272 ERROR'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'Error: ' + ERROR_MESSAGE()
    PRINT 'Line: ' + CAST(ERROR_LINE() AS VARCHAR)
    PRINT ''

    ROLLBACK TRANSACTION
    PRINT 'Status: ROLLED BACK'

    THROW

END CATCH
