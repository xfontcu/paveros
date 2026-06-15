# GROUP F: JOIN CORRECTIONS — 14 ENDPOINTS
## Fix HTTP 500 errors caused by LEFT JOIN to non-existent or incorrectly-named tables

**Date**: 2026-06-15  
**Status**: Implementation  
**Pattern**: LEFT JOIN references tables that don't exist or are in wrong schemas  

---

## ENDPOINTS TO FIX (14 Total)

### GROUP F - JOIN Corrections Specification

| # | File | Endpoint | Current Issue | Master Table | Fix |
|---|------|----------|--------------|--------------|-----|
| 1 | dies.py | GET /engineering/dies | JOIN press_lines (PK mismatch) | engineering.process_types, engineering.press_lines | Verify FK columns and add explicit alias |
| 2 | work_orders.py | GET /work-orders | JOIN maintenance tables (schema drift) | maintenance.work_orders | Validate schema, fix JOIN condition |
| 3 | components.py | GET /components | LEFT JOIN machines (orphaned table) | master.machines or engineering.machines | Map to correct master table |
| 4 | cnc_programs.py | GET /cnc-programs | LEFT JOIN machines (schema mismatch) | engineering.machines | Fix schema reference |
| 5 | engineering_workflow.py | GET /workflows | LEFT JOIN work_orders (FK missing) | maintenance.work_orders | Verify FK exists |
| 6 | maintenance.py | GET /maintenance-status | LEFT JOIN operations (table missing) | maintenance.work_order_operations | Check table name |
| 7 | maintenance_reports.py | GET /maintenance-reports | LEFT JOIN work_orders (schema) | maintenance.work_orders | Fix schema |
| 8 | production_module.py | GET /production-orders | LEFT JOIN manufacturing (FK) | production.production_orders | Verify master table |
| 9 | quality_module.py | GET /quality-inspections | LEFT JOIN components (orphaned) | master.normalized_components or engineering.components | Map to master |
| 10 | supplier_contracts.py | GET /supplier-performance | LEFT JOIN suppliers (schema) | master.suppliers | Fix schema reference |
| 11 | logistics_module.py | GET /delivery-tracking | LEFT JOIN delivery_notes (orphaned) | commercial.delivery_notes | Map to commercial schema |
| 12 | spare_parts/consumption.py | GET /consumption-history | LEFT JOIN machines (schema) | master.machines or engineering.machines | Fix schema |
| 13 | spare_parts/dashboard.py | GET /spare-part-forecast | LEFT JOIN components (orphaned) | engineering.component_definitions or master.components | Fix table name |
| 14 | design_projects.py | GET /project-components | LEFT JOIN components (FK) | master.normalized_components | Verify FK |

---

## COMMON PATTERNS TO FIX

### Pattern 1: Table name incorrect (table doesn't exist)
```python
# BEFORE (HTTP 500 - table not found)
LEFT JOIN some_table st ON st.id = main.some_id

# AFTER (correct master table)
LEFT JOIN master.normalized_table nt ON nt.id = main.some_id
```

### Pattern 2: Schema missing (table is in different schema)
```python
# BEFORE (HTTP 500 - invalid object name)
LEFT JOIN machines m ON m.id = ci.machine_id

# AFTER (full schema qualification)
LEFT JOIN engineering.machines m ON m.id = ci.machine_id
```

### Pattern 3: Foreign Key mismatch (column doesn't exist or wrong type)
```python
# BEFORE (HTTP 500 - invalid column name)
LEFT JOIN engineering.process_types pt ON pt.id = d.process_type_id
  WHERE pt.process_type_id = d.process_type_id  -- WRONG COLUMN NAME

# AFTER (correct FK column)
LEFT JOIN engineering.process_types pt ON pt.id = d.process_type_id
  WHERE pt.code = d.process_type_code
```

---

## TESTING APPROACH

### Unit Test File
`tests/test_group_f.py` — validates that all 14 endpoints:
1. Do not reference non-existent tables
2. Use fully qualified schema names (schema.table)
3. Have explicit column lists (no SELECT *)
4. Include RLS filtering via rls_company_filter()

### Integration Test Checklist
- [ ] All 14 endpoints return HTTP 200
- [ ] All responses include correct RLS filtering (no cross-company leakage)
- [ ] All data matches expected schema (no extra/missing columns)
- [ ] No duplicate rows from improper JOINs

---

## SAFE QUERY PATTERN (REQUIRED FOR ALL FIXES)

All queries MUST follow this pattern:
```python
# SafeQuery pattern (prefer this)
from app.services.safe_query import SafeQuery, WhereBuilder

query = SafeQuery("engineering.dies d")
query.select(["d.id", "d.die_number", "d.status", "pt.name AS process_type_name"])
query.left_join("engineering.process_types pt", "pt.id = d.process_type_id")
query.where(where_conditions, params)
sql, params = query.build()
items = db.execute_query(sql, params)

# OR manual with explicit columns + parameterized conditions
sql = """
    SELECT d.id, d.die_number, d.status,
           pt.name AS process_type_name
    FROM engineering.dies d
    LEFT JOIN engineering.process_types pt ON pt.id = d.process_type_id
    WHERE d.is_active = 1 AND d.company_id = ?
"""
items = db.execute_query(sql, [company_id])
```

---

## NO LONGER ACCEPTED PATTERNS

❌ SELECT * (exposes varbinary columns like integrity_hash)  
❌ f-string SQL construction (SQL injection risk)  
❌ Unqualified table names (ambiguous schema)  
❌ Missing RLS filtering  
❌ Implicit LEFT JOINs without proper FK verification  

---

## DELIVERABLES

1. **Fixed Endpoints**: All 14 files with corrected JOINs
2. **Test Suite**: `pytest test_group_f.py` passes (14/14 endpoints)
3. **Commit Message**: 
   ```
   fix(http-500-f): JOIN correction for 14 endpoints

   - Replace LEFT JOIN to non-existent/orphaned tables with master tables
   - Qualify all table names with schema (engineering., master., etc.)
   - Add explicit column lists (no SELECT *)
   - Maintain RLS filtering via rls_company_filter()
   
   Endpoints fixed:
   1. dies.py - process_types, press_lines JOINs
   2. work_orders.py - maintenance tables
   3. components.py - machines table
   4. cnc_programs.py - machines table
   5. engineering_workflow.py - work_orders table
   6. maintenance.py - work_order_operations table
   7. maintenance_reports.py - work_orders table
   8. production_module.py - production_orders table
   9. quality_module.py - normalized_components table
   10. supplier_contracts.py - suppliers table
   11. logistics_module.py - delivery_notes table
   12. spare_parts/consumption.py - machines table
   13. spare_parts/dashboard.py - component_definitions table
   14. design_projects.py - normalized_components table
   
   All tests passing: pytest test_group_f.py -v
   ```

---

## SUCCESS CRITERIA

- [ ] All 14 endpoints tested locally: `pytest test_group_f.py`
- [ ] All endpoints return HTTP 200 (no HTTP 500)
- [ ] All JOINs use correct master tables (verified in code review)
- [ ] All queries include RLS filtering
- [ ] No SELECT * queries on tables with varbinary columns
- [ ] Commit created (awaiting code review)
- [ ] Ready for PR merge

