-- ======================================================================
-- MIGRATION V226: RLS POLICIES & DATA MASKING
-- Date: 2026-04-21
-- Purpose: Enable Row-Level Security for FASE 2
-- ======================================================================

USE PaverBD;
GO

PRINT '========== Starting V226 Migration =========='

-- ======================================================================
-- SECTION 1: RLS Context Setup Procedure
-- ======================================================================

IF OBJECT_ID('dbo.sp_set_rls_context', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_set_rls_context;
GO

CREATE PROCEDURE dbo.sp_set_rls_context
    @user_id NVARCHAR(50),
    @company_id INT,
    @security_level INT = 1,
    @departments NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Set SESSION_CONTEXT for RLS filtering
    EXEC sp_set_context @key=N'user_id', @value=@user_id;
    EXEC sp_set_context @key=N'company_id', @value=CAST(@company_id AS NVARCHAR(10));
    EXEC sp_set_context @key=N'security_level', @value=CAST(@security_level AS NVARCHAR(10));

    IF @departments IS NOT NULL
        EXEC sp_set_context @key=N'departments', @value=@departments;

    -- Audit log
    BEGIN TRY
        INSERT INTO dbo.audit_ledger (user_id, action, entity_type, timestamp, details)
        VALUES (@user_id, 'RLS_CONTEXT_SET', 'SESSION_CONTEXT', GETUTCDATE(),
                'company=' + CAST(@company_id AS VARCHAR(10)) + ',level=' + CAST(@security_level AS VARCHAR(10)));
    END TRY
    BEGIN CATCH
        -- Non-blocking error (audit logging failure shouldn't break RLS)
        PRINT 'WARNING: Audit logging failed (non-critical)'
    END CATCH
END;
GO

PRINT '✅ sp_set_rls_context procedure created'

-- ======================================================================
-- SECTION 2: RLS Filter Functions (4 critical tables)
-- ======================================================================

-- Policy 1: rrhh.empleados (CRITICAL: salary, medical_data, biometric)
IF OBJECT_ID('dbo.fn_rls_empleados_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_empleados_filter;
GO

CREATE FUNCTION dbo.fn_rls_empleados_filter (@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
       OR CAST(SESSION_CONTEXT(N'security_level') AS INT) >= 5;
GO

-- Policy 2: engineering.dies (HIGH: calibration, measurements)
IF OBJECT_ID('dbo.fn_rls_dies_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_dies_filter;
GO

CREATE FUNCTION dbo.fn_rls_dies_filter (@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
       OR CAST(SESSION_CONTEXT(N'security_level') AS INT) >= 4;
GO

-- Policy 3: commercial.cost_estimates (HIGH: profit margins, pricing)
IF OBJECT_ID('dbo.fn_rls_cost_estimates_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_cost_estimates_filter;
GO

CREATE FUNCTION dbo.fn_rls_cost_estimates_filter (@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
       OR CAST(SESSION_CONTEXT(N'security_level') AS INT) >= 4;
GO

-- Policy 4: quality.non_conformities (MEDIUM: NCR isolation)
IF OBJECT_ID('dbo.fn_rls_ncr_filter', 'IF') IS NOT NULL
    DROP FUNCTION dbo.fn_rls_ncr_filter;
GO

CREATE FUNCTION dbo.fn_rls_ncr_filter (@company_id INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS result
    WHERE @company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
       OR CAST(SESSION_CONTEXT(N'security_level') AS INT) >= 4;
GO

PRINT '✅ RLS filter functions created (4)'

-- ======================================================================
-- SECTION 3: RLS Security Policies (bind filters to tables)
-- ======================================================================

-- Policy on rrhh.empleados
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_empleados')
BEGIN
    CREATE SECURITY POLICY rls_policy_empleados
        ADD FILTER PREDICATE dbo.fn_rls_empleados_filter(company_id)
        ON rrhh.empleados
        WITH (STATE = ON);
    PRINT '✅ Created RLS policy on rrhh.empleados'
END
ELSE
    PRINT '⚠️  RLS policy on rrhh.empleados already exists'
GO

-- Policy on engineering.dies
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_dies')
BEGIN
    CREATE SECURITY POLICY rls_policy_dies
        ADD FILTER PREDICATE dbo.fn_rls_dies_filter(company_id)
        ON engineering.dies
        WITH (STATE = ON);
    PRINT '✅ Created RLS policy on engineering.dies'
END
ELSE
    PRINT '⚠️  RLS policy on engineering.dies already exists'
GO

-- Policy on commercial.cost_estimates
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_cost_estimates')
BEGIN
    CREATE SECURITY POLICY rls_policy_cost_estimates
        ADD FILTER PREDICATE dbo.fn_rls_cost_estimates_filter(company_id)
        ON commercial.cost_estimates
        WITH (STATE = ON);
    PRINT '✅ Created RLS policy on commercial.cost_estimates'
END
ELSE
    PRINT '⚠️  RLS policy on commercial.cost_estimates already exists'
GO

-- Policy on quality.non_conformities
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'rls_policy_ncr')
BEGIN
    CREATE SECURITY POLICY rls_policy_ncr
        ADD FILTER PREDICATE dbo.fn_rls_ncr_filter(company_id)
        ON quality.non_conformities
        WITH (STATE = ON);
    PRINT '✅ Created RLS policy on quality.non_conformities'
END
ELSE
    PRINT '⚠️  RLS policy on quality.non_conformities already exists'
GO

PRINT '✅ RLS security policies created (4)'

-- ======================================================================
-- SECTION 4: Data Masking Functions
-- ======================================================================

-- Mask salary: 25000.50 → XXXXX.XX (only L4+ see full amount)
IF OBJECT_ID('dbo.fn_mask_salary', 'SF') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_salary;
GO

CREATE FUNCTION dbo.fn_mask_salary (@salary DECIMAL(10,2), @security_level INT)
RETURNS VARCHAR(20)
AS
BEGIN
    RETURN CASE
        WHEN @security_level >= 4 THEN FORMAT(@salary, 'N2')
        ELSE 'XXXXX.XX'
    END
END;
GO

-- Mask email: test@example.com → t***@example.com
IF OBJECT_ID('dbo.fn_mask_email', 'SF') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_email;
GO

CREATE FUNCTION dbo.fn_mask_email (@email NVARCHAR(255), @security_level INT)
RETURNS NVARCHAR(255)
AS
BEGIN
    IF @security_level >= 3
        RETURN @email
    ELSE
        DECLARE @first CHAR(1) = SUBSTRING(@email, 1, 1)
        DECLARE @domain NVARCHAR(255) = SUBSTRING(@email, CHARINDEX('@', @email), LEN(@email))
        RETURN @first + '***' + @domain
END;
GO

-- Mask DNI: 12345678A → XXXXXXXX (only L5 admin sees)
IF OBJECT_ID('dbo.fn_mask_dni', 'SF') IS NOT NULL
    DROP FUNCTION dbo.fn_mask_dni;
GO

CREATE FUNCTION dbo.fn_mask_dni (@dni NVARCHAR(20), @security_level INT)
RETURNS NVARCHAR(20)
AS
BEGIN
    RETURN CASE WHEN @security_level >= 5 THEN @dni ELSE 'XXXXXXXX' END
END;
GO

PRINT '✅ Data masking functions created (3)'

-- ======================================================================
-- SECTION 5: Audit Trail Enhancement
-- ======================================================================

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
              WHERE TABLE_NAME = 'audit_ledger' AND COLUMN_NAME = 'correlation_id')
BEGIN
    ALTER TABLE dbo.audit_ledger ADD correlation_id NVARCHAR(36) DEFAULT NEWID();
    PRINT '✅ Added correlation_id column to audit_ledger'
END
ELSE
    PRINT '⚠️  correlation_id column already exists'

IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
              WHERE TABLE_NAME = 'audit_ledger' AND COLUMN_NAME = 'data_sensitivity')
BEGIN
    ALTER TABLE dbo.audit_ledger ADD data_sensitivity VARCHAR(20) DEFAULT 'normal';
    PRINT '✅ Added data_sensitivity column to audit_ledger'
END
ELSE
    PRINT '⚠️  data_sensitivity column already exists'

-- ======================================================================
-- SECTION 6: Validation Queries
-- ======================================================================

PRINT ''
PRINT '========== VALIDATION RESULTS =========='

PRINT 'RLS Security Policies:'
SELECT
    name AS policy_name,
    'CREATED' AS status
FROM sys.security_policies
WHERE name LIKE 'rls_%'
ORDER BY name;

PRINT 'RLS Filter Functions:'
SELECT
    name AS function_name,
    'CREATED' AS status
FROM sys.objects
WHERE name LIKE 'fn_rls_%' AND type = 'IF'
ORDER BY name;

PRINT 'Data Masking Functions:'
SELECT
    name AS function_name,
    'CREATED' AS status
FROM sys.objects
WHERE name LIKE 'fn_mask_%' AND type = 'SF'
ORDER BY name;

PRINT ''
PRINT '========== V226 MIGRATION COMPLETED SUCCESSFULLY =========='
PRINT 'Components created:'
PRINT '  ✅ sp_set_rls_context procedure'
PRINT '  ✅ 4 RLS filter functions'
PRINT '  ✅ 4 RLS security policies'
PRINT '  ✅ 3 data masking functions'
PRINT '  ✅ 2 audit_ledger columns'
PRINT ''
PRINT 'Next step: Integrate @rls_required decorator into 50 critical endpoints'
GO
