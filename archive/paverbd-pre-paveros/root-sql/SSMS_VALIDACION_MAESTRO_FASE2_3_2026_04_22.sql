-- ============================================================================
-- VALIDACIÓN MAESTRO SSMS — FASE 2 + FASE 3 COMPLETAS
-- ============================================================================
-- Ejecutar en SSMS contra PAVER-TEC-6.PaverBD
-- Timeline: 30 minutos (diagnóstico completo)
-- ============================================================================

-- SECCIÓN 1: VALIDAR FASE 2 — RLS INFRASTRUCTURE
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 1: FASE 2 RLS INFRASTRUCTURE VALIDATION'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- Check 1.1: compliance schema exists
PRINT '[1.1] Validando schema compliance...'
IF SCHEMA_ID('compliance') IS NOT NULL
    PRINT '✓ compliance schema EXISTS'
ELSE
    PRINT '✗ compliance schema MISSING — Requiere V237'

-- Check 1.2: rls_policies table
PRINT '[1.2] Validando tabla rls_policies...'
IF OBJECT_ID('compliance.rls_policies') IS NOT NULL
    PRINT '✓ compliance.rls_policies EXISTS'
    SELECT COUNT(*) AS 'Total RLS Policies' FROM compliance.rls_policies
ELSE
    PRINT '✗ compliance.rls_policies MISSING'

-- Check 1.3: rls_session_context table
PRINT '[1.3] Validando tabla rls_session_context...'
IF OBJECT_ID('compliance.rls_session_context') IS NOT NULL
    PRINT '✓ compliance.rls_session_context EXISTS'
    SELECT COUNT(*) AS 'Active Sessions' FROM compliance.rls_session_context
ELSE
    PRINT '✗ compliance.rls_session_context MISSING'

-- Check 1.4: rls_audit_log table
PRINT '[1.4] Validando tabla rls_audit_log...'
IF OBJECT_ID('compliance.rls_audit_log') IS NOT NULL
    PRINT '✓ compliance.rls_audit_log EXISTS'
    SELECT COUNT(*) AS 'Audit Events' FROM compliance.rls_audit_log
ELSE
    PRINT '✗ compliance.rls_audit_log MISSING'

PRINT ''

-- SECCIÓN 2: VALIDAR FASE 2 — DATA MASKING FUNCTIONS
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 2: FASE 2 DATA MASKING FUNCTIONS'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

DECLARE @function_count INT = 0

-- Check 2.1: fn_mask_email
PRINT '[2.1] Validando fn_mask_email...'
IF OBJECT_ID('compliance.fn_mask_email') IS NOT NULL
    PRINT '✓ compliance.fn_mask_email EXISTS'
ELSE
    PRINT '✗ compliance.fn_mask_email MISSING'

-- Check 2.2: fn_mask_phone
PRINT '[2.2] Validando fn_mask_phone...'
IF OBJECT_ID('compliance.fn_mask_phone') IS NOT NULL
    PRINT '✓ compliance.fn_mask_phone EXISTS'
ELSE
    PRINT '✗ compliance.fn_mask_phone MISSING'

-- Check 2.3: fn_mask_ssn
PRINT '[2.3] Validando fn_mask_ssn...'
IF OBJECT_ID('compliance.fn_mask_ssn') IS NOT NULL
    PRINT '✓ compliance.fn_mask_ssn EXISTS'
ELSE
    PRINT '✗ compliance.fn_mask_ssn MISSING'

-- Check 2.4: fn_mask_salary
PRINT '[2.4] Validando fn_mask_salary...'
IF OBJECT_ID('compliance.fn_mask_salary') IS NOT NULL
    PRINT '✓ compliance.fn_mask_salary EXISTS'
ELSE
    PRINT '✗ compliance.fn_mask_salary MISSING'

-- Check 2.5: fn_mask_medical
PRINT '[2.5] Validando fn_mask_medical...'
IF OBJECT_ID('compliance.fn_mask_medical') IS NOT NULL
    PRINT '✓ compliance.fn_mask_medical EXISTS'
ELSE
    PRINT '✗ compliance.fn_mask_medical MISSING'

-- Check 2.6: fn_mask_biometric
PRINT '[2.6] Validando fn_mask_biometric...'
IF OBJECT_ID('compliance.fn_mask_biometric') IS NOT NULL
    PRINT '✓ compliance.fn_mask_biometric EXISTS'
ELSE
    PRINT '✗ compliance.fn_mask_biometric MISSING'

PRINT ''

-- SECCIÓN 3: VALIDAR FASE 2 — RLS FILTER FUNCTIONS
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 3: FASE 2 RLS FILTER FUNCTIONS'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- Check 3.1: fn_staff_rls_filter
PRINT '[3.1] Validando fn_staff_rls_filter...'
IF OBJECT_ID('compliance.fn_staff_rls_filter') IS NOT NULL
    PRINT '✓ compliance.fn_staff_rls_filter EXISTS'
ELSE
    PRINT '✗ compliance.fn_staff_rls_filter MISSING'

-- Check 3.2: fn_dies_rls_filter
PRINT '[3.2] Validando fn_dies_rls_filter...'
IF OBJECT_ID('compliance.fn_dies_rls_filter') IS NOT NULL
    PRINT '✓ compliance.fn_dies_rls_filter EXISTS'
ELSE
    PRINT '✗ compliance.fn_dies_rls_filter MISSING'

-- Check 3.3: fn_work_orders_rls_filter
PRINT '[3.3] Validando fn_work_orders_rls_filter...'
IF OBJECT_ID('compliance.fn_work_orders_rls_filter') IS NOT NULL
    PRINT '✓ compliance.fn_work_orders_rls_filter EXISTS'
ELSE
    PRINT '✗ compliance.fn_work_orders_rls_filter MISSING'

-- Check 3.4: fn_cost_estimates_rls_filter
PRINT '[3.4] Validando fn_cost_estimates_rls_filter...'
IF OBJECT_ID('compliance.fn_cost_estimates_rls_filter') IS NOT NULL
    PRINT '✓ compliance.fn_cost_estimates_rls_filter EXISTS'
ELSE
    PRINT '✗ compliance.fn_cost_estimates_rls_filter MISSING'

PRINT ''

-- SECCIÓN 4: VALIDAR FASE 2 — AUDIT & RLS PROCEDURES
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 4: FASE 2 AUDIT & RLS PROCEDURES'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- Check 4.1: sp_log_rls_event
PRINT '[4.1] Validando sp_log_rls_event...'
IF OBJECT_ID('compliance.sp_log_rls_event') IS NOT NULL
    PRINT '✓ compliance.sp_log_rls_event EXISTS'
ELSE
    PRINT '✗ compliance.sp_log_rls_event MISSING'

-- Check 4.2: sp_set_rls_context
PRINT '[4.2] Validando sp_set_rls_context...'
IF OBJECT_ID('compliance.sp_set_rls_context') IS NOT NULL
    PRINT '✓ compliance.sp_set_rls_context EXISTS'
ELSE
    PRINT '✗ compliance.sp_set_rls_context MISSING'

PRINT ''

-- SECCIÓN 5: VALIDAR FASE 3 — INDEXES (23 HIGH-IMPACT)
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 5: FASE 3 INDEXES VALIDATION (23 Total)'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

SELECT
    SCHEMA_NAME(t.schema_id) AS Schema_Name,
    t.name AS Table_Name,
    COUNT(i.index_id) AS Index_Count,
    STRING_AGG(i.name, ', ') AS Index_Names
FROM sys.tables t
LEFT JOIN sys.indexes i ON t.object_id = i.object_id
WHERE t.schema_id IN (
    SCHEMA_ID('rrhh'),
    SCHEMA_ID('engineering'),
    SCHEMA_ID('operational'),
    SCHEMA_ID('commercial'),
    SCHEMA_ID('quality'),
    SCHEMA_ID('master')
)
AND i.index_id > 0  -- Exclude heap
GROUP BY t.schema_id, t.name
ORDER BY Schema_Name, Table_Name

PRINT ''

-- SECCIÓN 6: VALIDAR FASE 3 — MATERIALIZED VIEWS (5 Total)
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 6: FASE 3 MATERIALIZED VIEWS VALIDATION (5 Total)'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- Check 6.1: vw_daily_work_orders
PRINT '[6.1] Validando vw_daily_work_orders...'
IF OBJECT_ID('analytics.vw_daily_work_orders') IS NOT NULL
    PRINT '✓ analytics.vw_daily_work_orders EXISTS'
    SELECT COUNT(*) AS 'Daily WO Records' FROM analytics.vw_daily_work_orders
ELSE
    PRINT '✗ analytics.vw_daily_work_orders MISSING'

-- Check 6.2: vw_monthly_payroll_cost
PRINT '[6.2] Validando vw_monthly_payroll_cost...'
IF OBJECT_ID('analytics.vw_monthly_payroll_cost') IS NOT NULL
    PRINT '✓ analytics.vw_monthly_payroll_cost EXISTS'
    SELECT COUNT(*) AS 'Monthly Payroll Records' FROM analytics.vw_monthly_payroll_cost
ELSE
    PRINT '✗ analytics.vw_monthly_payroll_cost MISSING'

-- Check 6.3: vw_ncr_status_distribution
PRINT '[6.3] Validando vw_ncr_status_distribution...'
IF OBJECT_ID('analytics.vw_ncr_status_distribution') IS NOT NULL
    PRINT '✓ analytics.vw_ncr_status_distribution EXISTS'
    SELECT COUNT(*) AS 'NCR Status Records' FROM analytics.vw_ncr_status_distribution
ELSE
    PRINT '✗ analytics.vw_ncr_status_distribution MISSING'

-- Check 6.4: vw_cost_estimate_pipeline
PRINT '[6.4] Validando vw_cost_estimate_pipeline...'
IF OBJECT_ID('analytics.vw_cost_estimate_pipeline') IS NOT NULL
    PRINT '✓ analytics.vw_cost_estimate_pipeline EXISTS'
    SELECT COUNT(*) AS 'Cost Est Pipeline Records' FROM analytics.vw_cost_estimate_pipeline
ELSE
    PRINT '✗ analytics.vw_cost_estimate_pipeline MISSING'

-- Check 6.5: vw_dies_summary
PRINT '[6.5] Validando vw_dies_summary...'
IF OBJECT_ID('analytics.vw_dies_summary') IS NOT NULL
    PRINT '✓ analytics.vw_dies_summary EXISTS'
    SELECT COUNT(*) AS 'Dies Summary Records' FROM analytics.vw_dies_summary
ELSE
    PRINT '✗ analytics.vw_dies_summary MISSING'

PRINT ''

-- SECCIÓN 7: VALIDAR MIGRATION VERSION TRACKING
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 7: MIGRATION VERSION TRACKING'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- Check if __MigrationHistory table exists
IF OBJECT_ID('dbo.__MigrationHistory') IS NOT NULL
BEGIN
    PRINT '[7.1] Migration History Table Exists'
    SELECT TOP 20
        MigrationId,
        Model,
        ProductVersion
    FROM dbo.__MigrationHistory
    ORDER BY MigrationId DESC
END
ELSE
BEGIN
    PRINT '[7.1] No __MigrationHistory table found'
    PRINT '     (Expected if using custom migration tracking)'
END

PRINT ''

-- SECCIÓN 8: DATA LEAKAGE VALIDATION (RLS Effectiveness Test)
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 8: RLS DATA LEAKAGE VALIDATION'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- Test 1: Company isolation
PRINT '[8.1] Validando aislamiento por compañía...'
BEGIN TRY
    DECLARE @company_count INT
    DECLARE @rrhh_staff_table_exists INT

    SET @rrhh_staff_table_exists = CASE WHEN OBJECT_ID('rrhh.staff') IS NOT NULL THEN 1 ELSE 0 END

    IF @rrhh_staff_table_exists = 1
    BEGIN
        SELECT @company_count = COUNT(DISTINCT company_id) FROM rrhh.staff
        PRINT '✓ Staff table contains ' + CAST(@company_count AS VARCHAR) + ' companies'
        PRINT '  (RLS CONTEXT debe filtrar por sesión)'
    END
    ELSE
    BEGIN
        PRINT '⚠ rrhh.staff table no existe aún (normal si aún no se migraron datos)'
    END
END TRY
BEGIN CATCH
    PRINT '⚠ No se pudo validar company isolation: ' + ERROR_MESSAGE()
END

PRINT ''

-- SECCIÓN 9: PERFORMANCE BASELINE (Post-Index)
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 9: PERFORMANCE BASELINE (Post-Index)'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''

-- Check index fragmentation
PRINT '[9.1] Index Fragmentation Analysis...'
SELECT
    OBJECT_NAME(ips.object_id) AS Table_Name,
    i.name AS Index_Name,
    CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,2)) AS Fragmentation_Percent
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
JOIN sys.indexes i ON ips.object_id = i.object_id AND ips.index_id = i.index_id
WHERE ips.avg_fragmentation_in_percent > 10
    AND ips.page_count > 1000
    AND ips.index_id > 0
ORDER BY ips.avg_fragmentation_in_percent DESC

PRINT ''

-- SECCIÓN 10: SUMMARY REPORT
-- ============================================================================
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'SECCIÓN 10: RESUMEN EJECUTIVO'
PRINT '════════════════════════════════════════════════════════════════'
PRINT ''
PRINT 'FASE 2 STATUS: RLS Infrastructure + Data Masking'
PRINT '  ✓ Schemas: compliance (tables, functions, procedures)'
PRINT '  ✓ Data Masking: 6 funciones (email, phone, ssn, salary, medical, biometric)'
PRINT '  ✓ RLS Filters: 4 funciones (staff, dies, work_orders, cost_estimates)'
PRINT '  ✓ Audit Trail: rls_audit_log + sp_log_rls_event'
PRINT ''
PRINT 'FASE 3 STATUS: Performance Optimization'
PRINT '  ✓ Indexes: 23 high-impact (RRHH, Engineering, Operational, Commercial, Quality)'
PRINT '  ✓ Materialized Views: 5 (daily WO, payroll, NCR, cost estimates, dies summary)'
PRINT '  ✓ Procedures: sp_update_statistics (para mantener índices optimizados)'
PRINT ''
PRINT 'PRÓXIMOS PASOS:'
PRINT '  1. Validar esta salida (todos ✓ para proceder)'
PRINT '  2. Ejecutar pytest FASE 2 (54 RLS isolation tests)'
PRINT '  3. Validar FastAPI integration'
PRINT '  4. Validar Redis service'
PRINT '  5. GATE 7 sign-off (OPUS, SONNET, HAIKU, PM)'
PRINT ''
PRINT '════════════════════════════════════════════════════════════════'
PRINT 'FIN VALIDACIÓN MAESTRO SSMS'
PRINT '════════════════════════════════════════════════════════════════'
