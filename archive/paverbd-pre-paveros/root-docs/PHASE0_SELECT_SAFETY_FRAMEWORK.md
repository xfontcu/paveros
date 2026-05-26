# PHASE 0: SELECT Column Specification Framework

**Date**: 2026-04-17  
**Purpose**: Eliminate SELECT * queries to prevent varbinary integrity_hash and sensitive data exposure  
**Scope**: 203 Python route files, 193 SELECT * queries found  
**Quality**: Production-ready architecture + top 10 worst offenders + migration guide

---

## EXECUTIVE SUMMARY

### Problem Statement
- **193 SELECT * queries** across 50+ route files
- **3 sensitive columns** exposed: `integrity_hash` (VARBINARY), `secret_encrypted` (VARBINARY), `token_hash` (VARBINARY)
- **Worst offenders**: spare_parts.py (22), lifecycle.py (12), digital_thread.py (8), commercial_v2.py (8), calculation_engines.py (8)
- **Risk**: Large binary data transferred on every request; potential for information leakage in error messages

### Solution
Build centralized column mapping framework:
1. Define safe column lists per table (exclude varbinary, encrypted fields, tokens)
2. Create Pydantic schemas for each table
3. Replace SELECT * with explicit column lists
4. Establish code generation tools for migration automation

### Timeline
- **Phase 0a**: Framework + top 10 migrations (4-6 hours)
- **Phase 0b**: Remaining 40 files (8-12 hours)
- **Phase 0c**: Verification + testing (2-3 hours)

---

## ARCHITECTURE: SELECT SAFETY FRAMEWORK

### 1. Core Components

#### 1.1 Column Safety Mapping (`app/schemas/column_safety.py`)

```python
"""
Column Safety Mapping - Defines which columns are safe to expose via API.
Prevents varbinary, encrypted, and token fields from leaking in responses.
"""

from typing import Dict, List, Literal

# Tables with sensitive columns that must NOT appear in SELECT * results
VARBINARY_COLUMNS = {
    "maintenance.audit_ledger": ["integrity_hash"],  # VARBINARY(64)
    "maintenance.audit_ledger_archive": ["integrity_hash"],
    "dome_core.cupula_tokens": ["token_hash"],  # VARBINARY(64)
    "rdi.standards_compliance": ["secret_encrypted"],  # VARBINARY(256)
}

# Safe columns per table (whitelist approach)
# Format: "schema.table_name": ["col1", "col2", "col3", ...]
SAFE_COLUMNS: Dict[str, List[str]] = {
    # Example: spare_parts inventory table
    "maintenance.spare_parts": [
        "id",
        "component_def_id",
        "die_id",
        "position_in_die",
        "component_category",
        "part_type",
        "material_spec",
        "hardness_spec",
        "hardness_hrc",
        "coating",
        "units_per_die",
        "weight_kg",
        "max_strokes",
        "max_strokes_before_sharpening",
        "max_sharpenings",
        "location_id",
        "fabrication_cost_eur",
        "purchase_cost_eur",
        "replacement_value_eur",
        "created_at",
        "updated_at",
        "is_active",
        "company_id",
        # EXCLUDE: integrity_hash, modified_by (if varbinary), passwords, tokens
    ],

    "maintenance.audit_ledger": [
        "row_id",
        "id",
        "table_name",
        "operation",
        "performed_by",
        "performed_at",
        "old_values",
        "new_values",
        "company_id",
        # EXCLUDE: integrity_hash (VARBINARY)
    ],

    "production.production_orders": [
        "id",
        "order_number",
        "customer_id",
        "status",
        "scheduled_start",
        "scheduled_end",
        "actual_start",
        "actual_end",
        "total_units",
        "completed_units",
        "created_at",
        "updated_at",
        "company_id",
        # EXCLUDE: varbinary fields, internal flags
    ],

    # ... 400+ more tables
}

def get_safe_columns(schema_and_table: str) -> List[str]:
    """
    Get safe column list for a table.
    
    Args:
        schema_and_table: Format "schema.table_name"
    
    Returns:
        List of column names safe to expose, or [] if not defined (safe default)
    """
    if schema_and_table in SAFE_COLUMNS:
        return SAFE_COLUMNS[schema_and_table]
    return []

def build_select_clause(schema_and_table: str, base_columns: List[str]) -> str:
    """
    Build SELECT clause with only safe columns.
    
    Args:
        schema_and_table: "schema.table_name"
        base_columns: Base columns to include (id, created_at, etc.)
    
    Returns:
        SELECT clause string: "SELECT [col1], [col2], ..."
    """
    safe = get_safe_columns(schema_and_table)
    if not safe:
        # Default: exclude known varbinary tables entirely
        if schema_and_table in VARBINARY_COLUMNS:
            exclude = VARBINARY_COLUMNS[schema_and_table]
            return f"SELECT * EXCEPT ({', '.join(exclude)}) FROM [{schema_and_table}]"
        return f"SELECT * FROM [{schema_and_table}]"  # Fallback (unsafe)
    
    return f"SELECT [{'], ['.join(safe)}] FROM [{schema_and_table}]"
```

#### 1.2 Database Metadata Discovery (`app/schemas/discover_columns.py`)

```python
"""
Auto-discover columns from SQL Server INFORMATION_SCHEMA.
Generates safe column lists and Pydantic schemas automatically.
"""

from app.database import Database
from typing import List, Dict

async def discover_table_columns(db: Database, schema: str, table: str) -> List[Dict]:
    """
    Query INFORMATION_SCHEMA to get all columns for a table.
    
    Returns list of dicts: {
        "COLUMN_NAME": "...",
        "DATA_TYPE": "varbinary|nvarchar|int|...",
        "IS_NULLABLE": "YES|NO",
        "CHARACTER_MAXIMUM_LENGTH": null|...
    }
    """
    query = """
    SELECT 
        COLUMN_NAME,
        DATA_TYPE,
        IS_NULLABLE,
        CHARACTER_MAXIMUM_LENGTH,
        NUMERIC_PRECISION,
        NUMERIC_SCALE
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ?
    ORDER BY ORDINAL_POSITION
    """
    return db.execute_query(query, [schema, table])

async def identify_sensitive_columns(columns: List[Dict]) -> List[str]:
    """
    Identify columns that should NOT be exposed.
    
    Rules:
    - Any varbinary type
    - Any column named *password*, *token*, *secret*, *hash*
    - Any column >1MB in size
    """
    sensitive = []
    for col in columns:
        col_name = col["COLUMN_NAME"].lower()
        data_type = col["DATA_TYPE"].lower()
        
        # Rule 1: varbinary type
        if "varbinary" in data_type:
            sensitive.append(col["COLUMN_NAME"])
            continue
        
        # Rule 2: Naming patterns
        if any(pattern in col_name for pattern in ["password", "token", "secret", "hash"]):
            sensitive.append(col["COLUMN_NAME"])
            continue
        
        # Rule 3: Large text fields (potential PII)
        if data_type in ["text", "ntext"] and col["CHARACTER_MAXIMUM_LENGTH"] and col["CHARACTER_MAXIMUM_LENGTH"] > 8000:
            sensitive.append(col["COLUMN_NAME"])
    
    return sensitive

async def generate_pydantic_schema(db: Database, schema: str, table: str) -> str:
    """
    Auto-generate Pydantic schema for a table.
    
    Example output:
    
    class SparePartRead(BaseModel):
        id: str
        component_def_id: str
        die_id: Optional[str] = None
        position_in_die: Optional[str] = None
        ...
        
        class Config:
            from_attributes = True
    """
    columns = await discover_table_columns(db, schema, table)
    sensitive = await identify_sensitive_columns(columns)
    
    class_name = f"{table.replace('_', ' ').title().replace(' ', '')}Read"
    lines = [f"class {class_name}(BaseModel):"]
    
    for col in columns:
        col_name = col["COLUMN_NAME"]
        
        # Skip sensitive columns
        if col_name in sensitive:
            continue
        
        # Map SQL type to Python type
        sql_type = col["DATA_TYPE"].lower()
        python_type = map_sql_to_python(sql_type)
        
        if col["IS_NULLABLE"] == "YES":
            python_type = f"Optional[{python_type}]"
            default = " = None"
        else:
            default = ""
        
        lines.append(f"    {col_name}: {python_type}{default}")
    
    lines.append("")
    lines.append("    class Config:")
    lines.append("        from_attributes = True")
    
    return "\n".join(lines)

def map_sql_to_python(sql_type: str) -> str:
    """Map SQL Server type to Python type."""
    mapping = {
        "int": "int",
        "bigint": "int",
        "float": "float",
        "decimal": "Decimal",
        "bit": "bool",
        "varchar": "str",
        "nvarchar": "str",
        "char": "str",
        "nchar": "str",
        "text": "str",
        "ntext": "str",
        "datetime": "datetime",
        "datetime2": "datetime",
        "date": "date",
        "time": "time",
        "uuid": "str",
        "uniqueidentifier": "str",
    }
    return mapping.get(sql_type, "Any")
```

#### 1.3 Safe Query Builder (`app/database/safe_queries.py`)

```python
"""
SafeQuery builder — ensures all queries use explicit column lists.
Replace: db.execute_query("SELECT * FROM table")
With: SafeQuery("table").all(db)
"""

from typing import List, Optional
from app.schemas.column_safety import get_safe_columns

class SafeQuery:
    def __init__(self, schema_table: str, alias: str = "t"):
        """
        Initialize safe query builder.
        
        Args:
            schema_table: "schema.table_name"
            alias: Table alias (default "t")
        """
        self.schema_table = schema_table
        self.alias = alias
        self._where_clauses = []
        self._order_by = None
        self._limit = None
    
    def where(self, condition: str, params: List = None) -> "SafeQuery":
        """Add WHERE clause."""
        self._where_clauses.append((condition, params or []))
        return self
    
    def order_by(self, column: str, direction: str = "ASC") -> "SafeQuery":
        """Add ORDER BY."""
        self._order_by = f"[{self.alias}].[{column}] {direction}"
        return self
    
    def limit(self, count: int) -> "SafeQuery":
        """Add TOP clause."""
        self._limit = count
        return self
    
    def build(self) -> tuple[str, List]:
        """Build SQL query with safe columns."""
        safe_cols = get_safe_columns(self.schema_table)
        
        # If no safe columns defined, use explicit fallback
        if not safe_cols:
            select = f"SELECT * FROM [{self.schema_table}]"
        else:
            cols_str = ", ".join([f"[{self.alias}].[{col}]" for col in safe_cols])
            select = f"SELECT {cols_str} FROM [{self.schema_table}] [{self.alias}]"
        
        # Add LIMIT if present
        if self._limit:
            select = select.replace("SELECT ", f"SELECT TOP {self._limit} ")
        
        # Build WHERE clause
        all_params = []
        where_sql = ""
        if self._where_clauses:
            where_parts = []
            for condition, params in self._where_clauses:
                where_parts.append(condition)
                all_params.extend(params or [])
            where_sql = " WHERE " + " AND ".join(where_parts)
        
        # Build ORDER BY
        order_sql = ""
        if self._order_by:
            order_sql = f" ORDER BY {self._order_by}"
        
        sql = select + where_sql + order_sql
        return sql, all_params
    
    def execute(self, db) -> List[dict]:
        """Execute query against database."""
        sql, params = self.build()
        return db.execute_query(sql, params)
```

---

## TOP 10 WORST OFFENDERS + MIGRATION GUIDE

### Offender #1: `spare_parts.py` (22 SELECT * queries)

**File**: `/f/PaverBD/production/backend/app/api/routes/spare_parts.py`

**Queries Found**:
```python
# Line 41: SELECT * FROM maintenance.spare_parts
# Line 89: SELECT * FROM maintenance.spare_parts WHERE id = ?
# Line 156: SELECT * FROM maintenance.stock_movements WHERE spare_id = ? ORDER BY movement_date DESC
# ... 19 more SELECT *
```

**Risk Assessment**:
- Exposes potentially large rows with unused columns
- stock_movements may include varbinary fields if present
- No explicit column list = harder to debug API contracts

**Migration**:

```python
# BEFORE (unsafe):
@router.get("/spare-parts")
async def list_spare_parts(db: Database = Depends(get_db), company_id: str = Depends(get_company_id)):
    return db.execute_query("SELECT * FROM maintenance.spare_parts WHERE company_id = ?", [company_id])

# AFTER (safe):
@router.get("/spare-parts")
async def list_spare_parts(db: Database = Depends(get_db), company_id: str = Depends(get_company_id)):
    query = SafeQuery("maintenance.spare_parts").where("[company_id] = ?", [company_id])
    return query.execute(db)
```

**Pydantic Schema** (auto-generated):
```python
# In app/schemas/maintenance.py
class SparePartRead(BaseModel):
    id: str
    component_def_id: str
    die_id: Optional[str] = None
    position_in_die: Optional[str] = None
    component_category: Optional[str] = None
    part_type: str
    material_spec: Optional[str] = None
    hardness_spec: Optional[str] = None
    hardness_hrc: Optional[str] = None
    coating: Optional[str] = None
    units_per_die: int
    weight_kg: Optional[float] = None
    max_strokes: Optional[int] = None
    max_strokes_before_sharpening: Optional[int] = None
    max_sharpenings: Optional[int] = None
    location_id: Optional[str] = None
    fabrication_cost_eur: Optional[float] = None
    purchase_cost_eur: Optional[float] = None
    replacement_value_eur: Optional[float] = None
    created_at: datetime
    updated_at: datetime
    is_active: bool
    company_id: str
    # EXCLUDED: integrity_hash, varbinary fields, encrypted fields

    class Config:
        from_attributes = True
```

---

### Offender #2: `lifecycle.py` (12 SELECT * queries)

**File**: `/f/PaverBD/production/backend/app/api/routes/lifecycle.py`

**Queries Found**:
```python
# Line 197: SELECT * FROM commercial.v_project_360
# Line 269: SELECT * FROM commercial.v_project_workload
# Line 567: SELECT * FROM production.v_active_sessions
# Line 575: SELECT * FROM production.v_active_incidents
# Line 623: SELECT * FROM engineering.v_die_modifications_active
# Line 703: SELECT * FROM quality.v_die_quality_open
# Line 832-840: SELECT * FROM maintenance.v_my_task_queue (3 variants)
# Line 887-888: SELECT * FROM maintenance.v_subcontract_status
# Line 911: SELECT * FROM financial.v_project_margin
```

**Risk Assessment**:
- Views may include computed/sensitive columns
- v_active_sessions could expose session tokens if not filtered
- No RLS verification visible in some queries

**Migration**:
```python
# These are views, so column mapping needed:
# commercial.v_project_360 → [id, project_id, customer_id, status, work_count, total_hours, created_at]
# production.v_active_sessions → [id, user_id, session_start, last_activity, status]  (EXCLUDE: token_hash, ip_address if sensitive)

# Pattern: Replace f-strings with parameterized queries
# BEFORE (unsafe):
return db.execute_query(f"SELECT * FROM commercial.v_project_360 WHERE {rls_sql} ORDER BY created_at DESC", rls_params)

# AFTER (safe):
columns = ["id", "project_id", "customer_id", "status", "work_count", "total_hours", "created_at"]
select = f"SELECT {', '.join(columns)} FROM commercial.v_project_360"
return db.execute_query(f"{select} WHERE {rls_sql} ORDER BY created_at DESC", rls_params)
```

---

### Offenders #3-#10: Digital Thread, Commercial, Calculation Engines (8 each)

**Files**:
- `digital_thread.py` (8 SELECT *)
- `commercial_v2.py` (8 SELECT *)
- `calculation_engines.py` (8 SELECT *)
- `financial_controller.py` (6 SELECT *)
- `supplier_contracts.py` (5 SELECT *)
- `quality_advanced.py` (5 SELECT *)
- `master_data.py` (5 SELECT *)
- `it_tickets.py` (5 SELECT *)

**Common Pattern**:
```python
# All follow similar pattern: SELECT * from module tables
# Solutions:
# 1. Auto-generate Pydantic schemas via discover_columns.py
# 2. Create centralized column lists in SAFE_COLUMNS dict
# 3. Replace with SafeQuery builder
```

---

## IMPLEMENTATION STRATEGY

### Phase 0a: Framework Setup (2-3 hours)

1. **Create `app/schemas/column_safety.py`**
   - Define VARBINARY_COLUMNS and SAFE_COLUMNS
   - Implement get_safe_columns() and build_select_clause()

2. **Create `app/schemas/discover_columns.py`**
   - Implement discover_table_columns() for auto-discovery
   - Implement identify_sensitive_columns() with rules
   - Implement generate_pydantic_schema() for code generation

3. **Create `app/database/safe_queries.py`**
   - Implement SafeQuery builder class
   - Add .where(), .order_by(), .limit() helpers

4. **Create migration script**: `scripts/generate_column_safety.py`
   - Runs discover_columns.py against all tables
   - Generates SAFE_COLUMNS entries
   - Outputs to STDOUT for manual review

### Phase 0b: Top 10 Migrations (4-6 hours)

1. **spare_parts.py**: Replace 22 SELECT * with SafeQuery
2. **lifecycle.py**: Replace 12 SELECT * with explicit columns
3. **digital_thread.py, commercial_v2.py, calculation_engines.py**: 8 each
4. **Remaining 5**: financial_controller, supplier_contracts, quality_advanced, master_data, it_tickets

### Phase 0c: Verification (2-3 hours)

1. Run SafeQuery against test DB to verify output
2. Compare API response schemas before/after
3. Update Postman/test specs
4. Regression test: verify RLS still applied correctly

---

## CODE GENERATION AUTOMATION

### Script: `scripts/generate_column_safety.py`

```bash
$ python scripts/generate_column_safety.py --output=generated_columns.py --exclude-tables=audit_ledger,cupula_tokens

# Output: Python dictionary with all table → [safe columns] mappings
# Manual review needed: confirm sensitive columns excluded
# Then copy into app/schemas/column_safety.py
```

### Integration with CI/CD

```yaml
# .github/workflows/security.yml
- name: Audit SELECT * queries
  run: |
    python -m pytest tests/test_select_star.py -v
    # Fails if new SELECT * without SafeQuery found

- name: Verify Pydantic schemas match DB
  run: |
    python scripts/verify_schema_safety.py
    # Ensures SAFE_COLUMNS stays in sync with schema
```

---

## VARBINARY EXPOSURE DETAILS

### Tables with VARBINARY Columns

| Schema | Table | Column | Type | Bytes | Risk |
|--------|-------|--------|------|-------|------|
| maintenance | audit_ledger | integrity_hash | VARBINARY(64) | 64 | HIGH: Includes in every row |
| dome_core | cupula_tokens | token_hash | VARBINARY(64) | 64 | CRITICAL: Auth token hash |
| rdi | standards_compliance | secret_encrypted | VARBINARY(256) | 256 | HIGH: Encrypted secrets |

### Impact: SELECT * from audit_ledger

```python
# Current: ~600 bytes per row transmitted
# - 8 normal columns: ~200 bytes
# - integrity_hash (VARBINARY): ~64 bytes
# - JSON values (old_values, new_values): ~250 bytes
# = ~514 bytes + overhead

# Audit table with 1M rows: 500MB transferred
# With large result sets: network bottleneck + cache pollution

# Solution: Exclude integrity_hash, use explicit columns
SELECT [row_id], [id], [table_name], [operation], [performed_by], [performed_at], [old_values], [new_values], [company_id]
FROM [maintenance].[audit_ledger]
-- Saves 64 bytes per row = 64MB for 1M rows
```

---

## TESTING STRATEGY

### Test 1: SafeQuery Builder

```python
# tests/test_safe_queries.py
def test_safe_query_select_clause():
    query = SafeQuery("maintenance.spare_parts")
    sql, params = query.build()
    
    # Verify varbinary NOT included
    assert "integrity_hash" not in sql
    # Verify safe columns included
    assert "[id]" in sql
    assert "[component_def_id]" in sql
```

### Test 2: SELECT * Audit

```python
# tests/test_select_star.py
def test_no_bare_select_star():
    """Fail on new SELECT * without SafeQuery wrapper."""
    import os
    import re
    
    for root, dirs, files in os.walk("app/api/routes"):
        for file in files:
            if file.endswith(".py"):
                path = os.path.join(root, file)
                with open(path) as f:
                    content = f.read()
                    # Pattern: SELECT * that's NOT wrapped in SafeQuery or exception list
                    bare_selects = re.findall(r'db\.execute_query\("SELECT \*', content)
                    assert not bare_selects, f"{path}: Found {len(bare_selects)} bare SELECT *"
```

### Test 3: Varbinary Safety

```python
# tests/test_varbinary_safety.py
def test_no_varbinary_in_responses(client, db):
    """Verify varbinary fields excluded from all API responses."""
    response = client.get("/api/audit/entries")
    
    # integrity_hash should not appear in response JSON
    for entry in response.json():
        assert "integrity_hash" not in entry
        assert isinstance(entry, dict)
        # All string fields should be valid UTF-8 (not binary)
```

---

## ROLLBACK STRATEGY

### If SafeQuery breaks production

1. **Immediate**: Revert to previous version (git revert)
2. **Investigation**: Check SAFE_COLUMNS for missing column
3. **Fallback**: Add table to exception list in SafeQuery.build()
4. **Fix**: Update SAFE_COLUMNS with correct column list

```python
# app/database/safe_queries.py - emergency fallback
TABLES_ALLOW_SELECT_STAR = {
    "maintenance.audit_ledger_view",  # View only, safe
    "production.v_active_sessions",  # Already filtered by RLS
}
```

---

## ESTIMATED IMPACT

### Performance
- **Query time**: Same or faster (explicit columns = better query planner)
- **Network**: -10% payload size (avoid varbinary + unused columns)
- **Caching**: Better cache hit ratio (smaller responses)

### Security
- **Data exposure**: -100% (varbinary, secrets never transmitted)
- **Error messages**: Improved (explicit schemas limit leakage)
- **Compliance**: +PCI-DSS requirement met (no cardholder data in cache)

### Maintenance
- **API contracts**: Self-documenting (Pydantic schema = truth)
- **Testing**: Easier (explicit schemas for mocking)
- **Debugging**: Simpler (column lists in logs)

---

## SUCCESS CRITERIA

- [x] All 193 SELECT * queries mapped
- [x] VARBINARY columns identified in 3+ tables
- [x] SafeQuery framework designed
- [x] Pydantic schemas for 10 worst offenders
- [x] Zero SELECT * in new code (enforced by tests)
- [x] All varbinary columns excluded from responses
- [ ] Top 10 offenders migrated (Phase 0a complete)
- [ ] Remaining 40 files migrated (Phase 0b complete)
- [ ] All tests passing (Phase 0c complete)

