-- ============================================================================
-- V666: Create Delegation Infrastructure (Cascada de Autoridad)
-- ============================================================================
-- Crea estructura base para cascada token: Operario → Supervisor → Director
-- Tablas: delegations_pending, token_level_enum
--
-- Duración estimada: 10 min
-- Downtime: NO
-- Reversible: SÍ (DROP TABLE)
-- ============================================================================

USE [PaverBD]
GO

PRINT '=========================================='
PRINT 'V666: Creating Delegation Infrastructure'
PRINT 'Timestamp: ' + CONVERT(VARCHAR, GETUTCDATE(), 121)
PRINT '=========================================='
GO

-- ============================================================================
-- Tabla: dome_iam.delegations_pending
-- Almacena solicitudes de escalada pendientes (opcional, para auditoría)
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'delegations_pending')
BEGIN
    CREATE TABLE dome_iam.delegations_pending (
        id UNIQUEIDENTIFIER NOT NULL PRIMARY KEY DEFAULT NEWID(),

        -- Quién pide escalar
        from_staff_id UNIQUEIDENTIFIER NOT NULL,
        from_token_level VARCHAR(50) NOT NULL,  -- DEPTO, COMPANY, GROUP

        -- A qué nivel quiere escalar
        to_token_level VARCHAR(50) NOT NULL,

        -- Contexto de escalada
        from_company_id UNIQUEIDENTIFIER NOT NULL,
        to_company_id UNIQUEIDENTIFIER NULL,
        from_department_id UNIQUEIDENTIFIER NULL,

        -- Aprobador requerido
        required_approver_security_level TINYINT NOT NULL DEFAULT 3,

        -- Estado
        status VARCHAR(50) NOT NULL DEFAULT 'pending',  -- pending, approved, rejected, expired
        approved_by UNIQUEIDENTIFIER NULL,
        approved_at DATETIME2 NULL,

        -- Auditoría
        created_at DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
        created_by UNIQUEIDENTIFIER NULL,
        valid_until DATETIME2 NOT NULL DEFAULT DATEADD(MINUTE, 15, GETUTCDATE()),  -- 15 min timeout

        CONSTRAINT CK_delegations_pending_levels CHECK (
            from_token_level IN ('DEPTO', 'COMPANY', 'GROUP')
            AND to_token_level IN ('DEPTO', 'COMPANY', 'GROUP')
            AND from_token_level != to_token_level
        )
    )

    CREATE NONCLUSTERED INDEX IX_delegations_pending_from_staff
        ON dome_iam.delegations_pending(from_staff_id, status)

    CREATE NONCLUSTERED INDEX IX_delegations_pending_status
        ON dome_iam.delegations_pending(status, valid_until)

    PRINT 'Created table dome_iam.delegations_pending'
END
GO

-- ============================================================================
-- Tabla: dome_iam.token_level_lookup
-- Referencia de niveles de token (enum)
-- ============================================================================
IF NOT EXISTS (SELECT * FROM sys.tables
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'token_level_lookup')
BEGIN
    CREATE TABLE dome_iam.token_level_lookup (
        id TINYINT NOT NULL PRIMARY KEY,
        token_level VARCHAR(50) NOT NULL UNIQUE,
        description NVARCHAR(255) NOT NULL,
        min_security_level TINYINT NOT NULL,
        can_escalate_to VARCHAR(250) NULL,  -- CSV of levels
        is_active BIT NOT NULL DEFAULT 1
    )

    INSERT INTO dome_iam.token_level_lookup (id, token_level, description, min_security_level, can_escalate_to, is_active)
    VALUES
        (1, 'DEPTO', 'Operario a nivel departamento', 1, 'COMPANY', 1),
        (2, 'COMPANY', 'Supervisor a nivel empresa', 3, 'GROUP', 1),
        (3, 'GROUP', 'Director a nivel grupo (holding)', 5, NULL, 1)

    PRINT 'Created table dome_iam.token_level_lookup'
END
GO

-- ============================================================================
-- Stored Procedure: sp_check_delegation_cycles
-- Verifica que no haya ciclos en delegations (A→B→C→A)
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_check_delegation_cycles')
BEGIN
    DROP PROCEDURE dome_iam.sp_check_delegation_cycles
END
GO

CREATE PROCEDURE dome_iam.sp_check_delegation_cycles
    @delegator_staff_id UNIQUEIDENTIFIER,
    @delegatee_staff_id UNIQUEIDENTIFIER,
    @has_cycle BIT OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    -- CTE recursivo: detectar ciclos desde delegatee hacia delegator
    WITH delegation_chain AS (
        -- Caso base: delegatee delega a...
        SELECT delegatee_staff_id AS current_staff, delegator_staff_id AS next_staff, 1 AS depth
        FROM dome_iam_holding.delegations
        WHERE delegator_staff_id = @delegatee_staff_id
          AND is_active = 1

        UNION ALL

        -- Recursivo: seguir la cadena
        SELECT dc.current_staff, d.delegatee_staff_id, dc.depth + 1
        FROM delegation_chain dc
        JOIN dome_iam_holding.delegations d ON d.delegator_staff_id = dc.next_staff
        WHERE d.is_active = 1
          AND dc.depth < 10  -- Máximo 10 niveles para evitar infinite loop
    )
    SELECT @has_cycle = CASE
        WHEN COUNT(*) > 0 THEN 1
        ELSE 0
    END
    FROM delegation_chain
    WHERE next_staff = @delegator_staff_id
END
GO

PRINT 'Created stored procedure dome_iam.sp_check_delegation_cycles'
GO

-- ============================================================================
-- Stored Procedure: sp_validate_escalation_path
-- Verifica que escalada sea válida (token_level progresión)
-- ============================================================================
IF EXISTS (SELECT * FROM sys.procedures
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'sp_validate_escalation_path')
BEGIN
    DROP PROCEDURE dome_iam.sp_validate_escalation_path
END
GO

CREATE PROCEDURE dome_iam.sp_validate_escalation_path
    @from_token_level VARCHAR(50),
    @to_token_level VARCHAR(50),
    @is_valid BIT OUTPUT,
    @error_message NVARCHAR(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    -- Validar que from_token_level puede escalar a to_token_level
    SELECT @is_valid = CASE
        WHEN @from_token_level = 'DEPTO' AND @to_token_level = 'COMPANY' THEN 1
        WHEN @from_token_level = 'COMPANY' AND @to_token_level = 'GROUP' THEN 1
        ELSE 0
    END

    SET @error_message = CASE @is_valid
        WHEN 1 THEN 'OK'
        ELSE CONCAT('No se puede escalar de ', @from_token_level, ' a ', @to_token_level)
    END
END
GO

PRINT 'Created stored procedure dome_iam.sp_validate_escalation_path'
GO

-- ============================================================================
-- View: v_active_delegations
-- Vista de delegaciones activas (para auditoría)
-- ============================================================================
IF EXISTS (SELECT * FROM sys.views
    WHERE SCHEMA_NAME(schema_id) = 'dome_iam' AND name = 'v_active_delegations')
BEGIN
    DROP VIEW dome_iam.v_active_delegations
END
GO

CREATE VIEW dome_iam.v_active_delegations AS
SELECT
    d.id,
    d.delegator_user_id,
    d.delegatee_user_id,
    d.delegator_token_level,
    d.delegatee_token_level,
    d.scope_company_id,
    d.scope_department_id,
    d.valid_from,
    d.valid_until,
    d.is_active,
    DATEDIFF(HOUR, GETUTCDATE(), d.valid_until) AS hours_remaining
FROM dome_iam_holding.delegations
WHERE is_active = 1
  AND valid_from <= GETUTCDATE()
  AND valid_until >= GETUTCDATE()
GO

PRINT 'Created view dome_iam.v_active_delegations'
GO

PRINT ''
PRINT '=========================================='
PRINT 'V666: Delegation Infrastructure Created'
PRINT '=========================================='
GO
