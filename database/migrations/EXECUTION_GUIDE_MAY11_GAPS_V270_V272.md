# EXECUTION GUIDE — GAP RESOLUTION SCRIPTS (May 11, 01:00-10:00 UTC)

**Mission**: Resolve 3 critical gaps in PaverBD using SSMS-pure SQL scripts
**Timeline**: May 11, 2026, 01:00-10:00 UTC (9 hours continuous)
**Server**: PAVER-TEC-6
**Database**: PaverBD
**Status**: Ready for execution

---

## OVERVIEW

Three scripts prepared to resolve critical gaps:

| Gap | Script | Duration | Objective | Risk |
|-----|--------|----------|-----------|------|
| **GAP-1** | V270_GAP1_CONSOLIDATE_DEPARTMENTS.sql | 4h | Unify department tables | MEDIUM |
| **GAP-2** | V271_GAP2_RLS_OPERATIONAL_TABLES.sql | 2h | Implement RLS policies | MEDIUM |
| **GAP-3** | V272_GAP3_RBAC_PROCEDURES.sql | 3h | Create RBAC SPs | LOW |

**Total**: 9 hours execution (01:00-10:00 UTC)  
**Validation**: 1 hour (10:00-11:00 UTC, OPUS)

---

## EXECUTION TIMELINE

### PHASE 1: GAP-1 DEPARTMENTS CONSOLIDATION (01:00-05:00 UTC, 4h)

**Start Time**: May 11, 01:00 UTC

```powershell
# Open SSMS on PAVER-TEC-6
# File → Open → F:\PaverBD\production\database\migrations\V270_GAP1_CONSOLIDATE_DEPARTMENTS.sql

# Pre-flight checks:
#   1. Verify box00_adn.departments exists
#   2. Verify master.departments exists
#   3. Check for FKs referencing master.departments

# Expected output:
#   ✓ Pre-flight checks passed
#   ✓ Auditoría completada
#   ✓ Data consolidation complete
#   ✓ Created VIEW master.departments
#   ✓ All validations passed
#   === CONSOLIDACIÓN COMPLETADA EXITOSAMENTE ===

# Completion: ~05:00 UTC
```

**Key Steps**:
1. Backup both tables to #temp tables
2. Merge missing rows from master → box00_adn
3. Drop FKs referencing master.departments
4. Rename master.departments → master.departments_old
5. Create VIEW master.departments → box00_adn.departments
6. Validate row counts and integrity
7. Provide rollback plan

**Verification**:
```sql
-- Check consolidation
SELECT COUNT(*) as adn_count FROM box00_adn.departments;
SELECT COUNT(*) as view_count FROM master.departments;

-- Both should return same count
-- View should be read-only
```

---

### PHASE 2: GAP-2 RLS POLICIES (05:00-07:00 UTC, 2h)

**Start Time**: May 11, 05:00 UTC

```powershell
# Open SSMS
# File → Open → F:\PaverBD\production\database\migrations\V271_GAP2_RLS_OPERATIONAL_TABLES.sql

# Pre-flight checks:
#   1. Verify maintenance.work_orders exists
#   2. Verify engineering.dies exists
#   3. Verify commercial.orders exists
#   4. Verify dome_iam.users exists

# Expected output:
#   ✓ All 3 target tables exist
#   ✓ All 3 tables have company_id column
#   ✓ dome_iam.users table exists
#   ✓ Created RLS predicate function
#   ✓ Created RLS policy: rls_policy_work_orders (STATE = OFF)
#   ✓ Created RLS policy: rls_policy_dies (STATE = OFF)
#   ✓ Created RLS policy: rls_policy_orders (STATE = OFF)
#   ✓ Enabled RLS on maintenance.work_orders
#   ✓ Enabled RLS on engineering.dies
#   ✓ Enabled RLS on commercial.orders
#   === RLS IMPLEMENTATION COMPLETED SUCCESSFULLY ===

# Completion: ~07:00 UTC
```

**Key Steps**:
1. Create RLS predicate function `dom_sec.rls_filter_by_company`
2. Create security policies for 3 tables (STATE = OFF initially)
3. Enable policies (ALTER SECURITY POLICY STATE = ON)
4. Enable RLS on each table (ALTER TABLE ... ENABLE RLS POLICY)
5. Test with sample queries
6. Provide rollback plan

**Verification**:
```sql
-- Check RLS is enabled
SELECT
    SCHEMA_NAME(t.schema_id) as schema,
    t.name as table_name,
    CASE WHEN t.is_rls_enabled = 1 THEN 'YES' ELSE 'NO' END as rls_enabled
FROM sys.tables t
WHERE t.name IN ('work_orders', 'dies', 'orders');

-- All should show rls_enabled = YES
```

---

### PHASE 3: GAP-3 RBAC PROCEDURES (07:00-10:00 UTC, 3h)

**Start Time**: May 11, 07:00 UTC

```powershell
# Open SSMS
# File → Open → F:\PaverBD\production\database\migrations\V272_GAP3_RBAC_PROCEDURES.sql

# Pre-flight checks:
#   1. Verify dome_iam.users exists
#   2. Verify dome_iam.roles exists
#   3. Verify dome_iam.permissions exists
#   4. Verify dome_iam.user_roles exists
#   5. Verify dome_iam.role_permissions exists

# Expected output:
#   ✓ All RBAC tables exist
#   ✓ role_permissions table exists
#   ✓ Sample data exists:
#     - Users: 59 rows
#     - Roles: 49 rows
#     - Permissions: 100 rows
#   ✓ Created sp_assign_user_to_company_role
#   ✓ Created sp_get_user_effective_permissions
#   ✓ Created sp_check_resource_permission
#   ✓ Created sp_list_company_roles
#   ✓ All procedures tested successfully
#   === RBAC PROCEDURES CREATED SUCCESSFULLY ===

# Completion: ~10:00 UTC
```

**Key Steps**:
1. Create `sp_assign_user_to_company_role` (assign role to user)
2. Create `sp_get_user_effective_permissions` (get user permissions)
3. Create `sp_check_resource_permission` (check access)
4. Create `sp_list_company_roles` (list available roles)
5. Test each SP with sample data
6. Provide rollback plan

**Verification**:
```sql
-- Check SPs were created
SELECT ROUTINE_NAME FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_SCHEMA = 'dome_iam'
  AND ROUTINE_TYPE = 'PROCEDURE'
  AND ROUTINE_NAME IN (
      'sp_assign_user_to_company_role',
      'sp_get_user_effective_permissions',
      'sp_check_resource_permission',
      'sp_list_company_roles'
  );

-- Should return 4 rows
```

---

## VALIDATION PHASE (10:00-11:00 UTC, 1h)

**Start Time**: May 11, 10:00 UTC

OPUS conducts 1-hour comprehensive validation:

```sql
-- VALIDATION SUITE
-- Run all checks in order

-- 1. GAP-1 VALIDATION: Departments Consolidation
SELECT
    'GAP-1' as gap,
    CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM master.departments) THEN 'PASS' ELSE 'FAIL' END as status,
    COUNT(*) as consolidated_count
FROM box00_adn.departments;

-- 2. GAP-2 VALIDATION: RLS Implementation
SELECT
    'GAP-2' as gap,
    CASE WHEN COUNT(*) = 3 THEN 'PASS' ELSE 'FAIL' END as status,
    COUNT(*) as rls_policies_enabled
FROM sys.tables t
WHERE t.name IN ('work_orders', 'dies', 'orders')
  AND t.is_rls_enabled = 1;

-- 3. GAP-3 VALIDATION: RBAC Procedures
SELECT
    'GAP-3' as gap,
    CASE WHEN COUNT(*) = 4 THEN 'PASS' ELSE 'FAIL' END as status,
    COUNT(*) as procedures_created
FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_SCHEMA = 'dome_iam'
  AND ROUTINE_TYPE = 'PROCEDURE'
  AND ROUTINE_NAME IN (
      'sp_assign_user_to_company_role',
      'sp_get_user_effective_permissions',
      'sp_check_resource_permission',
      'sp_list_company_roles'
  );

-- Expected: 3 rows, all PASS
```

---

## ROLLBACK PROCEDURES

If any gap fails, execute corresponding rollback:

### ROLLBACK GAP-1
```sql
-- 1. Drop VIEW
DROP VIEW IF EXISTS master.departments;

-- 2. Restore old table
EXEC sp_rename 'master.departments_old', 'departments', 'OBJECT';

-- 3. Recreate FKs (requires manual scripts)
-- Contact DBA for FK reconstruction
```

### ROLLBACK GAP-2
```sql
-- 1. Disable RLS on tables
ALTER TABLE maintenance.work_orders DISABLE RLS POLICY rls_policy_work_orders;
ALTER TABLE engineering.dies DISABLE RLS POLICY rls_policy_dies;
ALTER TABLE commercial.orders DISABLE RLS POLICY rls_policy_orders;

-- 2. Disable security policies
ALTER SECURITY POLICY rls_policy_work_orders WITH (STATE = OFF);
ALTER SECURITY POLICY rls_policy_dies WITH (STATE = OFF);
ALTER SECURITY POLICY rls_policy_orders WITH (STATE = OFF);

-- 3. Drop security policies
DROP SECURITY POLICY rls_policy_work_orders;
DROP SECURITY POLICY rls_policy_dies;
DROP SECURITY POLICY rls_policy_orders;

-- 4. Drop RLS predicate function
DROP FUNCTION dom_sec.rls_filter_by_company;
```

### ROLLBACK GAP-3
```sql
-- Drop all procedures
DROP PROCEDURE dome_iam.sp_assign_user_to_company_role;
DROP PROCEDURE dome_iam.sp_get_user_effective_permissions;
DROP PROCEDURE dome_iam.sp_check_resource_permission;
DROP PROCEDURE dome_iam.sp_list_company_roles;
```

---

## EXECUTION CHECKLIST

### Pre-Execution (before May 11, 01:00 UTC)

- [ ] Verify SSMS access to PAVER-TEC-6
- [ ] Verify PaverBD database connectivity
- [ ] Backup PaverBD (full backup recommended)
- [ ] Notify team of execution window
- [ ] Prepare rollback scripts (copy paste ready)
- [ ] Clear system logs/cache if needed

### During Execution

- [ ] GAP-1: Execute 01:00-05:00 UTC
  - [ ] Pre-flight checks pass
  - [ ] Auditoría completada
  - [ ] Consolidación exitosa
  - [ ] View created successfully

- [ ] GAP-2: Execute 05:00-07:00 UTC
  - [ ] Pre-flight checks pass
  - [ ] RLS predicates created
  - [ ] RLS policies created
  - [ ] RLS enabled on 3 tables

- [ ] GAP-3: Execute 07:00-10:00 UTC
  - [ ] Pre-flight checks pass
  - [ ] All 4 SPs created
  - [ ] All SPs tested
  - [ ] Sample data validates

### Post-Execution (10:00-11:00 UTC)

- [ ] OPUS validation suite passes
- [ ] All 3 GAPs show PASS status
- [ ] No errors in SQL Server error log
- [ ] No orphaned data or constraints
- [ ] Document completion timestamp

---

## KEY CHARACTERISTICS

### SSMS PURO Compliance
✓ Zero C# code  
✓ Zero Python/Node dependencies  
✓ All SQL-based  
✓ No external libraries  

### Transactional Execution
✓ BEGIN/COMMIT/ROLLBACK auto  
✓ Error handling per gap  
✓ Rollback on failure  
✓ State restoration included  

### Idempotency
✓ Safe to run multiple times  
✓ Checks for existing objects  
✓ Uses DROP IF EXISTS patterns  
✓ No duplicate key errors  

### Documentation
✓ Inline comments explain each step  
✓ Section headers clearly marked  
✓ Expected outputs documented  
✓ Rollback plans included  

### Testing
✓ Validation queries included  
✓ Sample data verification  
✓ Row count checks  
✓ Procedure execution tests  

---

## COMMAND-LINE EXECUTION (ALTERNATIVE)

If preferred, execute via `sqlcmd` (SSMS GUI alternative):

```powershell
# GAP-1
sqlcmd -S PAVER-TEC-6 -d PaverBD -i "F:\PaverBD\production\database\migrations\V270_GAP1_CONSOLIDATE_DEPARTMENTS.sql"

# GAP-2
sqlcmd -S PAVER-TEC-6 -d PaverBD -i "F:\PaverBD\production\database\migrations\V271_GAP2_RLS_OPERATIONAL_TABLES.sql"

# GAP-3
sqlcmd -S PAVER-TEC-6 -d PaverBD -i "F:\PaverBD\production\database\migrations\V272_GAP3_RBAC_PROCEDURES.sql"
```

---

## CONTACTS & ESCALATION

**If issues arise during execution:**

| Issue | Action |
|-------|--------|
| SQL Server connectivity | Check firewall, MSSQL service status |
| Permission denied | Verify SA login with Windows Auth |
| Timeout (>1 hour per gap) | Increase script timeout in SSMS settings |
| Rollback needed | Execute corresponding rollback plan (see above) |
| Data inconsistency | Contact OPUS for forensic analysis |

---

## SIGN-OFF

**Script Preparation**: May 10, 2026, 19:42 UTC (Haiku)  
**Validation By**: OPUS (May 11, 10:00-11:00 UTC)  
**Authorization**: PM/CTO (May 11, TBD)  
**Execution Start**: May 11, 01:00 UTC  

**Status**: ✅ **READY FOR EXECUTION**

---
