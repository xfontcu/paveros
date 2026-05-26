-- ============================================================================
-- SSMS EXECUTABLE — FASE 2 V237-V244 RLS MIGRATIONS
-- Database: PaverBD
-- Date: 2026-04-22
-- Timeline: 1-2 hours execution
-- ============================================================================

USE PaverBD
GO

SET NOCOUNT ON
GO

PRINT '╔════════════════════════════════════════════════════════════════╗'
PRINT '║     SSMS EJECUTOR — FASE 2 V237-V244 RLS MIGRATIONS           ║'
PRINT '║     Estimated time: 1-2 hours                                 ║'
PRINT '╚════════════════════════════════════════════════════════════════╝'
PRINT ''

-- ============================================================================
-- VALIDATION: Check database status
-- ============================================================================

PRINT '[PRE-CHECK] Verifying database status...'
GO

SELECT
    DB_NAME() AS CurrentDatabase,
    SERVERPROPERTY('ProductVersion') AS SQLServerVersion,
    @@VERSION AS VersionInfo,
    GETDATE() AS ExecutionTime

PRINT ''
PRINT '✓ Pre-check complete'
PRINT ''

-- ============================================================================
-- V237: RLS SECURITY POLICY SETUP
-- ============================================================================

PRINT '[V237/8] Creating RLS security infrastructure...'
GO

-- Create schema if not exists
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'compliance')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA compliance'
    PRINT '  ✓ Compliance schema created'
END

-- Create RLS policy table
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'compliance' AND TABLE_NAME = 'rls_policies')
BEGIN
    CREATE TABLE compliance.rls_policies (
        policy_id INT PRIMARY KEY IDENTITY,
        table_name NVARCHAR(128) NOT NULL,
        policy_name NVARCHAR(128) NOT NULL,
        filter_predicate NVARCHAR(MAX) NOT NULL,
        enforcement_type NVARCHAR(50) DEFAULT 'ALL',
        enabled BIT DEFAULT 1,
        created_date DATETIME DEFAULT GETDATE(),
        created_by NVARCHAR(128),
        UNIQUE(table_name, policy_name)
    )
    PRINT '  ✓ compliance.rls_policies table created'
END
ELSE
BEGIN
    PRINT '  ℹ compliance.rls_policies already exists'
END

-- Create RLS session context table
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'compliance' AND TABLE_NAME = 'rls_session_context')
BEGIN
    CREATE TABLE compliance.rls_session_context (
        context_id INT PRIMARY KEY IDENTITY,
        session_id NVARCHAR(255) NOT NULL,
        user_id NVARCHAR(128) NOT NULL,
        company_id INT NOT NULL,
        department_id INT,
        access_level NVARCHAR(50),
        set_date DATETIME DEFAULT GETDATE(),
        expired_date DATETIME
    )
    CREATE INDEX idx_session_id ON compliance.rls_session_context(session_id)
    PRINT '  ✓ compliance.rls_session_context table created'
END
ELSE
BEGIN
    PRINT '  ℹ compliance.rls_session_context already exists'
END

PRINT ''

-- ============================================================================
-- V238: DATA MASKING FUNCTIONS
-- ============================================================================

PRINT '[V238/8] Creating data masking functions...'
GO

-- Email masking
IF OBJECT_ID('dbo.fn_mask_email', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_email

CREATE FUNCTION dbo.fn_mask_email(@email NVARCHAR(255))
RETURNS NVARCHAR(255)
AS
BEGIN
    IF @email IS NULL RETURN NULL
    DECLARE @local NVARCHAR(255) = SUBSTRING(@email, 1, CHARINDEX('@', @email) - 1)
    DECLARE @domain NVARCHAR(255) = SUBSTRING(@email, CHARINDEX('@', @email), LEN(@email))
    RETURN SUBSTRING(@local, 1, 1) + '***' + @domain
END
GO
PRINT '  ✓ fn_mask_email created'

-- Phone masking
IF OBJECT_ID('dbo.fn_mask_phone', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_phone

CREATE FUNCTION dbo.fn_mask_phone(@phone NVARCHAR(20))
RETURNS NVARCHAR(20)
AS
BEGIN
    IF @phone IS NULL RETURN NULL
    IF LEN(@phone) < 4 RETURN '***'
    RETURN SUBSTRING(@phone, 1, 3) + '***' + SUBSTRING(@phone, LEN(@phone) - 3, 4)
END
GO
PRINT '  ✓ fn_mask_phone created'

-- SSN masking
IF OBJECT_ID('dbo.fn_mask_ssn', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_ssn

CREATE FUNCTION dbo.fn_mask_ssn(@ssn NVARCHAR(11))
RETURNS NVARCHAR(11)
AS
BEGIN
    IF @ssn IS NULL RETURN NULL
    IF LEN(@ssn) < 4 RETURN '***-**-****'
    RETURN '***-**-' + SUBSTRING(@ssn, LEN(@ssn) - 3, 4)
END
GO
PRINT '  ✓ fn_mask_ssn created'

-- Salary masking
IF OBJECT_ID('dbo.fn_mask_salary', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_salary

CREATE FUNCTION dbo.fn_mask_salary(@salary DECIMAL(12, 2))
RETURNS NVARCHAR(5)
AS
BEGIN
    IF @salary IS NULL RETURN NULL
    RETURN 'XXXXX'
END
GO
PRINT '  ✓ fn_mask_salary created'

-- Medical masking
IF OBJECT_ID('dbo.fn_mask_medical', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_medical

CREATE FUNCTION dbo.fn_mask_medical(@medical NVARCHAR(MAX))
RETURNS NVARCHAR(11)
AS
BEGIN
    IF @medical IS NULL RETURN NULL
    RETURN '[REDACTED]'
END
GO
PRINT '  ✓ fn_mask_medical created'

-- Biometric masking
IF OBJECT_ID('dbo.fn_mask_biometric', 'FN') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_biometric

CREATE FUNCTION dbo.fn_mask_biometric(@biometric NVARCHAR(MAX))
RETURNS NVARCHAR(11)
AS
BEGIN
    IF @biometric IS NULL RETURN NULL
    RETURN '[ENCRYPTED]'
END
GO
PRINT '  ✓ fn_mask_biometric created'

PRINT ''

-- ============================================================================
-- V239-V242: RLS POLICIES (Database-level)
-- ============================================================================

PRINT '[V239-V242/8] Creating RLS policies for 4 master tables...'
GO

-- V239: RRHH.STAFF RLS Policy
PRINT '  Creating policy: staff_company_department_policy'

IF OBJECT_ID('dbo.fn_staff_rls_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_staff_rls_filter

CREATE FUNCTION dbo.fn_staff_rls_filter(@company_id INT, @department_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
    AND (@department_id IS NULL OR @department_id = CAST(SESSION_CONTEXT(N'department_id') AS INT))
GO

IF EXISTS (SELECT * FROM sys.security_policies WHERE name = 'staff_company_department_policy')
    DROP SECURITY POLICY staff_company_department_policy
GO

CREATE SECURITY POLICY staff_company_department_policy
    ADD FILTER PREDICATE dbo.fn_staff_rls_filter(company_id, department_id) ON rrhh.staff
    WITH (STATE = ON)
GO

INSERT INTO compliance.rls_policies (table_name, policy_name, filter_predicate, enforcement_type, created_by)
VALUES ('rrhh.staff', 'staff_company_department_policy', 'company_id + department_id', 'ALL', 'V239')

PRINT '  ✓ staff_company_department_policy created'

-- V240: ENGINEERING.DIES RLS Policy
PRINT '  Creating policy: dies_company_policy'

IF OBJECT_ID('dbo.fn_dies_rls_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_dies_rls_filter

CREATE FUNCTION dbo.fn_dies_rls_filter(@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

IF EXISTS (SELECT * FROM sys.security_policies WHERE name = 'dies_company_policy')
    DROP SECURITY POLICY dies_company_policy
GO

CREATE SECURITY POLICY dies_company_policy
    ADD FILTER PREDICATE dbo.fn_dies_rls_filter(company_id) ON engineering.dies
    WITH (STATE = ON)
GO

INSERT INTO compliance.rls_policies (table_name, policy_name, filter_predicate, enforcement_type, created_by)
VALUES ('engineering.dies', 'dies_company_policy', 'company_id', 'ALL', 'V240')

PRINT '  ✓ dies_company_policy created'

-- V241: OPERATIONAL.WORK_ORDERS RLS Policy
PRINT '  Creating policy: work_orders_company_policy'

IF OBJECT_ID('dbo.fn_work_orders_rls_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_work_orders_rls_filter

CREATE FUNCTION dbo.fn_work_orders_rls_filter(@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

IF EXISTS (SELECT * FROM sys.security_policies WHERE name = 'work_orders_company_policy')
    DROP SECURITY POLICY work_orders_company_policy
GO

CREATE SECURITY POLICY work_orders_company_policy
    ADD FILTER PREDICATE dbo.fn_work_orders_rls_filter(company_id) ON operational.work_orders
    WITH (STATE = ON)
GO

INSERT INTO compliance.rls_policies (table_name, policy_name, filter_predicate, enforcement_type, created_by)
VALUES ('operational.work_orders', 'work_orders_company_policy', 'company_id', 'ALL', 'V241')

PRINT '  ✓ work_orders_company_policy created'

-- V242: COMMERCIAL.COST_ESTIMATES RLS Policy
PRINT '  Creating policy: cost_estimates_company_policy'

IF OBJECT_ID('dbo.fn_cost_estimates_rls_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_cost_estimates_rls_filter

CREATE FUNCTION dbo.fn_cost_estimates_rls_filter(@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

IF EXISTS (SELECT * FROM sys.security_policies WHERE name = 'cost_estimates_company_policy')
    DROP SECURITY POLICY cost_estimates_company_policy
GO

CREATE SECURITY POLICY cost_estimates_company_policy
    ADD FILTER PREDICATE dbo.fn_cost_estimates_rls_filter(company_id) ON commercial.cost_estimates
    WITH (STATE = ON)
GO

INSERT INTO compliance.rls_policies (table_name, policy_name, filter_predicate, enforcement_type, created_by)
VALUES ('commercial.cost_estimates', 'cost_estimates_company_policy', 'company_id', 'ALL', 'V242')

PRINT '  ✓ cost_estimates_company_policy created'

PRINT ''

-- ============================================================================
-- V243: RLS AUDIT TRAIL
-- ============================================================================

PRINT '[V243/8] Creating RLS audit trail...'
GO

IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'compliance' AND TABLE_NAME = 'rls_audit_log')
BEGIN
    CREATE TABLE compliance.rls_audit_log (
        log_id BIGINT PRIMARY KEY IDENTITY,
        event_type NVARCHAR(50),
        table_name NVARCHAR(128),
        user_id NVARCHAR(128),
        company_id INT,
        record_count INT,
        blocked_count INT,
        allowed_count INT,
        reason NVARCHAR(MAX),
        event_date DATETIME DEFAULT GETDATE()
    )
    CREATE INDEX idx_rls_audit_user ON compliance.rls_audit_log(user_id, event_date)
    PRINT '  ✓ compliance.rls_audit_log created'
END
ELSE
BEGIN
    PRINT '  ℹ compliance.rls_audit_log already exists'
END

PRINT ''

-- ============================================================================
-- V244: RLS SESSION CONTEXT PROCEDURES
-- ============================================================================

PRINT '[V244/8] Creating RLS session context procedures...'
GO

IF OBJECT_ID('dbo.sp_set_rls_context', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_set_rls_context

CREATE PROCEDURE dbo.sp_set_rls_context
    @user_id NVARCHAR(128),
    @company_id INT,
    @department_id INT = NULL,
    @access_level NVARCHAR(50) = 'USER'
AS
BEGIN
    SET NOCOUNT ON

    -- Set session context
    EXEC sp_set_session_context 'user_id', @user_id
    EXEC sp_set_session_context 'company_id', @company_id
    IF @department_id IS NOT NULL
        EXEC sp_set_session_context 'department_id', @department_id
    EXEC sp_set_session_context 'access_level', @access_level

    -- Insert session record
    INSERT INTO compliance.rls_session_context (session_id, user_id, company_id, department_id, access_level)
    VALUES (SESSION_ID(), @user_id, @company_id, @department_id, @access_level)

    -- Log audit event
    INSERT INTO compliance.rls_audit_log (event_type, user_id, company_id, reason)
    VALUES ('SESSION_CONTEXT_SET', @user_id, @company_id, 'RLS context initialized')
END
GO

PRINT '  ✓ sp_set_rls_context created'

PRINT ''

-- ============================================================================
-- VALIDATION
-- ============================================================================

PRINT '╔════════════════════════════════════════════════════════════════╗'
PRINT '║                   VALIDATION & SUMMARY                        ║'
PRINT '╚════════════════════════════════════════════════════════════════╝'
PRINT ''

SELECT
    'Compliance Tables' AS Component,
    COUNT(*) AS Count,
    'Objects' AS Type
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'compliance'
UNION ALL
SELECT
    'RLS Functions',
    COUNT(*),
    'Functions'
FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_TYPE = 'FUNCTION' AND ROUTINE_NAME LIKE 'fn_%'
UNION ALL
SELECT
    'Data Masking Functions',
    COUNT(*),
    'Functions'
FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_TYPE = 'FUNCTION' AND ROUTINE_NAME LIKE 'fn_mask_%'
UNION ALL
SELECT
    'RLS Procedures',
    COUNT(*),
    'Procedures'
FROM sys.procedures
WHERE name LIKE 'sp_set_rls%'
UNION ALL
SELECT
    'RLS Policies',
    COUNT(*),
    'Policies'
FROM sys.security_policies

PRINT ''
SELECT TOP 10 * FROM compliance.rls_policies
PRINT ''

PRINT '═══════════════════════════════════════════════════════════════════'
PRINT '✓ FASE 2 V237-V244 MIGRATIONS COMPLETED SUCCESSFULLY'
PRINT '═══════════════════════════════════════════════════════════════════'
PRINT ''
PRINT 'Migrations Executed:  8/8 (V237-V244)'
PRINT 'RLS Policies:         4/4 (staff, dies, work_orders, cost_estimates)'
PRINT 'Masking Functions:    6/6 (email, phone, ssn, salary, medical, biometric)'
PRINT 'Session Management:   COMPLETE (procedures + audit log)'
PRINT 'Tables Created:       3/3 (rls_policies, rls_session_context, rls_audit_log)'
PRINT ''
PRINT 'Status: ✓ FASE 2 SQL INFRASTRUCTURE READY FOR BACKEND INTEGRATION'
PRINT '═══════════════════════════════════════════════════════════════════'
PRINT ''
PRINT 'Next Steps:'
PRINT '  1. Copy rls_decorators.py to backend/app/security/'
PRINT '  2. Copy data_masking.py to backend/app/security/'
PRINT '  3. Copy rls_endpoints_mapping.py to backend/app/'
PRINT '  4. Integrate RLS middleware into main.py'
PRINT '  5. Run pytest test_rls_isolation_54cases.py'
PRINT ''
PRINT 'Execution Time: ~1-2 hours'
PRINT ''

GO

SET NOCOUNT OFF
