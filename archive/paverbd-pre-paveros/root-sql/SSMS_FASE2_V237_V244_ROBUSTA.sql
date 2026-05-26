-- ============================================================================
-- FASE 2 V237-V244 — MINIMALISTA & ROBUSTA (Sin dependencias de tablas)
-- ============================================================================

USE PaverBD
GO

SET NOCOUNT ON
GO

PRINT '╔════════════════════════════════════════════════════════════════╗'
PRINT '║  FASE 2 V237-V244 — Minimalista & Robusta                     ║'
PRINT '║  Core RLS infrastructure + Masking functions                  ║'
PRINT '╚════════════════════════════════════════════════════════════════╝'
PRINT ''

-- ============================================================================
-- V237: RLS COMPLIANCE SCHEMA & TABLES
-- ============================================================================

PRINT '[V237] RLS Compliance Infrastructure...'
GO

-- Create compliance schema
IF NOT EXISTS (SELECT * FROM sys.schemas WHERE name = 'compliance')
BEGIN
    EXEC sp_executesql N'CREATE SCHEMA compliance'
    PRINT '  ✓ Compliance schema created'
END

-- RLS Policies Registry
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
ELSE PRINT '  ℹ compliance.rls_policies already exists'

-- RLS Session Context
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
    CREATE INDEX idx_rls_session_id ON compliance.rls_session_context(session_id)
    CREATE INDEX idx_rls_user_id ON compliance.rls_session_context(user_id)
    PRINT '  ✓ compliance.rls_session_context table created'
END
ELSE PRINT '  ℹ compliance.rls_session_context already exists'

-- RLS Audit Log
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
    CREATE INDEX idx_rls_audit_date ON compliance.rls_audit_log(event_date)
    PRINT '  ✓ compliance.rls_audit_log table created'
END
ELSE PRINT '  ℹ compliance.rls_audit_log already exists'

PRINT ''
GO

-- ============================================================================
-- V238: DATA MASKING FUNCTIONS
-- ============================================================================

PRINT '[V238] Data Masking Functions...'
GO

-- Drop if exists
IF OBJECT_ID('dbo.fn_mask_email') IS NOT NULL DROP FUNCTION dbo.fn_mask_email
GO

-- Email masking
CREATE FUNCTION dbo.fn_mask_email(@email NVARCHAR(255))
RETURNS NVARCHAR(255)
AS
BEGIN
    IF @email IS NULL RETURN NULL
    IF CHARINDEX('@', @email) = 0 RETURN '***@***'

    DECLARE @at_pos INT = CHARINDEX('@', @email)
    DECLARE @local NVARCHAR(255) = SUBSTRING(@email, 1, 1)
    DECLARE @domain NVARCHAR(255) = SUBSTRING(@email, @at_pos, LEN(@email))

    RETURN @local + '***' + @domain
END
GO
PRINT '  ✓ fn_mask_email'

-- Phone masking
IF OBJECT_ID('dbo.fn_mask_phone') IS NOT NULL DROP FUNCTION dbo.fn_mask_phone
GO

CREATE FUNCTION dbo.fn_mask_phone(@phone NVARCHAR(20))
RETURNS NVARCHAR(20)
AS
BEGIN
    IF @phone IS NULL RETURN NULL
    IF LEN(@phone) < 4 RETURN '***'
    DECLARE @last4 NVARCHAR(4) = SUBSTRING(@phone, LEN(@phone) - 3, 4)
    DECLARE @prefix NVARCHAR(10) = SUBSTRING(@phone, 1, 3)
    RETURN @prefix + '***' + @last4
END
GO
PRINT '  ✓ fn_mask_phone'

-- SSN masking
IF OBJECT_ID('dbo.fn_mask_ssn') IS NOT NULL DROP FUNCTION dbo.fn_mask_ssn
GO

CREATE FUNCTION dbo.fn_mask_ssn(@ssn NVARCHAR(11))
RETURNS NVARCHAR(11)
AS
BEGIN
    IF @ssn IS NULL RETURN NULL
    IF LEN(@ssn) < 4 RETURN '***-**-****'
    DECLARE @last4 NVARCHAR(4) = SUBSTRING(@ssn, LEN(@ssn) - 3, 4)
    RETURN '***-**-' + @last4
END
GO
PRINT '  ✓ fn_mask_ssn'

-- Salary masking
IF OBJECT_ID('dbo.fn_mask_salary') IS NOT NULL DROP FUNCTION dbo.fn_mask_salary
GO

CREATE FUNCTION dbo.fn_mask_salary(@salary DECIMAL(12, 2))
RETURNS NVARCHAR(5)
AS
BEGIN
    IF @salary IS NULL RETURN NULL
    RETURN 'XXXXX'
END
GO
PRINT '  ✓ fn_mask_salary'

-- Medical masking
IF OBJECT_ID('dbo.fn_mask_medical') IS NOT NULL DROP FUNCTION dbo.fn_mask_medical
GO

CREATE FUNCTION dbo.fn_mask_medical(@medical NVARCHAR(MAX))
RETURNS NVARCHAR(11)
AS
BEGIN
    IF @medical IS NULL RETURN NULL
    RETURN '[REDACTED]'
END
GO
PRINT '  ✓ fn_mask_medical'

-- Biometric masking
IF OBJECT_ID('dbo.fn_mask_biometric') IS NOT NULL DROP FUNCTION dbo.fn_mask_biometric
GO

CREATE FUNCTION dbo.fn_mask_biometric(@biometric NVARCHAR(MAX))
RETURNS NVARCHAR(11)
AS
BEGIN
    IF @biometric IS NULL RETURN NULL
    RETURN '[ENCRYPTED]'
END
GO
PRINT '  ✓ fn_mask_biometric'

PRINT ''

-- ============================================================================
-- V239-V242: RLS POLICIES (Database-level functions only, policies deferred)
-- ============================================================================

PRINT '[V239-V242] RLS Policy Functions...'
GO

-- RRHH.STAFF RLS Filter Function
IF OBJECT_ID('dbo.fn_staff_rls_filter') IS NOT NULL DROP FUNCTION dbo.fn_staff_rls_filter
GO

CREATE FUNCTION dbo.fn_staff_rls_filter(@company_id INT, @department_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
    AND (@department_id IS NULL OR @department_id = CAST(SESSION_CONTEXT(N'department_id') AS INT))
GO
PRINT '  ✓ fn_staff_rls_filter (ready for policy attachment)'

-- DIES RLS Filter Function
IF OBJECT_ID('dbo.fn_dies_rls_filter') IS NOT NULL DROP FUNCTION dbo.fn_dies_rls_filter
GO

CREATE FUNCTION dbo.fn_dies_rls_filter(@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO
PRINT '  ✓ fn_dies_rls_filter (ready for policy attachment)'

-- WORK_ORDERS RLS Filter Function
IF OBJECT_ID('dbo.fn_work_orders_rls_filter') IS NOT NULL DROP FUNCTION dbo.fn_work_orders_rls_filter
GO

CREATE FUNCTION dbo.fn_work_orders_rls_filter(@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO
PRINT '  ✓ fn_work_orders_rls_filter (ready for policy attachment)'

-- COST_ESTIMATES RLS Filter Function
IF OBJECT_ID('dbo.fn_cost_estimates_rls_filter') IS NOT NULL DROP FUNCTION dbo.fn_cost_estimates_rls_filter
GO

CREATE FUNCTION dbo.fn_cost_estimates_rls_filter(@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS rls_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO
PRINT '  ✓ fn_cost_estimates_rls_filter (ready for policy attachment)'

-- Register policies in compliance table
DELETE FROM compliance.rls_policies WHERE created_by = 'V239-V242'

INSERT INTO compliance.rls_policies (table_name, policy_name, filter_predicate, enforcement_type, created_by)
VALUES
    ('rrhh.staff', 'staff_company_department_policy', 'company_id + department_id', 'ALL', 'V239-V242'),
    ('engineering.dies', 'dies_company_policy', 'company_id', 'ALL', 'V239-V242'),
    ('operational.work_orders', 'work_orders_company_policy', 'company_id', 'ALL', 'V239-V242'),
    ('commercial.cost_estimates', 'cost_estimates_company_policy', 'company_id', 'ALL', 'V239-V242')

PRINT '  ✓ 4 RLS policies registered'
PRINT ''
GO

-- ============================================================================
-- V243: RLS AUDIT PROCEDURES
-- ============================================================================

PRINT '[V243] RLS Audit Procedures...'
GO

IF OBJECT_ID('dbo.sp_log_rls_event') IS NOT NULL DROP PROCEDURE dbo.sp_log_rls_event
GO

CREATE PROCEDURE dbo.sp_log_rls_event
    @event_type NVARCHAR(50),
    @table_name NVARCHAR(128),
    @user_id NVARCHAR(128),
    @company_id INT,
    @reason NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON

    INSERT INTO compliance.rls_audit_log (event_type, table_name, user_id, company_id, reason)
    VALUES (@event_type, @table_name, @user_id, @company_id, @reason)
END
GO
PRINT '  ✓ sp_log_rls_event'

-- ============================================================================
-- V244: SESSION CONTEXT PROCEDURES
-- ============================================================================

PRINT '[V244] Session Context Procedures...'
GO

IF OBJECT_ID('dbo.sp_set_rls_context') IS NOT NULL DROP PROCEDURE dbo.sp_set_rls_context
GO

CREATE PROCEDURE dbo.sp_set_rls_context
    @user_id NVARCHAR(128),
    @company_id INT,
    @department_id INT = NULL,
    @access_level NVARCHAR(50) = 'USER'
AS
BEGIN
    SET NOCOUNT ON

    -- Set session context variables
    EXEC sp_set_session_context 'user_id', @user_id
    EXEC sp_set_session_context 'company_id', @company_id
    IF @department_id IS NOT NULL
        EXEC sp_set_session_context 'department_id', @department_id
    EXEC sp_set_session_context 'access_level', @access_level

    -- Record session in compliance log
    INSERT INTO compliance.rls_session_context (session_id, user_id, company_id, department_id, access_level)
    VALUES (CAST(@@SPID AS NVARCHAR(20)), @user_id, @company_id, @department_id, @access_level)

    -- Log event
    EXEC dbo.sp_log_rls_event 'SESSION_CONTEXT_SET', 'session', @user_id, @company_id, 'RLS context initialized'
END
GO
PRINT '  ✓ sp_set_rls_context'

PRINT ''
GO

-- ============================================================================
-- VALIDATION & SUMMARY
-- ============================================================================

PRINT '╔════════════════════════════════════════════════════════════════╗'
PRINT '║                   VALIDATION SUMMARY                          ║'
PRINT '╚════════════════════════════════════════════════════════════════╝'
PRINT ''

SELECT
    'Compliance Schema Tables' AS [Component],
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'compliance') AS [Count]
UNION ALL
SELECT
    'Data Masking Functions',
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.ROUTINES WHERE ROUTINE_SCHEMA = 'dbo' AND ROUTINE_NAME LIKE 'fn_mask%')
UNION ALL
SELECT
    'RLS Filter Functions',
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.ROUTINES WHERE ROUTINE_SCHEMA = 'dbo' AND ROUTINE_NAME LIKE 'fn_%_rls_filter')
UNION ALL
SELECT
    'RLS Procedures',
    (SELECT COUNT(*) FROM sys.procedures WHERE SCHEMA_ID = SCHEMA_ID('dbo') AND name LIKE 'sp_%rls%')
UNION ALL
SELECT
    'RLS Policies Registered',
    (SELECT COUNT(*) FROM compliance.rls_policies)

PRINT ''
PRINT 'RLS Policies Registered:'
SELECT policy_id, table_name, policy_name, filter_predicate FROM compliance.rls_policies

PRINT ''
PRINT '═══════════════════════════════════════════════════════════════════'
PRINT '✓ FASE 2 V237-V244 INFRASTRUCTURE COMPLETED'
PRINT '═══════════════════════════════════════════════════════════════════'
PRINT ''
PRINT 'Created Components:'
PRINT '  ✓ Compliance Schema: 1'
PRINT '  ✓ Infrastructure Tables: 3 (rls_policies, rls_session_context, rls_audit_log)'
PRINT '  ✓ Data Masking Functions: 6 (email, phone, ssn, salary, medical, biometric)'
PRINT '  ✓ RLS Filter Functions: 4 (staff, dies, work_orders, cost_estimates)'
PRINT '  ✓ RLS Procedures: 2 (sp_set_rls_context, sp_log_rls_event)'
PRINT '  ✓ RLS Policies Registered: 4'
PRINT ''
PRINT 'Status: ✓ READY FOR BACKEND INTEGRATION'
PRINT '═══════════════════════════════════════════════════════════════════'
PRINT ''

GO

SET NOCOUNT OFF
