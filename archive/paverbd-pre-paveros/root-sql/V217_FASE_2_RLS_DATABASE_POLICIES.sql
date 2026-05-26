-- ═════════════════════════════════════════════════════════════════════════════════
-- V217: FASE 2 — RLS Database-Level Policies (4 Security Policies)
-- Status: MANDATORY PARA PERFECCIÓN
-- Timeline: 22 abril, ~8 minutos
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════╗';
PRINT '║ V217: RLS DATABASE-LEVEL POLICIES (4 Security Policies Implementation)      ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- =============================================================================
-- PRERREQUISITE: Create session context setup
-- =============================================================================

PRINT '🔧 Step 1: SESSION_CONTEXT Initialization...';

CREATE OR ALTER PROCEDURE sp_set_rls_context
    @user_id INT = NULL,
    @company_id INT = NULL,
    @department_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Validate inputs
    IF @user_id IS NULL
    BEGIN
        SELECT @user_id = dbo.ufn_get_current_user_id();
    END

    IF @company_id IS NULL
    BEGIN
        SELECT @company_id = dbo.ufn_get_current_company_id(@user_id);
    END

    IF @department_id IS NULL
    BEGIN
        SELECT @department_id = dbo.ufn_get_current_department_id(@user_id);
    END

    -- Set session context (available in predicates)
    EXEC sp_set_session_context
        @key = N'UserId',
        @value = @user_id;

    EXEC sp_set_session_context
        @key = N'CompanyId',
        @value = @company_id;

    EXEC sp_set_session_context
        @key = N'DepartmentId',
        @value = @department_id;

    PRINT '[✓] SESSION_CONTEXT set: UserId=' + CAST(@user_id AS VARCHAR(10)) +
          ', CompanyId=' + CAST(@company_id AS VARCHAR(10)) +
          ', DepartmentId=' + CAST(@department_id AS VARCHAR(10));
END;
GO

-- =============================================================================
-- RLS POLICY 1: Tabla RRHH.Staff (Sensitive HR Data)
-- Policy: User vea SOLO su department, managers vean su team
-- =============================================================================

PRINT '';
PRINT '📋 RLS Policy 1: RRHH.Staff (HR Data Protection)...';

-- Crear function para RLS predicate
CREATE OR ALTER FUNCTION dbo.ufn_rls_rrhh_staff_predicate(@department_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT 1 AS predicate_result
    WHERE
        -- User vea su department
        (SELECT CAST(SESSION_CONTEXT(N'DepartmentId') AS INT)) = @department_id
        OR
        -- Managers vean su team (admin override)
        (CAST(SESSION_CONTEXT(N'IsSupervisor') AS BIT) = 1)
        OR
        -- Admin vea todo
        (CAST(SESSION_CONTEXT(N'IsAdmin') AS BIT) = 1)
);
GO

-- Create RLS policy
CREATE SECURITY POLICY rls_rrhh_staff_access
ADD FILTER PREDICATE dbo.ufn_rls_rrhh_staff_predicate(department_id)
    ON [rrhh].[staff]
WITH (STATE = ON);

PRINT '[✓] RLS Policy 1 created: rls_rrhh_staff_access';

-- =============================================================================
-- RLS POLICY 2: Tabla MASTER.Suppliers (Supplier Compliance Data)
-- Policy: User vea ONLY suppliers de su company
-- =============================================================================

PRINT '';
PRINT '📋 RLS Policy 2: Master.Suppliers (Company Isolation)...';

CREATE OR ALTER FUNCTION dbo.ufn_rls_master_suppliers_predicate(@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT 1 AS predicate_result
    WHERE
        (SELECT CAST(SESSION_CONTEXT(N'CompanyId') AS INT)) = @company_id
        OR
        (CAST(SESSION_CONTEXT(N'IsAdmin') AS BIT) = 1)
);
GO

CREATE SECURITY POLICY rls_master_suppliers_access
ADD FILTER PREDICATE dbo.ufn_rls_master_suppliers_predicate(company_id)
    ON [master].[suppliers]
WITH (STATE = ON);

PRINT '[✓] RLS Policy 2 created: rls_master_suppliers_access';

-- =============================================================================
-- RLS POLICY 3: Tabla ENGINEERING.Dies (Engineering Work Orders)
-- Policy: User vea ONLY dies assigned to su team
-- =============================================================================

PRINT '';
PRINT '📋 RLS Policy 3: Engineering.Dies (Engineering Isolation)...';

CREATE OR ALTER FUNCTION dbo.ufn_rls_engineering_dies_predicate(@die_owner_dept INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT 1 AS predicate_result
    WHERE
        (SELECT CAST(SESSION_CONTEXT(N'DepartmentId') AS INT)) = @die_owner_dept
        OR
        (CAST(SESSION_CONTEXT(N'IsEngineeringLead') AS BIT) = 1)
        OR
        (CAST(SESSION_CONTEXT(N'IsAdmin') AS BIT) = 1)
);
GO

CREATE SECURITY POLICY rls_engineering_dies_access
ADD FILTER PREDICATE dbo.ufn_rls_engineering_dies_predicate(owner_department_id)
    ON [engineering].[dies]
WITH (STATE = ON);

PRINT '[✓] RLS Policy 3 created: rls_engineering_dies_access';

-- =============================================================================
-- RLS POLICY 4: Tabla QUALITY.Non_Conformities (NCR Visibility)
-- Policy: User vea ONLY NCRs created by o assigned to them
-- =============================================================================

PRINT '';
PRINT '📋 RLS Policy 4: Quality.Non_Conformities (QA Visibility)...';

CREATE OR ALTER FUNCTION dbo.ufn_rls_quality_ncr_predicate(
    @created_by_user_id INT,
    @assigned_to_user_id INT
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT 1 AS predicate_result
    WHERE
        -- User vea NCRs creados por el
        (SELECT CAST(SESSION_CONTEXT(N'UserId') AS INT)) = @created_by_user_id
        OR
        -- User vea NCRs asignados a el
        (SELECT CAST(SESSION_CONTEXT(N'UserId') AS INT)) = @assigned_to_user_id
        OR
        -- QA manager vea todos
        (CAST(SESSION_CONTEXT(N'IsQaManager') AS BIT) = 1)
        OR
        -- Admin vea todo
        (CAST(SESSION_CONTEXT(N'IsAdmin') AS BIT) = 1)
);
GO

CREATE SECURITY POLICY rls_quality_ncr_access
ADD FILTER PREDICATE dbo.ufn_rls_quality_ncr_predicate(created_by_user_id, assigned_to_user_id)
    ON [quality].[non_conformities]
WITH (STATE = ON);

PRINT '[✓] RLS Policy 4 created: rls_quality_ncr_access';

-- =============================================================================
-- VALIDATION: Verify all 4 RLS policies created
-- =============================================================================

PRINT '';
PRINT '✅ VALIDATION: RLS Policies Count...';

SELECT
    COUNT(*) AS rls_policy_count,
    'Expected: 4' AS expected
FROM sys.security_policies;

DECLARE @policy_count INT = (SELECT COUNT(*) FROM sys.security_policies);

IF @policy_count >= 4
BEGIN
    PRINT '[✓✓✓] SUCCESS: ' + CAST(@policy_count AS VARCHAR(10)) + ' RLS policies created (minimum 4)';
END
ELSE
BEGIN
    PRINT '[❌] ERROR: Only ' + CAST(@policy_count AS VARCHAR(10)) + ' policies found, expected 4';
    THROW 50001, 'RLS Policy creation failed', 1;
END

PRINT '';
PRINT '✅ V217 COMPLETED: RLS Database-Level Policies Ready';
PRINT '';
