# V268 FASE 3 Execution Checklist

**Migration**: V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql  
**Date**: 2026-05-10  
**Environment**: PaverBD Production Database  
**Execution Window**: [TBD - Off-hours]  
**Approval Status**: Pending

---

## PRE-EXECUTION PHASE (24-48 hours before)

### 1. Pre-Deployment Validation

- [ ] **Database Backup**
  - Full backup created: ________________
  - Backup location: F:\PaverBD\backups\
  - Backup size: ________________ GB
  - Test restore successful: YES / NO
  - Backup verified readable: YES / NO

- [ ] **Disk Space Verification**
  - Available space on data drive: ________________ GB
  - Required space for indexes: ~950 MB
  - Available > Required + 2GB buffer: YES / NO
  - Command: `Get-Volume -DriveLetter F | Select-Object SizeRemaining`

- [ ] **SQL Server Version Check**
  - SQL Server version: ________________
  - Service Pack: ________________
  - Minimum required: SQL Server 2019
  - Version compatible: YES / NO
  - Command: `SELECT @@VERSION;`

- [ ] **Database State Verification**
  - Database status: ________________
  - Database health check running: YES / NO
  - Last DBCC CHECKDB: ________________ (date)
  - All tables accessible: YES / NO
  - Command: `DBCC CHECKDB (PaverBD, NOINFO);`

- [ ] **Transaction Log Backup**
  - Last TLog backup: ________________ (timestamp)
  - TLog size: ________________ MB
  - TLog backup frequency: Every ____ minutes
  - Backup job running: YES / NO

- [ ] **Service Account Permissions**
  - SQL Server service account: ________________
  - Account has db_ddladmin role: YES / NO
  - Account has db_securityadmin role: YES / NO
  - Account can create indexes: YES / NO

- [ ] **Network & Connectivity**
  - sqlcmd.exe available on client: YES / NO
  - Network latency to SQL Server: ________________ ms
  - Network stability test (ping -c 10): PASS / FAIL
  - Command: `ping -c 10 PROD-SQL01`

---

### 2. Stakeholder Notifications

- [ ] **PM Notification**
  - Date/time informed: ________________
  - Maintenance window confirmed: ________________
  - Acceptance received: YES / NO
  - Contact person: ________________

- [ ] **Application Team Notification**
  - Dev lead informed: ________________
  - QA lead informed: ________________
  - Support team informed: ________________
  - Maintenance window published in wiki: YES / NO

- [ ] **User Notification**
  - Application downtime scheduled: [Start] ________________ to [End] ________________
  - Notification sent 48h before: YES / NO
  - Notification sent 24h before: YES / NO
  - Scheduled maintenance banner displayed: YES / NO

- [ ] **Change Record Created**
  - Change ticket #: ________________
  - CAB approval obtained: YES / NO
  - Risk assessment documented: YES / NO
  - Rollback plan documented: YES / NO

---

### 3. Test Execution (Optional but Recommended)

- [ ] **Test Database Execution**
  - Test database available: YES / NO
  - Test DB has similar data volume to prod: YES / NO
  - Migration executed on test DB: YES / NO
  - Test execution time recorded: ________________ seconds
  - Validation script passed on test: YES / NO
  - Test checkpoint created post-execution: YES / NO

- [ ] **Performance Testing**
  - Sample queries executed: YES / NO
  - Query execution times (before/after recorded): YES / NO
  - Index usage verified (sys.dm_db_index_usage_stats): YES / NO
  - No performance regressions found: YES / NO

- [ ] **Constraint Testing**
  - Test INSERT with invalid OEE data: PASS / FAIL
  - Test INSERT with invalid PO total: PASS / FAIL
  - Test INSERT with invalid quality bounds: PASS / FAIL
  - Error messages captured and reviewed: YES / NO

---

## EXECUTION PHASE (During maintenance window)

### 4. Pre-Execution Final Checks (15 minutes before)

- [ ] **Final Backup**
  - Full backup created: ________________
  - Backup completed successfully: YES / NO
  - No other backups running: YES / NO
  - Backup verified: YES / NO

- [ ] **System State Verification**
  - No running jobs: YES / NO
  - No blocking sessions: YES / NO
  - Database connections < 10: YES / NO
  - Command: `SELECT * FROM sys.dm_exec_sessions WHERE database_id = DB_ID('PaverBD');`

- [ ] **Migration Files Ready**
  - V268 migration script exists: YES / NO
  - V268 validation script exists: YES / NO
  - EXECUTE_V268_FASE3.ps1 exists: YES / NO
  - All files readable: YES / NO

- [ ] **Execution Environment**
  - Connected to correct SQL Server: PROD-SQL01 / [TBD]
  - Connected to correct database: PaverBD
  - User account has correct permissions: YES / NO
  - Execution window approved: YES / NO
  - Rollback plan accessible: YES / NO

---

### 5. Migration Execution

**Execution Method**: [ ] sqlcmd | [ ] PowerShell Wrapper | [ ] SSMS

**Start Time**: ________________  
**Execution Window**: [TBD]  

#### Option 1: PowerShell Wrapper Execution (Recommended)

```powershell
cd F:\PaverBD\production\database\migrations
.\EXECUTE_V268_FASE3.ps1 -ServerName "PROD-SQL01" -DatabaseName "PaverBD" -Verbose
```

- [ ] PowerShell script launched: YES / NO
- [ ] Execution started: YES / NO
- [ ] Pre-validation completed: PASS / FAIL
  - [ ] sqlcmd available
  - [ ] Database connection successful
  - [ ] Migration script exists
  - [ ] Validation script exists
- [ ] Migration execution started: YES / NO
- [ ] Status: [CHECK TERMINAL]
  - P3.1 Indexes: [ ] IN_PROGRESS [ ] COMPLETE
  - P3.2 Constraints: [ ] PENDING [ ] IN_PROGRESS [ ] COMPLETE
  - P3.3 SPs: [ ] PENDING [ ] IN_PROGRESS [ ] COMPLETE

#### Option 2: Direct sqlcmd Execution

```powershell
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql
```

- [ ] Command executed: YES / NO
- [ ] Exit code: ________ (expect: 0)
- [ ] Output captured: YES / NO
- [ ] Errors observed: YES / NO
- [ ] Warnings observed: YES / NO

#### Option 3: SSMS Manual Execution

- [ ] SSMS connected to PaverBD: YES / NO
- [ ] V268 script opened: YES / NO
- [ ] Execute clicked (F5): YES / NO
- [ ] Messages pane monitored: YES / NO
- [ ] Progress observed: YES / NO

---

### 6. Execution Monitoring

**Execution Start Time**: ________________  
**Monitoring Interval**: Every 5 seconds

| Time | Component | Status | Notes |
|------|-----------|--------|-------|
| T+0s | P3.1 Indexes | Starting | ... |
| T+5s | P3.1 Indexes | IN_PROGRESS | Creating 20 indexes |
| T+15s | P3.1 Indexes | COMPLETE | 20/20 indexes created |
| T+20s | P3.2 Constraints | IN_PROGRESS | Adding 6 constraints |
| T+23s | P3.2 Constraints | COMPLETE | 6/6 constraints added |
| T+25s | P3.3 SPs | IN_PROGRESS | Creating 3 SPs |
| T+28s | P3.3 SPs | COMPLETE | 3/3 SPs created |
| T+30s | Overall | COMPLETE | Migration finished |

**Total Execution Time**: ________________ seconds (target: ~20-25s)

- [ ] No timeout occurred: YES / NO
- [ ] No deadlocks detected: YES / NO
- [ ] No blocking observed: YES / NO
- [ ] No database errors: YES / NO

---

### 7. Immediate Post-Execution (5 minutes after)

**Execution End Time**: ________________  
**Time to Complete**: ________________ seconds

- [ ] **Migration Exit Status**
  - Exit code: ________ (expect: 0)
  - Command completed successfully: YES / NO
  - No error messages: YES / NO

- [ ] **Execution Log Review**
  - Log file exists: YES / NO
  - Log file location: F:\PaverBD\logs\V268_EXECUTION_*.log
  - Log file reviewed: YES / NO
  - All components show "✓ Complete": YES / NO

- [ ] **Database State Post-Execution**
  - Database status: ONLINE / [OTHER]
  - Database responsive: YES / NO
  - No locks present: YES / NO
  - Connections stable: YES / NO

---

## VALIDATION PHASE (5-10 minutes after)

### 8. Functional Validation

- [ ] **Run Validation Script**

```powershell
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_VALIDATION_SCRIPT.sql
```

- [ ] Validation script executed: YES / NO
- [ ] Exit code: ________ (expect: 0)

#### P3.1 Index Validation
- [ ] P3.1 PASS status displayed: YES / NO
- [ ] 20 indexes found: YES / NO
  - [ ] Gap 10: 3 indexes
  - [ ] Gap 11: 2 indexes
  - [ ] Gap 12: 3 indexes
  - [ ] Gap 13: 4 indexes
  - [ ] Gap 14: 2 indexes
  - [ ] Gap 15: 2 indexes
  - [ ] Gap 16: 2 indexes
  - [ ] Gap 17: 2 indexes
  - [ ] Gap 18: 2 indexes
- [ ] All indexes detail report reviewed: YES / NO

#### P3.2 Constraint Validation
- [ ] P3.2 PASS status displayed: YES / NO
- [ ] 6 constraints found: YES / NO
  - [ ] CK_oee_formula
  - [ ] CK_po_total
  - [ ] CK_reorder_logical
  - [ ] CK_measurement_bounds
  - [ ] CK_payroll_net_formula
  - [ ] CK_variance_logic
- [ ] All constraint definitions reviewed: YES / NO

#### P3.3 SP Validation
- [ ] P3.3 PASS status displayed: YES / NO
- [ ] 3 SPs found: YES / NO
  - [ ] sp_validate_rls_multi_tenant_isolation
  - [ ] sp_validate_data_quality_algorithms
  - [ ] sp_validate_audit_trail_completeness
- [ ] All SP details reviewed: YES / NO

#### Validation Log Review
- [ ] fk_validation_log table created: YES / NO
- [ ] Sample validation SPs executed: YES / NO
- [ ] All SPs returned 0 (PASS): YES / NO
- [ ] No anomalies logged: YES / NO

---

### 9. Sample Query Testing

- [ ] **Test Index Usage**

```sql
-- Sample query using IX_oee_metrics_company_period
SELECT TOP 10 oee_percent, metric_date
FROM oee.oee_metrics
WHERE company_id = '12345678-1234-1234-1234-123456789012'
ORDER BY metric_date DESC;
```

- [ ] Query executed: YES / NO
- [ ] Results returned: YES / NO
- [ ] Execution plan shows index usage: YES / NO
- [ ] Response time acceptable: YES / NO

- [ ] **Test Constraint Validation**

```sql
-- This should FAIL (OEE > 100)
INSERT INTO oee.oee_metrics (...)
VALUES (..., oee_percent = 110, availability_percent = 100, performance_percent = 100, quality_percent = 110);
```

- [ ] Insert failed as expected: YES / NO
- [ ] Constraint violation error message shown: YES / NO
- [ ] Error captured in application logs: YES / NO

- [ ] **Test Validation SPs**

```sql
EXEC sp_validate_rls_multi_tenant_isolation @debug = 1;
EXEC sp_validate_data_quality_algorithms @debug = 1;
EXEC sp_validate_audit_trail_completeness @debug = 1;
```

- [ ] All 3 SPs executed successfully: YES / NO
- [ ] All returned 0 (PASS): YES / NO
- [ ] Debug output reviewed: YES / NO
- [ ] No anomalies detected: YES / NO

---

## POST-EXECUTION PHASE (1-24 hours after)

### 10. Performance Monitoring (1-4 hours after)

- [ ] **Query Performance Baseline**
  - Representative query executed: YES / NO
  - Execution time recorded: ________________ ms
  - Expected time (with index): < 50ms
  - Performance meets expectation: YES / NO

- [ ] **CPU & Memory Impact**
  - CPU usage normal (< 50%): YES / NO
  - Memory usage stable: YES / NO
  - Disk I/O stable: YES / NO
  - No slow query log entries: YES / NO

- [ ] **Application Health**
  - Application responsive: YES / NO
  - User-reported issues: NONE / [list]
  - Error rate normal: YES / NO
  - API response times stable: YES / NO

- [ ] **Database Health**
  - No blocking queries: YES / NO
  - No deadlocks: YES / NO
  - Transaction log growing normally: YES / NO
  - Backup job completed successfully: YES / NO

---

### 11. Documentation & Knowledge Transfer

- [ ] **Migration Log**
  - Execution log saved: YES / NO
  - Log location: F:\PaverBD\logs\V268_EXECUTION_*.log
  - Log reviewed by DBA: YES / NO
  - Key metrics documented: YES / NO

- [ ] **Index Statistics Updated**
  - Index statistics auto-updated: YES / NO
  - Manual UPDATE STATISTICS executed: YES / NO
  - Command: `UPDATE STATISTICS oee.oee_metrics;` (etc)
  - All 20 indexes have statistics: YES / NO

- [ ] **Rollback Plan Archived**
  - Rollback script saved: YES / NO
  - Rollback procedure documented: YES / NO
  - Team knows how to execute rollback: YES / NO
  - Estimated rollback time: < 10 seconds

- [ ] **Knowledge Base Updated**
  - V268_FASE3_README.md reviewed by team: YES / NO
  - V268_TECHNICAL_SPECIFICATIONS.md reviewed by team: YES / NO
  - New indexes documented in schema wiki: YES / NO
  - New constraints documented in business rules wiki: YES / NO
  - New SPs documented in procedure wiki: YES / NO

---

### 12. Sign-Off & Communication

- [ ] **Technical Sign-Off**
  - DBA Lead sign-off: ________________
  - Performance Engineer sign-off: ________________
  - Database Architect sign-off: ________________
  - Application Owner sign-off: ________________

- [ ] **Stakeholder Notification**
  - PM notified of successful completion: YES / NO
  - Dev team notified: YES / NO
  - QA team notified: YES / NO
  - Support team updated: YES / NO
  - Users notified (completion message): YES / NO

- [ ] **Change Management Update**
  - Change ticket status: COMPLETED / [OTHER]
  - Change ticket closed: YES / NO / [PENDING APPROVAL]
  - Post-implementation review scheduled: YES / NO
  - Lessons learned documented: YES / NO

---

### 13. Long-Term Monitoring (Ongoing)

- [ ] **Daily Health Checks** (First 7 days)
  - [ ] Day 1: ________________ - Status: PASS / WARN / FAIL
  - [ ] Day 2: ________________ - Status: PASS / WARN / FAIL
  - [ ] Day 3: ________________ - Status: PASS / WARN / FAIL
  - [ ] Day 4: ________________ - Status: PASS / WARN / FAIL
  - [ ] Day 5: ________________ - Status: PASS / WARN / FAIL
  - [ ] Day 6: ________________ - Status: PASS / WARN / FAIL
  - [ ] Day 7: ________________ - Status: PASS / WARN / FAIL

- [ ] **Weekly Health Checks** (First 4 weeks)
  - [ ] Week 1: ________________ - Status: PASS / WARN / FAIL
  - [ ] Week 2: ________________ - Status: PASS / WARN / FAIL
  - [ ] Week 3: ________________ - Status: PASS / WARN / FAIL
  - [ ] Week 4: ________________ - Status: PASS / WARN / FAIL

- [ ] **Monthly Sign-Off** (Ongoing)
  - [ ] Month 1: ________________ - Status: PASS / WARN / FAIL
  - [ ] Month 2: ________________ - Status: PASS / WARN / FAIL
  - [ ] Month 3: ________________ - Status: PASS / WARN / FAIL

---

## ROLLBACK CONTINGENCY (If Needed)

### 14. Rollback Decision Tree

**Decision Point 1**: Did migration complete successfully?
- YES → Continue to Validation Phase (section 8)
- NO → Proceed to 14a (Immediate Rollback)

**Decision Point 2**: Did validation pass (all components)?
- YES → Continue to Monitoring Phase (section 10)
- NO → Proceed to 14b (Investigation Rollback)

**Decision Point 3**: Are there critical application errors?
- NO → Proceed normally to Post-Execution Phase
- YES → Proceed to 14c (Error-Based Rollback)

---

### 14a. Immediate Rollback (Migration Failed)

**Trigger**: Migration did not complete successfully (exit code ≠ 0)

- [ ] **Decision Confirmation**
  - Migration failed: YES / NO
  - Rollback approved by: ________________
  - CAB decision: ROLLBACK / INVESTIGATE
  - Time of decision: ________________

- [ ] **Rollback Execution**

```powershell
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql.ROLLBACK
```

- [ ] Rollback command executed: YES / NO
- [ ] Rollback exit code: ________ (expect: 0)
- [ ] All procedures dropped: YES / NO
- [ ] All constraints dropped: YES / NO
- [ ] All indexes dropped: YES / NO
- [ ] Database state restored: YES / NO

- [ ] **Post-Rollback Verification**
  - Database responsive: YES / NO
  - No orphaned objects: YES / NO
  - V266 changes still present (unchanged): YES / NO
  - Application reconnected: YES / NO

- [ ] **Post-Rollback Notification**
  - PM notified of rollback: YES / NO
  - Root cause analysis initiated: YES / NO
  - Investigation owner assigned: ________________
  - Retry date scheduled: ________________

---

### 14b. Investigation Rollback (Validation Failed)

**Trigger**: Validation script shows FAIL on P3.1, P3.2, or P3.3

- [ ] **Investigation Phase** (max 30 minutes)
  - Failed component: [ ] P3.1 | [ ] P3.2 | [ ] P3.3
  - Issue: ________________
  - Root cause analysis: ________________
  - Resolution possible without rollback: YES / NO

- [ ] **Decision**
  - Rollback decision: YES / NO
  - Rollback approved by: ________________
  - If NO rollback, manual remediation: [ ] In Progress

- [ ] **If Rollback Approved**:
  - See section 14a
  - Investigation ticket created: ________________
  - Engineering review scheduled: ________________

---

### 14c. Error-Based Rollback (Application Errors)

**Trigger**: Critical application errors observed post-migration

- [ ] **Error Documentation**
  - Error description: ________________
  - Affected users: ________________
  - Business impact: CRITICAL / HIGH / MEDIUM / LOW
  - Error source: V268 change / Other cause
  - Root cause verified: YES / NO

- [ ] **Decision**
  - V268 confirmed as cause: YES / NO
  - Rollback approved by: ________________ (PM + CTO)
  - Rollback decision: YES / NO

- [ ] **Rollback Execution**
  - See section 14a
  - Error ticket created: ________________
  - Incident severity: ________________

---

## FINAL CHECKLIST SUMMARY

- [ ] **Pre-Execution**: All 3 sections complete (Validation, Notification, Testing)
- [ ] **Execution**: Migration completed successfully (Exit Code 0)
- [ ] **Validation**: All 3 components PASS (P3.1, P3.2, P3.3)
- [ ] **Monitoring**: 1-hour health check shows stable performance
- [ ] **Documentation**: All logs, procedures, and knowledge base updated
- [ ] **Sign-Off**: All stakeholders approved and notified

**Overall Status**: ✓ COMPLETE / ⚠ IN_PROGRESS / ✗ ROLLBACK_REQUIRED

---

## Appendix: Quick Reference Commands

### Pre-Execution Commands
```powershell
# Check disk space
Get-Volume -DriveLetter F

# Check database status
sqlcmd -S PROD-SQL01 -d PaverBD -E -Q "SELECT @@VERSION; SELECT name, state_desc FROM sys.databases WHERE name='PaverBD';"

# Backup database
BACKUP DATABASE PaverBD TO DISK = 'F:\PaverBD\backups\PaverBD_Pre_V268_$(Get-Date -Format yyyyMMdd_HHmmss).bak';
```

### Execution Commands
```powershell
# PowerShell wrapper (recommended)
cd F:\PaverBD\production\database\migrations
.\EXECUTE_V268_FASE3.ps1 -ServerName "PROD-SQL01" -DatabaseName "PaverBD" -Verbose

# Direct sqlcmd
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql
```

### Post-Execution Commands
```powershell
# Run validation
sqlcmd -S PROD-SQL01 -d PaverBD -E -i V268_VALIDATION_SCRIPT.sql

# Check index creation
sqlcmd -S PROD-SQL01 -d PaverBD -E -Q "SELECT COUNT(*) AS IndexCount FROM sys.indexes WHERE name LIKE 'IX_%' AND create_date > DATEADD(HOUR, -1, GETDATE());"

# Check constraints
sqlcmd -S PROD-SQL01 -d PaverBD -E -Q "SELECT COUNT(*) AS ConstraintCount FROM sys.check_constraints WHERE create_date > DATEADD(HOUR, -1, GETDATE());"

# Check SPs
sqlcmd -S PROD-SQL01 -d PaverBD -E -Q "SELECT COUNT(*) AS SpCount FROM sys.procedures WHERE name LIKE 'sp_validate%' AND create_date > DATEADD(HOUR, -1, GETDATE());"
```

### Rollback Commands
```powershell
# Execute rollback script (from V268_FASE_3_INDEXES_CONSTRAINTS_VALIDATION.sql)
sqlcmd -S PROD-SQL01 -d PaverBD -E -Q "
DROP PROCEDURE IF EXISTS dbo.sp_validate_rls_multi_tenant_isolation;
DROP PROCEDURE IF EXISTS dbo.sp_validate_data_quality_algorithms;
DROP PROCEDURE IF EXISTS dbo.sp_validate_audit_trail_completeness;
-- ... (etc, full rollback script)
"
```

---

**Checklist Version**: 1.0  
**Last Updated**: 2026-05-10  
**Next Review**: Post-execution (2026-05-11)

**Execution Coordinator**: ________________  
**Execution Date**: ________________  
**Execution Time**: ________________ to ________________  
**Status at Completion**: ✓ PASS / ⚠ PARTIAL / ✗ FAIL
