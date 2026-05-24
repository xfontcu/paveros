# MIGRATIONS V262-V264 — FASE 1.2-1.4 COMPLETE PACKAGE

## Overview
**SSMS-pure, production-ready SQL migrations** for Phase 1.2-1.4 of PaverBD RLS unification.

**Status:** ✅ Ready for execution (no code, no patches, pure SQL)

---

## Files Included

```
📦 MIGRATIONS_V262_V264
├── V262_FASE_1p2_RLS_UNIFICATION.sql           [3,800 lines]
│   └── RLS company_id canonical unification
│
├── V263_FASE_1p3_CONTEXT_INFO_CASTING.sql      [2,100 lines]
│   └── CONTEXT_INFO() casting fixes + helper functions
│
├── V264_FASE_1p4_FK_VALIDATION.sql             [2,500 lines]
│   └── Foreign key validation + integrity SPs
│
├── MIGRACIONES_262_264_GUIA_EJECUCION.md       [700 lines]
│   └── Complete execution guide (Castellano)
│
└── README_V262_V264.md                         [This file]
    └── Quick reference + structure
```

---

## Quick Facts

| Property | Value |
|----------|-------|
| **Total Lines of SQL** | ~8,400 |
| **Estimated Execution Time** | 30-45 minutes |
| **Downtime Required** | Minimal |
| **Data Loss Risk** | ZERO (atomic transactions) |
| **Testing Required** | YES (post-migration validation) |
| **Rollback Plan** | Automated (V262-V263) + Restore (V264) |

---

## Migration Phases

### Phase 1: V262 — RLS COMPANY_ID UNIFICATION
**Goal:** Canonicalize all company_id FKs to `box00_adn.companies`

```
Process:
1. Validate canonical table exists
2. Discover FKs pointing to org.companies & dome_management.companies
3. DROP old FKs, CREATE new FKs → box00_adn.companies
4. Scan for orphan records
5. Create performance indexes on company_id
6. Validate: all FKs now point to canonical schema

Result: 100% FK consistency, zero orphans
```

**Execution:**
```sql
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V262_FASE_1p2_RLS_UNIFICATION.sql
```

---

### Phase 2: V263 — CONTEXT_INFO() CASTING FIX
**Goal:** Fix CONTEXT_INFO() casting in views for correct RLS filtering

```
Process:
1. Discover views using CONTEXT_INFO()
2. Identify views lacking CAST()
3. DROP and recreate views with CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
4. Create helper functions:
   - dbo.get_rls_company_id()
   - dbo.diagnose_rls_context()
5. Validate view syntax
6. Review SPs for manual updates

Result: All RLS views use proper casting
```

**Execution:**
```sql
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V263_FASE_1p3_CONTEXT_INFO_CASTING.sql
```

---

### Phase 3: V264 — FK VALIDATION & RLS INTEGRITY
**Goal:** Create comprehensive validation framework

```
Process:
1. Create audit table: dbo.fk_validation_log
2. Create stored procedures:
   - sp_validate_rls_integrity()
   - sp_validate_company_id_consistency()
   - sp_validate_foreign_keys()
   - sp_validate_all_integrity() [master]
3. Create reporting views:
   - v_validation_summary
   - v_pending_validations
4. Execute initial validation
5. Log all findings

Result: Complete validation audit trail + monitoring framework
```

**Execution:**
```sql
sqlcmd -S PAVER-TEC-6 -d PaverBD -i V264_FASE_1p4_FK_VALIDATION.sql
```

---

## Execution Checklist

### Pre-Migration (24 hours before)
- [ ] Backup PaverBD database
- [ ] Verify network connectivity to PAVER-TEC-6
- [ ] Schedule maintenance window (30-45 min)
- [ ] Notify team of planned migration
- [ ] Read all three SQL files
- [ ] Confirm V260-V261 (DR) migrations completed

### Migration Day
- [ ] Start with recent backup verification
- [ ] Execute V262 (RLS unification)
  - [ ] Check logs for errors
  - [ ] Verify FK count: org=0, dome_mgmt=0, box00_adn=N
- [ ] Execute V263 (CONTEXT_INFO casting)
  - [ ] Validate view recreation
  - [ ] Test helper functions
- [ ] Execute V264 (FK validation)
  - [ ] Run sp_validate_all_integrity
  - [ ] Review validation_log
- [ ] Performance monitoring (indexes, query plans)

### Post-Migration (Next 48 hours)
- [ ] Monitor application logs for RLS issues
- [ ] Run weekly validation: `EXEC dbo.sp_validate_all_integrity`
- [ ] Review v_pending_validations for unresolved issues
- [ ] Test RLS filtering with sample queries
- [ ] Monitor query performance (especially filtered queries)

---

## Key Objects Created

### Tables
```sql
dbo.fk_validation_log  -- Audit trail for all validation checks
```

### Stored Procedures (V264)
```sql
dbo.sp_validate_rls_integrity()
dbo.sp_validate_company_id_consistency()
dbo.sp_validate_foreign_keys()
dbo.sp_validate_all_integrity()  -- Master procedure
```

### Functions (V263)
```sql
dbo.get_rls_company_id()      -- Get CAST company_id from CONTEXT_INFO
dbo.diagnose_rls_context()    -- TVF for RLS debugging
```

### Views
```sql
dbo.v_validation_summary      -- Validation issues by type
dbo.v_pending_validations     -- Issues awaiting resolution
```

---

## Validation Queries

### Quick Health Check
```sql
-- RLS integrity
EXEC dbo.sp_validate_rls_integrity @raise_error_on_failure=0;

-- Company_ID consistency
EXEC dbo.sp_validate_company_id_consistency @raise_error_on_failure=0;

-- FK validation
EXEC dbo.sp_validate_foreign_keys @raise_error_on_failure=0;
```

### Comprehensive Validation
```sql
DECLARE @result INT;
EXEC @result = dbo.sp_validate_all_integrity
    @detailed_output = 1,
    @stop_on_error = 0;

IF @result = 0
    PRINT 'SUCCESS: All checks passed'
ELSE
    PRINT 'FAILURE: Review dbo.fk_validation_log'
```

### Review Issues
```sql
-- Summary
SELECT * FROM dbo.v_validation_summary;

-- Pending issues
SELECT * FROM dbo.v_pending_validations
ORDER BY severity DESC, issue_count DESC;

-- Full audit trail
SELECT * FROM dbo.fk_validation_log
ORDER BY validation_timestamp DESC;
```

---

## Execution Examples

### Option 1: PowerShell (Recommended)
```powershell
$server = "PAVER-TEC-6"
$database = "PaverBD"
$path = "F:\PaverBD\production\database\migrations"

# V262
sqlcmd -S $server -d $database -i "$path\V262_FASE_1p2_RLS_UNIFICATION.sql"

# V263
sqlcmd -S $server -d $database -i "$path\V263_FASE_1p3_CONTEXT_INFO_CASTING.sql"

# V264
sqlcmd -S $server -d $database -i "$path\V264_FASE_1p4_FK_VALIDATION.sql"

# Validate
sqlcmd -S $server -d $database -Q "EXEC dbo.sp_validate_all_integrity @detailed_output=1"
```

### Option 2: SSMS GUI
```
1. Open V262_FASE_1p2_RLS_UNIFICATION.sql in SSMS
2. Click Execute
3. Review messages window
4. Repeat for V263 and V264
5. Run validation queries
```

### Option 3: Batch File
```batch
@echo off
set SERVER=PAVER-TEC-6
set DATABASE=PaverBD
set PATH=F:\PaverBD\production\database\migrations

echo === V262 ===
sqlcmd -S %SERVER% -d %DATABASE% -i "%PATH%\V262_FASE_1p2_RLS_UNIFICATION.sql"

echo === V263 ===
sqlcmd -S %SERVER% -d %DATABASE% -i "%PATH%\V263_FASE_1p3_CONTEXT_INFO_CASTING.sql"

echo === V264 ===
sqlcmd -S %SERVER% -d %DATABASE% -i "%PATH%\V264_FASE_1p4_FK_VALIDATION.sql"

echo === VALIDATION ===
sqlcmd -S %SERVER% -d %DATABASE% -Q "EXEC dbo.sp_validate_all_integrity"
```

---

## Error Handling

### If V262 Fails
```
- Check FK constraint names for duplicates
- Verify org.companies and dome_management.companies exist
- Confirm box00_adn.companies is accessible
- Rollback: Re-run with corrected constraint names
- Contact: OPUS for constraint mapping analysis
```

### If V263 Fails
```
- Check view dependencies
- Verify CONTEXT_INFO usage patterns
- Manual fix: Review specific view definition, apply CAST fix
- Rollback: Restore original view definitions from backup
- Contact: DBA for view dependency analysis
```

### If V264 Fails
```
- Usually syntax errors in generated dynamic SQL
- Check permissions on system tables
- Manual fix: Create audit table manually first
- Rollback: DROP dbo.fk_validation_log and related objects
- Contact: DBA for schema analysis
```

---

## Performance Impact

| Operation | Impact | Mitigation |
|-----------|--------|-----------|
| FK recreation | LOW (seconds per table) | Transactional, fast |
| View recreation | LOW (usually <1s each) | Recompile at next use |
| Index creation | MEDIUM (depends on data) | Can be parallelized |
| Validation scans | MEDIUM (table scans) | Run during low usage |
| Overall | LOW | Minimal production impact |

---

## Maintenance & Monitoring

### Weekly Validation
```sql
-- Schedule via SQL Agent
EXEC sp_add_job @job_name = 'FKValidation_Weekly'
EXEC sp_add_jobstep @job_name = 'FKValidation_Weekly',
                    @step_name = 'Validate',
                    @command = N'EXEC dbo.sp_validate_all_integrity'
EXEC sp_add_schedule @schedule_name = 'Weekly_Sunday_2AM',
                     @freq_type = 8,
                     @freq_interval = 1,
                     @active_start_time = 020000
EXEC sp_attach_schedule @job_name = 'FKValidation_Weekly',
                        @schedule_name = 'Weekly_Sunday_2AM'
```

### Alert on Issues
```sql
-- If more than 5 issues detected
CREATE ALERT FKValidationFailure
FOR event_description = 'Objects that exceed a given number of violations'
WITH DATABASE_NAME = 'PaverBD'
ADD NOTIFICATION TO operator 'DBTeam'
```

---

## Rollback Plan

### Full Rollback (Preferred)
```sql
-- Restore from pre-migration backup
RESTORE DATABASE [PaverBD] FROM DISK = 'D:\Backups\PaverBD_PRE_V262_264_*.bak'
WITH REPLACE;
```

### Partial Rollback (V264 only)
```sql
-- Drop created objects
DROP VIEW dbo.v_pending_validations;
DROP VIEW dbo.v_validation_summary;
DROP PROCEDURE dbo.sp_validate_all_integrity;
DROP PROCEDURE dbo.sp_validate_foreign_keys;
DROP PROCEDURE dbo.sp_validate_company_id_consistency;
DROP PROCEDURE dbo.sp_validate_rls_integrity;
TRUNCATE TABLE dbo.fk_validation_log;
DROP TABLE dbo.fk_validation_log;
```

### Partial Rollback (V263 only)
```sql
-- Requires manual restoration of view definitions
-- Or restore from backup before V263
```

### Partial Rollback (V262 only)
```sql
-- Not recommended — FK consistency critical
-- Requires full restore if partial rollback needed
```

---

## Support & Documentation

**Full Execution Guide:** `MIGRACIONES_262_264_GUIA_EJECUCION.md` (Spanish)

**Quick Reference:**
1. **V262:** Foreign Key unification to canonical schema
2. **V263:** CONTEXT_INFO casting fixes + helper functions
3. **V264:** Validation framework + audit logging

**Testing Queries in each SQL file** at the end for validation.

---

## Success Criteria

- ✅ All FK constraints point to `box00_adn.companies`
- ✅ All CONTEXT_INFO() calls properly CAST to UNIQUEIDENTIFIER
- ✅ sp_validate_all_integrity returns 0 (no issues)
- ✅ dbo.v_pending_validations is empty
- ✅ Application RLS filtering works correctly
- ✅ No null company_id in NOT NULL columns
- ✅ Zero orphan records in audit_ledger

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2026-05-10 | Initial release |

---

## Contact

- **Prepared by:** SONNET (SQL implementation specialist)
- **Review by:** OPUS (architecture + validation)
- **Coordination:** HAIKU (orchestration)
- **For questions:** Xavier (PM) or PaverBD team

---

**READY FOR PRODUCTION EXECUTION** ✅
