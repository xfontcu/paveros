SET NOCOUNT ON;
USE [PaverBD_STAGING];
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- TABLE 1: dome_iam.staff_delegations
-- Purpose: Track delegation relationships for revocation (Decision 4 IMMEDIATE path)
-- ══════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('dome_iam.staff_delegations', 'U') IS NULL
BEGIN
    CREATE TABLE dome_iam.staff_delegations (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),

        -- Delegation relationship
        delegated_staff_id UNIQUEIDENTIFIER NOT NULL,
        delegated_by_staff_id UNIQUEIDENTIFIER NOT NULL,

        -- Delegation metadata
        delegation_type VARCHAR(50) NOT NULL DEFAULT 'TEMPORARY',
        delegation_reason NVARCHAR(500) NULL,

        -- Validity window
        valid_from DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        valid_to DATETIME2(3) NULL,

        -- Status flags
        is_active BIT NOT NULL DEFAULT 1,

        -- Revocation audit trail
        revoked_at DATETIME2(3) NULL,
        revoked_by UNIQUEIDENTIFIER NULL,
        revocation_reason NVARCHAR(500) NULL,

        -- System metadata
        created_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        created_by UNIQUEIDENTIFIER NOT NULL,
        modified_at DATETIME2(3) NULL,
        modified_by UNIQUEIDENTIFIER NULL,

        -- Constraints
        CONSTRAINT FK_delegation_delegated_staff FOREIGN KEY (delegated_staff_id)
            REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_delegation_delegated_by_staff FOREIGN KEY (delegated_by_staff_id)
            REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_delegation_revoked_by_staff FOREIGN KEY (revoked_by)
            REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_delegation_created_by_staff FOREIGN KEY (created_by)
            REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_delegation_modified_by_staff FOREIGN KEY (modified_by)
            REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_delegation_valid_dates CHECK (valid_from < ISNULL(valid_to, GETDATE() + 1000))
    )

    CREATE INDEX IX_delegation_delegated_staff ON dome_iam.staff_delegations(delegated_staff_id, is_active)
    CREATE INDEX IX_delegation_delegated_by_staff ON dome_iam.staff_delegations(delegated_by_staff_id, is_active)
    CREATE INDEX IX_delegation_active_valid ON dome_iam.staff_delegations(is_active, valid_from, valid_to)

    PRINT 'Created table: dome_iam.staff_delegations'
END
ELSE
BEGIN
    PRINT 'Table dome_iam.staff_delegations already exists (skipped)'
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- TABLE 2: dome_iam.revocation_queue
-- ══════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('dome_iam.revocation_queue', 'U') IS NULL
BEGIN
    CREATE TABLE dome_iam.revocation_queue (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),

        -- Revocation target
        delegated_staff_id UNIQUEIDENTIFIER NOT NULL,
        requested_by UNIQUEIDENTIFIER NOT NULL,

        -- Request metadata
        revocation_method VARCHAR(20) NOT NULL DEFAULT 'ASYNC',
        request_id UNIQUEIDENTIFIER NOT NULL,
        reason NVARCHAR(500) NULL,

        -- Processing status
        status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
        error_message NVARCHAR(MAX) NULL,
        retry_count INT NOT NULL DEFAULT 0,
        max_retries INT NOT NULL DEFAULT 3,

        -- Timing
        queued_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        processed_at DATETIME2(3) NULL,
        completed_at DATETIME2(3) NULL,

        -- System metadata
        created_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

        -- Constraints
        CONSTRAINT FK_revocation_delegated_staff FOREIGN KEY (delegated_staff_id)
            REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_revocation_requested_by FOREIGN KEY (requested_by)
            REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_revocation_status CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED')),
        CONSTRAINT CK_revocation_method CHECK (revocation_method IN ('ASYNC', 'IMMEDIATE')),
        CONSTRAINT UQ_revocation_request_id UNIQUE (request_id)
    )

    SET QUOTED_IDENTIFIER ON

    CREATE INDEX IX_revocation_status_queued ON dome_iam.revocation_queue(status, queued_at)
        WHERE status IN ('PENDING', 'PROCESSING')
    CREATE INDEX IX_revocation_delegated_staff ON dome_iam.revocation_queue(delegated_staff_id)
    CREATE UNIQUE INDEX IX_revocation_request_id ON dome_iam.revocation_queue(request_id)

    PRINT 'Created table: dome_iam.revocation_queue'
END
ELSE
BEGIN
    PRINT 'Table dome_iam.revocation_queue already exists (skipped)'
END
GO

-- ══════════════════════════════════════════════════════════════════════════════
-- STORED PROCEDURE 1: sp_get_token_claims_with_cascada
-- ══════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('dome_iam.sp_get_token_claims_with_cascada', 'P') IS NOT NULL
    DROP PROCEDURE dome_iam.sp_get_token_claims_with_cascada
GO

CREATE PROCEDURE dome_iam.sp_get_token_claims_with_cascada
    @staff_id UNIQUEIDENTIFIER,
    @company_id INT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @department_id UNIQUEIDENTIFIER
    DECLARE @department_code VARCHAR(50)
    DECLARE @security_level INT
    DECLARE @token_claims_json NVARCHAR(MAX)
    DECLARE @escalation_chain_json NVARCHAR(MAX)
    DECLARE @delegation_status_json NVARCHAR(MAX)

    -- Load staff department
    SELECT @department_id = s.department_id
    FROM box00_adn.staff s
    WHERE s.id = @staff_id AND s.is_active = 1

    SELECT @department_code = d.code
    FROM box00_adn.departments d
    WHERE d.id = @department_id AND d.is_active = 1

    -- Get security level from primary role assignment
    SELECT @security_level = r.security_level
    FROM box00_adn.staff_assignments sa
    JOIN dome_iam.roles r ON r.id = sa.role_id
    WHERE sa.staff_id = @staff_id
      AND sa.company_id = @company_id
      AND sa.is_active = 1
      AND sa.is_primary = 1
      AND sa.valid_from <= CAST(GETDATE() AS DATE)
      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))

    IF @security_level IS NULL
        SET @security_level = 1

    -- Build token claims JSON (Decision 5: compact, no permissions)
    SET @token_claims_json = (
        SELECT
            @staff_id AS staff_id,
            @company_id AS company_id,
            @security_level AS security_level,
            @department_id AS department_id,
            @department_code AS department_code,
            CASE
                WHEN @security_level >= 3 THEN 'COMPANY'
                ELSE 'DEPTO'
            END AS token_level
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    )

    -- Build escalation chain JSON (DEPTO → COMPANY → GROUP hierarchy)
    DECLARE @tempEscalation TABLE (
        level VARCHAR(20),
        scope_id UNIQUEIDENTIFIER,
        scope_code VARCHAR(50),
        granted_at VARCHAR(30)
    )

    ;WITH EscalationChainCTE AS (
        SELECT
            'DEPTO' AS level,
            @department_id AS scope_id,
            @department_code AS scope_code,
            FORMAT(SYSDATETIME(), 'yyyy-MM-dd HH:mm:ss') AS granted_at
        WHERE @department_id IS NOT NULL
        UNION ALL
        SELECT
            'COMPANY' AS level,
            CAST(@company_id AS UNIQUEIDENTIFIER) AS scope_id,
            NULL AS scope_code,
            FORMAT(SYSDATETIME(), 'yyyy-MM-dd HH:mm:ss') AS granted_at
        WHERE @security_level >= 3
        UNION ALL
        SELECT
            'GROUP' AS level,
            CAST(10 AS UNIQUEIDENTIFIER) AS scope_id,
            NULL AS scope_code,
            FORMAT(SYSDATETIME(), 'yyyy-MM-dd HH:mm:ss') AS granted_at
        WHERE @security_level >= 6
    )
    INSERT INTO @tempEscalation SELECT * FROM EscalationChainCTE
    SET @escalation_chain_json = (SELECT * FROM @tempEscalation FOR JSON AUTO)

    -- Build delegation status JSON
    SET @delegation_status_json = (
        SELECT
            COUNT(*) AS active_delegations
        FROM dome_iam.staff_delegations
        WHERE (delegated_staff_id = @staff_id OR delegated_by_staff_id = @staff_id)
          AND is_active = 1
          AND valid_from <= SYSDATETIME()
          AND (valid_to IS NULL OR valid_to >= SYSDATETIME())
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    )

    -- Return result set
    SELECT
        @token_claims_json AS token_claims_json,
        @escalation_chain_json AS escalation_chain_json,
        @delegation_status_json AS delegation_status_json

END
GO

PRINT 'Created procedure: dome_iam.sp_get_token_claims_with_cascada'

-- ══════════════════════════════════════════════════════════════════════════════
-- STORED PROCEDURE 2: sp_check_delegation_cycles
-- ══════════════════════════════════════════════════════════════════════════════

IF OBJECT_ID('dome_iam.sp_check_delegation_cycles', 'P') IS NOT NULL
    DROP PROCEDURE dome_iam.sp_check_delegation_cycles
GO

CREATE PROCEDURE dome_iam.sp_check_delegation_cycles
    @staff_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @has_cycles BIT = 0
    DECLARE @max_depth INT = 10

    ;WITH DelegationChain AS (
        SELECT
            delegated_staff_id AS chain_staff_id,
            delegated_by_staff_id AS root_staff_id,
            1 AS depth
        FROM dome_iam.staff_delegations
        WHERE delegated_by_staff_id = @staff_id
          AND is_active = 1
          AND valid_from <= SYSDATETIME()
          AND (valid_to IS NULL OR valid_to >= SYSDATETIME())

        UNION ALL

        SELECT
            sd.delegated_staff_id AS chain_staff_id,
            dc.root_staff_id AS root_staff_id,
            dc.depth + 1 AS depth
        FROM DelegationChain dc
        JOIN dome_iam.staff_delegations sd ON sd.delegated_by_staff_id = dc.chain_staff_id
        WHERE sd.is_active = 1
          AND sd.valid_from <= SYSDATETIME()
          AND (sd.valid_to IS NULL OR sd.valid_to >= SYSDATETIME())
          AND dc.depth < @max_depth
    )

    SELECT @has_cycles = CASE
        WHEN COUNT(*) > 0 THEN 1
        ELSE 0
    END
    FROM DelegationChain
    WHERE chain_staff_id = @staff_id

    SELECT @has_cycles AS has_cycles

END
GO

PRINT 'Created procedure: dome_iam.sp_check_delegation_cycles'
PRINT ''
PRINT '════════════════════════════════════════════════════════════════════'
PRINT 'V761 MIGRATION COMPLETE'
PRINT '════════════════════════════════════════════════════════════════════'

