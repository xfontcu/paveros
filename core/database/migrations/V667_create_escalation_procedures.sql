-- ============================================================================
-- V667: Create Escalation Procedures (Token Cascade)
-- ============================================================================
-- SPs para validar y ejecutar escaladas de token
--
-- Duración estimada: 10 min
-- Downtime: NO
-- Reversible: SÍ (DROP PROCEDURE)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V667: Creating Escalation Procedures'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Stored Procedure: sp_verify_escalation_authorization
-- Verifica si un usuario puede escalar a nivel superior
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_verify_escalation_authorization')
BEGIN
    DROP PROCEDURE dome_iam.sp_verify_escalation_authorization
END
GO

CREATE PROCEDURE dome_iam.sp_verify_escalation_authorization
    @staff_id UNIQUEIDENTIFIER,
    @current_token_level VARCHAR(50),
    @requested_token_level VARCHAR(50),
    @company_id UNIQUEIDENTIFIER,
    @department_id UNIQUEIDENTIFIER = NULL,
    @is_authorized BIT OUTPUT,
    @reason NVARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @current_security_level TINYINT
    DECLARE @required_security_level TINYINT
    DECLARE @is_valid_path BIT = 0

    -- Validar ruta de escalada (DEPTO→COMPANY→GROUP)
    IF @current_token_level = 'DEPTO' AND @requested_token_level = 'COMPANY'
        SET @is_valid_path = 1
    ELSE IF @current_token_level = 'COMPANY' AND @requested_token_level = 'GROUP'
        SET @is_valid_path = 1

    IF @is_valid_path = 0
    BEGIN
        SET @is_authorized = 0
        SET @reason = CONCAT('Escalada inválida: ', @current_token_level, ' → ', @requested_token_level)
        RETURN
    END

    -- Obtener security_level actual del usuario
    SELECT @current_security_level = r.security_level
    FROM dome_iam_holding.user_roles ur
    JOIN dome_iam_holding.roles r ON ur.role_id = r.id
    WHERE ur.user_id = (
        SELECT id FROM dome_iam_holding.users WHERE staff_id = @staff_id
    )
    AND ur.is_active = 1

    IF @current_security_level IS NULL
    BEGIN
        SET @is_authorized = 0
        SET @reason = 'Usuario sin rol activo'
        RETURN
    END

    -- Verificar security_level requerido para escalada
    SET @required_security_level = CASE @requested_token_level
        WHEN 'COMPANY' THEN 3  -- SUPERVISION level
        WHEN 'GROUP' THEN 5    -- SOVEREIGN level
        ELSE 1
    END

    IF @current_security_level < @required_security_level
    BEGIN
        SET @is_authorized = 0
        SET @reason = CONCAT('Security level insuficiente: ', @current_security_level, ' < ', @required_security_level)
        RETURN
    END

    -- Verificar que usuario está en la company solicitada
    DECLARE @user_company_id UNIQUEIDENTIFIER
    SELECT @user_company_id = company_id
    FROM dome_iam_holding.users
    WHERE staff_id = @staff_id AND is_active = 1

    IF @user_company_id != @company_id
    BEGIN
        SET @is_authorized = 0
        SET @reason = 'Usuario no pertenece a la empresa solicitada'
        RETURN
    END

    -- Verificar ciclos de delegación
    DECLARE @has_cycle BIT
    EXEC dome_iam.sp_check_delegation_cycles @staff_id, @staff_id, @has_cycle OUTPUT
    IF @has_cycle = 1
    BEGIN
        SET @is_authorized = 0
        SET @reason = 'Ciclo detectado en cadena de delegación'
        RETURN
    END

    -- Autorización OK
    SET @is_authorized = 1
    SET @reason = 'Autorizado'
END
GO

PRINT 'Created stored procedure dome_iam.sp_verify_escalation_authorization'
GO

-- ============================================================================
-- Stored Procedure: sp_create_escalation_delegation
-- Crea una entrada de delegación cuando usuario escala
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_create_escalation_delegation')
BEGIN
    DROP PROCEDURE dome_iam.sp_create_escalation_delegation
END
GO

CREATE PROCEDURE dome_iam.sp_create_escalation_delegation
    @delegator_user_id UNIQUEIDENTIFIER,
    @delegator_token_level VARCHAR(50),
    @delegatee_token_level VARCHAR(50),
    @scope_company_id UNIQUEIDENTIFIER,
    @scope_department_id UNIQUEIDENTIFIER = NULL,
    @valid_until DATETIME2,
    @new_delegation_id UNIQUEIDENTIFIER OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    SET XACT_ABORT ON

    BEGIN TRANSACTION

    -- Insertar nueva delegación
    SET @new_delegation_id = NEWID()

    INSERT INTO dome_iam_holding.delegations (
        id, delegator_user_id, delegatee_user_id, delegator_token_level, delegatee_token_level,
        scope_company_id, scope_department_id, valid_from, valid_until, is_active,
        created_at, created_by
    )
    VALUES (
        @new_delegation_id,
        @delegator_user_id,
        @delegator_user_id,  -- Mismo usuario, escalando nivel de token
        @delegator_token_level,
        @delegatee_token_level,
        @scope_company_id,
        @scope_department_id,
        GETUTCDATE(),
        @valid_until,
        1,
        GETUTCDATE(),
        @delegator_user_id
    )

    -- Auditar en login_attempts como escalación
    INSERT INTO dome_iam_holding.login_attempts (
        email, ip_address, success, failure_reason, attempted_at, staff_id,
        created_at, created_by
    )
    SELECT
        email, NULL, 1, CONCAT('ESCALATE: ', @delegator_token_level, ' → ', @delegatee_token_level),
        GETUTCDATE(), staff_id, GETUTCDATE(), email
    FROM dome_iam_holding.users
    WHERE id = @delegator_user_id

    COMMIT TRANSACTION
END
GO

PRINT 'Created stored procedure dome_iam.sp_create_escalation_delegation'
GO

-- ============================================================================
-- Stored Procedure: sp_revoke_delegation
-- Revoca una delegación activa (atomic operation)
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_revoke_delegation')
BEGIN
    DROP PROCEDURE dome_iam.sp_revoke_delegation
END
GO

CREATE PROCEDURE dome_iam.sp_revoke_delegation
    @delegation_id UNIQUEIDENTIFIER,
    @revoked_by UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON
    SET XACT_ABORT ON

    BEGIN TRANSACTION

    UPDATE dome_iam_holding.delegations
    SET is_active = 0, modified_at = GETUTCDATE(), modified_by = @revoked_by
    WHERE id = @delegation_id

    -- Auditar revocación
    INSERT INTO dome_iam_holding.login_attempts (
        email, success, failure_reason, attempted_at, created_at
    )
    VALUES (
        (SELECT TOP 1 email FROM dome_iam_holding.users WHERE id = @revoked_by),
        1,
        CONCAT('REVOKE: delegation_id=', CAST(@delegation_id AS VARCHAR(36))),
        GETUTCDATE(),
        GETUTCDATE()
    )

    COMMIT TRANSACTION
END
GO

PRINT 'Created stored procedure dome_iam.sp_revoke_delegation'
GO

PRINT ''
PRINT '=========================================='
PRINT 'V667: Escalation Procedures Created'
PRINT '=========================================='
GO
