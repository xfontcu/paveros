-- ============================================================================
-- V669: Create Cascaded Token Generation SP
-- ============================================================================
-- SP para generar token con cascada (incluye delegación info)
--
-- Duración estimada: 5 min
-- Downtime: NO
-- Reversible: SÍ (DROP PROCEDURE)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V669: Creating Cascaded Token SP'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Stored Procedure: sp_get_token_claims_with_cascada
-- Obtiene claims para token incluyendo cascada info
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_get_token_claims_with_cascada')
BEGIN
    DROP PROCEDURE dome_iam.sp_get_token_claims_with_cascada
END
GO

CREATE PROCEDURE dome_iam.sp_get_token_claims_with_cascada
    @staff_id UNIQUEIDENTIFIER,
    @requested_token_level VARCHAR(50)  -- DEPTO, COMPANY, GROUP
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @user_id UNIQUEIDENTIFIER
    DECLARE @company_id UNIQUEIDENTIFIER
    DECLARE @department_id UNIQUEIDENTIFIER
    DECLARE @role_code VARCHAR(50)
    DECLARE @security_level TINYINT
    DECLARE @delegated_from UNIQUEIDENTIFIER
    DECLARE @escalation_chain NVARCHAR(MAX)
    DECLARE @permissions_json NVARCHAR(MAX)

    -- Obtener user_id desde staff_id
    SELECT @user_id = id, @company_id = company_id
    FROM dome_iam_holding.users
    WHERE staff_id = @staff_id AND is_active = 1

    IF @user_id IS NULL
    BEGIN
        RAISERROR('User not found or inactive', 16, 1)
        RETURN
    END

    -- Obtener rol y security_level
    SELECT TOP 1
        @role_code = r.role_code,
        @security_level = r.security_level
    FROM dome_iam_holding.user_roles ur
    JOIN dome_iam_holding.roles r ON ur.role_id = r.id
    WHERE ur.user_id = @user_id
      AND ur.is_active = 1

    IF @role_code IS NULL
        SET @role_code = 'ROL01'  -- Fallback

    -- Obtener permisos
    SELECT @permissions_json = JSON_QUERY(
        (
            SELECT permission_code
            FROM dome_iam_holding.role_permissions rp
            JOIN dome_iam_holding.permissions p ON rp.permission_id = p.id
            JOIN dome_iam_holding.roles r ON rp.role_id = r.id
            WHERE r.role_code = @role_code
              AND rp.role_id = (SELECT role_id FROM dome_iam_holding.user_roles WHERE user_id = @user_id AND is_active = 1)
            FOR JSON PATH
        )
    )

    -- Obtener department_id si el token es DEPTO
    IF @requested_token_level = 'DEPTO'
    BEGIN
        SELECT @department_id = department_id
        FROM box00_adn.staff
        WHERE id = @staff_id
    END

    -- Obtener escalation chain (delegaciones activas)
    SELECT @delegated_from = delegator_user_id,
           @escalation_chain = JSON_QUERY(
               (
                   SELECT CONCAT(delegator_user_id, ' → ', delegatee_user_id)
                   FROM dome_iam_holding.delegations
                   WHERE delegatee_user_id = @user_id
                     AND is_active = 1
                     AND valid_from <= GETUTCDATE()
                     AND valid_until >= GETUTCDATE()
                   FOR JSON PATH
               )
           )
    FROM dome_iam_holding.delegations
    WHERE delegatee_user_id = @user_id
      AND is_active = 1
      AND valid_from <= GETUTCDATE()
      AND valid_until >= GETUTCDATE()

    -- Retornar claims
    SELECT
        @user_id AS user_id,
        @staff_id AS staff_id,
        @company_id AS company_id,
        @department_id AS department_id,
        @requested_token_level AS token_level,
        @role_code AS role_code,
        @security_level AS security_level,
        @delegated_from AS delegated_from,
        @escalation_chain AS escalation_chain,
        @permissions_json AS permissions,
        DATEADD(HOUR, 8, GETUTCDATE()) AS exp  -- 8 hora TTL
END
GO

PRINT 'Created stored procedure dome_iam.sp_get_token_claims_with_cascada'
GO

PRINT ''
PRINT '=========================================='
PRINT 'V669: Cascaded Token SP Created'
PRINT '=========================================='
GO
