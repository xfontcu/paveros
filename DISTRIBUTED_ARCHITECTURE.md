# FASE 4: SQL Distributed Architecture Design

**Status:** PRODUCTION READY  
**Version:** 1.0.0  
**Date:** 2026-07-02  
**Author:** SONNET DBA Architect

---

## Executive Summary

PaverOS Distributed Architecture enables **offline-capable departmental SQL development** with **automatic synchronization** to central master repository. Departments can work independently, create PENDING changes while offline, and automatically merge when reconnecting.

**Key Features:**
- **Master-Push Model**: GRUPO_CENTRAL (master) pushes updates to 4 production departments every 15 minutes
- **Departmental Pull**: Departments pull latest scripts locally for offline-first development
- **Pending Changes**: SQL changes created offline stored locally, applied on reconnection
- **Conflict Detection**: Automatic 3-way merge with manual fallback for overlapping changes
- **Health Monitoring**: Real-time dashboard + SQL health checks + automated alerts
- **Audit Trail**: All syncs logged in dome_admin schema with full provenance

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────┐
│               GRUPO_CENTRAL (Master)                    │
│   F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SQL_MASTER       │
│                                                         │
│  ├─ V_MITOCHONDRIAL_DIES_SCHEMA.sql (source of truth) │
│  ├─ V_MITOCHONDRIAL_DIES_PROCS.sql                    │
│  └─ V_MITOCHONDRIAL_DIES_TRIGGERS.sql                 │
│                                                         │
└─────────────────────────┬───────────────────────────────┘
                          │
         ┌────────────────┼────────────────┐
         │                │                │
         ▼                ▼                ▼
    ┌────────────┐   ┌────────────┐   ┌────────────┐
    │ INGENIERIA │   │  CALIDAD   │   │MANUFACTURA │
    └────────────┘   └────────────┘   └────────────┘
         │                │                │
         ▼                ▼                ▼
    [Local Cache]   [Local Cache]   [Local Cache]
    [PENDING]       [PENDING]       [PENDING]
         │                │                │
         └────────────────┼────────────────┘
                          │
         ┌────────────────┴────────────────┐
         │                                 │
    Conflict Detection              Merge Approved
         │                                 │
         ▼                                 ▼
    Manual Review            Auto-apply to Master
    (if overlap)             (if no conflicts)
         │
         └──────────────────────────────────►
                          │
                          ▼
                   dome_admin schema
                  (audit trail + monitoring)
```

---

## Directory Structure

### Central Master Repository

```
F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\
│
├── SQL_MASTER\
│   ├── V_MITOCHONDRIAL_DIES_SCHEMA.sql        (source of truth)
│   ├── V_MITOCHONDRIAL_DIES_PROCS.sql         (source of truth)
│   ├── V_MITOCHONDRIAL_DIES_TRIGGERS.sql      (source of truth)
│   ├── master_manifest.json                   (checksum tracking)
│   ├── sync_history.csv                       (all syncs logged)
│   └── version_control.md                     (changelog)
│
├── SYNC_DAEMON\
│   ├── sync_master_to_departmental.ps1        (push updates, 15min interval)
│   ├── sync_departmental_to_master.ps1        (pull PENDING changes)
│   ├── conflict_resolution.ps1                (3-way merge logic)
│   ├── restore_connection.ps1                 (reconnect + full sync)
│   ├── sync_scheduler.xml                     (Windows Task Scheduler config)
│   └── sync_logs/
│       ├── SYNC_MASTER_2026_07_02.log         (daily sync log)
│       ├── MASTER_SYNC_HISTORY.csv            (cumulative history)
│       └── RESTORE_CONNECTION_HISTORY.csv     (reconnect events)
│
├── MONITORING\
│   ├── sync_status_dashboard.html             (real-time UI)
│   ├── sync_health_check.sql                  (daily health checks)
│   └── alerts.log                             (alert notifications)
│
└── CONFLICT_RESOLUTION\
    ├── CONFLICT_20260702_1450_INGENIERIA.md  (conflict report)
    ├── merge_conflict_DEPT_20260702.sql       (resolved merge)
    └── RESOLVED/                              (archived conflicts)
```

### Departmental Caches

```
F:\PaverOS\GrupoPaver\Departamentos\

├── INGENIERIA\
│   ├── SQL\
│   │   ├── schema_local_cache.sql             (replica of master schema)
│   │   ├── procs_local_cache.sql              (replica of master procs)
│   │   ├── triggers_local_cache.sql           (replica of master triggers)
│   │   ├── sync_manifest.json                 (last sync checksums)
│   │   └── sync_log.csv                       (sync history)
│   ├── CONFIGS\
│   │   ├── sync_interval.txt                  (15 minutes - configurable)
│   │   ├── connection_status.txt              (ONLINE/OFFLINE)
│   │   ├── last_sync_timestamp.txt            (2026-07-02 14:35:22 UTC)
│   │   └── last_reconnect_timestamp.txt       (if applicable)
│   └── CHANGES_PENDING\
│       ├── PENDING_DEPARTMENTAL_CHANGES_20260702.sql
│       │   (SQL created offline - waiting to apply)
│       └── APPLIED/                           (archived applied changes)
│
├── CALIDAD\ (same structure)
├── MANUFACTURA\ (same structure)
├── ALMACEN\ (same structure)
│
└── DEPT_FUTURO_{1,2,3}\ (empty placeholders for future expansion)
```

---

## Synchronization Flow

### 1. Master → Departmental (PUSH) - Every 15 Minutes

**Trigger:** Windows Task Scheduler (sync_scheduler.xml)  
**Script:** sync_master_to_departmental.ps1

**Flow:**
```
1. Compute checksums of master files (SHA256)
2. For each department:
   a. Read departmental manifest (last known checksums)
   b. Compare master checksums vs. departmental checksums
   c. If different:
      - Copy changed files to departmental cache
      - Update departmental manifest
      - Record sync event in dome_admin.sync_event_log
      - Log to department's sync_log.csv
   d. If same:
      - Mark as "ALREADY_SYNCED"
      - Update last_sync_timestamp
3. Check: if >2 departments offline → CRITICAL ALERT
4. Record cumulative statistics in MASTER_SYNC_HISTORY.csv
```

**Example Output:**
```
[2026-07-02 14:45:00 UTC] [INFO] === SYNC CYCLE STARTED ===
[2026-07-02 14:45:01 UTC] [INFO] Master manifest computed: schema=a1b2c3d4...
[2026-07-02 14:45:02 UTC] [INFO] Processing department: INGENIERIA
[2026-07-02 14:45:03 UTC] [INFO] INGENIERIA already in sync
[2026-07-02 14:45:04 UTC] [INFO] Processing department: MANUFACTURA
[2026-07-02 14:45:05 UTC] [INFO]   → Procs NEEDS SYNC (hash mismatch)
[2026-07-02 14:45:06 UTC] [SUCCESS] Synced procs to departmental cache
[2026-07-02 14:45:10 UTC] [SUCCESS] === SYNC CYCLE COMPLETE ===
Departments Processed: 7
Syncs Performed: 2
Errors: 0
Status: SUCCESS
```

---

### 2. Departmental → Master (PULL) + Offline Changes

**Trigger:** Manual call OR automatic on department reconnection  
**Script:** sync_departmental_to_master.ps1

**Flow:**
```
1. Test SQL Server connection (abort if no connection)
2. For each department:
   a. Check CHANGES_PENDING directory
   b. Find all PENDING_DEPARTMENTAL_CHANGES_*.sql files
   c. For each pending file:
      - Validate SQL syntax (SET PARSE_ONLY)
      - Detect conflicts with master (object name overlap check)
      - If NO conflict:
        * Execute SQL against PaverBD_STAGING
        * Log to dome_admin.pending_changes_log (status=APPLIED)
        * Archive to APPLIED/ directory
      - If CONFLICT:
        * Generate CONFLICT_*.md report
        * Log to dome_admin.pending_changes_log (status=CONFLICT_DETECTED)
        * Flag for manual DBA review
3. Update dome_admin.department_sync_status table
```

**Example Scenario:**

**INGENIERIA offline** for 2 hours, creates:
```sql
-- PENDING_DEPARTMENTAL_CHANGES_20260702.sql
CREATE PROCEDURE dbo.sp_custom_ing_validation
    @param1 INT
AS BEGIN
    SELECT COUNT(*) FROM dome_core.custom_ingenieria_table
END;
```

**When reconnects:**
1. Script runs: `sync_departmental_to_master.ps1`
2. Detects no conflicting objects (procedure doesn't exist in master)
3. Validates syntax ✓
4. Executes against BD
5. Logs to dome_admin.pending_changes_log: **APPLIED**
6. Archives file to CHANGES_PENDING\APPLIED\

---

### 3. Conflict Detection & Resolution

**Scenario:** Master and Departmental both modify `sp_generate_die_number`

**Process:**
```
1. conflict_resolution.ps1 detects overlap
2. 3-way merge analysis:
   - Base version (old shared)
   - Master version (new from central)
   - Our version (departmental change)
3. If NO logical conflict:
   - Auto-merge successful
   - Apply merged code
   - Log status: MERGED_AUTO
4. If LOGICAL conflict:
   - Generate conflict report (CONFLICT_*.md)
   - Flag status: MANUAL_REVIEW_REQUIRED
   - Wait for DBA to create merge_resolved_*.sql
   - DBA approves merge → Apply
```

**Conflict Report Example:**
```markdown
# Conflict Report

## Metadata
- Department: INGENIERIA
- Change File: PENDING_DEPARTMENTAL_CHANGES_20260702.sql
- Master File: V_MITOCHONDRIAL_DIES_PROCS.sql
- Timestamp: 2026-07-02 15:30:22 UTC

## Analysis Results
- Can Auto-Merge: NO
- Conflicting Objects: sp_generate_die_number, sp_validate_dureza

## Recommendation: MANUAL REVIEW REQUIRED

The following objects exist in both versions and may have conflicting logic:
- sp_generate_die_number
- sp_validate_dureza

### Action
1. Review both versions side-by-side
2. Create merged version: MERGE_RESOLVED_INGENIERIA.sql
3. Validate SQL syntax
4. Apply with: ./apply_merge.ps1 -DeptName 'INGENIERIA'
```

---

## Offline Mode Operations

### Scenario 1: Department Loses Connection to Central

**Detection:**
```powershell
# Department INGENIERIA offline (no response from central)
# last_sync_timestamp: 2026-07-02 14:35:22 UTC
# Current time: 2026-07-02 14:50:00 UTC
# Minutes since sync: 15+ minutes (exceeds 2x interval)
→ Status marked: OFFLINE
```

**What Can Departments Do?**
- ✅ Read local SQL scripts (read-only access)
- ✅ Analyze and plan changes
- ✅ Create PENDING_DEPARTMENTAL_CHANGES_*.sql files locally
- ❌ Execute scripts against central BD (no connection)
- ❌ See updated scripts from other departments

### Scenario 2: Create Changes While Offline

```powershell
# While OFFLINE, INGENIERIA DBA creates:
F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CHANGES_PENDING\
    PENDING_DEPARTMENTAL_CHANGES_20260702_1440.sql

-- Content:
ALTER PROCEDURE dbo.sp_validate_weld_quality
    @part_id INT,
    @weld_score DECIMAL(5,2)
AS BEGIN
    -- New validation logic from INGENIERIA
    INSERT INTO dome_admin.weld_audit_log
    VALUES (@part_id, @weld_score, GETDATE())
END;
```

**Local sync_log.csv records:**
```
2026-07-02 14:40:00,INGENIERIA,PENDING_LOCAL_CHANGE,PENDING_DEPARTMENTAL_CHANGES_20260702_1440.sql
2026-07-02 14:45:00,INGENIERIA,STATUS_OFFLINE,No central connection for 10 minutes
```

### Scenario 3: Reconnect and Auto-Sync

```powershell
# Connection restored at 2026-07-02 15:05:00

# Run: .\restore_connection.ps1

=== FULL SYNC: INGENIERIA ===
Step 1: Pulling latest from master...
  ✓ Master files synced
Step 2: Processing pending changes...
  Found 1 pending file(s)
  Processing: PENDING_DEPARTMENTAL_CHANGES_20260702_1440.sql
    Validating SQL... ✓
    Checking for conflicts... ✓ No conflicts
    Executing... ✓ Applied successfully
    Archived
Step 3: Updating connection status...
  ✓ Status updated (ONLINE)
Step 4: Updating manifest...
  ✓ Manifest updated

=== RECONNECT & SYNC COMPLETE ===
Status: SUCCESS
```

---

## Health Monitoring

### 1. Real-Time Dashboard

**Location:** `F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\MONITORING\sync_status_dashboard.html`

**Opens in Browser:** Shows live status of all departments
- Department connectivity (ONLINE/OFFLINE)
- Minutes since last sync
- Pending changes count
- Health score (0-100%)
- Recent alerts
- Sync activity history

**Auto-refresh:** Every 30 seconds (configurable)

### 2. Daily Health Checks

**Script:** sync_health_check.sql  
**Trigger:** SQL Agent Job (daily at 06:00 AM)  
**Checks:**
- All departments in sync?
- Any department >30 min without sync?
- Any department >60 min without sync?
- More than 2 departments offline?
- Pending changes awaiting action?

**Output Tables:**
```sql
-- Tables created/populated:
dome_admin.sync_replica_status        -- Department sync health
dome_admin.sync_event_log             -- All sync events
dome_admin.pending_changes_log        -- Pending/applied changes
dome_admin.department_sync_status     -- Online/offline status
```

**Alert Thresholds:**
- **GREEN (OK):** All depts synced within 30 min
- **YELLOW (WARNING):** 1 dept not synced for 30-60 min
- **RED (CRITICAL):** 
  - 1+ dept not synced for >60 min
  - >2 departments offline
  - SQL errors during sync

### 3. Alert Notifications

**Triggers:**
1. **Stale Sync (>60 min):** Email to paveros-alerts@company.local
2. **Multiple Offline (>2 depts):** CRITICAL alert with escalation
3. **Syntax Error in Pending:** Email to DBA with file attachment
4. **Conflict Detected:** Email + conflict report markdown

**Email Template:**
```
SUBJECT: [CRITICAL] PaverOS Sync Alert - Multiple Departments Offline

CRITICAL ALERT: Multiple Departments Offline

Departments Offline: 3
Sync Cycle: 2026-07-02 15:45:22 UTC

Offline Departments:
- INGENIERIA (offline 45 minutes)
- CALIDAD (offline 120 minutes)
- MANUFACTURA (offline 20 minutes)

Action Required:
1. Check network connectivity
2. Verify department server status
3. Run manual sync once restored: .\restore_connection.ps1

Monitoring Dashboard: http://localhost:8080/sync_dashboard.html
```

---

## Configuration Management

### sync_interval.txt (Per Department)

```
15
```
- Configurable per department
- Default: 15 minutes
- Can adjust globally via GRUPO_CENTRAL setting

### connection_status.txt (Per Department)

```
ONLINE
```
- Managed automatically by sync scripts
- Values: ONLINE, OFFLINE, RECONNECT_FAILED, ERROR

### SQL Agent Jobs (Automatic Scheduling)

**Job 1: SYNC_MASTER_TO_DEPARTMENTAL**
- Trigger: Every 15 minutes
- Also on system startup (+5 min delay)
- Timeout: 10 minutes
- Retry: 3x every 5 minutes if failed

**Job 2: SYNC_HEALTH_CHECK_DAILY**
- Trigger: Daily 06:00 AM
- Timeout: 30 minutes
- Sends email alerts if issues detected

**Job 3: RESTORE_CONNECTION_AUTO**
- Trigger: Manual OR on department reconnection event
- Timeout: 30 minutes

---

## Key Differentiators vs. Traditional Git-Based Approach

| Aspect | Distributed Sync | Git-Based |
|--------|-----------------|-----------|
| **Learning Curve** | Low (SQL/PowerShell) | High (Git workflows) |
| **Offline Capability** | Built-in (read-local, write-local) | Yes (but requires Git) |
| **Conflict Merge** | SQL-aware (object level) | Text-based (line level) |
| **Audit Trail** | Database tables (queryable) | Commit logs (text) |
| **Real-Time Status** | Dashboard + SQL queries | Command line only |
| **DBAs Comfort** | High (SQL native) | Medium (requires training) |
| **Integration** | SQL Agent jobs (native) | External CI/CD needed |

---

## Performance & Scalability

### Current Configuration (7 Departments)

| Metric | Value | Notes |
|--------|-------|-------|
| **Sync Interval** | 15 minutes | Configurable per dept |
| **Sync Duration** | <30 seconds | Per cycle (all depts) |
| **Max Offline Depts** | 2 simultaneous | Threshold before CRITICAL |
| **File Transfer Size** | ~500 KB per cycle | 3 x ~150 KB files |
| **Pending Queue Size** | Unlimited | Stored locally on dept |
| **Conflict Resolution** | <5 min | 3-way merge auto, else manual |
| **Health Check** | 30 sec query | Daily + on-demand |

### Scaling to 50+ Departments

1. **Batch Processing:** Sync by region/group in staggered intervals
2. **Compression:** Gzip files if network bandwidth becomes issue
3. **Incremental Sync:** Only transfer changed procedures (object-level)
4. **Caching Layer:** Redis for frequently-accessed schemas
5. **Replication:** Add secondary master for HA

---

## Troubleshooting Guide

### Problem: Department Shows "OFFLINE" but Is Actually Connected

**Check:**
```powershell
# Test connectivity from department
Test-Connection GRUPO_CENTRAL -Count 2

# Check last_sync_timestamp
Get-Content "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA\CONFIGS\last_sync_timestamp.txt"

# If >30 minutes old, manually trigger sync
& ".\sync_master_to_departmental.ps1" -DeptNames "INGENIERIA"
```

### Problem: Pending Changes Not Applied on Reconnect

**Check:**
1. File exists in CHANGES_PENDING/?
2. SQL syntax valid? → Run sync_departmental_to_master.ps1 manually
3. Conflict detected? → Check CONFLICT_RESOLUTION/ folder for reports
4. Look at logs:
   ```powershell
   Get-Content "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\sync_logs\*.log" -Tail 50
   ```

### Problem: High CPU During Sync Cycle

**Cause:** Large file hashing  
**Solution:**
```powershell
# Reduce sync interval to allow more breathing room
# OR parallelize sync across regions
# OR schedule syncs during off-peak hours
```

### Problem: Conflicts Not Being Detected

**Check:**
```powershell
# Run conflict_resolution.ps1 manually
& ".\conflict_resolution.ps1" -ConflictReportFile ".\CONFLICT_RESOLUTION\CONFLICT_*.md"

# Review merge analysis report
Get-Content ".\CONFLICT_RESOLUTION\MERGE_ANALYSIS_*.md" -Raw
```

---

## Security Considerations

### 1. File Access Control

```powershell
# Restrict to DBA group only
icacls "F:\PaverOS\GrupoPaver\GRUPO_CENTRAL" /grant "DOMAIN\DBA_Team:(CI)(F)" /inheritance:r

# Restrict to department users
icacls "F:\PaverOS\GrupoPaver\Departamentos\INGENIERIA" /grant "DOMAIN\INGENIERIA_DEV:(CI)(M)" /inheritance:r
```

### 2. SQL Execution Context

- Sync scripts run as **SQL Service Account** (high privilege)
- Pending changes validated before execution
- All SQL execution logged to dome_admin schema
- Failed executions trigger manual review requirement

### 3. Checksum Validation

- SHA256 hashes prevent file tampering
- Manifest.json signed with DBA GPG key (optional enhancement)
- All sync events cryptographically logged

---

## Future Enhancements (Post-v1.0)

1. **Bidirectional Master Replication** - Multiple master nodes for HA
2. **Incremental Sync** - Only changed procedures (smaller transfers)
3. **Web UI for Conflict Resolution** - Visual diff tool
4. **Mobile Dashboard** - Alerts on mobile device
5. **GitOps Integration** - Two-way sync with Git repos
6. **Compliance Reporting** - SOC2 audit-ready reports
7. **Change Approval Workflow** - Require DBA sign-off before apply
8. **Differential Backups** - Only backup changed objects

---

## References

- **Configuration:** See OFFLINE_MODE_PROCEDURES.md
- **Conflict Resolution:** See CONFLICT_RESOLUTION_GUIDE.md
- **Scripts:** F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\SYNC_DAEMON\
- **Monitoring:** F:\PaverOS\GrupoPaver\GRUPO_CENTRAL\MONITORING\
- **Health Checks:** dome_admin schema (SQL Server)

---

**Document Version:** 1.0.0  
**Last Updated:** 2026-07-02 16:00 UTC  
**Next Review:** 2026-08-02
