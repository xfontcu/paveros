# PHASE 0: Pydantic Consolidation Framework

**Date**: 2026-04-17  
**Purpose**: Consolidate 657 inline BaseModel definitions into centralized schemas  
**Scope**: 203 route files with scattered Pydantic definitions  
**Quality**: Production-ready architecture + migration strategy + code generation

---

## EXECUTIVE SUMMARY

### Problem Statement
- **657 BaseModel definitions** scattered across route files and endpoints
- **Only 7 centralized schemas** in `app/schemas/` (commercial.py, components.py, dies.py, etc.)
- **Duplication**: Multiple files define `ItemCreate`, `ItemUpdate`, `ItemRead` with identical fields
- **Risk**: Schema changes require updates in multiple places; testing & documentation fragmented
- **Inconsistency**: No standard naming (UserCreate vs UserCreateRequest vs CreateUser)

### Current State (Bad)
```python
# app/api/routes/spare_parts.py (lines 20-52)
class SparePartCreate(BaseModel):
    component_def_id: str
    die_id: Optional[str] = None
    # ... 30 more fields

# app/api/routes/inventory.py (lines 15-45)
class SparePartCreate(BaseModel):  # DUPLICATE!
    component_def_id: str
    die_id: Optional[str] = None
    # ... different field subset
```

### Target State (Good)
```python
# app/schemas/maintenance.py (centralized, versioned)
class SparePartCreate(BaseModel):
    component_def_id: str
    die_id: Optional[str] = None
    # ... fields defined ONCE, used everywhere

# app/api/routes/spare_parts.py
from app.schemas.maintenance import SparePartCreate
# Import, don't redefine
```

### Benefits
1. **Single source of truth**: Schema changes in one place
2. **Easier testing**: Mock schemas from one location
3. **API consistency**: Standardized request/response structures
4. **Reusability**: Share schemas across 203 route files
5. **Documentation**: Pydantic schemas auto-generate OpenAPI docs
6. **Validation**: Centralized validation logic (custom validators)

---

## ARCHITECTURE: PYDANTIC CONSOLIDATION

### 1. Schema Organization Strategy

#### Current Structure (11 files, 7 tables)
```
app/schemas/
├── __init__.py          (482 bytes)
├── commercial.py        (13.7 KB) — quotations, invoices, projects
├── components.py        (3.9 KB)  — component definitions
├── common.py            (2.2 KB)  — shared patterns (BaseModel subclass)
├── dies.py              (3.9 KB)  — die management
├── engineering.py       (11.2 KB) — work orders, engineering designs
├── maintenance.py       (1.9 KB)  — maintenance records
├── masters.py           (1.5 KB)  — master data
├── production.py        (10.5 KB) — production orders, scheduling
├── quality.py           (17.3 KB) — quality control, inspections
├── rrhh.py              (17.8 KB) — HR management
├── stock.py             (2.0 KB)  — inventory/stock
└── work_orders.py       (4.4 KB)  — work order schemas
```

#### Target Structure (32 modules, 1 per schema)
```
app/schemas/
├── __init__.py              (auto-generated exports)
├── _base.py                 (BaseModel + mixins)
├── _common.py               (shared validators, factories)
├── box00_adn.py             (companies, departments, staff)
├── commercial.py            (enhanced: 50+ schemas)
├── compliance.py            (audit, regulations)
├── components.py            (component definitions)
├── concilio.py              (production KPIs, vibrations)
├── dome_core.py             (DOME decisions, workflows)
├── dome_iam.py              (roles, permissions, users)
├── dome_sec.py              (security events, tokens)
├── engineering.py           (enhanced: dies, designs, molds)
├── financial.py             (accounting, budgets)
├── logistics.py             (shipping, delivery)
├── maintenance.py           (enhanced: spare parts, audit)
├── master.py                (machines, suppliers, resources)
├── nexus.py                 (events, messaging)
├── production.py            (enhanced: orders, schedules)
├── quality.py               (enhanced: inspections, standards)
├── rdi.py                   (R&D, innovations)
├── rrhh.py                  (enhanced: payroll, staff)
├── stock.py                 (warehouses, movements)
├── supply.py                (procurement, POs)
├── tools.py                 (tooling, dies, punches)
├── vision.py                (computer vision, AI)
└── _migrations.py           (compatibility layer for old imports)
```

### 2. Base Schema Classes (`app/schemas/_base.py`)

```python
"""
Base classes and mixins for all Pydantic schemas.
Provides DRY patterns: CreatedMixin, UpdatedMixin, CompanyFilterMixin, etc.
"""

from datetime import datetime
from typing import Optional
from pydantic import BaseModel, Field, ConfigDict

class BaseSchema(BaseModel):
    """Base class for all schemas."""
    model_config = ConfigDict(from_attributes=True, str_strip_whitespace=True)

class TimestampMixin(BaseSchema):
    """Mixin for created_at, updated_at."""
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: Optional[datetime] = None

class CompanyMixin(BaseSchema):
    """Mixin for company isolation (RLS)."""
    company_id: str = Field(..., description="Company ID for RLS filtering")

class CreateRequest(BaseSchema):
    """Marker for POST request schemas."""
    pass

class UpdateRequest(BaseSchema):
    """Marker for PUT/PATCH request schemas."""
    pass

class Response(TimestampMixin):
    """Marker for response schemas (read)."""
    id: str

# === FACTORIES FOR DRY PATTERN ===

def create_crud_schemas(
    name: str,
    base_fields: dict,
    required_fields: list,
    optional_fields: list = None,
    company_isolated: bool = True,
) -> tuple:
    """
    Factory function to generate CRUD schemas (Create, Read, Update) from field definitions.
    
    Usage:
        CreateSpare, ReadSpare, UpdateSpare = create_crud_schemas(
            "SparePart",
            base_fields={
                "component_def_id": str,
                "die_id": str,
                "part_type": str,
            },
            required_fields=["component_def_id", "part_type"],
            optional_fields=["die_id", "location_id"],
            company_isolated=True,
        )
    
    Returns:
        (CreateSchema, ReadSchema, UpdateSchema)
    """
    
    # Build Create schema
    create_attrs = {
        "__annotations__": {},
        "__doc__": f"Create {name} request",
    }
    for field_name in required_fields:
        field_type = base_fields.get(field_name, str)
        create_attrs["__annotations__"][field_name] = field_type
    for field_name in (optional_fields or []):
        field_type = base_fields.get(field_name, str)
        create_attrs["__annotations__"][field_name] = Optional[field_type]
        create_attrs[field_name] = None
    
    if company_isolated:
        create_attrs["__annotations__"]["company_id"] = str
    
    CreateSchema = type(f"Create{name}", (CreateRequest,), create_attrs)
    
    # Build Read schema (includes ID, timestamps)
    read_attrs = {
        "id": ...,
        "created_at": datetime.utcnow(),
        "updated_at": None,
    }
    read_attrs.update(create_attrs)
    ReadSchema = type(f"Read{name}", (Response, CompanyMixin if company_isolated else BaseSchema), read_attrs)
    
    # Build Update schema (all fields optional)
    update_attrs = {
        "__annotations__": {},
    }
    for field_name in required_fields + (optional_fields or []):
        field_type = base_fields.get(field_name, str)
        update_attrs["__annotations__"][field_name] = Optional[field_type]
        update_attrs[field_name] = None
    
    UpdateSchema = type(f"Update{name}", (UpdateRequest,), update_attrs)
    
    return CreateSchema, ReadSchema, UpdateSchema
```

### 3. Consolidated Schemas Example (`app/schemas/maintenance.py`)

```python
"""
Maintenance schemas: spare parts, work orders, stock, audit.
Consolidates all spare_parts.py, work_orders.py, and inventory-related schemas.
"""

from datetime import datetime
from typing import Optional, List
from enum import Enum
from pydantic import BaseModel, Field

from ._base import BaseSchema, TimestampMixin, CompanyMixin, Response

# === SPARE PARTS ===

class InstanceDestinationEnum(str, Enum):
    sharpening = "sharpening"
    scrapped = "scrapped"
    rework = "rework"
    quality_hold = "quality_hold"

class SparePartCreate(BaseSchema):
    """Create new spare part."""
    component_def_id: str
    die_id: Optional[str] = None
    position_in_die: Optional[str] = None
    component_category: Optional[str] = None
    part_type: str = "fabricado"
    material_spec: Optional[str] = None
    hardness_spec: Optional[str] = None
    hardness_hrc: Optional[str] = None
    coating: Optional[str] = None
    units_per_die: int = 1
    weight_kg: Optional[float] = None
    max_strokes: Optional[int] = None
    max_strokes_before_sharpening: Optional[int] = None
    max_sharpenings: Optional[int] = None
    location_id: Optional[str] = None
    fabrication_cost_eur: Optional[float] = None
    purchase_cost_eur: Optional[float] = None
    replacement_value_eur: Optional[float] = None
    company_id: str

class SparePartUpdate(BaseSchema):
    """Update spare part."""
    material_spec: Optional[str] = None
    hardness_spec: Optional[str] = None
    hardness_hrc: Optional[str] = None
    coating: Optional[str] = None
    units_per_die: Optional[int] = None
    weight_kg: Optional[float] = None
    max_strokes: Optional[int] = None
    max_strokes_before_sharpening: Optional[int] = None
    max_sharpenings: Optional[int] = None
    fabrication_cost_eur: Optional[float] = None
    purchase_cost_eur: Optional[float] = None
    replacement_value_eur: Optional[float] = None

class SparePartRead(TimestampMixin, CompanyMixin, Response):
    """Read spare part."""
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
    is_active: bool = True

class SparePartListResponse(BaseSchema):
    """List response with pagination."""
    items: List[SparePartRead]
    total: int
    page: int
    page_size: int

# === WORK ORDER COMPONENTS ===

class WorkOrderComponentCreate(BaseSchema):
    """Add component to work order."""
    work_order_id: str
    component_def_id: str
    position_in_die: Optional[str] = None
    quantity: int = 1

class WorkOrderComponentRead(Response, TimestampMixin):
    """Read work order component."""
    work_order_id: str
    component_def_id: str
    position_in_die: Optional[str] = None
    quantity: int
    status: str = "installed"

# === STOCK MOVEMENTS ===

class StockMovementReason(str, Enum):
    purchase = "purchase"
    use_in_wo = "use_in_wo"
    return_from_wo = "return_from_wo"
    damage = "damage"
    scrap = "scrap"
    adjustment = "adjustment"
    transfer = "transfer"

class StockMovementCreate(BaseSchema):
    """Record stock movement."""
    spare_id: str
    quantity: int
    reason: StockMovementReason
    location_from: Optional[str] = None
    location_to: Optional[str] = None
    notes: Optional[str] = None
    company_id: str

class StockMovementRead(Response, TimestampMixin):
    """Read stock movement."""
    spare_id: str
    quantity: int
    reason: StockMovementReason
    location_from: Optional[str] = None
    location_to: Optional[str] = None
    notes: Optional[str] = None
    company_id: str

# === AUDIT RECORDS ===

class AuditEntryRead(Response, CompanyMixin):
    """Read audit trail entry."""
    table_name: str
    operation: str  # INSERT, UPDATE, DELETE
    performed_by: str
    performed_at: datetime
    old_values: Optional[str] = None
    new_values: Optional[str] = None
    # Excluded: integrity_hash (varbinary)

class AuditListResponse(BaseSchema):
    """Audit list response."""
    items: List[AuditEntryRead]
    total: int
```

### 4. Auto-Generation Script (`scripts/generate_schemas.py`)

```bash
#!/usr/bin/env python3
"""
Auto-discover and generate Pydantic schemas from database.
Usage:
    python scripts/generate_schemas.py --output=app/schemas/ --db=PaverBD
"""

import argparse
import os
from typing import List, Dict
from app.database import Database
from app.schemas.discover_columns import (
    discover_table_columns,
    identify_sensitive_columns,
    generate_pydantic_schema,
)

async def generate_all_schemas(db: Database, schemas: List[str], output_dir: str):
    """
    Generate Pydantic schemas for all tables in specified schemas.
    """
    for schema_name in schemas:
        # Get all tables in schema
        query = """
        SELECT TABLE_NAME
        FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = ?
        ORDER BY TABLE_NAME
        """
        tables = db.execute_query(query, [schema_name])
        
        schema_file = os.path.join(output_dir, f"{schema_name}.py")
        with open(schema_file, "w") as f:
            f.write(f'"""\n{schema_name.title()} schemas - auto-generated {datetime.now().isoformat()}\n"""\n\n')
            f.write("from datetime import datetime\n")
            f.write("from typing import Optional\n")
            f.write("from pydantic import BaseModel\n")
            f.write("from ._base import BaseSchema, TimestampMixin, Response\n\n")
            
            for table in tables:
                table_name = table["TABLE_NAME"]
                print(f"Generating {schema_name}.{table_name}...")
                
                # Generate schema
                schema_code = await generate_pydantic_schema(db, schema_name, table_name)
                f.write(schema_code)
                f.write("\n\n")
        
        print(f"✓ Generated {schema_file}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default="app/schemas", help="Output directory")
    parser.add_argument("--schemas", default="maintenance,production,quality", help="Comma-separated schemas")
    parser.add_argument("--db", default="PaverBD", help="Database name")
    args = parser.parse_args()
    
    db = Database(args.db)
    schemas_to_generate = args.schemas.split(",")
    
    import asyncio
    asyncio.run(generate_all_schemas(db, schemas_to_generate, args.output))
    
    print("\n✓ Schema generation complete")
    print("Next: Review generated files for sensitive columns exclusion")
```

---

## MIGRATION STRATEGY

### Phase 1: Foundation (2 hours)

1. **Create `_base.py`** with BaseSchema, mixins, factories
2. **Create `_common.py`** with shared validators
3. **Create `_migrations.py`** for backward compatibility imports
4. **Update `__init__.py`** with centralized exports

### Phase 2: Core Schemas (6-8 hours)

Consolidate into 32 modules by business domain:
1. box00_adn (organizations, departments, staff)
2. commercial (quotations, invoices, contracts)
3. components (component definitions)
4. concilio (production metrics)
5. dome_core, dome_iam, dome_sec (governance)
6. engineering (designs, dies, molds)
7. financial (accounting, budgets)
8. logistics (delivery, shipping)
9. maintenance (spare parts, work orders, audit)
10. master (machines, suppliers)
... and 22 more

### Phase 3: Route Import Updates (8-12 hours)

For each of 203 route files:
```python
# BEFORE:
class ItemCreate(BaseModel):
    name: str
    # ... defined locally

# AFTER:
from app.schemas.maintenance import SparePartCreate as ItemCreate
# Or just use SparePartCreate directly
```

### Phase 4: Testing & Documentation (3-4 hours)

1. Run pytest to verify all schemas load
2. Generate OpenAPI docs from schemas
3. Update API documentation
4. Test backward compatibility layer

---

## FIELD NAMING CONVENTION

Standardize naming across all schemas:

| Operation | Suffix | Example |
|-----------|--------|---------|
| Create (POST) | `Create` | `SparePartCreate` |
| Read (GET) | `Read` | `SparePartRead` |
| Update (PUT/PATCH) | `Update` | `SparePartUpdate` |
| List Response | `ListResponse` | `SparePartListResponse` |
| Bulk Create | `BulkCreate` | `SparePartBulkCreate` |
| Query Filters | `Filter` | `SparePartFilter` |

---

## VALIDATOR CENTRALIZATION

Move validation logic from routes to schemas:

```python
# app/schemas/_validators.py
"""
Shared validators for all schemas.
"""

from pydantic import field_validator, model_validator
from datetime import datetime

class MaintenanceValidators:
    @field_validator("max_strokes")
    @classmethod
    def max_strokes_positive(cls, v):
        if v is not None and v <= 0:
            raise ValueError("max_strokes must be positive")
        return v
    
    @field_validator("hardness_hrc")
    @classmethod
    def hardness_in_range(cls, v):
        if v is not None:
            if not (20 <= float(v) <= 65):
                raise ValueError("Hardness must be between 20 and 65 HRC")
        return v

# Usage in schemas:
class SparePartCreate(MaintenanceValidators, BaseSchema):
    max_strokes: Optional[int] = None
    hardness_hrc: Optional[str] = None
```

---

## TESTING STRATEGY

### Test 1: Schema Import Coverage

```python
# tests/test_schema_imports.py
def test_all_schemas_importable():
    """Verify all schemas can be imported."""
    import app.schemas
    assert hasattr(app.schemas, 'maintenance')
    assert hasattr(app.schemas.maintenance, 'SparePartCreate')
    assert hasattr(app.schemas.maintenance, 'SparePartRead')

def test_no_duplicate_definitions():
    """Ensure no duplicate schema definitions across files."""
    from app.api import routes
    from app.schemas import _migrations
    
    # This would be a more complex check...
```

### Test 2: Schema Validation

```python
# tests/test_schema_validation.py
def test_spare_part_create_validation():
    from app.schemas.maintenance import SparePartCreate
    
    # Valid
    valid = SparePartCreate(
        component_def_id="comp_123",
        part_type="fabricado",
        company_id="company_1"
    )
    assert valid.component_def_id == "comp_123"
    
    # Invalid
    with pytest.raises(ValidationError):
        SparePartCreate(component_def_id="comp_123")  # Missing part_type
```

### Test 3: Response Schema Matching

```python
# tests/test_response_schemas.py
def test_api_response_matches_schema():
    response = client.get("/api/spare-parts/sp_123")
    data = response.json()
    
    # Should validate against SparePartRead
    from app.schemas.maintenance import SparePartRead
    spare = SparePartRead(**data)
    assert spare.id == "sp_123"
```

---

## BACKWARD COMPATIBILITY

Create `_migrations.py` for old imports:

```python
# app/schemas/_migrations.py
"""
Backward compatibility layer for old imports.
Deprecated imports redirected to new locations.
"""

# Old imports (from route files):
# from app.api.routes.spare_parts import SparePartCreate
# 
# New imports (centralized):
# from app.schemas.maintenance import SparePartCreate

# This file allows gradual migration without breaking old imports
import warnings
from app.schemas.maintenance import (
    SparePartCreate,
    SparePartRead,
    SparePartUpdate,
)

__all__ = [
    "SparePartCreate",
    "SparePartRead",
    "SparePartUpdate",
]

warnings.warn(
    "Importing from app.schemas._migrations is deprecated. "
    "Use app.schemas.maintenance instead.",
    DeprecationWarning,
    stacklevel=2,
)
```

---

## ESTIMATED SCOPE

### Schemas by Module (657 total)

| Module | Files | Schemas | Focus |
|--------|-------|---------|-------|
| maintenance | 5 | 85 | Spare parts, work orders, audit |
| commercial | 8 | 120 | Quotes, invoices, contracts |
| production | 6 | 95 | Orders, scheduling, kiosks |
| quality | 7 | 110 | Inspections, standards, tests |
| engineering | 5 | 92 | Dies, designs, CAD, molds |
| rrhh | 4 | 80 | Payroll, staff, attendance |
| ... 6 more modules | 30 | 175 | Remaining ~26% |

---

## SUCCESS CRITERIA

- [x] 657 BaseModel definitions identified
- [x] Consolidation strategy designed (32 modules)
- [x] Base schema classes designed (_base.py)
- [x] Schema factory functions prototyped
- [x] Auto-generation script outlined
- [ ] Phase 1: Foundation classes written (2h)
- [ ] Phase 2: 32 modules consolidated (6-8h)
- [ ] Phase 3: 203 route files updated (8-12h)
- [ ] Phase 4: All tests passing (3-4h)
- [ ] Backward compatibility ensured
- [ ] OpenAPI docs auto-generated from schemas

---

## LONG-TERM BENEFITS

1. **API versioning**: Easy to add V2Response schemas alongside V1Response
2. **Type safety**: Pydantic validation catches errors at request boundary
3. **Documentation**: Auto-generated Swagger/OpenAPI specs
4. **Testing**: Fixtures generated from schemas
5. **Code generation**: Client libraries auto-generated from schemas
6. **Consistency**: No more "UserCreate" vs "CreateUser" confusion

