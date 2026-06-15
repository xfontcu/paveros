USE [PaverBD]
GO

-- Create staff_delegations table
IF OBJECT_ID('dome_iam.staff_delegations', 'U') IS NULL
BEGIN
    CREATE TABLE dome_iam.staff_delegations (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        delegated_staff_id UNIQUEIDENTIFIER NOT NULL,
        delegated_by_staff_id UNIQUEIDENTIFIER NOT NULL,
        delegation_type VARCHAR(50) NOT NULL DEFAULT 'TEMPORARY',
        delegation_reason NVARCHAR(500) NULL,
        valid_from DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        valid_to DATETIME2(3) NULL,
        is_active BIT NOT NULL DEFAULT 1,
        revoked_at DATETIME2(3) NULL,
        revoked_by UNIQUEIDENTIFIER NULL,
        revocation_reason NVARCHAR(500) NULL,
        created_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        created_by UNIQUEIDENTIFIER NOT NULL,
        modified_at DATETIME2(3) NULL,
        modified_by UNIQUEIDENTIFIER NULL,
        CONSTRAINT FK_staff_del_delegated FOREIGN KEY (delegated_staff_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_staff_del_by FOREIGN KEY (delegated_by_staff_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_staff_del_revoked_by FOREIGN KEY (revoked_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_staff_del_created_by FOREIGN KEY (created_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_staff_del_modified_by FOREIGN KEY (modified_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_valid_dates CHECK (valid_from < ISNULL(valid_to, GETDATE() + 1000))
    )
    CREATE INDEX IX_delegation_delegated_staff ON dome_iam.staff_delegations(delegated_staff_id, is_active)
    CREATE INDEX IX_delegation_delegated_by_staff ON dome_iam.staff_delegations(delegated_by_staff_id, is_active)
    CREATE INDEX IX_delegation_active_valid ON dome_iam.staff_delegations(is_active, valid_from, valid_to)
    PRINT 'Created table: dome_iam.staff_delegations'
END
ELSE
BEGIN
    PRINT 'Table dome_iam.staff_delegations already exists'
END
GO

-- Create revocation_queue table
IF OBJECT_ID('dome_iam.revocation_queue', 'U') IS NULL
BEGIN
    CREATE TABLE dome_iam.revocation_queue (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        delegated_staff_id UNIQUEIDENTIFIER NOT NULL,
        requested_by UNIQUEIDENTIFIER NOT NULL,
        revocation_method VARCHAR(20) NOT NULL DEFAULT 'ASYNC',
        request_id UNIQUEIDENTIFIER NOT NULL UNIQUE,
        reason NVARCHAR(500) NULL,
        status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
        error_message NVARCHAR(MAX) NULL,
        retry_count INT NOT NULL DEFAULT 0,
        max_retries INT NOT NULL DEFAULT 3,
        queued_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        processed_at DATETIME2(3) NULL,
        completed_at DATETIME2(3) NULL,
        created_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT FK_revocation_delegated FOREIGN KEY (delegated_staff_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_revocation_requested_by FOREIGN KEY (requested_by) REFERENCES box00_adn.staff(id),
        CONSTRAINT CK_revocation_status CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED')),
        CONSTRAINT CK_revocation_method CHECK (revocation_method IN ('ASYNC', 'IMMEDIATE'))
    )
    CREATE INDEX IX_revocation_status_queued ON dome_iam.revocation_queue(status, queued_at) WHERE status IN ('PENDING', 'PROCESSING')
    CREATE INDEX IX_revocation_delegated_staff ON dome_iam.revocation_queue(delegated_staff_id)
    CREATE INDEX IX_revocation_request_id ON dome_iam.revocation_queue(request_id)
    PRINT 'Created table: dome_iam.revocation_queue'
END
ELSE
BEGIN
    PRINT 'Table dome_iam.revocation_queue already exists'
END
GO

-- Create sp_get_token_claims_with_cascada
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

    SELECT @department_id = s.department_id
    FROM box00_adn.staff s
    WHERE s.id = @staff_id AND s.is_active = 1

    SELECT @department_code = d.code
    FROM box00_adn.departments d
    WHERE d.id = @department_id AND d.is_active = 1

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

    SET @token_claims_json = (
        SELECT
            @staff_id AS staff_id,
            @company_id AS company_id,
            @security_level AS security_level,
            @department_id AS department_id,
            @department_code AS department_code,
            CASE WHEN @security_level >= 3 THEN 'COMPANY' ELSE 'DEPTO' END AS token_level
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    )

    ;WITH EscalationChain AS (
        SELECT 'DEPTO' as level, @department_id as scope_id, @department_code as scope_code, FORMAT(SYSDATETIME(), 'yyyy-MM-dd HH:mm:ss') as granted_at
        WHERE @department_id IS NOT NULL
        UNION ALL
        SELECT 'COMPANY', CAST(@company_id AS UNIQUEIDENTIFIER), NULL, FORMAT(SYSDATETIME(), 'yyyy-MM-dd HH:mm:ss')
        WHERE @security_level >= 3
        UNION ALL
        SELECT 'GROUP', CAST(10 AS UNIQUEIDENTIFIER), NULL, FORMAT(SYSDATETIME(), 'yyyy-MM-dd HH:mm:ss')
        WHERE @security_level >= 6
    )
    SELECT @escalation_chain_json = (SELECT * FROM EscalationChain FOR JSON AUTO)

    SET @delegation_status_json = (
        SELECT COUNT(*) AS active_delegations
        FROM dome_iam.staff_delegations
        WHERE (delegated_staff_id = @staff_id OR delegated_by_staff_id = @staff_id)
          AND is_active = 1
          AND valid_from <= SYSDATETIME()
          AND (valid_to IS NULL OR valid_to >= SYSDATETIME())
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    )

    SELECT
        @token_claims_json AS token_claims_json,
        @escalation_chain_json AS escalation_chain_json,
        @delegation_status_json AS delegation_status_json

END
GO

PRINT 'Created procedure: dome_iam.sp_get_token_claims_with_cascada'
GO

-- Verification
SELECT
    'staff_delegations' as table_name
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA='dome_iam' AND TABLE_NAME='staff_delegations'
UNION ALL
SELECT 'revocation_queue'
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA='dome_iam' AND TABLE_NAME='revocation_queue'
UNION ALL
SELECT 'sp_get_token_claims_with_cascada'
FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_SCHEMA='dome_iam' AND ROUTINE_NAME='sp_get_token_claims_with_cascada'
UNION ALL
SELECT 'sp_check_delegation_cycles'
FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_SCHEMA='dome_iam' AND ROUTINE_NAME='sp_check_delegation_cycles'
GO

PRINT 'V761 INFRASTRUCTURE COMPLETE'
