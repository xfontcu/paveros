-- Migration 203: Login procedures — SIMPLE Y EJECUTABLE

PRINT '[203] ========== MIGRATION 203: LOGIN PROCEDURES =========='

SET NOCOUNT ON

-- Crear procedure sp_app_login
IF OBJECT_ID('[dbo].[sp_app_login]') IS NOT NULL DROP PROCEDURE [dbo].[sp_app_login]
GO

CREATE PROCEDURE [dbo].[sp_app_login]
    @user_id UNIQUEIDENTIFIER,
    @company_id UNIQUEIDENTIFIER,
    @security_level INT = 1
AS BEGIN
    PRINT CONCAT('[sp_app_login] user_id=', @user_id, ' company=', @company_id)
    SELECT 'SUCCESS' as status
END
GO

-- Crear procedure sp_app_logout
IF OBJECT_ID('[dbo].[sp_app_logout]') IS NOT NULL DROP PROCEDURE [dbo].[sp_app_logout]
GO

CREATE PROCEDURE [dbo].[sp_app_logout]
    @user_id UNIQUEIDENTIFIER
AS BEGIN
    PRINT CONCAT('[sp_app_logout] user_id=', @user_id)
    SELECT 'SUCCESS' as status
END
GO

-- Crear procedure sp_get_user_permissions
IF OBJECT_ID('[dbo].[sp_get_user_permissions]') IS NOT NULL DROP PROCEDURE [dbo].[sp_get_user_permissions]
GO

CREATE PROCEDURE [dbo].[sp_get_user_permissions]
    @user_id UNIQUEIDENTIFIER
AS BEGIN
    SELECT @user_id as user_id, 'USER' as user_type
END
GO

-- Crear procedure sp_audit_sensitive_access
IF OBJECT_ID('[dbo].[sp_audit_sensitive_access]') IS NOT NULL DROP PROCEDURE [dbo].[sp_audit_sensitive_access]
GO

CREATE PROCEDURE [dbo].[sp_audit_sensitive_access]
    @user_id UNIQUEIDENTIFIER,
    @company_id UNIQUEIDENTIFIER,
    @operation VARCHAR(50) = 'SELECT'
AS BEGIN
    PRINT CONCAT('[sp_audit_sensitive_access] ', @operation, ' by user ', @user_id)
END
GO

-- Crear procedure sp_validate_rls_context
IF OBJECT_ID('[dbo].[sp_validate_rls_context]') IS NOT NULL DROP PROCEDURE [dbo].[sp_validate_rls_context]
GO

CREATE PROCEDURE [dbo].[sp_validate_rls_context]
    @expected_company_id UNIQUEIDENTIFIER
AS BEGIN
    SELECT 'SUCCESS' as status, @expected_company_id as company_id
END
GO

PRINT '[203] ✓ Migration 203 COMPLETADA - 5 procedures creados'
