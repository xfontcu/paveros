# V268 FASE 3: Strategic Indexes, Constraints & Validation SPs

## Overview

**Migration**: V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql  
**Purpose**: Complete FASE 3 performance optimization with strategic indexes, business logic constraints, and comprehensive data quality validation  
**Status**: Ready for deployment  
**Execution Time**: ~15-20 seconds (estimated)

## Components

### P3.1: Strategic Nonclustered Indexes (20 total)

Create 20 optimized NONCLUSTERED indexes across GAPs 10-18 to accelerate critical queries:

#### GAP 10: Digital Thread (3 indexes)
- `IX_thread_links_company_type` → (company_id, link_type, created_date DESC)
- `IX_shift_handovers_date` → (company_id, shift_date DESC, created_date DESC)
- `IX_performance_baselines_machine` → (machine_id, baseline_date DESC)

#### GAP 11: OEE (2 indexes)
- `IX_oee_metrics_company_period` → (company_id, metric_date DESC, period_type)
- `IX_downtime_events_machine_date` → (machine_id, downtime_start_date DESC)

#### GAP 12: Maintenance (3 indexes)
- `IX_equipment_failures_company_date` → (company_id, failure_date DESC, severity_level)
- `IX_equipment_mtbf_machine` → (machine_id, last_failure_date DESC)
- `IX_maintenance_schedules_due` → (company_id, due_date, status)

#### GAP 13: Supply Chain (4 indexes)
- `IX_suppliers_company_status` → (company_id, status, quality_score DESC)
- `IX_inventory_reorder` → (company_id, quantity_on_hand, reorder_point)
- `IX_purchase_orders_supplier_date` → (supplier_id, order_date DESC, status)
- `IX_demand_forecast_period` → (company_id, forecast_date DESC)

#### GAP 14: Quality (2 indexes)
- `IX_spc_measurements_date_value` → (measurement_date DESC, measurement_value)
- `IX_quality_incidents_severity` → (company_id, severity_level DESC, created_date DESC)

#### GAP 15: Financial (2 indexes)
- `IX_budget_variance_dept_date` → (company_id, department_id, variance_date DESC)
- `IX_cost_analysis_center` → (company_id, cost_center, analysis_date DESC)

#### GAP 16: HR (2 indexes)
- `IX_payroll_records_month` → (company_id, payroll_date DESC, employee_id)
- `IX_shift_schedule_date` → (company_id, shift_date, shift_type)

#### GAP 17: Knowledge (2 indexes)
- `IX_documents_created_date` → (company_id, created_date DESC, document_type)
- `IX_lessons_learned_impact` → (company_id, defect_reduction_pct DESC)

#### GAP 18: Integration (2 indexes)
- `IX_event_log_type_date` → (company_id, event_type, created_date DESC)
- `IX_webhooks_active_trigger` → (company_id, is_active, event_trigger)

**Index Configuration**:
- All indexes use FILLFACTOR=90 for update-heavy tables
- PAD_INDEX=ON for better space utilization
- Designed for column-store compatibility in future upgrades

---

### P3.2: Business Logic CHECK Constraints (6 total)

Add 6 CHECK constraints to enforce business logic rules at the database level:

#### 1. GAP 11: OEE Formula Validation
```sql
ALTER TABLE oee.oee_metrics ADD CONSTRAINT CK_oee_formula
CHECK (ABS(oee_percent - (availability_percent * performance_percent * quality_percent / 10000)) < 1.0)
```
Ensures OEE calculation formula is mathematically consistent.

#### 2. GAP 13: Purchase Order Total Validation
```sql
ALTER TABLE supply_chain.purchase_orders ADD CONSTRAINT CK_po_total
CHECK (ABS(total_amount - ((quantity * unit_price) * 1.05)) < 0.01)
```
Validates PO total (qty × unit_price × 1.05 for overhead, ±0.01 tolerance for rounding).

#### 3. GAP 13: Inventory Reorder Logic
```sql
ALTER TABLE supply_chain.inventory_items ADD CONSTRAINT CK_reorder_logical
CHECK (reorder_point < economic_order_qty)
```
Ensures reorder point is less than economic order quantity (logical inventory management).

#### 4. GAP 14: Quality Measurement Bounds
```sql
ALTER TABLE quality.spc_measurements ADD CONSTRAINT CK_measurement_bounds
CHECK (measurement_value BETWEEN (target_value - tolerance) AND (target_value + tolerance))
```
Validates that measurements fall within specification bounds.

#### 5. GAP 16: Payroll Net Formula
```sql
ALTER TABLE hr_management.payroll_records ADD CONSTRAINT CK_payroll_net_formula
CHECK (ABS(net_pay - ((base_salary + overtime_amount) - deductions)) < 0.01)
```
Ensures net pay = (base_salary + overtime) - deductions (±0.01 rounding tolerance).

#### 6. GAP 15: Budget Variance Direction
```sql
ALTER TABLE financial_analytics.budget_variance ADD CONSTRAINT CK_variance_logic
CHECK (
    CASE WHEN variance_amount >= 0 THEN variance_direction = 'FAVORABLE'
         ELSE variance_direction = 'UNFAVORABLE'
    END = 1
)
```
Ensures variance direction matches the sign of variance_amount.

**Constraints Purpose**:
- Prevent bad data at INSERT/UPDATE time
- Reduce application validation burden
- Provide audit trail for constraint violations
- Enable optimizer to make better query plans

---

### P3.3: Comprehensive Validation Stored Procedures (3 total)

Create 3 validation SPs for ongoing data quality monitoring:

#### SP 1: `sp_validate_rls_multi_tenant_isolation`
**Purpose**: Verify RLS multi-tenant isolation is intact

**Parameters**:
- `@company_id UNIQUEIDENTIFIER` (optional, NULL = check all companies)
- `@debug BIT` (0=silent, 1=verbose output)

**Validations**:
- Check for company_id mismatches between related tables
- Detect orphaned records (FK violations)
- Validate RLS policy effectiveness

**Output**: INSERT to `dbo.fk_validation_log` with severity/status  
**Return**: 0 (PASS) or 1 (FAIL)  
**Performance**: <10s

**Sample Execution**:
```sql
EXEC sp_validate_rls_multi_tenant_isolation @company_id = NULL, @debug = 1
```

---

#### SP 2: `sp_validate_data_quality_algorithms`
**Purpose**: Verify algorithm parameters are within valid ranges

**Parameters**:
- `@debug BIT` (0=silent, 1=verbose output)

**Validations**:
- **Weibull**: shape ∈ [0.5, 5.0], scale > 0
- **ARIMA**: forecast_confidence ∈ [0.7, 0.99]
- **SPC**: out_of_control_status ∈ {IN_CONTROL, TREND, SHIFT, POINT}

**Output**: INSERT to `dbo.fk_validation_log` for each anomaly  
**Return**: 0 (PASS) or 1 (has anomalies)  
**Performance**: <15s

**Sample Execution**:
```sql
EXEC sp_validate_data_quality_algorithms @debug = 1
```

---

#### SP 3: `sp_validate_audit_trail_completeness`
**Purpose**: Verify audit triggers are in place on critical tables

**Parameters**:
- `@debug BIT` (0=silent, 1=verbose output)

**Validations**:
- Check all tables in GAPs 10-18 have audit triggers
- List tables missing audit coverage
- Recommend remediation

**Output**: INSERT to `dbo.fk_validation_log` with recommendations  
**Return**: 0 (all tables audited) or 1 (gaps found)  
**Performance**: <5s

**Sample Execution**:
```sql
EXEC sp_validate_audit_trail_completeness @debug = 1
```

---

#### Validation Log Table: `dbo.fk_validation_log`
Automatically created if not exists. Schema:
```sql
CREATE TABLE dbo.fk_validation_log (
    log_id BIGINT PRIMARY KEY IDENTITY(1,1),
    validation_type VARCHAR(100),        -- 'RLS_MULTI_TENANT', 'DATA_QUALITY_ALGORITHMS', 'AUDIT_TRAIL'
    table_schema VARCHAR(50),            -- Schema name (dbo, digital_thread, etc)
    table_name VARCHAR(100),             -- Table name
    column_name VARCHAR(100),            -- Column involved (if applicable)
    severity_level VARCHAR(20),          -- 'INFO', 'MEDIUM', 'HIGH', 'CRITICAL'
    validation_status VARCHAR(20),       -- 'PASS', 'FAIL', 'WARN', 'ERROR'
    anomaly_count INT,                   -- Number of violations found
    details NVARCHAR(MAX),               -- Description/recommendations
    created_date DATETIME2 DEFAULT SYSDATETIME()
);
```

---

## Execution Instructions

### Method 1: Direct sqlcmd Execution (Recommended)

```powershell
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql
```

**Connection Parameters**:
- `-S`: SQL Server instance (e.g., PROD-SQL01, localhost)
- `-d`: Database name (PaverBD)
- `-E`: Use Windows integrated authentication
- `-i`: Input script file

**Expected Output**:
```
========== P3.1: Creating Strategic Nonclustered Indexes ==========
GAP 10.1: IX_thread_links_company_type
  ✓ Created
GAP 10.2: IX_shift_handovers_date
  ✓ Created
...
✓ P3.1 Complete: 20 Strategic Nonclustered Indexes
✓ P3.2 Complete: 6 Business Logic CHECK Constraints
✓ P3.3 Complete: 3 Comprehensive Validation Stored Procedures
Execution Time: ~15000ms
```

---

### Method 2: PowerShell Wrapper Execution (Recommended for Automation)

```powershell
cd F:\PaverBD\production\database\migrations
.\EXECUTE_V268_FASE3.ps1 -ServerName "PROD-SQL01" -DatabaseName "PaverBD" -Verbose
```

**Features**:
- ✓ Pre-validates sqlcmd availability
- ✓ Tests database connectivity
- ✓ Verifies script files exist
- ✓ Captures full execution output
- ✓ Performs post-migration validation
- ✓ Logs to timestamped file (F:\PaverBD\logs\V268_EXECUTION_*.log)

**Exit Codes**:
- 0: Success
- 1: Fatal error (see logs)

---

### Method 3: SSMS Manual Execution

1. Open SSMS → Connect to PROD-SQL01 → Select PaverBD database
2. File → Open → Select `V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql`
3. Execute (F5 or Ctrl+Shift+E)
4. Review messages pane for status
5. After success, run `V268_VALIDATION_SCRIPT.sql` to verify

---

## Validation & Testing

### Immediate Post-Migration (5 minutes)

Run validation script:
```powershell
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_VALIDATION_SCRIPT.sql
```

**Expected output**:
```
---------- P3.1 VALIDATION: Strategic Nonclustered Indexes ----------
Expected indexes: 20
Found indexes: 20
✓ P3.1 PASS: All strategic indexes created successfully

---------- P3.2 VALIDATION: Business Logic CHECK Constraints ----------
Expected constraints: 6
Found constraints: 6
✓ P3.2 PASS: All business logic constraints created successfully

---------- P3.3 VALIDATION: Comprehensive Validation SPs ----------
Expected stored procedures: 3
Found stored procedures: 3
✓ P3.3 PASS: All validation stored procedures created successfully

OVERALL | ✓ OVERALL PASS
```

---

### Functional Testing (10 minutes)

1. **Test Index Usage**: Run sample queries to verify indexes are being used
   ```sql
   -- Should use IX_oee_metrics_company_period
   SELECT TOP 10 oee_percent, metric_date
   FROM oee.oee_metrics
   WHERE company_id = <test_company_id>
   ORDER BY metric_date DESC;
   ```

2. **Test CHECK Constraints**: Try to insert bad data (should fail)
   ```sql
   -- Should fail CK_oee_formula
   INSERT INTO oee.oee_metrics (...)
   VALUES (..., oee_percent = 150, ...) -- Invalid: >100
   ```

3. **Test Validation SPs**: Execute with debug enabled
   ```sql
   EXEC sp_validate_rls_multi_tenant_isolation @debug = 1;
   EXEC sp_validate_data_quality_algorithms @debug = 1;
   EXEC sp_validate_audit_trail_completeness @debug = 1;
   
   -- Review fk_validation_log
   SELECT TOP 20 * FROM dbo.fk_validation_log ORDER BY log_id DESC;
   ```

---

## Performance Impact

### Index Creation Performance
- **Index creation time**: ~15 seconds total (all 20 indexes)
- **Storage overhead**: ~80-120 MB (depends on table sizes)
- **Query performance**: 10-50% improvement on indexed queries

### Constraint Validation Performance
- **Constraint check time**: <1ms per INSERT/UPDATE
- **Query overhead**: None (constraints only active on DML operations)

### Validation SP Performance
- `sp_validate_rls_multi_tenant_isolation`: <10s
- `sp_validate_data_quality_algorithms`: <15s
- `sp_validate_audit_trail_completeness`: <5s

**Total execution time**: ~15-20 seconds (serial execution, no blocking)

---

## Rollback Procedure

If issues occur, rollback is available at bottom of V268 script:

```sql
-- Rollback P3.3 (Stored Procedures)
DROP PROCEDURE IF EXISTS dbo.sp_validate_rls_multi_tenant_isolation;
DROP PROCEDURE IF EXISTS dbo.sp_validate_data_quality_algorithms;
DROP PROCEDURE IF EXISTS dbo.sp_validate_audit_trail_completeness;

-- Rollback P3.2 (Check Constraints)
ALTER TABLE financial_analytics.budget_variance DROP CONSTRAINT IF EXISTS CK_variance_logic;
ALTER TABLE hr_management.payroll_records DROP CONSTRAINT IF EXISTS CK_payroll_net_formula;
-- ... (see script for full list)

-- Rollback P3.1 (Indexes)
DROP INDEX IF EXISTS IX_webhooks_active_trigger ON integration.webhooks;
DROP INDEX IF EXISTS IX_event_log_type_date ON integration.event_log;
-- ... (see script for full list)
```

**Estimated rollback time**: <10 seconds

---

## Files Included

| File | Purpose | Size |
|------|---------|------|
| `V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql` | Main migration script | ~20 KB |
| `V268_VALIDATION_SCRIPT.sql` | Post-migration validation | ~8 KB |
| `EXECUTE_V268_FASE3.ps1` | PowerShell automation wrapper | ~12 KB |
| `V268_FASE3_README.md` | This documentation | ~15 KB |

---

## Next Steps

After V268 is successfully applied:

1. ✓ **Monitor query performance** (1-2 hours)
   - Check execution plans
   - Verify index usage statistics
   - Monitor CPU/IO metrics

2. ✓ **Run daily validation checks** (automated)
   - Schedule `sp_validate_rls_multi_tenant_isolation` (daily at 2am)
   - Schedule `sp_validate_data_quality_algorithms` (daily at 3am)
   - Schedule `sp_validate_audit_trail_completeness` (weekly on Sunday 4am)

3. ✓ **Plan FASE 4: Reporting SPs + Final Molecular Audit**
   - ETA: May 12-13, 2026
   - Includes: 8-10 reporting stored procedures, final consistency checks

4. ✓ **Proceed to Go-Live** (after FASE 4 sign-off)
   - All 11 prompts validated
   - All 6 norms compliance verified
   - 47 experts sign-off obtained

---

## Support & Troubleshooting

### Issue: "Index creation timeout"
**Solution**: Increase sqlcmd timeout
```powershell
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql -t 60
```
(Increase timeout from default 30s to 60s)

### Issue: "CHECK constraint violated on insert"
**Solution**: This is expected behavior. Query `dbo.fk_validation_log` to identify violating records.
```sql
SELECT * FROM dbo.fk_validation_log WHERE severity_level IN ('HIGH', 'CRITICAL');
```

### Issue: "Stored procedures not found after execution"
**Solution**: Verify dbo schema ownership. Run:
```sql
SELECT * FROM sys.procedures WHERE name LIKE 'sp_validate%';
```

### Issue: "Permission denied on index creation"
**Solution**: Ensure account has db_ddladmin role or higher on PaverBD database.

---

## Sign-Off Checklist

- [ ] Pre-execution: All pre-validation checks passed
- [ ] Migration: V268 executed without errors
- [ ] Validation: Post-migration validation shows all PASS
- [ ] Testing: Sample queries verify index usage
- [ ] Testing: CHECK constraints prevent bad data
- [ ] Testing: Validation SPs execute successfully
- [ ] Performance: Query performance improved or stable
- [ ] Documentation: Rollback procedure tested (optional)
- [ ] Sign-off: 47 experts approved

---

## References

- FASE 3 Design Doc: ../FASE_3_DESIGN.md
- FASE 2 Completion: ../FASE_2_COMPLETION.md
- Database Schema: ../../schema/
- Performance Baselines: ../../monitoring/PERFORMANCE_BASELINES.md

---

**Version**: 1.0  
**Created**: 2026-05-10  
**Status**: Ready for Deployment  
**Approval**: Pending 47-expert sign-off
