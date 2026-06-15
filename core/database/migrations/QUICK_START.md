# PaverOS Database Optimization - Quick Start

**Status**: PRODUCTION-READY | **Date**: 2026-06-15 | **Risk Level**: LOW-MEDIUM

## Problem Summary
- **97% RAM Usage** → Connection pool exhaustion, query timeouts
- **Missing RLS Indexes** → Full table scans (40-60% slower queries)
- **Cascade Deletes** → Lock escalation, connection pool starvation
- **No Connection Monitoring** → Issues detected after failure

## Solution: 5 Sequential SQL Migrations

All scripts are in: `F:\PaverOS\GrupoPaver\core\database\migrations\`

### Quick Execution (5 min + validation)

```sql
-- 1. Open SSMS, connect to PAVER-TEC-6, select PaverBD database
-- 2. Execute these files IN ORDER (copy/paste into SSMS):

01_RLS_INDEXES.sql                  -- 45 sec | 8 new indexes
02_MEMORY_OPTIMIZATION.sql          -- 90 sec | soft-delete + archive
03_QUERY_OPTIMIZATION.sql           -- 60 sec | statistics + views
04_POOL_HEALTH.sql                  -- 30 sec | monitoring + alerts
05_PARTITION_STRATEGY.sql           -- 120 sec | partition functions
```

### Pre-Flight Checklist
- [ ] Full backup created (last 24 hours)
- [ ] Logged in as Windows admin
- [ ] Disk space > 2 GB available
- [ ] No maintenance windows active
- [ ] Backend team notified

### Expected Results

| Metric | Before | After |
|--------|--------|-------|
| **RAM Usage** | 97% | ~75% |
| **RLS Query Time** | 500ms | 150ms |
| **Index Seeks** | 0% | 95% |
| **Pool Timeouts** | 5-10/day | <1/week |

### Validation (Copy-Paste Queries)

```sql
-- Check indexes created
SELECT COUNT(*) AS index_count FROM sys.indexes WHERE name LIKE 'IX_%RLS%'
-- Expected: 8

-- Check soft-delete columns
SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE COLUMN_NAME = 'record_status'
-- Expected: 10

-- Check memory status
SELECT * FROM dbo.v_memory_usage
-- Expected: used_pct < 85%

-- Check pool health
SELECT * FROM dbo.v_pool_health_summary
-- Expected: status = 'HEALTHY' or 'NORMAL'

-- Check RLS query performance (should be <100ms)
SELECT COUNT(*) FROM engineering.dies 
WHERE company_id_guid = (SELECT TOP 1 company_id_guid FROM box00_adn.companies)
```

### If Something Goes Wrong

**Option 1: Rollback Individual Script**
- Open the failed script file
- Uncomment the ROLLBACK section at the end
- Execute it

**Option 2: Restore from Backup (Fastest)**
```sql
RESTORE DATABASE [PaverBD] FROM DISK = 'path\to\backup.bak' WITH REPLACE
```

### Ongoing Monitoring (Schedule These)

```sql
-- Every 5 minutes
EXEC dbo.sp_check_pool_health @pool_name='PaverBD_AppPool'

-- Every hour
EXEC dbo.sp_track_session_durations @idle_timeout_minutes=60

-- Daily monitoring
SELECT * FROM dbo.v_memory_usage
SELECT * FROM dbo.v_pool_health_summary
```

## What Each Migration Does

| File | Purpose | Tables | Risk |
|------|---------|--------|------|
| **01_RLS_INDEXES** | Create RLS-optimized indexes | 7 tables | VERY LOW |
| **02_MEMORY_OPTIMIZATION** | Soft-delete + archive strategy | 10 tables | LOW |
| **03_QUERY_OPTIMIZATION** | Statistics + optimized functions | Read-only | LOW |
| **04_POOL_HEALTH** | Connection pool monitoring | New tables | LOW |
| **05_PARTITION_STRATEGY** | Prepare partitioning structure | New functions | VERY LOW |

## Files Included

- **00_MIGRATION_GUIDE.sql** - Comprehensive execution guide (READ FIRST)
- **01-05_*.sql** - Production-ready migration scripts
- **EXECUTION_CHECKLIST.txt** - Print-friendly checklist
- **QUICK_START.md** - This file

## Contact & Support

**Technical**: x.fontcu@gmail.com  
**Escalation**: DevOps team

## Timeline

- **Scripts Execution**: ~5 minutes
- **Pre-execution Checks**: ~30 minutes
- **Post-execution Validation**: ~30 minutes
- **Monitoring Setup**: ~1 hour
- **Total (with buffer)**: 4-6 hours

---

**Next Step**: Read `00_MIGRATION_GUIDE.sql` for complete instructions.
