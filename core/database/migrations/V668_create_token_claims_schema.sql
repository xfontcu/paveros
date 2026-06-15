-- ============================================================================
-- V668: Create Extended Token Claims Schema
-- ============================================================================
-- Tabla para guardar claims extendidos del JWT (cascada info)
--
-- Duración estimada: 5 min
-- Downtime: NO
-- Reversible: SÍ (DROP TABLE)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V668: Creating Token Claims Schema'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Tabla: dome_iam.token_claims_audit
-- Auditoría de tokens emitidos (para debugging + validación cascada)
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'token_claims_audit')
BEGIN
    CREATE TABLE dome_iam.token_claims_audit (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),

        -- Identidad
        staff_id UNIQUEIDENTIFIER NOT NULL,
        email NVARCHAR(255) NOT NULL,

        -- Token level (DEPTO, COMPANY, GROUP)
        token_level VARCHAR(50) NOT NULL,

        -- Contexto
        company_id UNIQUEIDENTIFIER NOT NULL,
        department_id UNIQUEIDENTIFIER NULL,

        -- Cascada info
        delegated_from UNIQUEIDENTIFIER NULL,  -- Usuario que delegó autoridad
        escalation_chain NVARCHAR(MAX) NULL,   -- JSON array de UIDs en la cadena

        -- Permisos del token
        permissions_snapshot NVARCHAR(MAX) NULL,  -- JSON array de códigos de permiso
        security_level TINYINT NOT NULL,
        role_code VARCHAR(50) NOT NULL,

        -- JWT claims
        jti VARCHAR(100) NOT NULL UNIQUE,  -- JWT ID (token único)
        iss VARCHAR(100) NOT NULL DEFAULT 'PaverOS',  -- Issuer
        aud VARCHAR(100) NOT NULL DEFAULT 'PaverOS-API',  -- Audience
        iat DATETIME2 NOT NULL,  -- Issued at
        exp DATETIME2 NOT NULL,  -- Expires at
        nbf DATETIME2 NOT NULL,  -- Not before

        -- Auditoría
        created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        revoked_at DATETIME2 NULL,
        revoke_reason VARCHAR(255) NULL,

        CONSTRAINT CK_token_level CHECK (token_level IN ('DEPTO', 'COMPANY', 'GROUP'))
    )

    CREATE NONCLUSTERED INDEX IX_token_claims_audit_staff
        ON dome_iam.token_claims_audit(staff_id, created_at DESC)

    CREATE NONCLUSTERED INDEX IX_token_claims_audit_jti
        ON dome_iam.token_claims_audit(jti)

    CREATE NONCLUSTERED INDEX IX_token_claims_audit_exp
        ON dome_iam.token_claims_audit(exp)

    PRINT 'Created table dome_iam.token_claims_audit'
END
GO

-- ============================================================================
-- Stored Procedure: sp_log_token_claim
-- Registra emisión de token para auditoría + debugging
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_log_token_claim')
BEGIN
    DROP PROCEDURE dome_iam.sp_log_token_claim
END
GO

CREATE PROCEDURE dome_iam.sp_log_token_claim
    @staff_id UNIQUEIDENTIFIER,
    @email NVARCHAR(255),
    @token_level VARCHAR(50),
    @company_id UNIQUEIDENTIFIER,
    @department_id UNIQUEIDENTIFIER,
    @delegated_from UNIQUEIDENTIFIER,
    @escalation_chain NVARCHAR(MAX),
    @permissions_json NVARCHAR(MAX),
    @security_level TINYINT,
    @role_code VARCHAR(50),
    @jti VARCHAR(100),
    @exp DATETIME2
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO dome_iam.token_claims_audit (
        staff_id, email, token_level, company_id, department_id,
        delegated_from, escalation_chain, permissions_snapshot,
        security_level, role_code, jti, iat, exp, nbf
    )
    VALUES (
        @staff_id, @email, @token_level, @company_id, @department_id,
        @delegated_from, @escalation_chain, @permissions_json,
        @security_level, @role_code, @jti, GETUTCDATE(), @exp, GETUTCDATE()
    )
END
GO

PRINT 'Created stored procedure dome_iam.sp_log_token_claim'
GO

-- ============================================================================
-- Stored Procedure: sp_revoke_token_claims
-- Revoca tokens de un usuario (e.g., cuando se desactiva)
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_revoke_token_claims')
BEGIN
    DROP PROCEDURE dome_iam.sp_revoke_token_claims
END
GO

CREATE PROCEDURE dome_iam.sp_revoke_token_claims
    @staff_id UNIQUEIDENTIFIER,
    @reason VARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON
    SET XACT_ABORT ON

    BEGIN TRANSACTION

    UPDATE dome_iam.token_claims_audit
    SET revoked_at = GETUTCDATE(), revoke_reason = @reason
    WHERE staff_id = @staff_id
      AND revoked_at IS NULL
      AND exp >= GETUTCDATE()

    -- Revocar también todas las delegations del usuario
    UPDATE dome_iam_holding.delegations
    SET is_active = 0, modified_at = GETUTCDATE(), modified_by = @staff_id
    WHERE delegatee_user_id = @staff_id OR delegator_user_id = @staff_id

    COMMIT TRANSACTION
END
GO

PRINT 'Created stored procedure dome_iam.sp_revoke_token_claims'
GO

PRINT ''
PRINT '=========================================='
PRINT 'V668: Token Claims Schema Created'
PRINT '=========================================='
GO
