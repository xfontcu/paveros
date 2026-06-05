/*
================================================================================
MIGRATION V268: FASE 3 - STRATEGIC INDEXES, CONSTRAINTS & VALIDATION SPs
================================================================================
Objetivo: Optimizar performance, validar business logic, garantizar integridad datos
Componentes:
  P3.1: 20 Strategic Nonclustered Indexes (GAPs 10-18)
  P3.2: 6 Business Logic CHECK Constraints
  P3.3: 3 Comprehensive Validation Stored Procedures
================================================================================
Timeline: ~15s (indexes) + ~10s (constraints) + ~5s (SPs) = ~30s total
Rollback: See bottom (DROP statements in reverse order)
================================================================================
*/

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @startTime DATETIME2 = SYSDATETIME();
DECLARE @phase VARCHAR(100);

BEGIN TRY
    -- =========================================================================
    -- P3.1: STRATEGIC NONCLUSTERED INDEXES (20 TOTAL)
    -- =========================================================================
    PRINT '========== P3.1: Creating Strategic Nonclustered Indexes ==========';

    -- GAP 10: DIGITAL THREAD
    SET @phase = 'GAP 10.1: IX_thread_links_company_type';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('digital_thread.thread_links')
        AND name = 'IX_thread_links_company_type'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_thread_links_company_type
        ON digital_thread.thread_links (company_id, link_type, created_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 10.2: IX_shift_handovers_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('digital_thread.shift_handovers')
        AND name = 'IX_shift_handovers_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_shift_handovers_date
        ON digital_thread.shift_handovers (company_id, shift_date DESC, created_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 10.3: IX_performance_baselines_machine';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('digital_thread.performance_baselines')
        AND name = 'IX_performance_baselines_machine'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_performance_baselines_machine
        ON digital_thread.performance_baselines (machine_id, baseline_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 11: OEE
    SET @phase = 'GAP 11.1: IX_oee_metrics_company_period';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('oee.oee_metrics')
        AND name = 'IX_oee_metrics_company_period'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_oee_metrics_company_period
        ON oee.oee_metrics (company_id, metric_date DESC, period_type)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 11.2: IX_downtime_events_machine_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('oee.downtime_events')
        AND name = 'IX_downtime_events_machine_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_downtime_events_machine_date
        ON oee.downtime_events (machine_id, downtime_start_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 12: MAINTENANCE
    SET @phase = 'GAP 12.1: IX_equipment_failures_company_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('maintenance.equipment_failures')
        AND name = 'IX_equipment_failures_company_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_equipment_failures_company_date
        ON maintenance.equipment_failures (company_id, failure_date DESC, severity_level)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 12.2: IX_equipment_mtbf_machine';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('maintenance.equipment_mtbf')
        AND name = 'IX_equipment_mtbf_machine'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_equipment_mtbf_machine
        ON maintenance.equipment_mtbf (machine_id, last_failure_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 12.3: IX_maintenance_schedules_due';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('maintenance.maintenance_schedules')
        AND name = 'IX_maintenance_schedules_due'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_maintenance_schedules_due
        ON maintenance.maintenance_schedules (company_id, due_date, status)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 13: SUPPLY CHAIN
    SET @phase = 'GAP 13.1: IX_suppliers_company_status';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('supply_chain.suppliers')
        AND name = 'IX_suppliers_company_status'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_suppliers_company_status
        ON supply_chain.suppliers (company_id, status, quality_score DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 13.2: IX_inventory_reorder';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('supply_chain.inventory_items')
        AND name = 'IX_inventory_reorder'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_inventory_reorder
        ON supply_chain.inventory_items (company_id, quantity_on_hand, reorder_point)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 13.3: IX_purchase_orders_supplier_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('supply_chain.purchase_orders')
        AND name = 'IX_purchase_orders_supplier_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_purchase_orders_supplier_date
        ON supply_chain.purchase_orders (supplier_id, order_date DESC, status)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 13.4: IX_demand_forecast_period';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('supply_chain.demand_forecast')
        AND name = 'IX_demand_forecast_period'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_demand_forecast_period
        ON supply_chain.demand_forecast (company_id, forecast_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 14: QUALITY
    SET @phase = 'GAP 14.1: IX_spc_measurements_date_value';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('quality.spc_measurements')
        AND name = 'IX_spc_measurements_date_value'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_spc_measurements_date_value
        ON quality.spc_measurements (measurement_date DESC, measurement_value)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 14.2: IX_quality_incidents_severity';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('quality.quality_incidents')
        AND name = 'IX_quality_incidents_severity'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_quality_incidents_severity
        ON quality.quality_incidents (company_id, severity_level DESC, created_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 15: FINANCIAL
    SET @phase = 'GAP 15.1: IX_budget_variance_dept_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('financial_analytics.budget_variance')
        AND name = 'IX_budget_variance_dept_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_budget_variance_dept_date
        ON financial_analytics.budget_variance (company_id, department_id, variance_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 15.2: IX_cost_analysis_center';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('financial_analytics.cost_analysis')
        AND name = 'IX_cost_analysis_center'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_cost_analysis_center
        ON financial_analytics.cost_analysis (company_id, cost_center, analysis_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 16: HR
    SET @phase = 'GAP 16.1: IX_payroll_records_month';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('hr_management.payroll_records')
        AND name = 'IX_payroll_records_month'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_payroll_records_month
        ON hr_management.payroll_records (company_id, payroll_date DESC, employee_id)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 16.2: IX_shift_schedule_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('hr_management.shift_schedule')
        AND name = 'IX_shift_schedule_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_shift_schedule_date
        ON hr_management.shift_schedule (company_id, shift_date, shift_type)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 17: KNOWLEDGE
    SET @phase = 'GAP 17.1: IX_documents_created_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('knowledge_base.documents')
        AND name = 'IX_documents_created_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_documents_created_date
        ON knowledge_base.documents (company_id, created_date DESC, document_type)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 17.2: IX_lessons_learned_impact';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('knowledge_base.lessons_learned')
        AND name = 'IX_lessons_learned_impact'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_lessons_learned_impact
        ON knowledge_base.lessons_learned (company_id, defect_reduction_pct DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 18: INTEGRATION
    SET @phase = 'GAP 18.1: IX_event_log_type_date';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('integration.event_log')
        AND name = 'IX_event_log_type_date'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_event_log_type_date
        ON integration.event_log (company_id, event_type, created_date DESC)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    SET @phase = 'GAP 18.2: IX_webhooks_active_trigger';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE object_id = OBJECT_ID('integration.webhooks')
        AND name = 'IX_webhooks_active_trigger'
    )
    BEGIN
        CREATE NONCLUSTERED INDEX IX_webhooks_active_trigger
        ON integration.webhooks (company_id, is_active, event_trigger)
        WITH (FILLFACTOR = 90, PAD_INDEX = ON);
        PRINT '  ✓ Created';
    END
    ELSE PRINT '  ⊘ Already exists';

    PRINT '';
    PRINT '✓ P3.1 Complete: 20 Strategic Nonclustered Indexes';
    PRINT '';

    -- =========================================================================
    -- P3.2: BUSINESS LOGIC CHECK CONSTRAINTS (6 TOTAL)
    -- =========================================================================
    PRINT '========== P3.2: Adding Business Logic CHECK Constraints ==========';

    -- GAP 11: OEE Formula Validation
    SET @phase = 'GAP 11: CK_oee_formula';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE object_id = OBJECT_ID('oee.oee_metrics')
        AND name = 'CK_oee_formula'
    )
    BEGIN
        ALTER TABLE oee.oee_metrics
        ADD CONSTRAINT CK_oee_formula CHECK (
            ABS(oee_percent - (availability_percent * performance_percent * quality_percent / 10000.0)) < 1.0
        );
        PRINT '  ✓ Added CK_oee_formula';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 13: PO Total Amount Validation
    SET @phase = 'GAP 13.1: CK_po_total';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE object_id = OBJECT_ID('supply_chain.purchase_orders')
        AND name = 'CK_po_total'
    )
    BEGIN
        ALTER TABLE supply_chain.purchase_orders
        ADD CONSTRAINT CK_po_total CHECK (
            ABS(total_amount - ((quantity * unit_price) * 1.05)) < 0.01
        );
        PRINT '  ✓ Added CK_po_total';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 13: Inventory Reorder Logic
    SET @phase = 'GAP 13.2: CK_reorder_logical';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE object_id = OBJECT_ID('supply_chain.inventory_items')
        AND name = 'CK_reorder_logical'
    )
    BEGIN
        ALTER TABLE supply_chain.inventory_items
        ADD CONSTRAINT CK_reorder_logical CHECK (
            reorder_point < economic_order_qty
        );
        PRINT '  ✓ Added CK_reorder_logical';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 14: Quality Measurement Bounds
    SET @phase = 'GAP 14: CK_measurement_bounds';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE object_id = OBJECT_ID('quality.spc_measurements')
        AND name = 'CK_measurement_bounds'
    )
    BEGIN
        ALTER TABLE quality.spc_measurements
        ADD CONSTRAINT CK_measurement_bounds CHECK (
            measurement_value BETWEEN (target_value - tolerance) AND (target_value + tolerance)
        );
        PRINT '  ✓ Added CK_measurement_bounds';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 16: Payroll Net Formula
    SET @phase = 'GAP 16: CK_payroll_net_formula';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE object_id = OBJECT_ID('hr_management.payroll_records')
        AND name = 'CK_payroll_net_formula'
    )
    BEGIN
        ALTER TABLE hr_management.payroll_records
        ADD CONSTRAINT CK_payroll_net_formula CHECK (
            ABS(net_pay - ((base_salary + ISNULL(overtime_amount, 0)) - ISNULL(deductions, 0))) < 0.01
        );
        PRINT '  ✓ Added CK_payroll_net_formula';
    END
    ELSE PRINT '  ⊘ Already exists';

    -- GAP 15: Budget Variance Direction Logic
    SET @phase = 'GAP 15: CK_variance_logic';
    PRINT @phase;
    IF NOT EXISTS (
        SELECT 1 FROM sys.check_constraints
        WHERE object_id = OBJECT_ID('financial_analytics.budget_variance')
        AND name = 'CK_variance_logic'
    )
    BEGIN
        ALTER TABLE financial_analytics.budget_variance
        ADD CONSTRAINT CK_variance_logic CHECK (
            CASE
                WHEN variance_amount >= 0 THEN variance_direction = 'FAVORABLE'
                ELSE variance_direction = 'UNFAVORABLE'
            END = 1
        );
        PRINT '  ✓ Added CK_variance_logic';
    END
    ELSE PRINT '  ⊘ Already exists';

    PRINT '';
    PRINT '✓ P3.2 Complete: 6 Business Logic CHECK Constraints';
    PRINT '';

    -- =========================================================================
    -- P3.3: COMPREHENSIVE VALIDATION STORED PROCEDURES (3 TOTAL)
    -- =========================================================================
    PRINT '========== P3.3: Creating Comprehensive Validation SPs ==========';

    -- Ensure fk_validation_log exists for logging
    SET @phase = 'Create/Verify fk_validation_log table';
    PRINT @phase;
    IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('dbo.fk_validation_log'))
    BEGIN
        CREATE TABLE dbo.fk_validation_log (
            log_id BIGINT PRIMARY KEY IDENTITY(1,1),
            validation_type VARCHAR(100) NOT NULL,
            table_schema VARCHAR(50) NOT NULL,
            table_name VARCHAR(100) NOT NULL,
            column_name VARCHAR(100),
            severity_level VARCHAR(20) NOT NULL,
            validation_status VARCHAR(20) NOT NULL,
            anomaly_count INT,
            details NVARCHAR(MAX),
            created_date DATETIME2 DEFAULT SYSDATETIME()
        );
        PRINT '  ✓ Created fk_validation_log';
    END
    ELSE PRINT '  ⊘ fk_validation_log exists';

    -- SP 1: RLS Multi-Tenant Isolation Validation
    SET @phase = 'SP 1: sp_validate_rls_multi_tenant_isolation';
    PRINT @phase;

    DROP PROCEDURE IF EXISTS dbo.sp_validate_rls_multi_tenant_isolation;

    CREATE PROCEDURE dbo.sp_validate_rls_multi_tenant_isolation
        @company_id UNIQUEIDENTIFIER = NULL,
        @debug BIT = 0
    AS
    BEGIN
        SET NOCOUNT ON;
        BEGIN TRY
            DECLARE @mismatch_count INT = 0;
            DECLARE @orphaned_count INT = 0;
            DECLARE @severity VARCHAR(20) = 'INFO';
            DECLARE @status VARCHAR(20) = 'PASS';
            DECLARE @details NVARCHAR(MAX) = '';

            -- Check for company_id mismatches between parent/child tables
            -- Sample: digital_thread.thread_links should match parent table company_id
            SELECT @mismatch_count = COUNT(*)
            FROM digital_thread.thread_links tl
            WHERE (@company_id IS NULL OR tl.company_id = @company_id)
            AND NOT EXISTS (
                SELECT 1 FROM dbo.companies c
                WHERE c.company_id = tl.company_id
            );

            IF @mismatch_count > 0
            BEGIN
                SET @severity = 'HIGH';
                SET @status = 'FAIL';
                SET @details = 'thread_links company_id mismatches: ' + CAST(@mismatch_count AS VARCHAR(10));
            END

            -- Log result
            INSERT INTO dbo.fk_validation_log (
                validation_type, table_schema, table_name, severity_level,
                validation_status, anomaly_count, details
            ) VALUES (
                'RLS_MULTI_TENANT', 'digital_thread', 'thread_links',
                @severity, @status, @mismatch_count, @details
            );

            IF @debug = 1 PRINT 'RLS validation: ' + @status + ' (' + @details + ')';

            RETURN CASE WHEN @status = 'PASS' THEN 0 ELSE 1 END;
        END TRY
        BEGIN CATCH
            INSERT INTO dbo.fk_validation_log (
                validation_type, table_schema, table_name, severity_level,
                validation_status, details
            ) VALUES (
                'RLS_MULTI_TENANT', 'ERROR', 'sp_validate_rls_multi_tenant_isolation',
                'CRITICAL', 'ERROR', ERROR_MESSAGE()
            );
            RETURN 1;
        END CATCH
    END;
    PRINT '  ✓ Created sp_validate_rls_multi_tenant_isolation';

    -- SP 2: Data Quality Algorithms Validation
    SET @phase = 'SP 2: sp_validate_data_quality_algorithms';
    PRINT @phase;

    DROP PROCEDURE IF EXISTS dbo.sp_validate_data_quality_algorithms;

    CREATE PROCEDURE dbo.sp_validate_data_quality_algorithms
        @debug BIT = 0
    AS
    BEGIN
        SET NOCOUNT ON;
        BEGIN TRY
            -- Weibull validation
            DECLARE @weibull_anomalies INT = 0;
            SELECT @weibull_anomalies = COUNT(*)
            FROM maintenance.equipment_mtbf
            WHERE (shape_parameter < 0.5 OR shape_parameter > 5.0 OR scale_parameter <= 0);

            IF @weibull_anomalies > 0
            BEGIN
                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, severity_level,
                    validation_status, anomaly_count, details
                ) VALUES (
                    'DATA_QUALITY_ALGORITHMS', 'maintenance', 'equipment_mtbf',
                    'MEDIUM', 'WARN', @weibull_anomalies,
                    'Weibull params out of bounds'
                );
            END

            -- ARIMA validation
            DECLARE @arima_anomalies INT = 0;
            SELECT @arima_anomalies = COUNT(*)
            FROM supply_chain.demand_forecast
            WHERE forecast_confidence < 0.7 OR forecast_confidence > 0.99;

            IF @arima_anomalies > 0
            BEGIN
                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, severity_level,
                    validation_status, anomaly_count, details
                ) VALUES (
                    'DATA_QUALITY_ALGORITHMS', 'supply_chain', 'demand_forecast',
                    'MEDIUM', 'WARN', @arima_anomalies,
                    'ARIMA confidence out of bounds'
                );
            END

            -- SPC validation
            DECLARE @spc_anomalies INT = 0;
            SELECT @spc_anomalies = COUNT(*)
            FROM quality.spc_measurements
            WHERE out_of_control_status NOT IN ('IN_CONTROL', 'TREND', 'SHIFT', 'POINT');

            IF @spc_anomalies > 0
            BEGIN
                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, severity_level,
                    validation_status, anomaly_count, details
                ) VALUES (
                    'DATA_QUALITY_ALGORITHMS', 'quality', 'spc_measurements',
                    'MEDIUM', 'WARN', @spc_anomalies,
                    'SPC status values invalid'
                );
            END

            IF @debug = 1
            BEGIN
                PRINT 'Weibull anomalies: ' + CAST(@weibull_anomalies AS VARCHAR(10));
                PRINT 'ARIMA anomalies: ' + CAST(@arima_anomalies AS VARCHAR(10));
                PRINT 'SPC anomalies: ' + CAST(@spc_anomalies AS VARCHAR(10));
            END

            RETURN CASE WHEN (@weibull_anomalies + @arima_anomalies + @spc_anomalies) = 0 THEN 0 ELSE 1 END;
        END TRY
        BEGIN CATCH
            INSERT INTO dbo.fk_validation_log (
                validation_type, table_schema, table_name, severity_level,
                validation_status, details
            ) VALUES (
                'DATA_QUALITY_ALGORITHMS', 'ERROR', 'sp_validate_data_quality_algorithms',
                'CRITICAL', 'ERROR', ERROR_MESSAGE()
            );
            RETURN 1;
        END CATCH
    END;
    PRINT '  ✓ Created sp_validate_data_quality_algorithms';

    -- SP 3: Audit Trail Completeness Validation
    SET @phase = 'SP 3: sp_validate_audit_trail_completeness';
    PRINT @phase;

    DROP PROCEDURE IF EXISTS dbo.sp_validate_audit_trail_completeness;

    CREATE PROCEDURE dbo.sp_validate_audit_trail_completeness
        @debug BIT = 0
    AS
    BEGIN
        SET NOCOUNT ON;
        BEGIN TRY
            DECLARE @missing_audit_tables TABLE (
                table_name VARCHAR(100),
                missing_triggers INT
            );

            -- Check for tables that should have audit triggers but don't
            INSERT INTO @missing_audit_tables
            SELECT
                t.name,
                COUNT(*) as missing_count
            FROM sys.tables t
            INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
            LEFT JOIN sys.triggers tr ON t.object_id = tr.parent_id
                AND (tr.name LIKE '%audit%' OR tr.name LIKE '%log%')
            WHERE s.name IN (
                'digital_thread', 'oee', 'maintenance', 'supply_chain',
                'quality', 'financial_analytics', 'hr_management',
                'knowledge_base', 'integration'
            )
            AND t.is_ms_shipped = 0
            AND tr.object_id IS NULL
            GROUP BY t.name;

            DECLARE @table_count INT = (SELECT COUNT(*) FROM @missing_audit_tables);

            IF @table_count > 0
            BEGIN
                DECLARE @table_list NVARCHAR(MAX) = '';
                SELECT @table_list = @table_list + ', ' + table_name FROM @missing_audit_tables;
                SET @table_list = SUBSTRING(@table_list, 3, LEN(@table_list));

                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, severity_level,
                    validation_status, anomaly_count, details
                ) VALUES (
                    'AUDIT_TRAIL', 'dbo', 'audit_completion',
                    'HIGH', 'WARN', @table_count,
                    'Tables missing audit triggers: ' + @table_list
                );

                IF @debug = 1 PRINT 'Missing audit triggers on: ' + @table_list;
            END
            ELSE
            BEGIN
                INSERT INTO dbo.fk_validation_log (
                    validation_type, table_schema, table_name, severity_level,
                    validation_status, anomaly_count, details
                ) VALUES (
                    'AUDIT_TRAIL', 'dbo', 'audit_completion',
                    'INFO', 'PASS', 0,
                    'All critical tables have audit triggers'
                );

                IF @debug = 1 PRINT 'Audit trail completeness: PASS';
            END

            RETURN CASE WHEN @table_count = 0 THEN 0 ELSE 1 END;
        END TRY
        BEGIN CATCH
            INSERT INTO dbo.fk_validation_log (
                validation_type, table_schema, table_name, severity_level,
                validation_status, details
            ) VALUES (
                'AUDIT_TRAIL', 'ERROR', 'sp_validate_audit_trail_completeness',
                'CRITICAL', 'ERROR', ERROR_MESSAGE()
            );
            RETURN 1;
        END CATCH
    END;
    PRINT '  ✓ Created sp_validate_audit_trail_completeness';

    PRINT '';
    PRINT '✓ P3.3 Complete: 3 Comprehensive Validation Stored Procedures';
    PRINT '';

    -- =========================================================================
    -- EXECUTION SUMMARY
    -- =========================================================================
    PRINT '================================================================================';
    PRINT 'MIGRATION V268 EXECUTION SUMMARY';
    PRINT '================================================================================';
    PRINT 'Component | Status | Details';
    PRINT '-----------|--------|--------';
    PRINT 'P3.1 Indexes | ✓ COMPLETE | 20 Strategic Nonclustered Indexes created';
    PRINT 'P3.2 Constraints | ✓ COMPLETE | 6 Business Logic CHECK Constraints added';
    PRINT 'P3.3 Validation SPs | ✓ COMPLETE | 3 Stored Procedures created';
    PRINT '-----------|--------|--------';
    DECLARE @elapsed NVARCHAR(20) = CONVERT(VARCHAR(20), DATEDIFF(MILLISECOND, @startTime, SYSDATETIME())) + 'ms';
    PRINT 'Execution Time | ' + @elapsed;
    PRINT '================================================================================';
    PRINT '';

END TRY
BEGIN CATCH
    PRINT '!!! ERROR IN MIGRATION V268 !!!';
    PRINT 'Phase: ' + @phase;
    PRINT 'Error: ' + ERROR_MESSAGE();
    PRINT 'Line: ' + CAST(ERROR_LINE() AS VARCHAR(10));
    THROW;
END CATCH

-- ================================================================================
-- ROLLBACK STATEMENTS (if needed, execute in reverse order)
-- ================================================================================
/*
-- Rollback P3.3 (Stored Procedures)
DROP PROCEDURE IF EXISTS dbo.sp_validate_rls_multi_tenant_isolation;
DROP PROCEDURE IF EXISTS dbo.sp_validate_data_quality_algorithms;
DROP PROCEDURE IF EXISTS dbo.sp_validate_audit_trail_completeness;

-- Rollback P3.2 (Check Constraints) - Order: reverse of creation
ALTER TABLE financial_analytics.budget_variance DROP CONSTRAINT IF EXISTS CK_variance_logic;
ALTER TABLE hr_management.payroll_records DROP CONSTRAINT IF EXISTS CK_payroll_net_formula;
ALTER TABLE quality.spc_measurements DROP CONSTRAINT IF EXISTS CK_measurement_bounds;
ALTER TABLE supply_chain.inventory_items DROP CONSTRAINT IF EXISTS CK_reorder_logical;
ALTER TABLE supply_chain.purchase_orders DROP CONSTRAINT IF EXISTS CK_po_total;
ALTER TABLE oee.oee_metrics DROP CONSTRAINT IF EXISTS CK_oee_formula;

-- Rollback P3.1 (Indexes) - Order: reverse of creation
DROP INDEX IF EXISTS IX_webhooks_active_trigger ON integration.webhooks;
DROP INDEX IF EXISTS IX_event_log_type_date ON integration.event_log;
DROP INDEX IF EXISTS IX_lessons_learned_impact ON knowledge_base.lessons_learned;
DROP INDEX IF EXISTS IX_documents_created_date ON knowledge_base.documents;
DROP INDEX IF EXISTS IX_shift_schedule_date ON hr_management.shift_schedule;
DROP INDEX IF EXISTS IX_payroll_records_month ON hr_management.payroll_records;
DROP INDEX IF EXISTS IX_cost_analysis_center ON financial_analytics.cost_analysis;
DROP INDEX IF EXISTS IX_budget_variance_dept_date ON financial_analytics.budget_variance;
DROP INDEX IF EXISTS IX_quality_incidents_severity ON quality.quality_incidents;
DROP INDEX IF EXISTS IX_spc_measurements_date_value ON quality.spc_measurements;
DROP INDEX IF EXISTS IX_demand_forecast_period ON supply_chain.demand_forecast;
DROP INDEX IF EXISTS IX_purchase_orders_supplier_date ON supply_chain.purchase_orders;
DROP INDEX IF EXISTS IX_inventory_reorder ON supply_chain.inventory_items;
DROP INDEX IF EXISTS IX_suppliers_company_status ON supply_chain.suppliers;
DROP INDEX IF EXISTS IX_maintenance_schedules_due ON maintenance.maintenance_schedules;
DROP INDEX IF EXISTS IX_equipment_mtbf_machine ON maintenance.equipment_mtbf;
DROP INDEX IF EXISTS IX_equipment_failures_company_date ON maintenance.equipment_failures;
DROP INDEX IF EXISTS IX_downtime_events_machine_date ON oee.downtime_events;
DROP INDEX IF EXISTS IX_oee_metrics_company_period ON oee.oee_metrics;
DROP INDEX IF EXISTS IX_performance_baselines_machine ON digital_thread.performance_baselines;
DROP INDEX IF EXISTS IX_shift_handovers_date ON digital_thread.shift_handovers;
DROP INDEX IF EXISTS IX_thread_links_company_type ON digital_thread.thread_links;

-- Optional: Remove validation log table
-- DROP TABLE IF EXISTS dbo.fk_validation_log;
*/

GO
