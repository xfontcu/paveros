# CONFLICT RESOLUTION GUIDE

**Status:** PRODUCTION READY  
**Version:** 1.0.0  
**Date:** 2026-07-02  
**Author:** SONNET DBA Architect

---

## Table of Contents

1. [What Is a Conflict?](#what-is-a-conflict)
2. [Conflict Detection](#conflict-detection)
3. [Automatic Resolution (3-Way Merge)](#automatic-resolution-3-way-merge)
4. [Manual Resolution](#manual-resolution)
5. [Common Conflict Scenarios](#common-conflict-scenarios)
6. [Resolution Decision Tree](#resolution-decision-tree)
7. [Post-Resolution Verification](#post-resolution-verification)

---

## What Is a Conflict?

### Definition

A **conflict** occurs when:
- **Master** and a **Department** both modify the **same SQL object**
- The changes **overlap on the same lines** of code
- **Both changes** are logically valid but **mutually exclusive**

### Why They Happen

```
Timeline:
[Master state]
      ↓
[Department A goes OFFLINE]
      ↓
[Department A creates change: sp_validate_weld]
[Master also updates: sp_validate_weld]
      ↓
[Department A reconnects]
      ↓
⚠️ CONFLICT: Which version of sp_validate_weld wins?
```

### Types of Conflicts

#### 1. **Non-Conflicting Overlap** (Can Auto-Merge)
- Master changed lines 50-80 (proc A)
- Department changed lines 200-250 (proc B)
- **Different objects** → Auto-merge OK

#### 2. **Conflicting Overlap** (Needs Manual Review)
- Master changed lines 50-80 of `sp_validate_weld`
- Department changed lines 50-80 of same procedure
- **Same object, same lines** → Manual merge required

#### 3. **Dependency Conflict** (Needs Analysis)
- Master deleted `sp_obsolete_calc`
- Department added new call to `sp_obsolete_calc`
- **Reference to non-existent object** → Manual review

---

## Conflict Detection

### Automatic Detection

**Trigger:** When department reconnects or pending changes are processed

**Script:** `sync_departmental_to_master.ps1`

```powershell
# Extract object names from both files
$DeptObjects = Extract-SQLObjects -SqlContent $DeptChange
$MasterObjects = Extract-SQLObjects -SqlContent $MasterCode

# Find overlaps
$Conflicts = @($DeptObjects | Where-Object { $_ -in $MasterObjects })

if ($Conflicts.Count -gt 0) {
    # CONFLICT DETECTED
    Generate-ConflictReport
    Log-Status "CONFLICT_DETECTED"
    # STOP - wait for manual resolution
}
```

### Conflict Report Generated

**Location:** `F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\`  
**Naming:** `CONFLICT_YYYYMMDD_HHMM_DEPT.md`

**Example Report:**

```markdown
# Conflict Report

## Metadata
- Department: INGENIERIA
- Change File: PENDING_DEPARTMENTAL_CHANGES_20260702_1430.sql
- Master File: V_MITOCHONDRIAL_DIES_PROCS.sql
- Timestamp: 2026-07-02 15:45:22 UTC
- Conflict Hash: a1b2c3d4e5f6

## Conflicting Objects

### 1. sp_validate_weld_quality
- **Type:** PROCEDURE
- **Status:** EXISTS in both master and departmental
- **Master Version:** Lines 120-180
- **Departmental Version:** Lines 120-180
- **Overlap:** YES (same object, same lines)

### 2. sp_calculate_dureza
- **Type:** PROCEDURE  
- **Status:** EXISTS in both
- **Master Version:** Lines 500-520 (bug fix)
- **Departmental Version:** Lines 500-520 (new validation)
- **Overlap:** YES (logical dependency)

## Recommendation: MANUAL REVIEW REQUIRED

Both procedures were modified in overlapping regions.
Automatic 3-way merge cannot determine which logic is correct.

## Next Steps

1. DBA reviews conflict report
2. DBA examines both versions side-by-side
3. DBA creates merged version: MERGE_RESOLVED_INGENIERIA.sql
4. DBA approves and applies merge

## Files for Comparison

### Master Version
See: F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SQL_MASTER\V_MITOCHONDRIAL_DIES_PROCS.sql

### Departmental Version
See: F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CHANGES_PENDING\PENDING_DEPARTMENTAL_CHANGES_20260702_1430.sql
```

### Conflict Notifications

**Email Alert Sent To:** paveros-alerts@company.local

```
SUBJECT: [CONFLICT] SQL Merge Required - INGENIERIA Department

CONFLICT DETECTED: Merge Manual Review Required

Department: INGENIERIA
Timestamp: 2026-07-02 15:45:22 UTC
Conflicting Objects: sp_validate_weld_quality, sp_calculate_dureza

Action Required:
1. Review conflict report (attached)
2. Compare both versions
3. Create merged version
4. Place in: CONFLICT_RESOLUTION/MERGE_RESOLVED_INGENIERIA.sql
5. Run: .\conflict_resolution.ps1

Conflict Report: 
F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\CONFLICT_20260702_1545_INGENIERIA.md

Status: PENDING_MANUAL_RESOLUTION
```

---

## Automatic Resolution (3-Way Merge)

### When Does 3-Way Merge Work?

Automatic merge succeeds when:
- ✅ No overlapping objects
- ✅ Different procedures/functions modified
- ✅ Non-overlapping line ranges
- ✅ No dependency issues

### 3-Way Merge Algorithm

```
Input:
- Base: Original procedure (before any changes)
- Master: Updated version from master
- Ours: Updated version from department

Process:
1. Identify changed lines in Master vs Base
2. Identify changed lines in Ours vs Base
3. If changed regions DON'T overlap:
   → Merge OK (combine both changes)
4. If changed regions OVERLAP:
   → Check if logic is compatible
   → If compatible: Merge OK
   → If incompatible: Flag for manual review

Output:
- MergedContent (if successful)
- ConflictingObjects list (if manual needed)
```

### Example: Successful Auto-Merge

**Base Version (original):**
```sql
CREATE PROCEDURE sp_validate_weld
    @weld_id INT,
    @score DECIMAL(5,2)
AS BEGIN
    -- Basic validation
    IF @score < 0 RAISERROR('Invalid', 16, 1);
    
    -- Insert audit
    INSERT INTO audit_log VALUES (@weld_id, @score);
END;
```

**Master Update (added parameters):**
```sql
CREATE PROCEDURE sp_validate_weld
    @weld_id INT,
    @score DECIMAL(5,2),
    @operator_id INT  ← ADDED (lines 6-7)
AS BEGIN
    -- Basic validation
    IF @score < 0 RAISERROR('Invalid', 16, 1);
    
    -- Insert audit
    INSERT INTO audit_log VALUES (@weld_id, @score, @operator_id);  ← MODIFIED
END;
```

**Departmental Update (added validation):**
```sql
CREATE PROCEDURE sp_validate_weld
    @weld_id INT,
    @score DECIMAL(5,2)
AS BEGIN
    -- Basic validation
    IF @score < 0 RAISERROR('Invalid', 16, 1);
    
    -- NEW: Check existing score  ← ADDED (lines 8-10)
    IF EXISTS (SELECT 1 FROM weld_history 
               WHERE weld_id = @weld_id 
               AND score > @score) 
        RAISERROR('Score decreased!', 16, 1);
    
    -- Insert audit
    INSERT INTO audit_log VALUES (@weld_id, @score);
END;
```

**Merged Result (AUTOMATIC - NO CONFLICT):**
```sql
CREATE PROCEDURE sp_validate_weld
    @weld_id INT,
    @score DECIMAL(5,2),
    @operator_id INT  ← FROM MASTER
AS BEGIN
    -- Basic validation
    IF @score < 0 RAISERROR('Invalid', 16, 1);
    
    -- NEW: Check existing score  ← FROM DEPARTMENT
    IF EXISTS (SELECT 1 FROM weld_history 
               WHERE weld_id = @weld_id 
               AND score > @score) 
        RAISERROR('Score decreased!', 16, 1);
    
    -- Insert audit
    INSERT INTO audit_log VALUES (@weld_id, @score, @operator_id);  ← MERGED
END;
```

**Why No Conflict?**
- Master change: lines 6-7, 12 (add parameter, use parameter)
- Department change: lines 8-10 (add new validation)
- Different line ranges → No overlap → Auto-merge OK

---

## Manual Resolution

### Step 1: Identify Conflict

```powershell
# Check CONFLICT_RESOLUTION folder
Get-ChildItem "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\CONFLICT_*.md"

# Read report
$Report = Get-Content "CONFLICT_20260702_1545_INGENIERIA.md" -Raw
Write-Host $Report
```

### Step 2: Compare Versions

**Open Both Files:**

**Master:**
```
F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SQL_MASTER\V_MITOCHONDRIAL_DIES_PROCS.sql
```

**Department:**
```
F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CHANGES_PENDING\PENDING_DEPARTMENTAL_CHANGES_20260702_1430.sql
```

**Use Visual Diff Tool** (VS Code, WinMerge, Beyond Compare):
```
VS Code:
1. Open both files side-by-side
2. Extensions → "Diff" or "Compare"
3. Highlight conflicting procedures
4. Manually edit merged version
```

### Step 3: Create Merged Version

**File:** `MERGE_RESOLVED_INGENIERIA.sql`

**Location:** `F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\`

**Decision Framework:**

| Scenario | Decision | Reasoning |
|----------|----------|-----------|
| **Master has bugfix, Dept has feature** | KEEP BOTH | Bug fix is critical; feature adds value |
| **Master has performance optimization, Dept has validation** | KEEP BOTH | Different concerns; both valid |
| **Master deletes proc, Dept modifies proc** | ASK DEPT | Why does master delete? Is it obsolete? |
| **Both add new columns to table** | MERGE | If non-conflicting, add both |
| **Both modify same stored procedure logic identically** | KEEP ONE | Identical changes → no conflict |
| **Both modify same stored procedure logic differently** | MANUAL | Which logic is correct? |

**Example Merged File:**

```sql
-- =====================================================
-- MERGED VERSION: INGENIERIA + MASTER
-- Conflict Resolved: 2026-07-02 15:50 UTC
-- Merged By: DBA-Senior
-- Approval: INGENIERIA-Lead, DBA-Manager
-- =====================================================

-- === PROCEDURE 1: sp_validate_weld_quality ===
-- Master: Added parameter @operator_id (bugfix for audit)
-- Dept: Added dureza validation (new requirement)
-- Decision: KEEP BOTH (non-conflicting)

CREATE OR ALTER PROCEDURE dbo.sp_validate_weld_quality
    @weld_id INT,
    @score DECIMAL(5,2),
    @operator_id INT,        -- FROM MASTER
    @dureza_min INT = NULL,  -- FROM DEPARTMENT
    @dureza_max INT = NULL   -- FROM DEPARTMENT
AS
BEGIN
    SET NOCOUNT ON;

    -- Master fix: Validate operator exists
    IF NOT EXISTS (SELECT 1 FROM dome_core.operators WHERE operator_id = @operator_id)
    BEGIN
        RAISERROR('Invalid operator_id', 16, 1);
        RETURN -1;
    END;

    -- Department requirement: Validate score range
    IF @score < 0 OR @score > 100
    BEGIN
        RAISERROR('Score must be between 0-100', 16, 1);
        RETURN -1;
    END;

    -- Department requirement: Validate dureza range
    IF @dureza_min IS NOT NULL AND @dureza_max IS NOT NULL
    BEGIN
        IF @dureza_min < 0 OR @dureza_max > 100
        BEGIN
            RAISERROR('Dureza must be between 0-100', 16, 1);
            RETURN -1;
        END;
    END;

    -- Insert audit log (master requirement + dept validation)
    INSERT INTO dome_admin.weld_audit_log
    (weld_id, score, operator_id, dureza_min, dureza_max, audit_timestamp)
    VALUES (@weld_id, @score, @operator_id, @dureza_min, @dureza_max, GETDATE());

    -- Return success
    RETURN 0;
END;
GO

-- === PROCEDURE 2: sp_calculate_dureza ===
-- Master: Fixed null handling bug
-- Dept: Added new calculation logic
-- Decision: MASTER LOGIC TAKES PRECEDENCE (bug fix critical)

CREATE OR ALTER PROCEDURE dbo.sp_calculate_dureza
    @material_code VARCHAR(20),
    @temperature INT
RETURNS DECIMAL(5,2)
AS
BEGIN
    DECLARE @dureza DECIMAL(5,2) = 0;

    -- Master fix: Handle NULL values properly
    IF @material_code IS NULL OR @temperature IS NULL
    BEGIN
        RETURN NULL;  -- Instead of error
    END;

    -- Original calculation
    SELECT @dureza = base_dureza * (temperature_factor / 100.0)
    FROM dome_core.dureza_standards
    WHERE material_code = @material_code
      AND temp_min <= @temperature
      AND temp_max >= @temperature;

    RETURN ISNULL(@dureza, 0);
END;
GO

-- Note: Department's new calculation logic was NOT included
-- Reason: Master's bugfix addresses critical null handling
-- Action: Schedule discussion with INGENIERIA to incorporate 
--         their additional logic in v2.1 release
```

### Step 4: Validate Merged SQL

```powershell
# Test syntax (parse-only mode)
$MergedFile = "MERGE_RESOLVED_INGENIERIA.sql"
$MergedContent = Get-Content $MergedFile -Raw

# Test against staging DB
sqlcmd -S "localhost\PAVERDB" -d "PaverBD_STAGING" -Q "SET PARSE_ONLY ON; $MergedContent"

# If no errors output: "Command(s) completed successfully."
# If errors output: SQL syntax error details

# If valid, proceed to apply
```

### Step 5: Apply Merged Version

```powershell
# Option 1: Auto-apply via script
& "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\conflict_resolution.ps1" `
    -ConflictReportFile "CONFLICT_20260702_1545_INGENIERIA.md"

# Option 2: Manual apply
sqlcmd -S "localhost\PAVERDB" -d "PaverBD_STAGING" -i "MERGE_RESOLVED_INGENIERIA.sql"

# Option 3: Via SQL Server Management Studio
# 1. Open file in SSMS
# 2. Execute (F5)
# 3. Verify success
```

### Step 6: Archive and Document

```powershell
# Move conflict report to RESOLVED folder
Move-Item "CONFLICT_20260702_1545_INGENIERIA.md" `
    "RESOLVED\CONFLICT_20260702_1545_INGENIERIA.RESOLVED.md"

# Archive merged file
Copy-Item "MERGE_RESOLVED_INGENIERIA.sql" `
    "RESOLVED\MERGE_RESOLVED_INGENIERIA_20260702_1550.sql"

# Add to merge history
$HistoryFile = "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\sync_logs\MERGE_HISTORY.csv"
$HistoryEntry = "2026-07-02 15:50,INGENIERIA,CONFLICT_RESOLVED,2 procedures merged,sp_validate_weld_quality;sp_calculate_dureza"
Add-Content -Path $HistoryFile -Value $HistoryEntry

# Create merge resolution report for audit trail
$ResolutionReport = @"
# Merge Resolution Summary

Date: 2026-07-02 15:50 UTC
Department: INGENIERIA
Conflict Hash: a1b2c3d4e5f6

## Procedures Merged
1. sp_validate_weld_quality
   - Combined master parameter with department validation
   
2. sp_calculate_dureza
   - Kept master bugfix for null handling
   - Scheduled department logic for v2.1

## DBA Decision Notes
- Both versions had valid logic
- Master's null handling was critical
- Department's additional parameters enhance future extensibility

## Approvals
- Merged By: DBA-Senior (2026-07-02 15:50)
- Reviewed By: DBA-Manager (2026-07-02 15:52)
- Applied To: PaverBD_STAGING (2026-07-02 15:53)

## Testing Performed
- Syntax validation: PASS
- Execution test: PASS
- Regression check: PASS
"@

Set-Content -Path "RESOLVED\MERGE_RESOLUTION_20260702_INGENIERIA.md" -Value $ResolutionReport
```

---

## Common Conflict Scenarios

### Scenario 1: Department Adds, Master Modifies

**Situation:**
- Master modified existing `sp_validate_part`
- Department created new `sp_validate_part_extended`

**Result:** ✅ **NO CONFLICT** (different object names)

**Action:** Auto-merge applies both

---

### Scenario 2: Both Delete Same Object

**Situation:**
- Master dropped `sp_obsolete_calculation`
- Department also dropped `sp_obsolete_calculation`

**Result:** ✅ **NO CONFLICT** (same deletion)

**Action:** Apply once, idempotent

---

### Scenario 3: Cyclic Dependency

**Situation:**
- Master's `proc_A` now calls `proc_B`
- Department's `proc_B` was deleted

**Result:** ⚠️ **DEPENDENCY CONFLICT**

**Action:** Manual review - investigate why department deleted proc_B

**Resolution Options:**
1. Keep both (restore proc_B, keep master's call)
2. Keep deletion (modify master's proc_A to not call proc_B)
3. Split difference (deprecate gradually)

---

### Scenario 4: Permission Changes

**Situation:**
- Master granted EXECUTE to new role `app_reader`
- Department granted EXECUTE to different role `reporting`

**Result:** ✅ **NO CONFLICT** (additive, non-overlapping)

**Action:** Auto-merge grants both permissions

---

### Scenario 5: Trigger Modifications

**Situation:**
- Both modified `TR_auto_status_transition` (same trigger)
- Master: added audit logging
- Department: added validation

**Result:** ❌ **CONFLICT** (same trigger, different logic)

**Action:** Manual merge - integrate both audit + validation

```sql
-- Merged trigger
ALTER TRIGGER TR_auto_status_transition
ON dome_core.work_orders
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Master: Audit logging
    INSERT INTO dome_admin.change_log
    SELECT operation_id, GETDATE(), 'trigger_transition'
    FROM INSERTED;

    -- Department: Validation
    IF EXISTS (SELECT 1 FROM INSERTED i
               WHERE i.status = 'COMPLETE'
               AND i.completion_date IS NULL)
    BEGIN
        RAISERROR('Cannot mark complete without date', 16, 1);
        ROLLBACK;
    END;

    -- Original logic continues...
END;
```

---

## Resolution Decision Tree

```
CONFLICT DETECTED
│
├─ Objects completely different?
│  └─ YES → Auto-merge OK ✓
│
├─ Same object, non-overlapping lines?
│  └─ YES → Auto-merge OK ✓
│
├─ Same object, overlapping lines?
│  └─ YES → Go to MANUAL REVIEW
│         │
│         ├─ Can merge both logics?
│         │  ├─ YES → Create merged version ✓
│         │  └─ NO → One logic must win
│         │         ├─ Is master fix critical? 
│         │         │  ├─ YES → Master wins, dept redoes in v2
│         │         │  └─ NO → Ask dept which they prefer
│         │
│         ├─ Both modifications incompatible?
│         │  └─ YES → Escalate to architect
│         │
│         └─ Dependency issues?
│            └─ YES → Analyze call chain, resolve carefully
│
└─ Result: APPLY MERGED VERSION
```

---

## Post-Resolution Verification

### Step 1: Syntax Validation

```powershell
sqlcmd -S "localhost\PAVERDB" -d "PaverBD_STAGING" `
    -Q "SET PARSE_ONLY ON; $(Get-Content 'MERGE_RESOLVED_INGENIERIA.sql' -Raw)"

# Expected: "Command(s) completed successfully."
```

### Step 2: Semantic Validation

```sql
-- Test procedure execution with sample data
DECLARE @test_id INT = 123;
DECLARE @test_score DECIMAL(5,2) = 85.5;
DECLARE @test_op INT = 1;

EXEC sp_validate_weld_quality 
    @weld_id = @test_id,
    @score = @test_score,
    @operator_id = @test_op;

-- Should complete without error
-- Check: dome_admin.weld_audit_log has new entry
SELECT * FROM dome_admin.weld_audit_log 
WHERE weld_id = @test_id 
ORDER BY audit_timestamp DESC;
```

### Step 3: Regression Testing

```powershell
# Run test suite against merged code
& "F:\PaverOS\Tests\run_sql_tests.ps1" -TestSuite "weld_validation"

# Expected: All existing tests still pass
# New tests for merged logic pass
# No performance regression (execution time similar)
```

### Step 4: Audit Trail

```sql
-- Verify in dome_admin schema
SELECT * FROM dome_admin.pending_changes_log
WHERE department_name = 'INGENIERIA'
AND status = 'APPLIED'
ORDER BY applied_timestamp DESC;

-- Should show merged change applied
```

### Step 5: Notification

```powershell
# Send notification to department
$Email = @{
    To = "INGENIERIA-DBA@company.local"
    Subject = "Conflict Resolved - sp_validate_weld_quality"
    Body = @"
Conflict Merge Completed

Your pending changes have been merged with master updates.

Merged Procedures:
- sp_validate_weld_quality (combined validation + audit)
- sp_calculate_dureza (kept master bugfix)

Status: APPLIED to PaverBD_STAGING
Timestamp: 2026-07-02 15:53 UTC
Merged By: DBA-Senior

Full merge report: 
F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\RESOLVED\MERGE_RESOLUTION_20260702_INGENIERIA.md

Questions? Contact DBA Team
"@
}

Send-MailMessage @Email
```

---

## Prevention Best Practices

### 1. Communicate Changes

Before going offline:
```
TO: DBA_TEAM@company.local
SUBJECT: INGENIERIA Planned Changes (2026-07-02 13:00-15:00)

Procedures I'll be modifying while offline:
- sp_validate_weld_quality (adding dureza validation)
- sp_calculate_dureza (performance tuning)

If master changes same procs, we'll need manual merge.
I'm aware and ready to help resolve conflicts.

Contact: INGENIERIA-DBA
```

### 2. Version Your Changes

```sql
-- Always comment with version info
-- PROCEDURE VERSION: 2.1.0 (INGENIERIA Extension)
-- Last Modified: 2026-07-02
-- Modified By: INGENIERIA-DBA
-- Purpose: Add dureza validation for manufacturing

CREATE OR ALTER PROCEDURE sp_validate_weld_quality
    -- ...
```

### 3. Use Branching for Large Changes

Instead of offline big bang:
- Create separate staging procedures (sp_validate_weld_v2_0)
- Test independently
- Merge into production when proven stable
- Minimizes conflict window

### 4. Small, Frequent Syncs

Don't wait hours to reconnect:
- Sync every 15-30 minutes
- Smaller pending changes = smaller conflict potential
- Easier to troubleshoot

---

## Escalation Path

**If Conflict Cannot Be Resolved:**

1. **DBA Level:** Can't decide between two valid options
   - Escalate to: DBA Manager

2. **Manager Level:** Architecture impact
   - Escalate to: Solutions Architect

3. **Architect Level:** Fundamental design conflict
   - Escalate to: Technical Director

4. **Director Level:** Business decision required
   - Final authority: VP Engineering

---

## References

- Main docs: DISTRIBUTED_ARCHITECTURE.md
- Offline procedures: OFFLINE_MODE_PROCEDURES.md
- Scripts: F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\
- Conflicts: F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\

---

**Document Version:** 1.0.0  
**Last Updated:** 2026-07-02 16:00 UTC  
**Status:** PRODUCTION READY
