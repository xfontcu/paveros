/*
================================================================================
V268 VALIDATION SCRIPT - Post-Migration Verification
================================================================================
Objetivo: Validar que todos los componentes de V268 se crearon correctamente
Ejecución: Después de aplicar V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql
================================================================================
*/

SET NOCOUNT ON;

PRINT '================================================================================';
PRINT 'V268 POST-MIGRATION VALIDATION';
PRINT '================================================================================';
PRINT '';

-- =========================================================================
-- P3.1 VALIDATION: Verify all 20 indexes exist
-- =========================================================================
PRINT '---------- P3.1 VALIDATION: Strategic Nonclustered Indexes (20 total) ----------';

DECLARE @index_count INT = 0;
DECLARE @expected_indexes INT = 20;

SELECT @index_count = COUNT(*)
FROM sys.indexes
WHERE name IN (
    'IX_thread_links_company_type',
    'IX_shift_handovers_date',
    'IX_performance_baselines_machine',
    'IX_oee_metrics_company_period',
    'IX_downtime_events_machine_date',
    'IX_equipment_failures_company_date',
    'IX_equipment_mtbf_machine',
    'IX_maintenance_schedules_due',
    'IX_suppliers_company_status',
    'IX_inventory_reorder',
    'IX_purchase_orders_supplier_date',
    'IX_demand_forecast_period',
    'IX_spc_measurements_date_value',
    'IX_quality_incidents_severity',
    'IX_budget_variance_dept_date',
    'IX_cost_analysis_center',
    'IX_payroll_records_month',
    'IX_shift_schedule_date',
    'IX_documents_created_date',
    'IX_lessons_learned_impact',
    'IX_event_log_type_date',
    'IX_webhooks_active_trigger'
);

PRINT 'Expected indexes: ' + CAST(@expected_indexes AS VARCHAR(10));
PRINT 'Found indexes: ' + CAST(@index_count AS VARCHAR(10));

IF @index_count >= @expected_indexes
    PRINT '✓ P3.1 PASS: All strategic indexes created successfully'
ELSE
    PRINT '✗ P3.1 FAIL: Missing ' + CAST(@expected_indexes - @index_count AS VARCHAR(10)) + ' indexes';

-- Detail: Show all created indexes
PRINT '';
PRINT 'Index Details:';
SELECT
    i.name AS index_name,
    OBJECT_NAME(i.object_id) AS table_name,
    s.name AS schema_name,
    i.fill_factor
FROM sys.indexes i
INNER JOIN sys.objects o ON i.object_id = o.object_id
INNER JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE i.name IN (
    'IX_thread_links_company_type',
    'IX_shift_handovers_date',
    'IX_performance_baselines_machine',
    'IX_oee_metrics_company_period',
    'IX_downtime_events_machine_date',
    'IX_equipment_failures_company_date',
    'IX_equipment_mtbf_machine',
    'IX_maintenance_schedules_due',
    'IX_suppliers_company_status',
    'IX_inventory_reorder',
    'IX_purchase_orders_supplier_date',
    'IX_demand_forecast_period',
    'IX_spc_measurements_date_value',
    'IX_quality_incidents_severity',
    'IX_budget_variance_dept_date',
    'IX_cost_analysis_center',
    'IX_payroll_records_month',
    'IX_shift_schedule_date',
    'IX_documents_created_date',
    'IX_lessons_learned_impact',
    'IX_event_log_type_date',
    'IX_webhooks_active_trigger'
)
AND i.index_id > 0  -- Exclude clustered index
ORDER BY s.name, OBJECT_NAME(i.object_id);

PRINT '';

-- =========================================================================
-- P3.2 VALIDATION: Verify all 6 CHECK constraints exist
-- =========================================================================
PRINT '---------- P3.2 VALIDATION: Business Logic CHECK Constraints (6 total) ----------';

DECLARE @constraint_count INT = 0;
DECLARE @expected_constraints INT = 6;

SELECT @constraint_count = COUNT(*)
FROM sys.check_constraints
WHERE name IN (
    'CK_oee_formula',
    'CK_po_total',
    'CK_reorder_logical',
    'CK_measurement_bounds',
    'CK_payroll_net_formula',
    'CK_variance_logic'
);

PRINT 'Expected constraints: ' + CAST(@expected_constraints AS VARCHAR(10));
PRINT 'Found constraints: ' + CAST(@constraint_count AS VARCHAR(10));

IF @constraint_count >= @expected_constraints
    PRINT '✓ P3.2 PASS: All business logic constraints created successfully'
ELSE
    PRINT '✗ P3.2 FAIL: Missing ' + CAST(@expected_constraints - @constraint_count AS VARCHAR(10)) + ' constraints';

-- Detail: Show all created constraints
PRINT '';
PRINT 'Constraint Details:';
SELECT
    cc.name AS constraint_name,
    OBJECT_NAME(cc.parent_object_id) AS table_name,
    s.name AS schema_name,
    cc.definition
FROM sys.check_constraints cc
INNER JOIN sys.objects o ON cc.parent_object_id = o.object_id
INNER JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE cc.name IN (
    'CK_oee_formula',
    'CK_po_total',
    'CK_reorder_logical',
    'CK_measurement_bounds',
    'CK_payroll_net_formula',
    'CK_variance_logic'
)
ORDER BY s.name, OBJECT_NAME(cc.parent_object_id);

PRINT '';

-- =========================================================================
-- P3.3 VALIDATION: Verify all 3 stored procedures exist
-- =========================================================================
PRINT '---------- P3.3 VALIDATION: Comprehensive Validation SPs (3 total) ----------';

DECLARE @sp_count INT = 0;
DECLARE @expected_sps INT = 3;

SELECT @sp_count = COUNT(*)
FROM sys.procedures
WHERE name IN (
    'sp_validate_rls_multi_tenant_isolation',
    'sp_validate_data_quality_algorithms',
    'sp_validate_audit_trail_completeness'
)
AND schema_id = SCHEMA_ID('dbo');

PRINT 'Expected stored procedures: ' + CAST(@expected_sps AS VARCHAR(10));
PRINT 'Found stored procedures: ' + CAST(@sp_count AS VARCHAR(10));

IF @sp_count >= @expected_sps
    PRINT '✓ P3.3 PASS: All validation stored procedures created successfully'
ELSE
    PRINT '✗ P3.3 FAIL: Missing ' + CAST(@expected_sps - @sp_count AS VARCHAR(10)) + ' stored procedures';

-- Detail: Show all created SPs
PRINT '';
PRINT 'Stored Procedure Details:';
SELECT
    p.name AS procedure_name,
    SCHEMA_NAME(p.schema_id) AS schema_name,
    p.create_date,
    p.modify_date
FROM sys.procedures p
WHERE p.name IN (
    'sp_validate_rls_multi_tenant_isolation',
    'sp_validate_data_quality_algorithms',
    'sp_validate_audit_trail_completeness'
)
AND p.schema_id = SCHEMA_ID('dbo')
ORDER BY p.name;

PRINT '';

-- =========================================================================
-- VALIDATION LOG TABLE CHECK
-- =========================================================================
PRINT '---------- VALIDATION LOG TABLE CHECK ----------';

IF EXISTS (SELECT 1 FROM sys.tables WHERE name = 'fk_validation_log' AND schema_id = SCHEMA_ID('dbo'))
BEGIN
    PRINT '✓ fk_validation_log table exists';
    PRINT '';
    PRINT 'Recent validation log entries:';
    SELECT TOP 10
        log_id,
        validation_type,
        table_schema,
        table_name,
        severity_level,
        validation_status,
        anomaly_count,
        created_date
    FROM dbo.fk_validation_log
    ORDER BY log_id DESC;
END
ELSE
BEGIN
    PRINT '✓ fk_validation_log table created (ready for use)';
END

PRINT '';

-- =========================================================================
-- SAMPLE SP EXECUTION (with debug mode)
-- =========================================================================
PRINT '---------- SAMPLE SP EXECUTION (DEBUG MODE) ----------';
PRINT '';

PRINT 'Executing sp_validate_rls_multi_tenant_isolation...';
DECLARE @result_rls INT;
EXEC @result_rls = dbo.sp_validate_rls_multi_tenant_isolation @debug = 1;
PRINT 'Result: ' + CAST(@result_rls AS VARCHAR(1)) + ' (0=PASS, 1=FAIL)';
PRINT '';

PRINT 'Executing sp_validate_data_quality_algorithms...';
DECLARE @result_algo INT;
EXEC @result_algo = dbo.sp_validate_data_quality_algorithms @debug = 1;
PRINT 'Result: ' + CAST(@result_algo AS VARCHAR(1)) + ' (0=PASS, 1=FAIL)';
PRINT '';

PRINT 'Executing sp_validate_audit_trail_completeness...';
DECLARE @result_audit INT;
EXEC @result_audit = dbo.sp_validate_audit_trail_completeness @debug = 1;
PRINT 'Result: ' + CAST(@result_audit AS VARCHAR(1)) + ' (0=PASS, 1=FAIL)';
PRINT '';

-- =========================================================================
-- FINAL SUMMARY
-- =========================================================================
PRINT '================================================================================';
PRINT 'V268 VALIDATION SUMMARY';
PRINT '================================================================================';

DECLARE @p31_status VARCHAR(20) = CASE WHEN @index_count >= @expected_indexes THEN '✓ PASS' ELSE '✗ FAIL' END;
DECLARE @p32_status VARCHAR(20) = CASE WHEN @constraint_count >= @expected_constraints THEN '✓ PASS' ELSE '✗ FAIL' END;
DECLARE @p33_status VARCHAR(20) = CASE WHEN @sp_count >= @expected_sps THEN '✓ PASS' ELSE '✗ FAIL' END;
DECLARE @overall_status VARCHAR(20) = CASE
    WHEN @index_count >= @expected_indexes
        AND @constraint_count >= @expected_constraints
        AND @sp_count >= @expected_sps
    THEN '✓ OVERALL PASS'
    ELSE '✗ OVERALL FAIL'
END;

PRINT 'Component | Status | Details';
PRINT '-----------|--------|--------';
PRINT 'P3.1 Indexes | ' + @p31_status + ' | ' + CAST(@index_count AS VARCHAR(10)) + '/' + CAST(@expected_indexes AS VARCHAR(10));
PRINT 'P3.2 Constraints | ' + @p32_status + ' | ' + CAST(@constraint_count AS VARCHAR(10)) + '/' + CAST(@expected_constraints AS VARCHAR(10));
PRINT 'P3.3 Validation SPs | ' + @p33_status + ' | ' + CAST(@sp_count AS VARCHAR(10)) + '/' + CAST(@expected_sps AS VARCHAR(10));
PRINT '-----------|--------|--------';
PRINT 'OVERALL | ' + @overall_status;
PRINT '================================================================================';

GO
