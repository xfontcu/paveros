-- ============================================================================
-- CREAR FUNCIONES FASE 2 ADAPTADAS A TABLAS REALES
-- ============================================================================
-- Bases en diagnóstico: tablas reales encontradas
-- - box00_adn.staff (personal)
-- - engineering.dies (herramientas)
-- - maintenance.work_orders (órdenes trabajo)
-- - compliance.rls_audit_log (auditoría)
-- ============================================================================

USE PaverBD
GO

SET ANSI_NULLS ON
SET QUOTED_IDENTIFIER ON
GO

PRINT 'CREANDO FUNCIONES RLS ADAPTADAS A ESTRUCTURA REAL'
GO

-- fn_staff_rls_filter: Filtra staff (box00_adn.staff) por company_id desde context
CREATE OR ALTER FUNCTION compliance.fn_staff_rls_filter()
RETURNS TABLE
AS
RETURN
    SELECT
        s.*,
        CASE
            WHEN SESSION_CONTEXT(N'company_id') IS NULL THEN 0
            WHEN CONVERT(INT, s.company_id) = CAST(SESSION_CONTEXT(N'company_id') AS INT) THEN 1
            ELSE 0
        END AS rls_allowed
    FROM box00_adn.staff s
    WHERE SESSION_CONTEXT(N'company_id') IS NULL
       OR CONVERT(INT, s.company_id) = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

PRINT 'OK: fn_staff_rls_filter creada (box00_adn.staff)'
GO

-- fn_dies_rls_filter: Filtra dies (engineering.dies) por company_id desde context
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

PRINT 'OK: fn_dies_rls_filter creada (engineering.dies)'
GO

-- fn_work_orders_rls_filter: Filtra work_orders (maintenance.work_orders) por company_id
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
    FROM maintenance.work_orders w
    WHERE SESSION_CONTEXT(N'company_id') IS NULL
       OR w.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

PRINT 'OK: fn_work_orders_rls_filter creada (maintenance.work_orders)'
GO

-- fn_cost_estimates_rls_filter: Filtra cost data (commercial/costing) por company_id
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
    FROM commercial.die_cost_breakdown c
    WHERE SESSION_CONTEXT(N'company_id') IS NULL
       OR c.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
GO

PRINT 'OK: fn_cost_estimates_rls_filter creada (commercial.die_cost_breakdown)'
GO

-- ============================================================================
-- CREAR AUDIT PROCEDURES (2) - ADAPTADAS A ESTRUCTURA REAL
-- ============================================================================

-- sp_log_rls_event: Registra eventos RLS en audit_log
-- Estructura real: log_id, event_type, table_name, user_id, company_id, record_count, blocked_count, allowed_count, reason, event_date
CREATE OR ALTER PROCEDURE compliance.sp_log_rls_event
    @user_id NVARCHAR(256),
    @event_type NVARCHAR(100),
    @table_name NVARCHAR(256),
    @company_id INT = NULL,
    @record_count INT = 0,
    @blocked_count INT = 0,
    @allowed_count INT = 0,
    @reason NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON

    BEGIN TRY
        INSERT INTO compliance.rls_audit_log (
            event_type,
            table_name,
            user_id,
            company_id,
            record_count,
            blocked_count,
            allowed_count,
            reason,
            event_date
        )
        VALUES (
            @event_type,
            @table_name,
            @user_id,
            @company_id,
            @record_count,
            @blocked_count,
            @allowed_count,
            @reason,
            GETDATE()
        )
    END TRY
    BEGIN CATCH
        -- Log error silently to prevent application failure
        DECLARE @error_msg NVARCHAR(MAX) = 'RLS audit error: ' + ERROR_MESSAGE()
        RAISERROR(@error_msg, 0, 1)
    END CATCH
END
GO

PRINT 'OK: sp_log_rls_event creada'
GO

-- sp_set_rls_context: Establece context para la sesión actual
CREATE OR ALTER PROCEDURE compliance.sp_set_rls_context
    @user_id NVARCHAR(256),
    @company_id INT,
    @department_id INT = NULL,
    @access_level NVARCHAR(50) = 'USER'
AS
BEGIN
    SET NOCOUNT ON

    BEGIN TRY
        -- Set SESSION_CONTEXT values
        EXEC sp_set_session_context @key = N'user_id', @value = @user_id, @read_only = 0
        EXEC sp_set_session_context @key = N'company_id', @value = CONVERT(NVARCHAR(MAX), @company_id), @read_only = 0

        IF @department_id IS NOT NULL
            EXEC sp_set_session_context @key = N'department_id', @value = CONVERT(NVARCHAR(MAX), @department_id), @read_only = 0

        EXEC sp_set_session_context @key = N'access_level', @value = @access_level, @read_only = 0

        -- Log context setup event
        EXEC compliance.sp_log_rls_event
            @user_id = @user_id,
            @event_type = 'SESSION_INIT',
            @table_name = 'compliance.rls_session_context',
            @company_id = @company_id,
            @record_count = 1,
            @blocked_count = 0,
            @allowed_count = 1,
            @reason = 'RLS context initialized'

    END TRY
    BEGIN CATCH
        DECLARE @error_msg NVARCHAR(MAX) = 'RLS context error: ' + ERROR_MESSAGE()
        RAISERROR(@error_msg, 16, 1)
    END CATCH
END
GO

PRINT 'OK: sp_set_rls_context creada'
GO

-- ============================================================================
-- VALIDACIÓN FINAL
-- ============================================================================

PRINT ''
PRINT 'VALIDACION FINAL - 12 FUNCIONES ADAPTADAS'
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
ORDER BY ObjectName
GO

PRINT ''
PRINT 'FIN - FASE 2 FUNCIONES COMPLETADAS ADAPTADAS'
GO
