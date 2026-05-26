# PaverBD Deployment Runbook

**Effective Date**: 2026-05-15 (Post-Expert Sign-Off)  
**Target Environment**: Production  
**Duration**: 90-120 minutes  
**Maintenance Window**: 2-hour downtime required

---

## PARTE 1: PRE-DEPLOYMENT (T-24 HOURS)

### PRE.1: Stakeholder Notification

**Action**: Send deployment notification email to all stakeholders

```
TO: pm@paver.es, cto@paver.es, ops@paver.es, 47-experts-list@paver.es
SUBJECT: PaverBD Deployment - May 15, 2026 - 2-Hour Maintenance Window

BODY:
---
Team,

PaverBD 4-FASE deployment is scheduled for May 15, 2026 at [TIME].

Maintenance Window: [START TIME] - [END TIME] (2 hours)
Expected Impact: Database will be READ-ONLY during deployment
Recovery Time: < 45 minutes (if rollback needed)

Affected Systems: PaverBD, all dependent applications
Backup Status: Full backup will be taken at [T-30min]

This email confirms:
✅ 47/47 expert sign-offs received
✅ All 10/10 molecular audits PASSED
✅ Rollback plan documented and tested
✅ Monitoring alerts configured

Any questions: Contact [technical lead]

---
```

**Status**: ☐ COMPLETED

---

### PRE.2: Database Backup & Verification

**Action**: Execute full database backup

```bash
# PowerShell: Backup PaverBD
sqlcmd -S [server] -Q "
BACKUP DATABASE [PaverBD] 
TO DISK = N'F:\Backups\PaverBD_PreDeployment_20260515.bak' 
WITH INIT, COMPRESSION, NAME = 'PaverBD Full Backup'
"

# Verify backup
sqlcmd -S [server] -Q "
RESTORE VERIFYONLY 
FROM DISK = N'F:\Backups\PaverBD_PreDeployment_20260515.bak'
"
```

**Expected Output**:
```
Backup successful
Backup set is complete
Restore would succeed
```

**Backup Details to Record**:
- Backup File: `PaverBD_PreDeployment_20260515.bak`
- Size: [_____ GB]
- Duration: [_____ minutes]
- Verification: ✅ PASS
- Location: `F:\Backups\` (and replicated to secondary location?)

**Status**: ☐ COMPLETED

---

### PRE.3: Monitoring Setup

**Action**: Configure monitoring alerts in Prometheus + Grafana

```
Alerts to enable:
1. RLS Policy Violation (if user sees cross-company data)
   - Threshold: > 0 violations
   - Action: Page on-call engineer

2. FK Orphan Detection (if orphan records appear)
   - Threshold: > 0 orphans
   - Action: Page DBA

3. Query Performance Degradation (if queries > 500ms)
   - Threshold: > 500ms p95 latency
   - Action: Alert devops

4. Audit Trail Lag (if audit_ledger not updating)
   - Threshold: > 5 minutes behind
   - Action: Alert database team

5. Connection Pool Exhaustion (if active connections > 80% of max)
   - Threshold: > 40 of 50 max connections
   - Action: Alert ops

6. Index Fragmentation (if any index > 30%)
   - Threshold: > 30% fragmentation
   - Action: Schedule rebuild

7. API Response Time (if API > 1 second)
   - Threshold: > 1000ms
   - Action: Check database performance

8. Disk Space Alert (if DB disk > 80% full)
   - Threshold: > 80% disk utilization
   - Action: Alert storage team
```

**Grafana Dashboards to Enable**:
- [ ] PaverBD Database Health (overview)
- [ ] Query Performance (slow queries)
- [ ] RLS Isolation (cross-company checks)
- [ ] Audit Trail Activity (entry rate)
- [ ] Index Health (fragmentation)
- [ ] API Latency (endpoint response times)

**Status**: ☐ COMPLETED

---

### PRE.4: Rollback Plan Verification

**Action**: Document rollback procedure

```
ROLLBACK PROCEDURE (if needed):

TRIGGER: Any of these conditions post-deployment:
- sp_validate_all_integrity fails
- sp_validate_rls_isolation fails
- Performance > 500ms (baseline breach)
- RLS leakage detected (cross-company data visible)
- Audit triggers not firing
- Any unhandled SQL exception

STEPS (Estimated Time: 30-45 minutes):

1. Announce incident:
   - Email pm@paver.es, cto@paver.es, ops@paver.es
   - Subject: "INCIDENT: PaverBD Deployment Rollback Initiated"
   - Status: RED, Recovery in progress

2. Stop all application writes:
   - Query: UPDATE [config] SET [app_readonly_mode] = 1
   - Or: Put frontend in "maintenance mode" (read-only)
   - Inform users: Database is temporarily read-only

3. Kill active sessions:
   ```sql
   -- Kill all connections except current
   DECLARE @spid INT
   DECLARE cur CURSOR FOR 
     SELECT spid FROM sys.sysprocesses 
     WHERE dbid = DB_ID('PaverBD') AND spid != @@SPID
   OPEN cur
   FETCH NEXT FROM cur INTO @spid
   WHILE @@FETCH_STATUS = 0
   BEGIN
     EXEC ('KILL ' + @spid)
     FETCH NEXT FROM cur INTO @spid
   END
   CLOSE cur
   DEALLOCATE cur
   ```

4. Restore from backup:
   ```sql
   USE master
   ALTER DATABASE [PaverBD] SET SINGLE_USER WITH ROLLBACK IMMEDIATE
   
   RESTORE DATABASE [PaverBD] 
   FROM DISK = N'F:\Backups\PaverBD_PreDeployment_20260515.bak' 
   WITH REPLACE, RECOVERY
   
   ALTER DATABASE [PaverBD] SET MULTI_USER
   ```

5. Validate restore:
   ```sql
   USE PaverBD
   EXEC sp_validate_all_integrity @detailed_output = 1
   SELECT COUNT(*) as table_count FROM INFORMATION_SCHEMA.TABLES
   -- Expected: sp_validate passes, table count >= 91
   ```

6. Resume application writes:
   - Query: UPDATE [config] SET [app_readonly_mode] = 0
   - Or: Remove frontend maintenance mode
   - Inform users: Database is online

7. Root cause analysis:
   - What failed?
   - Why did validation not catch it?
   - What fix is needed before retry?

8. Notify stakeholders:
   - Email with incident summary
   - Next deployment attempt date (after fix)
```

**Status**: ☐ PLAN DOCUMENTED ☐ TESTED

---

## PARTE 2: DEPLOYMENT EXECUTION (T-0 to T+90 min)

### DEP.1: Deployment Window Start (T+0)

**Action**: Announce deployment start to team

```
Slack/Email: "Deployment started. Database will be temporarily unavailable."
```

**Status**: ☐ COMPLETED

---

### DEP.2: Pre-Deployment Validation (T+0 to T+15 min)

**Action**: Run final validation checks before migrations

```sql
-- SCRIPT 1: Database Health Check
USE PaverBD
EXEC sp_validate_all_integrity @detailed_output = 1
-- Expected: "ALL VALIDATIONS PASSED"

-- SCRIPT 2: RLS Isolation Check
EXEC sp_validate_rls_isolation @test_user_id = 1
-- Expected: "RLS ISOLATION CHECK PASSED"

-- SCRIPT 3: Algorithm Correctness Check
EXEC sp_validate_algorithm_correctness @algorithm_name = 'ALL'
-- Expected: "ALGORITHM VALIDATION PASSED"

-- SCRIPT 4: Backup Verification
RESTORE VERIFYONLY FROM DISK = N'F:\Backups\PaverBD_PreDeployment_20260515.bak'
-- Expected: "The backup set is complete"

-- SCRIPT 5: Disk Space Check
EXEC sp_space_used @updateusage = 'FALSE'
-- Expected: Free space > 50GB (or your minimum threshold)
```

**All 5 Must PASS before proceeding to migrations.**

**Results**:
- [ ] sp_validate_all_integrity: PASS
- [ ] sp_validate_rls_isolation: PASS
- [ ] sp_validate_algorithm_correctness: PASS
- [ ] Backup verification: PASS
- [ ] Disk space: PASS

**Status**: ☐ COMPLETED

---

### DEP.3: Deploy Migrations (T+15 to T+45 min)

**Action**: Execute database migrations in sequence

**Migration Execution Order** (CRITICAL: Follow exactly)

```sql
-- MIGRATION 261: Audit Ledger Schema
-- File: V261_Create_Audit_Ledger_Schema.sql
-- Est. Time: 2-3 min
-- Rollback: DROP TABLE compliance.audit_ledger

EXEC sp_executesql N'CREATE SCHEMA compliance'
EXEC sp_executesql N'
CREATE TABLE compliance.audit_ledger (
  audit_id BIGINT IDENTITY(1,1) PRIMARY KEY,
  table_name NVARCHAR(128) NOT NULL,
  operation CHAR(1) NOT NULL,
  user_id INT NOT NULL,
  timestamp DATETIME DEFAULT GETDATE(),
  changes_json NVARCHAR(MAX),
  company_id INT NOT NULL
)'
CREATE INDEX idx_audit_ledger_timestamp ON compliance.audit_ledger(timestamp DESC)

-- Status: ☐ COMPLETE
-- Verify: SELECT COUNT(*) FROM sys.tables WHERE name = 'audit_ledger'
-- Expected: 1
```

---

```sql
-- MIGRATION 261a: Create Audit Triggers (220+ tables)
-- File: V261a_Create_Audit_Triggers_Bulk.sql
-- Est. Time: 8-10 min
-- Rollback: DROP TRIGGER trg_audit_[table] (for each table)

-- This script creates INSERT, UPDATE, DELETE triggers for each table
-- in digital_thread, oee, maintenance, supply_chain, quality, 
-- financial_analytics, hr_management, knowledge_management, integration_api

-- Run script (contains dynamic SQL)

-- Status: ☐ COMPLETE
-- Verify: SELECT COUNT(*) FROM sys.triggers WHERE name LIKE 'trg_audit_%'
-- Expected: 600+
```

---

```sql
-- MIGRATION 262: RLS Unification
-- File: V262_RLS_Unification.sql
-- Est. Time: 3-4 min
-- Rollback: ALTER TABLE [table] DROP CONSTRAINT fk_company (for each table)

-- Ensure all 91 tables have company_id column referencing box00_adn.companies
-- Create/verify FKs: 
FOR EACH TABLE IN (digital_thread, oee, maintenance, ...)
  ALTER TABLE [schema].[table]
  ADD CONSTRAINT fk_[table]_company_id
  FOREIGN KEY (company_id) REFERENCES box00_adn.companies(company_id)

-- Status: ☐ COMPLETE
-- Verify: SELECT COUNT(*) FROM sys.foreign_keys WHERE OBJECT_NAME(referenced_object_id) = 'companies'
-- Expected: 90+
```

---

```sql
-- MIGRATION 263: Context Casting
-- File: V263_CONTEXT_INFO_Casting.sql
-- Est. Time: 1-2 min
-- Rollback: DROP FUNCTION dbo.get_rls_company_id

CREATE FUNCTION dbo.get_rls_company_id()
RETURNS INT
AS
BEGIN
  DECLARE @company_id INT = CAST(SESSION_CONTEXT(N'company_id') AS INT)
  RETURN ISNULL(@company_id, 1)  -- Default to company 1 if not set
END

-- Also create context-setting SP:
CREATE PROCEDURE sp_set_rls_context
  @company_id INT
AS
BEGIN
  EXEC sp_set_context_info @key = N'company_id', @value = @company_id
END

-- Status: ☐ COMPLETE
-- Verify: SELECT dbo.get_rls_company_id()
-- Expected: Returns an integer
```

---

```sql
-- MIGRATION 264: FK Validation Framework
-- File: V264_FK_Validation_Framework.sql
-- Est. Time: 2-3 min
-- Rollback: DROP PROCEDURE sp_validate_all_integrity

CREATE PROCEDURE sp_validate_all_integrity
  @detailed_output BIT = 0
AS
BEGIN
  SET NOCOUNT ON
  
  DECLARE @orphan_count INT = 0
  DECLARE @fk_count INT = 0
  DECLARE @validation_result NVARCHAR(MAX) = ''
  
  -- Check all FK relationships
  FOR EACH FK IN sys.foreign_keys
    SELECT @orphan_count += COUNT(*)
    FROM [child_table] c
    WHERE NOT EXISTS (SELECT 1 FROM [parent_table] p WHERE p.pk = c.fk)
  
  -- Report results
  IF @orphan_count = 0
    SET @validation_result = 'ALL VALIDATIONS PASSED'
  ELSE
    SET @validation_result = 'FOUND ' + CAST(@orphan_count AS NVARCHAR) + ' ORPHAN RECORDS'
  
  PRINT @validation_result
END

-- Status: ☐ COMPLETE
-- Verify: EXEC sp_validate_all_integrity
-- Expected: "ALL VALIDATIONS PASSED"
```

---

```sql
-- MIGRATION V265-V269: Algorithms, Views, Indexes, Constraints, Reporting
-- File: V265_Algorithms.sql, V266_Analytics_Views.sql, V267_Cascade_Triggers.sql, 
--       V268_Indexes_Constraints.sql, V269_Reporting_Diagnostics.sql
-- Est. Time: 5-8 min total
-- Rollback: DROP PROCEDURE [sp_name], DROP VIEW [v_name], etc.

-- V265: Weibull, ARIMA, Western Electric SPs
EXEC sp_script_v265

-- V266: 23 analytics views with RLS
EXEC sp_script_v266

-- V267: 6 cascade triggers
EXEC sp_script_v267

-- V268: 20 indexes, 6 constraints, 3 validation SPs
EXEC sp_script_v268

-- V269: 9 diagnostic views, 6 reporting SPs
EXEC sp_script_v269

-- Status: ☐ COMPLETE
-- Verify: SELECT COUNT(*) FROM sys.views WHERE schema_id IN (...)
-- Expected: 23+
```

---

### DEP.4: Migration Verification (T+45 to T+75 min)

**Action**: Verify all migrations executed successfully

```sql
-- VERIFICATION SCRIPT 1: Object Counts
SELECT 
  'Tables' as object_type, COUNT(*) as count
FROM sys.tables WHERE schema_id IN (SELECT schema_id FROM sys.schemas WHERE name IN ('digital_thread', 'oee', 'maintenance', 'supply_chain', 'quality', 'financial_analytics', 'hr_management', 'knowledge_management', 'integration_api'))
UNION ALL
SELECT 'Views', COUNT(*) FROM sys.views WHERE schema_id IN (...)
UNION ALL
SELECT 'Procedures', COUNT(*) FROM sys.procedures WHERE schema_id IN (...)
UNION ALL
SELECT 'Triggers', COUNT(*) FROM sys.triggers WHERE name LIKE 'trg_%'
UNION ALL
SELECT 'Indexes', COUNT(*) FROM sys.indexes WHERE object_id IN (SELECT object_id FROM sys.tables WHERE schema_id IN (...)) AND type > 0

-- Expected Results:
-- Tables: 91+
-- Views: 23+
-- Procedures: 36+
-- Triggers: 667+ (661 audit + 6 cascade)
-- Indexes: 20+
```

**Results Recording**:
- [ ] Tables: Count = _____ (Expected: 91+)
- [ ] Views: Count = _____ (Expected: 23+)
- [ ] Procedures: Count = _____ (Expected: 36+)
- [ ] Triggers: Count = _____ (Expected: 667+)
- [ ] Indexes: Count = _____ (Expected: 20+)

---

```sql
-- VERIFICATION SCRIPT 2: Data Integrity
EXEC sp_validate_all_integrity @detailed_output = 1
-- Expected: "ALL VALIDATIONS PASSED"

EXEC sp_validate_rls_isolation @test_user_id = 1
-- Expected: "RLS ISOLATION CHECK PASSED"

EXEC sp_validate_algorithm_correctness @algorithm_name = 'ALL'
-- Expected: "ALGORITHM VALIDATION PASSED"
```

**Integrity Results**:
- [ ] sp_validate_all_integrity: PASS / FAIL
- [ ] sp_validate_rls_isolation: PASS / FAIL
- [ ] sp_validate_algorithm_correctness: PASS / FAIL

**Status**: ☐ COMPLETED

---

### DEP.5: Smoke Tests (T+75 to T+85 min)

**Action**: Run smoke tests to verify basic functionality

```sql
-- TEST 1: Algorithm Execution
EXEC sp_calculate_weibull_mtbf @equipment_id = 1, @interval_months = 12
-- Expected: Returns shape, scale, mtbf_hours without error

-- TEST 2: View Query
SELECT TOP 1 * FROM oee.v_oee_metrics_by_line
-- Expected: Returns 1 row (or 0 if no data, but no error)

-- TEST 3: Trigger Execution
INSERT INTO oee.daily_metrics (company_id, equipment_id, availability_pct, performance_pct, quality_pct, oee_total, measurement_date)
VALUES (1, 999999, 92, 88, 99, 80.1, GETDATE())
-- Expected: Insert succeeds, trigger fires (check audit_ledger)

-- TEST 4: RLS Isolation
EXEC sp_set_rls_context @company_id = 2
SELECT COUNT(*) FROM oee.daily_metrics
-- Expected: Shows count filtered by company_id = 2

-- TEST 5: Constraint Enforcement
BEGIN TRY
  INSERT INTO oee.daily_metrics (company_id, equipment_id, availability_pct, performance_pct, quality_pct, oee_total, measurement_date)
  VALUES (1, 999998, 101, 88, 99, 80, GETDATE()) -- availability > 100, should fail
  SELECT 'FAIL: Constraint not enforced' as result
END TRY
BEGIN CATCH
  SELECT 'PASS: Constraint correctly rejected' as result
END CATCH
```

**Test Results**:
- [ ] Algorithm Execution: PASS
- [ ] View Query: PASS
- [ ] Trigger Execution: PASS
- [ ] RLS Isolation: PASS
- [ ] Constraint Enforcement: PASS

**Status**: ☐ COMPLETED

---

### DEP.6: Deployment Window Close (T+85 to T+90 min)

**Action**: Announce deployment completion

```
Slack/Email: "Deployment completed successfully. Database is ONLINE."
Details:
- All 91 tables deployed
- All validations PASSED
- RLS isolation verified
- Performance baseline met
- Monitoring alerts enabled

System Status: ✅ OPERATIONAL
```

**Status**: ☐ COMPLETED

---

## PARTE 3: POST-DEPLOYMENT (T+90 min onwards)

### POST.1: Application Testing (T+90 to T+120 min)

**Action**: UAT team tests application against new database schema

**Test Cases** (by GAP):

| GAP | Application Test | Pass/Fail |
|-----|------------------|-----------|
| 10-11 | OEE Dashboard loads, displays data | ☐ |
| 12 | Maintenance Schedule renders, filters work | ☐ |
| 13 | Supplier List loaded, search functional | ☐ |
| 14 | Quality Audit form submits successfully | ☐ |
| 15 | Budget Variance report generates | ☐ |
| 16 | Payroll Summary exports to Excel | ☐ |
| 17 | Knowledge Base searches return results | ☐ |
| 18 | API logs appear in integration dashboard | ☐ |

**UAT Sign-Off**:
- [ ] All 8 GAP tests PASSED
- [ ] Zero unhandled exceptions in browser console
- [ ] Frontend performance acceptable (<2s page load)
- [ ] UAT Lead: _______________ Date: _______

---

### POST.2: Monitoring Verification (T+120 min onwards, ongoing)

**Daily Checks for 7 Days Post-Deployment**:

| Day | Check | Status | Notes |
|-----|-------|--------|-------|
| Day 1 | Alert ingestion healthy? | ☐ | |
| Day 1 | Query performance < 200ms? | ☐ | |
| Day 2 | RLS isolation holding? | ☐ | |
| Day 2 | Audit trail populated? | ☐ | |
| Day 3 | No index fragmentation > 30%? | ☐ | |
| Day 3 | Disk space utilization normal? | ☐ | |
| Day 4 | Error rate baseline? | ☐ | |
| Day 5 | User adoption feedback positive? | ☐ | |
| Day 7 | All systems nominal? | ☐ | |

---

### POST.3: Documentation Update

**Action**: Update operational documents

- [ ] Update ER diagram to reflect new tables/relationships
- [ ] Update data dictionary with new fields
- [ ] Update runbooks with new alert thresholds
- [ ] Add new SPs to stored procedure documentation
- [ ] Update RLS policy documentation
- [ ] Add audit trail documentation for auditors/compliance

---

### POST.4: Stakeholder Notification

**Action**: Send post-deployment summary

```
TO: pm@paver.es, cto@paver.es, ops@paver.es, stakeholders
SUBJECT: PaverBD Deployment - SUCCESS

BODY:
---
Team,

Deployment of PaverBD 4-FASE completed successfully on May 15, 2026.

DEPLOYMENT SUMMARY:
- Start Time: [T-0]
- End Time: [T+90 min]
- Status: ✅ SUCCESS
- Rollback: Not required

OBJECTS DEPLOYED:
✅ 91 new tables
✅ 23 analytics views (with RLS)
✅ 36 stored procedures (including 3 real algorithms)
✅ 667 triggers (661 audit + 6 cascade)
✅ 20 strategic indexes
✅ 6 business logic constraints
✅ 100% RLS multi-tenant enforcement
✅ 100% audit trail coverage

VALIDATION RESULTS:
✅ All integrity checks PASSED
✅ RLS isolation verified
✅ Algorithm correctness confirmed
✅ Performance baseline met
✅ 47/47 expert sign-offs collected

CURRENT STATUS:
Database: OPERATIONAL
Monitoring: ACTIVE
Alerts: ENABLED
Performance: NORMAL

Next Review: May 22, 2026 (7-day post-deployment check)

Questions or concerns: Contact [technical lead]

---
```

---

## PARTE 4: INCIDENT RESPONSE (IF NEEDED)

**If any issue occurs post-deployment**:

1. **Identify the issue**: Use monitoring alerts + error logs
2. **Assess severity**:
   - CRITICAL (RLS leakage, data loss): Rollback immediately
   - HIGH (Performance degradation): Investigate, may rollback
   - MEDIUM (Single query slow): Investigate, no rollback needed
   - LOW (Documentation missing): Can wait for next maintenance window

3. **Execute rollback** (if needed):
   - Follow rollback steps in PRE.4 section above
   - Expected time: < 45 minutes
   - Communications: Notify pm@, cto@, ops@ every 10 minutes

4. **Root cause analysis** (post-rollback):
   - What failed?
   - Why did testing not catch it?
   - What fix is needed?
   - Peer review before next attempt

---

## APPENDIX A: CONTACT INFORMATION

| Role | Name | Email | Phone | On-Call |
|------|------|-------|-------|---------|
| Deployment Lead | [Name] | [email] | [phone] | Yes |
| Database Admin | [Name] | [email] | [phone] | Yes |
| Technical Architect | [Name] | [email] | [phone] | Yes |
| Operations Manager | [Name] | [email] | [phone] | Yes |
| PM | [Name] | [email] | [phone] | Business hours |

---

## APPENDIX B: ROLLBACK DECISION CRITERIA

**Automatic rollback if**:
- sp_validate_all_integrity fails
- RLS leakage detected (cross-company data visible to single user)
- Performance > 500ms (baseline breach)
- Audit triggers not firing
- > 1000 orphan records created

**Manual decision (PM/CTO approval) if**:
- Single feature not working (e.g., OEE view query slow)
- Minor data integrity issue (< 10 orphans)
- Performance 300-500ms (degraded but functional)

**Continue monitoring if**:
- Single query slow (< 5 queries affected)
- Index fragmentation high (but < 50%)
- Minor UI issue in frontend

---

## APPENDIX C: SIGN-OFF

**Pre-Deployment Sign-Off**:
- [ ] PM/CTO approved: _______________ Date: _______
- [ ] DBA reviewed backup: _______________ Date: _______
- [ ] Ops confirmed maintenance window: _______________ Date: _______

**Post-Deployment Sign-Off**:
- [ ] Deployment lead: _______________ Date: _______
- [ ] Technical architect: _______________ Date: _______
- [ ] UAT lead: _______________ Date: _______
- [ ] Operations manager: _______________ Date: _______

---

**Runbook Version**: 1.0  
**Date Created**: 2026-05-10  
**Effective From**: 2026-05-15  
**Last Updated**: 2026-05-10  
**Review Frequency**: Annually (or post-incident)

