-- ============================================================================
-- VALIDACIÓN SSMS ROBUSTA — FASE 2 + FASE 3
-- ============================================================================
-- Ejecutar en SSMS contra PAVER-TEC-6.PaverBD
-- ============================================================================

SET NOCOUNT ON
SET ANSI_WARNINGS OFF

-- SECCIÓN 1: VALIDAR FASE 2 INFRASTRUCTURE
PRINT 'VALIDACION FASE 2 - RLS INFRASTRUCTURE'
GO

-- Check compliance schema
IF SCHEMA_ID('compliance') IS NOT NULL
    PRINT 'OK: compliance schema exists'
ELSE
    PRINT 'ERROR: compliance schema missing'
GO

-- Check RLS tables
IF OBJECT_ID('compliance.rls_policies') IS NOT NULL
    PRINT 'OK: compliance.rls_policies exists'
ELSE
    PRINT 'ERROR: compliance.rls_policies missing'
GO

IF OBJECT_ID('compliance.rls_session_context') IS NOT NULL
    PRINT 'OK: compliance.rls_session_context exists'
ELSE
    PRINT 'ERROR: compliance.rls_session_context missing'
GO

IF OBJECT_ID('compliance.rls_audit_log') IS NOT NULL
    PRINT 'OK: compliance.rls_audit_log exists'
ELSE
    PRINT 'ERROR: compliance.rls_audit_log missing'
GO

-- SECCIÓN 2: VALIDAR MASKING FUNCTIONS
PRINT 'VALIDACION FASE 2 - DATA MASKING FUNCTIONS'
GO

IF OBJECT_ID('compliance.fn_mask_email') IS NOT NULL
    PRINT 'OK: fn_mask_email exists'
ELSE
    PRINT 'ERROR: fn_mask_email missing'
GO

IF OBJECT_ID('compliance.fn_mask_phone') IS NOT NULL
    PRINT 'OK: fn_mask_phone exists'
ELSE
    PRINT 'ERROR: fn_mask_phone missing'
GO

IF OBJECT_ID('compliance.fn_mask_ssn') IS NOT NULL
    PRINT 'OK: fn_mask_ssn exists'
ELSE
    PRINT 'ERROR: fn_mask_ssn missing'
GO

IF OBJECT_ID('compliance.fn_mask_salary') IS NOT NULL
    PRINT 'OK: fn_mask_salary exists'
ELSE
    PRINT 'ERROR: fn_mask_salary missing'
GO

IF OBJECT_ID('compliance.fn_mask_medical') IS NOT NULL
    PRINT 'OK: fn_mask_medical exists'
ELSE
    PRINT 'ERROR: fn_mask_medical missing'
GO

IF OBJECT_ID('compliance.fn_mask_biometric') IS NOT NULL
    PRINT 'OK: fn_mask_biometric exists'
ELSE
    PRINT 'ERROR: fn_mask_biometric missing'
GO

-- SECCIÓN 3: VALIDAR RLS FILTER FUNCTIONS
PRINT 'VALIDACION FASE 2 - RLS FILTER FUNCTIONS'
GO

IF OBJECT_ID('compliance.fn_staff_rls_filter') IS NOT NULL
    PRINT 'OK: fn_staff_rls_filter exists'
ELSE
    PRINT 'ERROR: fn_staff_rls_filter missing'
GO

IF OBJECT_ID('compliance.fn_dies_rls_filter') IS NOT NULL
    PRINT 'OK: fn_dies_rls_filter exists'
ELSE
    PRINT 'ERROR: fn_dies_rls_filter missing'
GO

IF OBJECT_ID('compliance.fn_work_orders_rls_filter') IS NOT NULL
    PRINT 'OK: fn_work_orders_rls_filter exists'
ELSE
    PRINT 'ERROR: fn_work_orders_rls_filter missing'
GO

IF OBJECT_ID('compliance.fn_cost_estimates_rls_filter') IS NOT NULL
    PRINT 'OK: fn_cost_estimates_rls_filter exists'
ELSE
    PRINT 'ERROR: fn_cost_estimates_rls_filter missing'
GO

-- SECCIÓN 4: VALIDAR PROCEDURES
PRINT 'VALIDACION FASE 2 - AUDIT PROCEDURES'
GO

IF OBJECT_ID('compliance.sp_log_rls_event') IS NOT NULL
    PRINT 'OK: sp_log_rls_event exists'
ELSE
    PRINT 'ERROR: sp_log_rls_event missing'
GO

IF OBJECT_ID('compliance.sp_set_rls_context') IS NOT NULL
    PRINT 'OK: sp_set_rls_context exists'
ELSE
    PRINT 'ERROR: sp_set_rls_context missing'
GO

-- SECCIÓN 5: COUNT FASE 2 COMPLIANCE OBJECTS
PRINT 'CONTADOR OBJETOS FASE 2'
GO

SELECT
    'compliance.rls_policies' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.rls_policies') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'compliance.rls_session_context' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.rls_session_context') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'compliance.rls_audit_log' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.rls_audit_log') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_mask_email' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_mask_email') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_mask_phone' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_mask_phone') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_mask_ssn' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_mask_ssn') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_mask_salary' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_mask_salary') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_mask_medical' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_mask_medical') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_mask_biometric' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_mask_biometric') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_staff_rls_filter' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_staff_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_dies_rls_filter' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_dies_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_work_orders_rls_filter' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_work_orders_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'fn_cost_estimates_rls_filter' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.fn_cost_estimates_rls_filter') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'sp_log_rls_event' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.sp_log_rls_event') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
UNION ALL
SELECT
    'sp_set_rls_context' AS ObjectName,
    CASE WHEN OBJECT_ID('compliance.sp_set_rls_context') IS NOT NULL THEN 'EXISTS' ELSE 'MISSING' END AS Status
GO

-- SECCIÓN 6: VALIDAR FASE 3 INDEXES
PRINT 'VALIDACION FASE 3 - HIGH IMPACT INDEXES'
GO

SELECT
    SCHEMA_NAME(t.schema_id) AS SchemaName,
    t.name AS TableName,
    COUNT(i.index_id) AS IndexCount,
    MAX(CAST(s.user_seeks AS INT)) AS UserSeeks,
    MAX(CAST(s.user_scans AS INT)) AS UserScans
FROM sys.tables t
LEFT JOIN sys.indexes i ON t.object_id = i.object_id AND i.index_id > 0
LEFT JOIN sys.dm_db_index_usage_stats s ON i.object_id = s.object_id AND i.index_id = s.index_id
WHERE t.schema_id IN (SCHEMA_ID('rrhh'), SCHEMA_ID('engineering'), SCHEMA_ID('operational'), SCHEMA_ID('commercial'), SCHEMA_ID('quality'), SCHEMA_ID('master'))
GROUP BY t.schema_id, t.name
ORDER BY SchemaName, TableName
GO

-- SECCIÓN 7: VALIDAR FASE 3 VIEWS
PRINT 'VALIDACION FASE 3 - MATERIALIZED VIEWS'
GO

IF OBJECT_ID('analytics.vw_daily_work_orders') IS NOT NULL
    PRINT 'OK: analytics.vw_daily_work_orders exists'
ELSE
    PRINT 'ERROR: analytics.vw_daily_work_orders missing'
GO

IF OBJECT_ID('analytics.vw_monthly_payroll_cost') IS NOT NULL
    PRINT 'OK: analytics.vw_monthly_payroll_cost exists'
ELSE
    PRINT 'ERROR: analytics.vw_monthly_payroll_cost missing'
GO

IF OBJECT_ID('analytics.vw_ncr_status_distribution') IS NOT NULL
    PRINT 'OK: analytics.vw_ncr_status_distribution exists'
ELSE
    PRINT 'ERROR: analytics.vw_ncr_status_distribution missing'
GO

IF OBJECT_ID('analytics.vw_cost_estimate_pipeline') IS NOT NULL
    PRINT 'OK: analytics.vw_cost_estimate_pipeline exists'
ELSE
    PRINT 'ERROR: analytics.vw_cost_estimate_pipeline missing'
GO

IF OBJECT_ID('analytics.vw_dies_summary') IS NOT NULL
    PRINT 'OK: analytics.vw_dies_summary exists'
ELSE
    PRINT 'ERROR: analytics.vw_dies_summary missing'
GO

-- SECCIÓN 8: RESUMEN FINAL
PRINT 'RESUMEN VALIDACION FASE 2 Y 3'
GO

DECLARE @fase2_count INT = 0
DECLARE @fase3_count INT = 0

SET @fase2_count = (
    SELECT COUNT(*) FROM (
        SELECT CASE WHEN OBJECT_ID('compliance.rls_policies') IS NOT NULL THEN 1 ELSE 0 END AS ct
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.rls_session_context') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.rls_audit_log') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_mask_email') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_mask_phone') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_mask_ssn') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_mask_salary') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_mask_medical') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_mask_biometric') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_staff_rls_filter') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_dies_rls_filter') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_work_orders_rls_filter') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.fn_cost_estimates_rls_filter') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.sp_log_rls_event') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('compliance.sp_set_rls_context') IS NOT NULL THEN 1 ELSE 0 END
    ) AS cnt(ct)
    WHERE ct = 1
)

SET @fase3_count = (
    SELECT COUNT(*) FROM (
        SELECT CASE WHEN OBJECT_ID('analytics.vw_daily_work_orders') IS NOT NULL THEN 1 ELSE 0 END AS ct
        UNION ALL SELECT CASE WHEN OBJECT_ID('analytics.vw_monthly_payroll_cost') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('analytics.vw_ncr_status_distribution') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('analytics.vw_cost_estimate_pipeline') IS NOT NULL THEN 1 ELSE 0 END
        UNION ALL SELECT CASE WHEN OBJECT_ID('analytics.vw_dies_summary') IS NOT NULL THEN 1 ELSE 0 END
    ) AS cnt(ct)
    WHERE ct = 1
)

SELECT
    'FASE 2 RLS INFRASTRUCTURE' AS Validation,
    @fase2_count AS ObjectsFound,
    '15' AS ObjectsExpected,
    CASE WHEN @fase2_count = 15 THEN 'PASSED' ELSE 'INCOMPLETE' END AS Status
UNION ALL
SELECT
    'FASE 3 PERFORMANCE VIEWS' AS Validation,
    @fase3_count AS ObjectsFound,
    '5' AS ObjectsExpected,
    CASE WHEN @fase3_count = 5 THEN 'PASSED' ELSE 'INCOMPLETE' END AS Status
GO

PRINT 'FIN VALIDACION SSMS FASE 2 + 3'
GO
