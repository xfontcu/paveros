# OFFLINE MODE PROCEDURES

**Status:** PRODUCTION READY  
**Version:** 1.0.0  
**Date:** 2026-07-02  
**Author:** SONNET DBA Architect

---

## Table of Contents

1. [Detecting Offline Status](#detecting-offline-status)
2. [Working Offline](#working-offline)
3. [Creating Pending Changes](#creating-pending-changes)
4. [Reconnecting to Master](#reconnecting-to-master)
5. [Troubleshooting Offline Scenarios](#troubleshooting-offline-scenarios)
6. [Best Practices](#best-practices)

---

## Detecting Offline Status

### Automatic Detection

The sync system automatically marks departments as OFFLINE when:
- **No sync for 30+ minutes** (2x normal 15-min interval)
- **Network ping fails** to GRUPO_CENTRAL
- **SQL connection times out** (>10 seconds)

### Manual Detection

```powershell
# Check connection status file
Get-Content "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CONFIGS\connection_status.txt"

# Output: ONLINE or OFFLINE

# Get last sync timestamp
Get-Content "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CONFIGS\last_sync_timestamp.txt"

# Output: 2026-07-02 14:35:22 UTC
```

### Monitoring Dashboard

**Open in browser:**
```
http://localhost:8080/sync_status_dashboard.html
```

**Shows:**
- Department status (green/red indicator)
- Minutes since last sync
- Pending changes count
- Health score percentage

---

## Working Offline

### What You CAN Do

✅ **Read-Only Operations:**
- View local SQL scripts (schema, procs, triggers caches)
- Review procedure definitions
- Analyze scripts without execution
- Create documentation
- Plan future changes

✅ **Local Development:**
- Create new SQL files in CHANGES_PENDING directory
- Write stored procedures locally
- Test syntax (parse-only mode) against local copy
- Review conflicts manually

✅ **Communication:**
- Email DBA team with change proposals
- Document rationale for changes
- Coordinate with other departments

### What You CANNOT Do

❌ **Prohibited Operations:**
- Execute scripts against central database
- Pull latest changes from other departments
- See if master has been updated
- Apply pending changes to BD
- Merge conflicts into master

---

## Creating Pending Changes

### Step 1: Verify Offline Status

```powershell
# Check status
$Status = Get-Content "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CONFIGS\connection_status.txt"

if ($Status -eq "OFFLINE") {
    Write-Host "OFFLINE mode confirmed - OK to create pending changes"
} else {
    Write-Host "Department is ONLINE - consider using normal deployment process"
}
```

### Step 2: Create Pending Change File

**Naming Convention:** `PENDING_DEPARTMENTAL_CHANGES_YYYYMMDD_HHMM.sql`

```powershell
# Create file
$ChangeFile = "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CHANGES_PENDING\PENDING_DEPARTMENTAL_CHANGES_20260702_1430.sql"

# Content:
$SqlCode = @"
-- ===================================================
-- PENDING CHANGE: New Welding Quality Validation
-- Department: INGENIERIA
-- Created: 2026-07-02 14:30 UTC
-- Purpose: Add quality score validation for welds
-- ===================================================

CREATE OR ALTER PROCEDURE dbo.sp_validate_weld_quality
    @part_id INT,
    @weld_score DECIMAL(5,2),
    @operator_id INT
AS
BEGIN
    SET NOCOUNT ON;

    -- Validate input parameters
    IF @weld_score < 0 OR @weld_score > 100
    BEGIN
        RAISERROR('Weld score must be between 0 and 100', 16, 1);
        RETURN -1;
    END;

    -- Insert audit log
    INSERT INTO dome_admin.weld_audit_log
    (part_id, weld_score, operator_id, audit_timestamp, audit_type)
    VALUES (@part_id, @weld_score, @operator_id, GETDATE(), 'QUALITY_CHECK');

    -- Return success
    RETURN 0;
END;
GO

-- Grant permissions
GRANT EXECUTE ON dbo.sp_validate_weld_quality TO [dome_app_role];
GO
"@

Set-Content -Path $ChangeFile -Value $SqlCode -Force
Write-Host "✓ Created pending change: $ChangeFile"
```

### Step 3: Document Change

```powershell
# Create accompanying documentation file
$DocFile = $ChangeFile -replace "\.sql$", ".md"

$Documentation = @"
# Change Documentation: Weld Quality Validation

## Summary
New stored procedure to validate weld quality scores with audit logging.

## Rationale
- Manufacturing department needs quality tracking for welds
- Scores must be between 0-100
- All validations must be logged for audit trail

## Objects Modified
- CREATE: dbo.sp_validate_weld_quality

## Dependencies
- Table: dome_admin.weld_audit_log (must exist)
- Role: dome_app_role (execute permission)

## Testing
- Validated with scores: 0, 50, 100 (OK)
- Tested with score: 150 (correctly rejects)
- Tested with score: -5 (correctly rejects)

## Rollback Plan
- DROP PROCEDURE dbo.sp_validate_weld_quality;

## Approval
- Reviewed by: INGENIERIA DBA
- Date: 2026-07-02
- Status: Ready for Production
"@

Set-Content -Path $DocFile -Value $Documentation -Force
Write-Host "✓ Created documentation: $DocFile"
```

### Step 4: Log Change Locally

```powershell
# Add to departmental sync log
$SyncLog = "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\SQL\sync_log.csv"

$LogEntry = "2026-07-02 14:30:00,INGENIERIA,PENDING_LOCAL_CHANGE,sp_validate_weld_quality"

Add-Content -Path $SyncLog -Value $LogEntry
Write-Host "✓ Logged to sync_log.csv"
```

---

## Reconnecting to Master

### Step 1: Detect Reconnection

The system automatically detects when central becomes reachable:

```powershell
# Manual trigger (if automatic not working):
# Run from department command line:

& "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\restore_connection.ps1" -DeptName "INGENIERIA"
```

### Step 2: Full Reconnection Sync

**Script:** `restore_connection.ps1`

**What Happens Automatically:**

```
Step 1: Pulling latest from master...
  ✓ Copy V_MITOCHONDRIAL_DIES_SCHEMA.sql to local cache
  ✓ Copy V_MITOCHONDRIAL_DIES_PROCS.sql to local cache
  ✓ Copy V_MITOCHONDRIAL_DIES_TRIGGERS.sql to local cache

Step 2: Processing pending changes...
  Found 1 pending file(s):
    - PENDING_DEPARTMENTAL_CHANGES_20260702_1430.sql
    
  Processing: sp_validate_weld_quality
    ✓ Validating SQL syntax
    ✓ Checking for conflicts with master
    ✓ No conflicts detected
    ✓ Executing against BD
    ✓ Applied successfully

Step 3: Updating connection status...
  ✓ Status: ONLINE
  ✓ Timestamp: 2026-07-02 15:05:22 UTC

Step 4: Updating manifest...
  ✓ Checksums updated
  ✓ Manifest: sync_manifest.json

=== RECONNECT & SYNC COMPLETE ===
Status: SUCCESS
```

### Step 3: Verify Reconnection

```powershell
# Verify status
$Status = Get-Content "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CONFIGS\connection_status.txt"
Write-Host "Status: $Status"  # Should be: ONLINE

# Check timestamp
$LastSync = Get-Content "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CONFIGS\last_sync_timestamp.txt"
Write-Host "Last sync: $LastSync"  # Should be recent

# Verify pending changes were applied
$AppliedDir = "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CHANGES_PENDING\APPLIED"
Get-ChildItem $AppliedDir -Filter "*.applied"
# Should see: PENDING_DEPARTMENTAL_CHANGES_20260702_1430.sql.applied
```

---

## Handling Conflicts During Reconnect

### Scenario: Department & Master Both Modified Same Procedure

**Situation:**
- Master updated `sp_generate_die_number` (bug fix for company_id)
- INGENIERIA modified `sp_generate_die_number` (new validation logic)
- Both changes overlap on lines 50-100

### What Happens:

```
Step 2: Processing pending changes...
  Processing: sp_validate_weld_quality
    ✓ No conflicts (new object)
  
  Processing: sp_generate_die_number_v2  
    ✗ CONFLICT DETECTED
    Conflicting objects: sp_generate_die_number
    Status: CONFLICT_REQUIRES_MANUAL_REVIEW
```

### Resolution Process:

1. **Conflict report generated:**
   ```
   F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\
       CONFLICT_20260702_1505_INGENIERIA.md
   ```

2. **DBA must review report:**
   ```markdown
   # Conflict Report
   - Department: INGENIERIA
   - Conflicting Objects: sp_generate_die_number
   - Both versions have changes to same procedure
   
   Master version (bug fix):
   - Fixed company_id handling in line 60
   
   Departmental version (new validation):
   - Added dureza validation in line 75
   ```

3. **DBA creates merged version:**
   ```powershell
   # Create: MERGE_RESOLVED_INGENIERIA.sql
   
   CREATE OR ALTER PROCEDURE dbo.sp_generate_die_number
       @company_id INT,
       @material_code VARCHAR(20),
       @dureza_min INT,
       @dureza_max INT
   AS
   BEGIN
       -- MASTER FIX: Proper company_id validation
       IF NOT EXISTS (SELECT 1 FROM dome_core.companies WHERE company_id = @company_id)
       BEGIN
           RAISERROR('Invalid company_id', 16, 1);
           RETURN -1;
       END;
       
       -- INGENIERIA ADDITION: Dureza validation
       IF @dureza_min < 0 OR @dureza_max > 100
       BEGIN
           RAISERROR('Dureza must be between 0-100', 16, 1);
           RETURN -1;
       END;
       
       -- ... rest of procedure
   END;
   ```

4. **DBA approves merge:**
   ```powershell
   # Place resolved file in conflict resolution dir
   Move-Item "MERGE_RESOLVED_INGENIERIA.sql" `
       "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\CONFLICT_RESOLUTION\"
   
   # Run conflict resolution
   & ".\conflict_resolution.ps1" `
       -ConflictReportFile ".\CONFLICT_*.md"
   
   # Result: Merged code applied to master
   ```

---

## Troubleshooting Offline Scenarios

### Problem 1: Department Marked OFFLINE but Has Connection

**Symptoms:**
- connection_status.txt says "OFFLINE"
- But department can ping GRUPO_CENTRAL
- Last sync timestamp is old

**Cause:** Sync script hasn't run in >30 minutes

**Solution:**

```powershell
# Manual sync trigger
& "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\sync_master_to_departmental.ps1" `
    -DeptNames "INGENIERIA"

# Or restart Windows Task Scheduler service
Restart-Service "Schedule" -Force

# Or manually update timestamp
Set-Content -Path "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CONFIGS\last_sync_timestamp.txt" `
    -Value (Get-Date -Format "yyyy-MM-dd HH:mm:ss UTC")
```

### Problem 2: Pending Changes Not Applying on Reconnect

**Symptoms:**
- Department reconnects
- Pending file still in CHANGES_PENDING directory
- Not moved to APPLIED directory

**Cause:** 
- File syntax error, OR
- Conflict detected, OR
- SQL execution failed

**Solution:**

```powershell
# Check sync logs
Get-Content "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\sync_logs\*" -Tail 100

# Check pending changes log in SQL
# SELECT * FROM dome_admin.pending_changes_log 
# WHERE department_name = 'INGENIERIA' 
# AND status IN ('SYNTAX_ERROR', 'CONFLICT_DETECTED', 'EXECUTION_ERROR')

# Manual validation
$SqlFile = "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CHANGES_PENDING\PENDING_*.sql"
$Content = Get-Content $SqlFile -Raw

# Test syntax (parse-only)
sqlcmd -S localhost\PAVERDB -d PaverBD_STAGING -Q "SET PARSE_ONLY ON; $Content"

# If syntax fails → Fix SQL file
# If conflict → Check CONFLICT_RESOLUTION folder for merge requirements
# If execution fails → Check BD logs for constraints violations
```

### Problem 3: Multiple Pending Files Not Processed

**Symptoms:**
- Created 3 pending files
- Only 1 applied on reconnect
- Others still in queue

**Cause:** 
- First file had execution error (stops processing others)
- OR naming convention issue

**Solution:**

```powershell
# Check naming
Get-ChildItem "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CHANGES_PENDING\" -Filter "*.sql"

# Must match: PENDING_DEPARTMENTAL_CHANGES_YYYYMMDD_HHMM.sql
# Rename if needed

# Process manually
foreach ($File in Get-ChildItem "PENDING_*.sql") {
    Write-Host "Processing: $($File.Name)"
    
    # 1. Validate
    $Content = Get-Content $File.FullName -Raw
    sqlcmd -S localhost -d PaverBD_STAGING -Q "SET PARSE_ONLY ON; $Content"
    
    # 2. If valid, execute
    sqlcmd -S localhost -d PaverBD_STAGING -i $File.FullName
    
    # 3. Archive
    Move-Item $File.FullName -Destination "APPLIED\$($File.Name).applied"
}
```

### Problem 4: Sync Daemon Not Running

**Symptoms:**
- Last sync timestamp very old (hours/days)
- Windows Task Scheduler shows last run failed

**Solution:**

```powershell
# Check task status
Get-ScheduledTask -TaskName "*SYNC_MASTER*" | Select-Object State, LastRunTime, LastTaskResult

# If disabled, enable
Enable-ScheduledTask -TaskName "PaverOS\SYNC_MASTER_TO_DEPARTMENTAL"

# Manually test script
& "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\sync_master_to_departmental.ps1" `
    -SyncIntervalMinutes 15

# Check PowerShell execution policy
Get-ExecutionPolicy

# If Restricted, change to Bypass (for system account)
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope CurrentUser
```

---

## Best Practices

### 1. Minimize Offline Time

**Why:** Reduces conflict risk and keeps all depts in sync

**How:**
- Notify IT immediately if connection lost
- Don't wait hours to report issue
- Use mobile hotspot if desperate (last resort)
- Keep VPN active

### 2. Small, Frequent Changes

**Instead of:** Create 1 huge file with 20 procedures
```sql
-- BAD: PENDING_DEPARTMENTAL_CHANGES_20260702.sql
CREATE PROCEDURE proc1 ...
CREATE PROCEDURE proc2 ...
CREATE PROCEDURE proc3 ...
... (20 total)
```

**Do:** Create multiple small files
```
PENDING_DEPARTMENTAL_CHANGES_20260702_1000.sql  (proc1, proc2)
PENDING_DEPARTMENTAL_CHANGES_20260702_1015.sql  (proc3, proc4)
PENDING_DEPARTMENTAL_CHANGES_20260702_1030.sql  (proc5, proc6)
```

**Benefit:** 
- Easier to debug if one fails
- Faster to apply
- Easier to roll back selective changes

### 3. Always Include Documentation

Every pending change MUST have accompanying .md file:
```
PENDING_DEPARTMENTAL_CHANGES_20260702_1000.sql
PENDING_DEPARTMENTAL_CHANGES_20260702_1000.md   ← Required
```

**Content:**
- What changed
- Why it changed
- Which objects affected
- Rollback procedure
- Testing done

### 4. Communicate Change Intent

Before going offline, email your change plan:

```
TO: DBA_TEAM@company.local
SUBJECT: Planned Changes While Offline - INGENIERIA (2026-07-02)

Department: INGENIERIA
Offline Expected: 2026-07-02 13:00 - 15:00 UTC

Planned Changes:
1. Create sp_validate_weld_quality (new)
2. Modify sp_generate_die_number (add dureza validation)
3. Drop sp_obsolete_weld_check (deprecated)

Dependencies:
- Requires: dome_admin.weld_audit_log table
- Impacts: Application v2.1+ only

Conflicts Anticipated:
- sp_generate_die_number might conflict if master also changes it

Contact: INGENIERIA-DBA on return to online
```

### 5. Test Syntax Before Going Offline

```powershell
# Before going offline, test pending SQL against local cache
$LocalCache = "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\SQL\procs_local_cache.sql"

# Validate your new procedures don't conflict
$NewProc = Get-Content "PENDING_DEPARTMENTAL_CHANGES_20260702_1000.sql" -Raw

# Use parse-only mode (doesn't execute, just checks syntax)
sqlcmd -S localhost\PAVERDB -d PaverBD_STAGING -Q "SET PARSE_ONLY ON; $NewProc"

# If no errors, safe to queue for when online
```

### 6. Monitor Reconnection Status

```powershell
# After connectivity restored, don't assume everything worked
# Check:
$Status = Get-Content ".\CONFIGS\connection_status.txt"
$LastSync = Get-Content ".\CONFIGS\last_sync_timestamp.txt"

if ($Status -ne "ONLINE") {
    Write-Host "ERROR: Still showing OFFLINE - investigate"
    Write-Host "Last sync: $LastSync (should be recent)"
}

# Verify pending changes applied
$PendingCount = @(Get-ChildItem "CHANGES_PENDING" -Filter "PENDING_*.sql").Count
$AppliedCount = @(Get-ChildItem "CHANGES_PENDING\APPLIED" -Filter "*.applied").Count

Write-Host "Pending: $PendingCount, Applied: $AppliedCount"
Write-Host "Status: $(if ($PendingCount -eq 0) { 'All applied ✓' } else { 'Some still waiting' })"
```

---

## Recovery Procedures

### Nuclear Option: Full Reset

If everything is broken and you need to start fresh:

```powershell
# ⚠️ WARNING: This resets all local changes - use only as last resort

# 1. Backup all pending changes
Copy-Item "CHANGES_PENDING\PENDING_*.sql" "CHANGES_PENDING\BACKUP_$(Get-Date -Format 'yyyyMMdd')"

# 2. Clear all local caches
Remove-Item "SQL\*_local_cache.sql" -Force

# 3. Reset manifest
@{ schema = ""; procs = ""; triggers = ""; timestamp = (Get-Date -Format "yyyy-MM-dd HH:mm:ss UTC") } | 
    ConvertTo-Json | Set-Content "SQL\sync_manifest.json" -Force

# 4. Mark offline manually
"OFFLINE" | Set-Content "CONFIGS\connection_status.txt"

# 5. Trigger full reconnection sync
& "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\restore_connection.ps1" -DeptName "INGENIERIA"

# 6. Reprocess pending changes manually
```

---

## References

- Main docs: DISTRIBUTED_ARCHITECTURE.md
- Conflict resolution: CONFLICT_RESOLUTION_GUIDE.md
- Central sync location: F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\
- Monitoring: http://localhost:8080/sync_status_dashboard.html

---

**Document Version:** 1.0.0  
**Last Updated:** 2026-07-02 16:00 UTC  
**Status:** PRODUCTION READY
