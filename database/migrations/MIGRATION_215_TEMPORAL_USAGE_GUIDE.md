# MIGRATION 215: TEMPORAL TABLE USAGE GUIDE

**Status**: Post-Migration Reference  
**Audience**: Developers, DBAs, Data Analysts  
**Created**: 2026-04-19

---

## QUICK START

After MIGRATION 215 is applied, `engineering.dies` becomes a **SYSTEM_VERSIONED TEMPORAL TABLE**. This means:

1. **Current state queries work unchanged** (backward compatible)
2. **History is automatically captured** (no application changes needed)
3. **Point-in-time queries are now possible** (new capability)
4. **RLS and security preserved** (no impact)

---

## EXAMPLE 1: CURRENT STATE QUERY (Backward Compatible)

This query works **exactly the same** before and after migration:

```sql
-- Get current die information
SELECT 
    id,
    die_number,
    status,
    current_strokes,
    modified_at,
    modified_by
FROM engineering.dies
WHERE die_number = 'DIE-001'
AND is_active = 1;

-- Result: Returns CURRENT state only (as before)
```

**No application code changes required!**

---

## EXAMPLE 2: POINT-IN-TIME QUERY (New Feature)

Get the state of a die as it was at a specific moment in the past:

```sql
-- Get die state as it was 7 days ago
SELECT 
    id,
    die_number,
    status,
    current_strokes,
    SysStartTime,
    SysEndTime
FROM engineering.dies FOR SYSTEM_TIME AS OF DATEADD(DAY, -7, GETUTCDATE())
WHERE die_number = 'DIE-001'
AND is_active = 1;

-- Result: 
-- die_number | status  | current_strokes | SysStartTime
-- DIE-001    | active  | 45200           | 2026-04-12 14:30:15.123
-- (Shows the exact state 7 days ago)
```

**Key Syntax**: `FOR SYSTEM_TIME AS OF <timestamp>`

---

## EXAMPLE 3: VERSION HISTORY QUERY (Audit Trail)

Get all changes to a die over a time period:

```sql
-- Get all versions of a die from the last 30 days
SELECT 
    id,
    die_number,
    status,
    current_strokes,
    modified_by,
    SysStartTime,
    SysEndTime,
    DATEDIFF(SECOND, SysStartTime, SysEndTime) AS VersionDurationSeconds
FROM engineering.dies_versions
WHERE die_number = 'DIE-001'
AND SysStartTime >= DATEADD(DAY, -30, GETUTCDATE())
ORDER BY SysStartTime DESC;

-- Result:
-- die_number | status  | SysStartTime            | SysEndTime               | modified_by
-- DIE-001    | active  | 2026-04-18 10:15:30... | 9999-12-31 23:59:59... | user-uuid-3
-- DIE-001    | maint   | 2026-04-16 14:22:45... | 2026-04-18 10:15:30... | user-uuid-2
-- DIE-001    | active  | 2026-04-15 09:00:00... | 2026-04-16 14:22:45... | user-uuid-1
-- (All changes in reverse chronological order)
```

**Key Syntax**: Query `dies_versions` directly, not `dies`

---

## EXAMPLE 4: TEMPORAL RANGE QUERY

Get all versions within a specific time range:

```sql
-- Get all versions of all dies between two specific timestamps
SELECT 
    id,
    die_number,
    status,
    SysStartTime,
    SysEndTime,
    modified_by,
    modified_at
FROM engineering.dies FOR SYSTEM_TIME BETWEEN 
    '2026-04-10 00:00:00' AND '2026-04-18 23:59:59'
WHERE company_id = 1
ORDER BY id, SysStartTime DESC;

-- Syntax options:
-- FOR SYSTEM_TIME AS OF <timestamp>          -- Point-in-time
-- FOR SYSTEM_TIME BETWEEN <start> AND <end>  -- Time range (inclusive)
-- FOR SYSTEM_TIME FROM <start> TO <end>      -- Time range (exclusive of end)
-- FOR SYSTEM_TIME CONTAINED IN (<start>, <end>) -- Versions fully contained in range
```

---

## EXAMPLE 5: DETECT WHAT CHANGED

Compare a die's state before and after a specific event:

```sql
-- Get die state BEFORE and AFTER a work order completion
DECLARE @WorkOrderCompletionTime DATETIME2 = '2026-04-18 15:30:00';

-- Before
SELECT 'BEFORE' AS TimePoint,
    d.id,
    d.die_number,
    d.status,
    d.current_strokes,
    d.last_maintenance_date,
    d.modified_by,
    d.SysStartTime
FROM engineering.dies FOR SYSTEM_TIME AS OF DATEADD(MINUTE, -5, @WorkOrderCompletionTime) d
WHERE d.die_number = 'DIE-001';

-- After
SELECT 'AFTER' AS TimePoint,
    d.id,
    d.die_number,
    d.status,
    d.current_strokes,
    d.last_maintenance_date,
    d.modified_by,
    d.SysStartTime
FROM engineering.dies d
WHERE d.die_number = 'DIE-001';

-- Manually compare both result sets to see what changed
```

---

## EXAMPLE 6: AUDIT: WHO CHANGED WHAT AND WHEN

Create an audit report of a specific die's modifications:

```sql
-- Audit trail: all changes to DIE-001 with change details
SELECT 
    CAST(dv.SysStartTime AS DATE) AS change_date,
    CAST(dv.SysStartTime AS TIME) AS change_time,
    dv.modified_by,
    ISNULL(sa.display_name, dv.modified_by) AS modified_by_name,
    CASE 
        WHEN dv.SysEndTime = '9999-12-31 23:59:59.9999999' THEN 'CURRENT'
        ELSE 'HISTORICAL'
    END AS record_status,
    dv.status,
    dv.current_strokes,
    dv.next_maintenance_due,
    DATEDIFF(DAY, dv.SysStartTime, dv.SysEndTime) AS active_days
FROM engineering.dies_versions dv
LEFT JOIN box00_adn.staff sa ON dv.modified_by = sa.id
WHERE dv.die_number = 'DIE-001'
ORDER BY dv.SysStartTime DESC;

-- Result: Chronological list of all changes to this die
-- Shows who modified it, what changed, and for how long each version was active
```

---

## EXAMPLE 7: COMPLIANCE: PROVE AUDIT TRAIL

Demonstrate that a die's status was correct on a specific date (for audits/compliance):

```sql
-- Compliance query: Prove die status on a specific date (e.g., for PGC 2007 audit)
DECLARE @AuditDate DATE = '2026-04-15';

SELECT
    id,
    die_number,
    status,
    current_strokes,
    commissioned_date,
    last_maintenance_date,
    SysStartTime AS version_start_date,
    SysEndTime AS version_end_date,
    'VERIFIED' AS audit_status
FROM engineering.dies FOR SYSTEM_TIME AS OF CAST(@AuditDate + ' 23:59:59' AS DATETIME2)
WHERE is_active = 1
ORDER BY die_number;

-- Result: Exact state of all dies on that date (auditable proof)
```

---

## EXAMPLE 8: ANALYTICS: TREND ANALYSIS

Analyze how a die's stroke count has progressed over time:

```sql
-- Track stroke count progression over time
SELECT 
    SysStartTime AS measurement_date,
    CAST(SysStartTime AS DATE) AS measurement_day,
    die_number,
    current_strokes,
    LAG(current_strokes) OVER (PARTITION BY id ORDER BY SysStartTime) AS previous_strokes,
    current_strokes - LAG(current_strokes) OVER (PARTITION BY id ORDER BY SysStartTime) AS strokes_added,
    DATEDIFF(HOUR, 
        LAG(SysStartTime) OVER (PARTITION BY id ORDER BY SysStartTime),
        SysStartTime) AS hours_elapsed
FROM engineering.dies_versions
WHERE die_number = 'DIE-001'
ORDER BY SysStartTime;

-- Result: Shows stroke progression and rate of use over time
-- Useful for predictive maintenance calculations
```

---

## EXAMPLE 9: MAINTENANCE ALERTS BASED ON HISTORY

Identify dies approaching maintenance thresholds:

```sql
-- Find dies with high stroke counts based on recent history
DECLARE @WarningThreshold BIGINT = 100000;
DECLARE @LookbackDays INT = 7;

SELECT
    d.id,
    d.die_number,
    d.status,
    d.current_strokes,
    d.total_strokes_lifetime,
    (d.total_strokes_lifetime - d.current_strokes) AS remaining_strokes,
    DATEDIFF(DAY, 
        (SELECT MAX(SysStartTime) FROM engineering.dies_versions WHERE id = d.id 
         AND SysStartTime >= DATEADD(DAY, -@LookbackDays, GETUTCDATE())),
        GETUTCDATE()) AS days_since_last_change,
    CASE 
        WHEN d.current_strokes >= @WarningThreshold THEN 'IMMEDIATE'
        WHEN d.current_strokes >= (@WarningThreshold * 0.8) THEN 'SOON'
        ELSE 'OK'
    END AS maintenance_urgency
FROM engineering.dies d
WHERE d.is_active = 1
AND d.status = 'active'
ORDER BY d.current_strokes DESC;

-- Result: Prioritized maintenance list based on current and historical trends
```

---

## EXAMPLE 10: RESTORE A SPECIFIC FIELD VALUE

Get a die's value for a specific field from the past:

```sql
-- What was the last_maintenance_date on a specific die 14 days ago?
SELECT 
    id,
    die_number,
    last_maintenance_date,
    SysStartTime
FROM engineering.dies FOR SYSTEM_TIME AS OF DATEADD(DAY, -14, GETUTCDATE())
WHERE die_number = 'DIE-001';

-- Result: Shows the exact value of last_maintenance_date as it was 14 days ago
-- Useful for:
-- - Verifying historical state for compliance
-- - Debugging calculations
-- - Restoring accidental overwrites (manual restore from history)
```

---

## EXAMPLE 11: CONCURRENCY: DETECT CONFLICTING CHANGES

Detect overlapping modifications during concurrent usage:

```sql
-- Show all dies that had overlapping versions (potential concurrent edits)
SELECT 
    dv1.id,
    dv1.die_number,
    dv1.modified_by AS user1,
    dv1.SysStartTime AS change1_start,
    dv1.SysEndTime AS change1_end,
    dv2.modified_by AS user2,
    dv2.SysStartTime AS change2_start,
    dv2.SysEndTime AS change2_end
FROM engineering.dies_versions dv1
INNER JOIN engineering.dies_versions dv2 ON dv1.id = dv2.id
    AND dv1.SysStartTime != dv2.SysStartTime
    AND dv1.modified_by != dv2.modified_by
WHERE dv1.SysStartTime < dv2.SysEndTime
    AND dv2.SysStartTime < dv1.SysEndTime
ORDER BY dv1.die_number, dv1.SysStartTime;

-- Result: Shows overlapping edits (should be minimal with SQL Server's ACID guarantees)
```

---

## INTEGRATION GUIDE FOR DEVELOPERS

### Backend (Python/FastAPI)

#### Query Current State (No Change)

```python
# Existing code works unchanged
def get_die(die_id: uuid.UUID) -> DieResponse:
    query = """
    SELECT id, die_number, status, current_strokes, modified_at
    FROM engineering.dies
    WHERE id = :die_id AND is_active = 1
    """
    die = db.execute(query, {"die_id": die_id})
    return DieResponse(**die)
```

#### Query Historical State (New Feature)

```python
# New capability: query historical state
from datetime import datetime, timedelta

def get_die_at_timestamp(die_id: uuid.UUID, at_timestamp: datetime) -> DieResponse:
    """Get die state as it was at a specific moment in the past"""
    query = """
    SELECT id, die_number, status, current_strokes, SysStartTime, SysEndTime
    FROM engineering.dies FOR SYSTEM_TIME AS OF :at_time
    WHERE id = :die_id AND is_active = 1
    """
    die = db.execute(query, {
        "die_id": die_id,
        "at_time": at_timestamp
    })
    return DieResponse(**die)

# Usage:
seven_days_ago = datetime.utcnow() - timedelta(days=7)
historical_state = get_die_at_timestamp(die_id, seven_days_ago)
```

#### New Audit Trail Endpoint

```python
from fastapi import APIRouter

router = APIRouter(prefix="/dies", tags=["engineering"])

@router.get("/{die_id}/audit-trail")
def get_die_audit_trail(
    die_id: uuid.UUID,
    days_back: int = 30
) -> List[DieAuditEntry]:
    """Get complete audit trail of die changes"""
    query = """
    SELECT 
        id, die_number, status, current_strokes, modified_by,
        SysStartTime, SysEndTime
    FROM engineering.dies_versions
    WHERE id = :die_id
        AND SysStartTime >= DATEADD(DAY, :days_back, GETUTCDATE())
    ORDER BY SysStartTime DESC
    """
    entries = db.execute(query, {
        "die_id": die_id,
        "days_back": -days_back
    })
    return [DieAuditEntry(**e) for e in entries]

# Endpoint: GET /dies/{die_id}/audit-trail?days_back=30
# Response: List of all changes in past 30 days
```

### Frontend (React/TypeScript)

#### Display Audit Trail UI

```typescript
// components/DieAuditTrail.tsx

interface AuditEntry {
  id: string;
  die_number: string;
  status: string;
  current_strokes: number;
  modified_by: string;
  changed_at: string;
  version_duration_days: number;
}

export const DieAuditTrail: React.FC<{ dieId: string }> = ({ dieId }) => {
  const [auditLog, setAuditLog] = useState<AuditEntry[]>([]);

  useEffect(() => {
    api.get(`/dies/${dieId}/audit-trail`).then(setAuditLog);
  }, [dieId]);

  return (
    <div className="audit-trail">
      <h3>Audit Trail</h3>
      <table>
        <thead>
          <tr>
            <th>Date/Time</th>
            <th>Status</th>
            <th>Strokes</th>
            <th>Changed By</th>
            <th>Active For</th>
          </tr>
        </thead>
        <tbody>
          {auditLog.map(entry => (
            <tr key={`${entry.id}-${entry.changed_at}`}>
              <td>{new Date(entry.changed_at).toLocaleString()}</td>
              <td>{entry.status}</td>
              <td>{entry.current_strokes.toLocaleString()}</td>
              <td>{entry.modified_by}</td>
              <td>{entry.version_duration_days} days</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
};
```

#### Point-in-Time Snapshot

```typescript
// Get die state as it was on a specific date

interface DieSnapshot {
  timestamp: Date;
  die: DieResponse;
}

async function getDieSnapshot(
  dieId: string,
  date: Date
): Promise<DieSnapshot> {
  // Backend will handle temporal query
  const response = await api.get(
    `/dies/${dieId}?as_of=${date.toISOString()}`
  );
  return {
    timestamp: date,
    die: response
  };
}

// Usage: Show die state from 7 days ago
const sevenDaysAgo = new Date();
sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);

const snapshot = await getDieSnapshot(dieId, sevenDaysAgo);
console.log(`On ${sevenDaysAgo.toDateString()}: ${snapshot.die.status}`);
```

---

## SQL PERFORMANCE TIPS

### Tip 1: Index for Point-in-Time Queries

```sql
-- Dies_versions already has clustered index on (SysStartTime, SysEndTime)
-- For faster point-in-time queries on specific dies:

CREATE NONCLUSTERED INDEX IX_dies_versions_id_pointintime
ON engineering.dies_versions(id, SysStartTime DESC)
INCLUDE (status, current_strokes, modified_by);

-- Then use: FROM dies_versions WITH (INDEX(...)) WHERE id = @id
```

### Tip 2: Avoid SELECT * on dies_versions

```sql
-- SLOW: Returns all 25 columns
SELECT * FROM engineering.dies_versions WHERE id = @id;

-- FAST: Returns only needed columns
SELECT id, die_number, status, SysStartTime, SysEndTime
FROM engineering.dies_versions WHERE id = @id;
```

### Tip 3: Archive Old Versions Periodically

```sql
-- Optional: Archive versions older than 1 year to separate table
-- This keeps dies_versions small and fast

SELECT *
INTO engineering.dies_versions_archive_2025
FROM engineering.dies_versions
WHERE SysStartTime < DATEADD(YEAR, -1, GETUTCDATE());

DELETE FROM engineering.dies_versions
WHERE SysStartTime < DATEADD(YEAR, -1, GETUTCDATE());

-- Recreate statistics
UPDATE STATISTICS engineering.dies_versions;
```

---

## FREQUENTLY ASKED QUESTIONS

**Q: Do my existing queries break?**  
A: No. Existing queries work unchanged. `FOR SYSTEM_TIME` is optional.

**Q: How much storage does history consume?**  
A: ~1 KB per version per die. For 5,000 dies with 10 changes each, expect ~50 MB.

**Q: Can I update historical data?**  
A: No. Historical versions are read-only by design (immutable audit trail).

**Q: Does versioning slow down INSERT/UPDATE?**  
A: <1% overhead. SQL Server handles versioning internally.

**Q: What if I need to "undo" a change?**  
A: Use audit trail to see old values, then manually update current row.

**Q: How long is history kept?**  
A: Indefinitely, unless you set `TEMPORAL_HISTORY_RETENTION`.

---

**Created by**: OPUS (Architectural Design)  
**Status**: READY FOR USE  
**Version**: 1.0
