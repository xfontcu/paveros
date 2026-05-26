-- ============================================================================
-- CREAR FUNCIONES FALTANTES FASE 2
-- ============================================================================
-- Ejecución: sqlcmd -S PAVER-TEC-6 -d PaverBD -i script.sql
-- ============================================================================

USE PaverBD
GO

SET ANSI_NULLS ON
SET QUOTED_IDENTIFIER ON
GO

-- SECCIÓN 1: DATA MASKING FUNCTIONS (6)
-- ============================================================================
PRINT 'Creando 6 Data Masking Functions...'
GO

-- fn_mask_email: user@example.com -> u***@example.com
CREATE OR ALTER FUNCTION compliance.fn_mask_email(@email NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    DECLARE @result NVARCHAR(MAX)

    IF @email IS NULL
        RETURN NULL

    DECLARE @atPos INT = CHARINDEX('@', @email)
    IF @atPos <= 0
        RETURN '[INVALID_EMAIL]'

    DECLARE @prefix NVARCHAR(MAX) = LEFT(@email, 1)
    DECLARE @domain NVARCHAR(MAX) = SUBSTRING(@email, @atPos, LEN(@email))

    SET @result = @prefix + REPLICATE('*', @atPos - 2) + @domain
    RETURN @result
END
GO

-- fn_mask_phone: +34912345678 -> +34***5678
CREATE OR ALTER FUNCTION compliance.fn_mask_phone(@phone NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    DECLARE @result NVARCHAR(MAX)

    IF @phone IS NULL
        RETURN NULL

    DECLARE @len INT = LEN(@phone)
    IF @len < 8
        RETURN '[INVALID_PHONE]'

    DECLARE @prefix NVARCHAR(MAX) = LEFT(@phone, 3)
    DECLARE @suffix NVARCHAR(MAX) = RIGHT(@phone, 4)

    SET @result = @prefix + REPLICATE('*', @len - 7) + @suffix
    RETURN @result
END
GO

-- fn_mask_ssn: 123-45-6789 -> ***-**-6789
CREATE OR ALTER FUNCTION compliance.fn_mask_ssn(@ssn NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    DECLARE @result NVARCHAR(MAX)

    IF @ssn IS NULL
        RETURN NULL

    IF LEN(@ssn) < 4
        RETURN '[INVALID_SSN]'

    DECLARE @suffix NVARCHAR(MAX) = RIGHT(@ssn, 4)
    SET @result = '***-**-' + @suffix
    RETURN @result
END
GO

-- fn_mask_salary: 50000 -> XXXXX
CREATE OR ALTER FUNCTION compliance.fn_mask_salary(@salary DECIMAL(15,2))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    IF @salary IS NULL
        RETURN NULL

    RETURN 'XXXXX'
END
GO

-- fn_mask_medical: any text -> [REDACTED]
CREATE OR ALTER FUNCTION compliance.fn_mask_medical(@medical_data NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    IF @medical_data IS NULL
        RETURN NULL

    RETURN '[REDACTED]'
END
GO

-- fn_mask_biometric: any text -> [ENCRYPTED]
CREATE OR ALTER FUNCTION compliance.fn_mask_biometric(@biometric_data NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    IF @biometric_data IS NULL
        RETURN NULL

    RETURN '[ENCRYPTED]'
END
GO

PRINT 'OK: 6 Data Masking Functions creadas'
GO

-- SECCIÓN 2: RLS FILTER FUNCTIONS (4)
-- ============================================================================
PRINT 'Creando 4 RLS Filter Functions...'
GO

-- fn_staff_rls_filter: Filtra staff por company_id desde context
CREATE OR ALTER FUNCTION compliance.fn_staff_rls_filter()
RETURNS TABLE
AS
RETURN
    SELECT
        s.*,
        CASE
            WHEN SESSION_CONTEXT(N'company_id') IS NULL THEN 0
            WHEN s.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT) THEN 1
            ELSE 0
        END AS rls_allowed
    FROM rrhh.staff s
    WHERE SESSION_CONTEXT(N'company_id') IS NULL
       OR s.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

-- fn_dies_rls_filter: Filtra dies por company_id desde context
CREATE OR ALTER FUNCTION compliance.fn_dies_rls_filter()
RETURNS TABLE
AS
RETURN
    SELECT
        d.*,
        CASE
            WHEN SESSION_CONTEXT(N'company_id') IS NULL THEN 0
            WHEN d.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT) THEN 1
            ELSE 0
        END AS rls_allowed
    FROM engineering.dies d
    WHERE SESSION_CONTEXT(N'company_id') IS NULL
       OR d.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

-- fn_work_orders_rls_filter: Filtra work_orders por company_id desde context
CREATE OR ALTER FUNCTION compliance.fn_work_orders_rls_filter()
RETURNS TABLE
AS
RETURN
    SELECT
        w.*,
        CASE
            WHEN SESSION_CONTEXT(N'company_id') IS NULL THEN 0
            WHEN w.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT) THEN 1
            ELSE 0
        END AS rls_allowed
    FROM operational.work_orders w
    WHERE SESSION_CONTEXT(N'company_id') IS NULL
       OR w.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

-- fn_cost_estimates_rls_filter: Filtra cost_estimates por company_id desde context
CREATE OR ALTER FUNCTION compliance.fn_cost_estimates_rls_filter()
RETURNS TABLE
AS
RETURN
    SELECT
        c.*,
        CASE
            WHEN SESSION_CONTEXT(N'company_id') IS NULL THEN 0
            WHEN c.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT) THEN 1
            ELSE 0
        END AS rls_allowed
    FROM commercial.cost_estimates c
    WHERE SESSION_CONTEXT(N'company_id') IS NULL
       OR c.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

PRINT 'OK: 4 RLS Filter Functions creadas'
GO

-- SECCIÓN 3: AUDIT & RLS PROCEDURES (2)
-- ============================================================================
PRINT 'Creando 2 Audit & RLS Procedures...'
GO

-- sp_log_rls_event: Registra eventos RLS en audit_log
CREATE OR ALTER PROCEDURE compliance.sp_log_rls_event
    @user_id NVARCHAR(128),
    @event_type NVARCHAR(50),
    @table_name NVARCHAR(128),
    @record_id INT,
    @result NVARCHAR(50),
    @details NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON

    BEGIN TRY
        INSERT INTO compliance.rls_audit_log (
            event_timestamp,
            user_id,
            event_type,
            table_name,
            record_id,
            result,
            details
        )
        VALUES (
            GETUTCDATE(),
            @user_id,
            @event_type,
            @table_name,
            @record_id,
            @result,
            @details
        )
    END TRY
    BEGIN CATCH
        -- Log error silently, don't fail the application
        PRINT 'Error logging RLS event: ' + ERROR_MESSAGE()
    END CATCH
END
GO

-- sp_set_rls_context: Establece context para la sesión actual
CREATE OR ALTER PROCEDURE compliance.sp_set_rls_context
    @user_id NVARCHAR(128),
    @company_id INT,
    @department_id INT = NULL,
    @access_level NVARCHAR(50) = 'USER'
AS
BEGIN
    SET NOCOUNT ON

    BEGIN TRY
        -- Set context values
        EXEC sp_set_session_context @key = N'user_id', @value = @user_id, @read_only = 0
        EXEC sp_set_session_context @key = N'company_id', @value = @company_id, @read_only = 0

        IF @department_id IS NOT NULL
            EXEC sp_set_session_context @key = N'department_id', @value = @department_id, @read_only = 0

        EXEC sp_set_session_context @key = N'access_level', @value = @access_level, @read_only = 0

        -- Log context setup
        INSERT INTO compliance.rls_session_context (
            context_timestamp,
            user_id,
            company_id,
            department_id,
            access_level
        )
        VALUES (
            GETUTCDATE(),
            @user_id,
            @company_id,
            @department_id,
            @access_level
        )

        -- Log event
        EXEC compliance.sp_log_rls_event
            @user_id = @user_id,
            @event_type = 'SESSION_INIT',
            @table_name = 'compliance.rls_session_context',
            @record_id = SCOPE_IDENTITY(),
            @result = 'SUCCESS',
            @details = 'RLS context initialized'

    END TRY
    BEGIN CATCH
        PRINT 'Error setting RLS context: ' + ERROR_MESSAGE()
        THROW
    END CATCH
END
GO

PRINT 'OK: 2 Audit & RLS Procedures creadas'
GO

-- SECCIÓN 4: VALIDACIÓN FINAL
-- ============================================================================
PRINT ''
PRINT 'VALIDACION FINAL - 12 FUNCIONES CREADAS'
GO

SELECT
    'fn_mask_email' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_mask_email') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL SELECT 'fn_mask_phone', CASE WHEN OBJECT_ID('compliance.fn_mask_phone') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_mask_ssn', CASE WHEN OBJECT_ID('compliance.fn_mask_ssn') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_mask_salary', CASE WHEN OBJECT_ID('compliance.fn_mask_salary') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_mask_medical', CASE WHEN OBJECT_ID('compliance.fn_mask_medical') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_mask_biometric', CASE WHEN OBJECT_ID('compliance.fn_mask_biometric') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_staff_rls_filter', CASE WHEN OBJECT_ID('compliance.fn_staff_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_dies_rls_filter', CASE WHEN OBJECT_ID('compliance.fn_dies_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_work_orders_rls_filter', CASE WHEN OBJECT_ID('compliance.fn_work_orders_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'fn_cost_estimates_rls_filter', CASE WHEN OBJECT_ID('compliance.fn_cost_estimates_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'sp_log_rls_event', CASE WHEN OBJECT_ID('compliance.sp_log_rls_event') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
UNION ALL SELECT 'sp_set_rls_context', CASE WHEN OBJECT_ID('compliance.sp_set_rls_context') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END
GO

PRINT 'FIN - FASE 2 FUNCIONES COMPLETADAS'
GO
