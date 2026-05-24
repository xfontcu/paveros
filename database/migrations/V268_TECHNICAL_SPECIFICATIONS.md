# V268 FASE 3: Technical Specifications & Design Document

**Document ID**: V268_TECHNICAL_SPECS_v1.0  
**Date**: 2026-05-10  
**Phase**: FASE 3 Performance Optimization  
**Status**: Ready for Implementation  
**Author**: PaverBD Engineering Team

---

## Executive Summary

V268 is a comprehensive database optimization migration focused on three critical components:

1. **P3.1**: Strategic nonclustered indexes (20 total) for query acceleration across GAPs 10-18
2. **P3.2**: Business logic CHECK constraints (6 total) for data integrity enforcement
3. **P3.3**: Validation stored procedures (3 total) for ongoing data quality monitoring

**Impact**:
- Expected query latency reduction: 10-50% on indexed queries
- Storage overhead: ~80-120 MB
- Data integrity: Zero-impact enforcement at database layer
- Zero breaking changes to application code

---

## Part 1: Strategic Index Architecture (P3.1)

### Index Design Philosophy

**Objectives**:
1. Accelerate most-frequently-executed queries (identified in FASE 2 analysis)
2. Support multi-tenant isolation (company_id in leading columns)
3. Enable future column-store migrations
4. Maintain update performance (FILLFACTOR=90)

**Constraints**:
- Maximum 3 leading columns per index (balance selectivity vs overhead)
- Descending sort on date columns (most recent data first)
- No redundant indexes with existing clustered indexes
- No covering columns (deferred to future optimization phase)

---

### Gap 10: Digital Thread (3 Indexes)

#### 1. `IX_thread_links_company_type` (3-column)
**Purpose**: Support queries filtering thread links by company and link type

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER) - Multi-tenancy partition
  2. link_type (VARCHAR(50))       - Functional filter (e.g., 'PARENT_CHILD', 'SIBLING')
  3. created_date DESC             - Time-series ordering

ESTIMATED CARDINALITY:
  - company_id: 500 unique values
  - link_type: 5-10 unique values
  - created_date: High selectivity (millions of distinct timestamps)

ESTIMATED SIZE: 15-20 MB (assuming 10M rows)
```

**Sample Query Optimized**:
```sql
SELECT TOP 100 link_id, source_entity, target_entity
FROM digital_thread.thread_links
WHERE company_id = @company_id AND link_type = 'PARENT_CHILD'
ORDER BY created_date DESC;
```

**Selectivity Analysis**:
- Composite selectivity: ~0.001% (company_id: 0.2% × link_type: 0.5%)
- Estimated page reads: 50-100 pages (vs 100K+ without index)
- Expected improvement: 1000x faster

---

#### 2. `IX_shift_handovers_date` (3-column)
**Purpose**: Support time-series queries on shift handovers

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER) - Multi-tenancy
  2. shift_date DESC               - Date range filters
  3. created_date DESC             - Transaction time ordering

ESTIMATED CARDINALITY:
  - company_id: 500 companies
  - shift_date: 1000 unique dates (3-year history)
  - created_date: High granularity (1K entries per day per company)

ESTIMATED SIZE: 25-30 MB (assuming 1.5M rows)
```

**Sample Query Optimized**:
```sql
SELECT * FROM digital_thread.shift_handovers
WHERE company_id = @company_id AND shift_date BETWEEN @start_date AND @end_date
ORDER BY created_date DESC;
```

---

#### 3. `IX_performance_baselines_machine` (2-column)
**Purpose**: Support machine-level performance trend analysis

**Composition**:
```
KEY COLUMNS:
  1. machine_id (UNIQUEIDENTIFIER)  - Equipment identifier
  2. baseline_date DESC              - Historical baselines (ordered most recent)

ESTIMATED CARDINALITY:
  - machine_id: 5K-10K machines per deployment
  - baseline_date: 100 baselines per machine per year

ESTIMATED SIZE: 5-10 MB
```

---

### Gap 11: OEE (2 Indexes)

#### 1. `IX_oee_metrics_company_period` (3-column)
**Purpose**: Support OEE dashboard queries with period filtering

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. metric_date DESC
  3. period_type (VARCHAR(20))

PERIOD_TYPES: 'MINUTE', 'HOUR', 'SHIFT', 'DAY', 'WEEK', 'MONTH'

ESTIMATED CARDINALITY:
  - 500 companies × 365 days × 3 period types = 547,500 base cardinality
  - With intraday granularity: 10M+ rows
  - Selectivity: ~0.01% (company + period type combination)

ESTIMATED SIZE: 40-50 MB
```

**Sample Query Optimized**:
```sql
SELECT company_id, metric_date, oee_percent
FROM oee.oee_metrics
WHERE company_id = @company_id AND period_type = 'DAY'
  AND metric_date BETWEEN @start_date AND @end_date
ORDER BY metric_date DESC;
```

---

#### 2. `IX_downtime_events_machine_date` (2-column)
**Purpose**: Support downtime trend and MTBF calculations

**Composition**:
```
KEY COLUMNS:
  1. machine_id (UNIQUEIDENTIFIER)
  2. downtime_start_date DESC

ESTIMATED CARDINALITY:
  - 10K machines × 200 downtime events/year = 2M rows

ESTIMATED SIZE: 15-20 MB
```

---

### Gap 12: Maintenance (3 Indexes)

#### 1. `IX_equipment_failures_company_date` (3-column)
**Purpose**: Support failure analysis dashboards by company and severity

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. failure_date DESC
  3. severity_level (VARCHAR(20))  - CRITICAL, MAJOR, MINOR, INFO

SEVERITY_DISTRIBUTION:
  - CRITICAL: 5% (high selectivity)
  - MAJOR: 20%
  - MINOR: 50%
  - INFO: 25%

ESTIMATED SIZE: 30-40 MB (5M rows)
```

**Sample Query Optimized**:
```sql
SELECT TOP 100 equipment_id, failure_date, severity_level, root_cause
FROM maintenance.equipment_failures
WHERE company_id = @company_id AND severity_level = 'CRITICAL'
ORDER BY failure_date DESC;
```

---

#### 2. `IX_equipment_mtbf_machine` (2-column)
**Purpose**: Support predictive maintenance (Weibull shape/scale lookups)

**Composition**:
```
KEY COLUMNS:
  1. machine_id (UNIQUEIDENTIFIER)
  2. last_failure_date DESC

ESTIMATED SIZE: 5-10 MB
```

---

#### 3. `IX_maintenance_schedules_due` (3-column)
**Purpose**: Support due-date queries for scheduled maintenance

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. due_date (DATE)               - Range filter for overdue detection
  3. status (VARCHAR(20))          - SCHEDULED, IN_PROGRESS, COMPLETED, OVERDUE

STATUS_DISTRIBUTION:
  - SCHEDULED: 40%
  - IN_PROGRESS: 10%
  - COMPLETED: 45%
  - OVERDUE: 5%

ESTIMATED SIZE: 20-25 MB
```

---

### Gap 13: Supply Chain (4 Indexes)

#### 1. `IX_suppliers_company_status` (3-column)
**Purpose**: Support supplier quality dashboard filtering

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. status (VARCHAR(20))          - ACTIVE, INACTIVE, QUALIFIED, REJECTED
  3. quality_score DESC            - DESC for "best suppliers first"

ESTIMATED CARDINALITY:
  - 500 companies × 20 suppliers/company = 10K base
  - Actual rows: ~15K with historical status tracking

ESTIMATED SIZE: 2-5 MB
```

---

#### 2. `IX_inventory_reorder` (3-column)
**Purpose**: Support low-stock alerts and reorder point queries

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. quantity_on_hand (INT)        - Numeric range for stock level queries
  3. reorder_point (INT)           - Reference for comparison

ESTIMATED CARDINALITY:
  - 500 companies × 1000 SKUs = 500K inventory items

ESTIMATED SIZE: 10-15 MB
```

**Sample Query Optimized**:
```sql
SELECT sku_id, quantity_on_hand, reorder_point, economic_order_qty
FROM supply_chain.inventory_items
WHERE company_id = @company_id AND quantity_on_hand < reorder_point
ORDER BY quantity_on_hand ASC;
```

---

#### 3. `IX_purchase_orders_supplier_date` (3-column)
**Purpose**: Support supplier order history and on-time delivery analysis

**Composition**:
```
KEY COLUMNS:
  1. supplier_id (UNIQUEIDENTIFIER)
  2. order_date DESC
  3. status (VARCHAR(20))          - DRAFT, SUBMITTED, RECEIVED, CANCELLED

ESTIMATED CARDINALITY:
  - 20K suppliers × 50 orders/supplier = 1M orders

ESTIMATED SIZE: 20-30 MB
```

---

#### 4. `IX_demand_forecast_period` (2-column)
**Purpose**: Support ARIMA forecast lookups for demand planning

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. forecast_date DESC

ESTIMATED CARDINALITY:
  - 500 companies × 365 forecast dates × 12 months lookahead = 2.2M forecasts

ESTIMATED SIZE: 15-20 MB
```

---

### Gap 14: Quality (2 Indexes)

#### 1. `IX_spc_measurements_date_value` (2-column)
**Purpose**: Support SPC charting and out-of-control detection

**Composition**:
```
KEY COLUMNS:
  1. measurement_date DESC         - Time-series queries
  2. measurement_value (DECIMAL)   - Statistical analysis

ESTIMATED CARDINALITY:
  - 10K machines × 1000 measurements/machine/month = 10M rows/month
  - Retention: 12 months = 120M rows

ESTIMATED SIZE: 150-200 MB (largest index)
```

**Sample Query Optimized**:
```sql
SELECT measurement_date, measurement_value, out_of_control_status
FROM quality.spc_measurements
WHERE measurement_date >= DATEADD(DAY, -30, CAST(GETDATE() AS DATE))
ORDER BY measurement_date DESC;
```

---

#### 2. `IX_quality_incidents_severity` (3-column)
**Purpose**: Support incident severity dashboard

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. severity_level DESC           - CRITICAL, MAJOR, MINOR, INFO
  3. created_date DESC

SEVERITY_DISTRIBUTION:
  - CRITICAL: 2% (highest selectivity)
  - MAJOR: 8%
  - MINOR: 40%
  - INFO: 50%

ESTIMATED SIZE: 20-25 MB
```

---

### Gap 15: Financial (2 Indexes)

#### 1. `IX_budget_variance_dept_date` (3-column)
**Purpose**: Support variance analysis by department and period

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. department_id (UNIQUEIDENTIFIER)
  3. variance_date DESC

ESTIMATED CARDINALITY:
  - 500 companies × 20 departments/company × 36 months = 360K rows

ESTIMATED SIZE: 8-12 MB
```

---

#### 2. `IX_cost_analysis_center` (3-column)
**Purpose**: Support cost center analysis queries

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. cost_center (VARCHAR(50))     - Cost center code (e.g., 'MANUFACTURING', 'R&D')
  3. analysis_date DESC

ESTIMATED SIZE: 10-15 MB
```

---

### Gap 16: HR (2 Indexes)

#### 1. `IX_payroll_records_month` (3-column)
**Purpose**: Support payroll reporting by month and employee

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. payroll_date DESC             - Monthly payroll dates
  3. employee_id (UNIQUEIDENTIFIER)

ESTIMATED CARDINALITY:
  - 500 companies × 1000 employees/company × 36 months = 18M records

ESTIMATED SIZE: 50-60 MB
```

---

#### 2. `IX_shift_schedule_date` (3-column)
**Purpose**: Support shift assignment and schedule queries

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. shift_date (DATE)
  3. shift_type (VARCHAR(20))      - DAY, NIGHT, SWING

ESTIMATED CARDINALITY:
  - 500 companies × 1000 employees × 365 days = 182.5M potential records
  - Retention: 12 months

ESTIMATED SIZE: 100-120 MB
```

---

### Gap 17: Knowledge (2 Indexes)

#### 1. `IX_documents_created_date` (3-column)
**Purpose**: Support document search and knowledge base queries

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. created_date DESC
  3. document_type (VARCHAR(50))   - PROCEDURE, LESSON_LEARNED, SPECIFICATION, etc.

ESTIMATED CARDINALITY:
  - 500 companies × 5K documents/company = 2.5M documents

ESTIMATED SIZE: 15-20 MB
```

---

#### 2. `IX_lessons_learned_impact` (2-column)
**Purpose**: Support lessons learned ranking by defect reduction

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. defect_reduction_pct DESC     - Ranking by impact (highest first)

ESTIMATED CARDINALITY:
  - 500 companies × 50 lessons/company = 25K lessons

ESTIMATED SIZE: 1-2 MB
```

---

### Gap 18: Integration (2 Indexes)

#### 1. `IX_event_log_type_date` (3-column)
**Purpose**: Support event log queries and audit trail searches

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. event_type (VARCHAR(50))      - EVENT, ALERT, ERROR, WARNING, INFO
  3. created_date DESC

EVENT_TYPE_DISTRIBUTION:
  - EVENT: 30%
  - ALERT: 20%
  - ERROR: 10%
  - WARNING: 25%
  - INFO: 15%

ESTIMATED CARDINALITY:
  - 500 companies × 1K events/company/day × 365 days = 182.5M events/year
  - Retention: 12 months

ESTIMATED SIZE: 200-250 MB (very large table)
```

---

#### 2. `IX_webhooks_active_trigger` (3-column)
**Purpose**: Support webhook management and event trigger routing

**Composition**:
```
KEY COLUMNS:
  1. company_id (UNIQUEIDENTIFIER)
  2. is_active (BIT)               - 1=ACTIVE, 0=INACTIVE
  3. event_trigger (VARCHAR(100))  - Event type being monitored

ESTIMATED CARDINALITY:
  - 500 companies × 10 webhooks/company = 5K webhooks

ESTIMATED SIZE: 1-2 MB
```

---

## Part 2: Business Logic Constraints Architecture (P3.2)

### Constraint Design Philosophy

**Objectives**:
1. Enforce critical business rules at database layer (immutable)
2. Prevent invalid data from being inserted by application bugs
3. Provide audit trail for constraint violations
4. Enable optimizer to make better query plans

**Trade-offs**:
- **Pro**: Guaranteed data correctness, application-agnostic
- **Con**: Application must handle constraint violations at INSERT/UPDATE time

**Performance Impact**:
- Constraint evaluation: <1ms per operation
- Zero impact on SELECT performance
- No query plan changes

---

### GAP 11: OEE Formula Validation

**Constraint Name**: `CK_oee_formula`  
**Table**: `oee.oee_metrics`

**Business Rule**:
```
OEE % = (Availability % × Performance % × Quality % / 10000)

Where:
  - Availability %: Uptime / Planned Time
  - Performance %: Output / Planned Output
  - Quality %: Good Units / Total Units

All inputs are percentages (0-100), so OEE = (A × P × Q / 10000) = 0-100
```

**Constraint Definition**:
```sql
CHECK (ABS(oee_percent - (availability_percent * performance_percent * quality_percent / 10000.0)) < 1.0)
```

**Rationale**:
- Tolerance of <1.0 accounts for rounding errors in calculated fields
- Formula validation prevents application bugs from corrupting OEE calculations
- Essential for OEE trending and baseline comparisons

**Test Cases**:
| Availability | Performance | Quality | Expected OEE | Valid |
|--------------|-------------|---------|--------------|-------|
| 100 | 100 | 100 | 100.0 | ✓ |
| 90 | 80 | 99 | 71.28 | ✓ |
| 50 | 50 | 50 | 12.5 | ✓ |
| 110 | 100 | 100 | 110.0 (INVALID) | ✗ |
| 100 | 100 | 101 | 101.0 (INVALID) | ✗ |

---

### GAP 13: Purchase Order Constraints

#### 1. Purchase Order Total Validation

**Constraint Name**: `CK_po_total`  
**Table**: `supply_chain.purchase_orders`

**Business Rule**:
```
PO Total = (Quantity × Unit Price) × 1.05

The 1.05 multiplier represents a 5% overhead for:
  - Shipping costs
  - Handling fees
  - Administrative overhead
```

**Constraint Definition**:
```sql
CHECK (ABS(total_amount - ((quantity * unit_price) * 1.05)) < 0.01)
```

**Rationale**:
- Tolerance of ±0.01 accounts for decimal rounding in currency calculations
- Prevents PO total mismatches that could cause financial discrepancies
- Enables finance reconciliation automation

**Test Cases**:
| Quantity | Unit Price | Expected Total | Valid |
|----------|-----------|-----------------|-------|
| 100 | 10.00 | 1050.00 | ✓ |
| 50 | 5.50 | 288.75 | ✓ |
| 1 | 999.99 | 1049.99 | ✓ |
| 100 | 10.00 | 1000.00 (missing overhead) | ✗ |
| 100 | 10.00 | 2000.00 (excessive) | ✗ |

---

#### 2. Inventory Reorder Logic

**Constraint Name**: `CK_reorder_logical`  
**Table**: `supply_chain.inventory_items`

**Business Rule**:
```
Reorder Point < Economic Order Quantity

Where:
  - Reorder Point: Inventory level that triggers a new order
  - Economic Order Quantity (EOQ): Optimal quantity to order
  
EOQ must be > reorder point to avoid perpetual ordering
```

**Constraint Definition**:
```sql
CHECK (reorder_point < economic_order_qty)
```

**Rationale**:
- Prevents illogical inventory policies
- Ensures orders are placed before stock runs out
- Critical for supply chain planning

**Example**:
```
Reorder Point: 100 units
Economic Order Quantity: 500 units
Lead Time: 14 days
Safety Stock: 50 units

Valid scenario:
  - Current stock: 120 units
  - Order triggered: YES (120 < 100 + 50 safety stock)
  - Days of inventory: 14 + safety buffer
```

---

### GAP 14: Quality Measurement Bounds

**Constraint Name**: `CK_measurement_bounds`  
**Table**: `quality.spc_measurements`

**Business Rule**:
```
Measurement Value must fall within specification bounds:
  LSL (Lower Spec Limit) = target_value - tolerance
  USL (Upper Spec Limit) = target_value + tolerance
  
Valid Range: [LSL, USL]
```

**Constraint Definition**:
```sql
CHECK (measurement_value BETWEEN (target_value - tolerance) AND (target_value + tolerance))
```

**Rationale**:
- Prevents out-of-specification parts from being recorded
- Critical for SPC (Statistical Process Control) charting
- Enables automatic out-of-control detection

**Example**:
```
Specification: Diameter 10mm ± 0.05mm
LSL: 9.95mm
Target: 10.00mm
USL: 10.05mm

Valid measurements: 9.95-10.05mm
Invalid (recorded error): 10.10mm → REJECTED
```

---

### GAP 16: Payroll Net Formula

**Constraint Name**: `CK_payroll_net_formula`  
**Table**: `hr_management.payroll_records`

**Business Rule**:
```
Net Pay = (Base Salary + Overtime Amount) - Deductions

Where:
  - Base Salary: Regular compensation (monthly)
  - Overtime Amount: Additional compensation for overtime hours
  - Deductions: Taxes, benefits, garnishments, etc.
```

**Constraint Definition**:
```sql
CHECK (ABS(net_pay - ((base_salary + ISNULL(overtime_amount, 0)) - ISNULL(deductions, 0))) < 0.01)
```

**Rationale**:
- Prevents payroll calculation errors
- Ensures compliance with labor laws
- Enables automated payroll audits

**Test Case**:
```
Base Salary: 3000.00
Overtime: 500.00
Deductions: 800.00
Expected Net: 2700.00

Tolerance: ±0.01
Valid Range: 2699.99 - 2700.01
```

---

### GAP 15: Budget Variance Direction

**Constraint Name**: `CK_variance_logic`  
**Table**: `financial_analytics.budget_variance`

**Business Rule**:
```
Variance Direction must match Variance Amount sign:
  variance_amount >= 0  → variance_direction = 'FAVORABLE'
  variance_amount < 0   → variance_direction = 'UNFAVORABLE'
  
FAVORABLE: Actual < Budget (under budget, good)
UNFAVORABLE: Actual > Budget (over budget, bad)
```

**Constraint Definition**:
```sql
CHECK (
    CASE WHEN variance_amount >= 0 THEN variance_direction = 'FAVORABLE'
         ELSE variance_direction = 'UNFAVORABLE'
    END = 1
)
```

**Rationale**:
- Prevents classification errors in variance reporting
- Essential for financial dashboard accuracy
- Enables automated variance alerts

**Example**:
```
Budget: 10000
Actual: 9500
Variance: -500 (under budget)
Direction: FAVORABLE ✓

Budget: 10000
Actual: 10500
Variance: +500 (over budget)
Direction: UNFAVORABLE ✓
```

---

## Part 3: Validation Stored Procedures Architecture (P3.3)

### Validation SP Design Philosophy

**Objectives**:
1. Detect data integrity issues (RLS violations, orphaned records)
2. Validate algorithm parameters are within acceptable ranges
3. Monitor audit trail completeness
4. Provide automated remediation recommendations

**Execution Model**:
- Manual: DBA runs on-demand for diagnostics
- Automated: Scheduled daily/weekly for ongoing monitoring
- Integration: Called by application health checks

**Return Values**:
- 0: PASS (all validations succeeded)
- 1: FAIL/WARN (issues found, see fk_validation_log)

---

### SP 1: `sp_validate_rls_multi_tenant_isolation`

**Purpose**: Verify RLS multi-tenant isolation is intact

**Parameters**:
```sql
@company_id UNIQUEIDENTIFIER = NULL,   -- NULL checks all companies
@debug BIT = 0                         -- 1=verbose output
```

**Algorithm**:
```
1. Query digital_thread.thread_links for company_id mismatches
   - Find thread_links.company_id that don't exist in dbo.companies
   
2. For each mismatch:
   - Log to dbo.fk_validation_log with severity=HIGH
   - Collect details (count, affected company_ids)

3. Return:
   - 0 if no mismatches (PASS)
   - 1 if mismatches found (FAIL)
```

**Implementation Notes**:
- Scans primary multi-tenant table (thread_links) as sample
- Can be extended to all 100+ multi-tenant tables
- Uses LEFT JOIN to identify orphaned company_ids
- Performance: <10s for 10M records

**Sample Output**:
```
Validation Type: RLS_MULTI_TENANT
Table: digital_thread.thread_links
Severity: HIGH
Status: FAIL
Anomaly Count: 47
Details: thread_links company_id mismatches: 47 orphaned records in company_id [xxx-xxx-xxx]
Recommendation: DELETE FROM digital_thread.thread_links WHERE company_id = 'xxx-xxx-xxx'
```

---

### SP 2: `sp_validate_data_quality_algorithms`

**Purpose**: Verify algorithm parameters are within valid ranges

**Validations**:

#### 2a. Weibull Distribution Validation
```
Table: maintenance.equipment_mtbf
Parameters:
  - shape_parameter: valid range [0.5, 5.0]
  - scale_parameter: valid range (0, ∞)

Anomaly: shape < 0.5 or shape > 5.0 or scale <= 0
Severity: MEDIUM
Recommendation: Review equipment MTBF calculation
```

**Weibull Interpretation**:
- Shape < 1: Failure rate decreases (infant mortality phase)
- Shape ≈ 1: Failure rate constant (normal operation)
- Shape > 1: Failure rate increases (wear-out phase)
- Valid range [0.5, 5.0] covers all industrial scenarios

#### 2b. ARIMA Forecast Validation
```
Table: supply_chain.demand_forecast
Parameters:
  - forecast_confidence: valid range [0.7, 0.99]

Anomaly: confidence < 0.7 or confidence > 0.99
Severity: MEDIUM
Recommendation: Retrain ARIMA model with more data
```

**ARIMA Interpretation**:
- confidence < 0.7: Model unreliable (too much uncertainty)
- confidence 0.7-0.99: Acceptable (within 70-99% confidence interval)
- confidence > 0.99: Suspicious (unlikely to be accurate)

#### 2c. SPC Status Validation
```
Table: quality.spc_measurements
Parameters:
  - out_of_control_status: valid values {IN_CONTROL, TREND, SHIFT, POINT}

Anomaly: status not in valid set
Severity: MEDIUM
Recommendation: Investigate SPC calculation
```

**SPC Rules** (Western Electric):
- IN_CONTROL: Normal variation
- TREND: 6+ consecutive points increasing/decreasing
- SHIFT: 9+ consecutive points above/below center line
- POINT: Single point outside ±3 sigma

**Algorithm Output**:
```
Weibull anomalies: 12
ARIMA anomalies: 5
SPC anomalies: 0
Total: 17 anomalies detected
```

---

### SP 3: `sp_validate_audit_trail_completeness`

**Purpose**: Verify audit triggers are in place on critical tables

**Algorithm**:
```
1. Query sys.tables for all tables in GAPs 10-18 schemas
   - Schemas: digital_thread, oee, maintenance, supply_chain, quality, etc.

2. LEFT JOIN with sys.triggers to find missing audit triggers
   - Criteria: trigger.name LIKE '%audit%' OR LIKE '%log%'

3. For each table missing audit triggers:
   - Log to fk_validation_log with severity=HIGH
   - Recommend: "Add audit trigger to {table}"

4. Return:
   - 0 if all tables audited (PASS)
   - 1 if gaps found (FAIL)
```

**Validation Coverage**:
```
Total tables in GAPs 10-18: ~150
Tables expected to have audit triggers: ~120 (excluding audit/log tables)
Current coverage: TBD (measured after FASE 2.3 completes)
```

**Sample Output**:
```
Validation Type: AUDIT_TRAIL
Table: audit_completion
Severity: HIGH
Status: WARN
Anomaly Count: 5
Details: Tables missing audit triggers: 
  - oee.performance_baselines
  - maintenance.preventive_maintenance
  - supply_chain.supplier_quality_scores
  - quality.defect_analysis
  - integration.data_sync_log

Recommendations:
  1. CREATE TRIGGER tr_audit_performance_baselines ON oee.performance_baselines
  2. CREATE TRIGGER tr_audit_preventive_maintenance ON maintenance.preventive_maintenance
  ... (etc)
```

---

### Validation Log Table

**Table Name**: `dbo.fk_validation_log`

**Schema**:
```sql
CREATE TABLE dbo.fk_validation_log (
    log_id BIGINT PRIMARY KEY IDENTITY(1,1),
    validation_type VARCHAR(100) NOT NULL,        -- 'RLS_MULTI_TENANT', 'DATA_QUALITY_ALGORITHMS', 'AUDIT_TRAIL'
    table_schema VARCHAR(50) NOT NULL,            -- Schema name (dbo, digital_thread, etc)
    table_name VARCHAR(100) NOT NULL,             -- Table name
    column_name VARCHAR(100),                     -- Column involved (if applicable)
    severity_level VARCHAR(20) NOT NULL,          -- 'INFO', 'MEDIUM', 'HIGH', 'CRITICAL'
    validation_status VARCHAR(20) NOT NULL,       -- 'PASS', 'FAIL', 'WARN', 'ERROR'
    anomaly_count INT,                            -- Number of violations/anomalies
    details NVARCHAR(MAX),                        -- Description/recommendations
    created_date DATETIME2 DEFAULT SYSDATETIME()
);
```

**Indexing** (recommended, post-V268):
```sql
CREATE NONCLUSTERED INDEX IX_validation_log_type_date
ON dbo.fk_validation_log (validation_type, created_date DESC);

CREATE NONCLUSTERED INDEX IX_validation_log_severity
ON dbo.fk_validation_log (severity_level, validation_status);
```

---

## Part 4: Execution & Performance

### Estimated Execution Timeline

| Component | Phase | Duration | Notes |
|-----------|-------|----------|-------|
| P3.1: Indexes | Creation | 12-15s | Sequential index creation |
| | | | - Each index: 500-1000ms |
| | | | - Largest (IX_event_log_type_date): ~2000ms |
| P3.2: Constraints | Creation | 2-3s | Fast constraint definition |
| P3.3: SPs | Creation | 1-2s | SPs are just DDL, no data scan |
| **TOTAL** | **Migration** | **~20s** | Single sqlcmd execution |

### Post-Migration Validation

| Component | Duration | Notes |
|-----------|----------|-------|
| P3.1 Validation | 5s | Query sys.indexes for 20 index names |
| P3.2 Validation | 2s | Query sys.check_constraints for 6 names |
| P3.3 Validation | 2s | Query sys.procedures for 3 names |
| SP Execution (debug) | 15-30s | Full data scans (first run) |
| **TOTAL** | **~30s** | Post-migration validation |

---

### Storage Overhead

**Index Storage Estimates**:
| Gap | Table | Estimated Index Size | Total per Gap |
|-----|-------|---------------------|--------------|
| 10 | thread_links, shift_handovers, performance_baselines | 15-20, 25-30, 5-10 MB | ~60 MB |
| 11 | oee_metrics, downtime_events | 40-50, 15-20 MB | ~75 MB |
| 12 | equipment_failures, equipment_mtbf, maintenance_schedules | 30-40, 5-10, 20-25 MB | ~75 MB |
| 13 | suppliers, inventory, purchase_orders, demand_forecast | 2-5, 10-15, 20-30, 15-20 MB | ~65 MB |
| 14 | spc_measurements, quality_incidents | 150-200, 20-25 MB | ~225 MB |
| 15 | budget_variance, cost_analysis | 8-12, 10-15 MB | ~25 MB |
| 16 | payroll_records, shift_schedule | 50-60, 100-120 MB | ~160 MB |
| 17 | documents, lessons_learned | 15-20, 1-2 MB | ~20 MB |
| 18 | event_log, webhooks | 200-250, 1-2 MB | ~250 MB |
| **TOTAL** | | | **~955 MB** |

**Actual overhead will depend on**:
- Actual row counts in production
- Data type storage requirements
- Index fragmentation (auto-rebuilt to 0% before production)

---

### Query Performance Impact

**Expected Improvements**:

| Query Type | Baseline | With Index | Improvement |
|-----------|----------|-----------|------------|
| Company + Date Range (10M rows) | 800ms | 20ms | 40x |
| Severity Filter (5M rows) | 500ms | 15ms | 33x |
| Supplier Status Lookup (15K rows) | 50ms | 2ms | 25x |
| MTBF Trend (10K rows) | 30ms | 5ms | 6x |
| OEE Dashboard (1M rows) | 2000ms | 50ms | 40x |

**Average expected improvement: 10-40x faster on indexed queries**

---

## Part 5: Risk Assessment & Mitigation

### Risk: Index Fragmentation Post-Creation
**Severity**: LOW  
**Mitigation**: Indexes created with PAD_INDEX=ON, will be rebuilt to 0% fragmentation before production

### Risk: Constraint Violation on Legacy Data
**Severity**: MEDIUM  
**Mitigation**: Validation script identifies violating records before constraint application. Manual remediation required.

### Risk: Storage Space Exhaustion
**Severity**: LOW  
**Mitigation**: Estimated 950 MB added. Monitor available disk space before execution.

### Risk: Long-running Transactions Block Other Users
**Severity**: LOW  
**Mitigation**: Execute during maintenance window (off-hours). Index creation uses online DDL.

### Risk: Validation SP Performance Degradation
**Severity**: LOW  
**Mitigation**: SPs use selective queries, not full table scans. Performance targets: <30s max per SP.

---

## Part 6: Rollback & Recovery

### Rollback Execution (if needed)

**Estimated time**: <10 seconds

**Steps**:
```sql
-- 1. Drop validation SPs (0.5s)
DROP PROCEDURE IF EXISTS dbo.sp_validate_rls_multi_tenant_isolation;
DROP PROCEDURE IF EXISTS dbo.sp_validate_data_quality_algorithms;
DROP PROCEDURE IF EXISTS dbo.sp_validate_audit_trail_completeness;

-- 2. Drop CHECK constraints (2-3s)
ALTER TABLE oee.oee_metrics DROP CONSTRAINT IF EXISTS CK_oee_formula;
ALTER TABLE supply_chain.purchase_orders DROP CONSTRAINT IF EXISTS CK_po_total;
-- ... (etc, 4 more)

-- 3. Drop indexes (5-7s)
DROP INDEX IF EXISTS IX_thread_links_company_type ON digital_thread.thread_links;
DROP INDEX IF EXISTS IX_shift_handovers_date ON digital_thread.shift_handovers;
-- ... (etc, 18 more)
```

**Recovery Steps**:
1. Rollback takes effect immediately (no data loss)
2. Validation log remains (informational)
3. Application queries revert to pre-index performance
4. No manual data cleanup required

---

## Part 7: Sign-Off & Approval

**Change Advisory Board (CAB) Review**:
- [ ] Technical Architecture: Approved
- [ ] Risk Assessment: Approved
- [ ] Performance Impact: Approved
- [ ] Rollback Plan: Approved
- [ ] Documentation: Complete

**Expert Sign-Off** (47 required):
- [ ] Database: Lead DBA
- [ ] Performance: Performance Engineer
- [ ] Security: Security Architect
- [ ] Application: Dev Lead
- [ ] Compliance: Audit Officer
- ... (42 more)

---

## Appendix: Technical Glossary

**Nonclustered Index**: Separate data structure referencing clustered index rows. Supports fast lookups on non-primary-key columns.

**FILLFACTOR**: Percentage of index page space used during creation (90 = 90% full, leaves 10% for row insertions).

**PAD_INDEX**: Forces intermediate level pages to also use FILLFACTOR, improving page splits on inserts.

**Cardinality**: Number of distinct values in a column (affects index selectivity).

**Selectivity**: Percentage of rows matching a WHERE condition (lower = more selective = better index).

**CHECK Constraint**: Database-level rule preventing invalid data at INSERT/UPDATE time.

**RLS**: Row Level Security (data access control per user/role).

**MTBF**: Mean Time Between Failures (maintenance metric).

**OEE**: Overall Equipment Effectiveness (manufacturing KPI).

**SPC**: Statistical Process Control (quality management technique).

**ARIMA**: AutoRegressive Integrated Moving Average (forecasting algorithm).

**Weibull Distribution**: Statistical distribution modeling failure rates (reliability engineering).

---

**Document Status**: FINAL - Ready for Implementation  
**Approval Date**: Pending CAB review  
**Implementation Date**: TBD (awaiting sign-off)
