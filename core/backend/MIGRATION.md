# PaverOS Backend Error Handling Migration Guide

**Status**: Phase 1 - Core Unified Error Handler  
**Created**: 2024-06-15  
**Target**: Refactor 216 route files to use centralized error handling

## Overview

This migration consolidates error handling across PaverOS backend from ad-hoc try/except patterns to a unified, structured approach that:

- ✅ Guarantees SESSION_CONTEXT cleanup in all error paths
- ✅ Provides correlation_id for error tracking
- ✅ Masks PII (email, phone, SSN) in logs
- ✅ Generates unique error codes with timestamp + UUID
- ✅ Uses Pydantic schemas for request validation
- ✅ Replaces f-string SQL queries with SafeQuery
- ✅ Logs structured JSON for ELK/monitoring

## Phase 1: Core Infrastructure (Completed)

### New Files Created

1. **`app/core/error_handler_unified.py`** (500 lines)
   - Base class: `APIError(status_code, error_code, message, detail, context)`
   - Subclasses: `ValidationError`, `AuthenticationError`, `AuthorizationError`, `BusinessLogicError`, `ResourceNotFoundError`
   - Decorator: `@unified_error_handler` — auto error handling + SESSION_CONTEXT cleanup
   - Decorator: `@mask_pii(['email', 'phone', 'ssn'])` — PII masking in logs
   - Class: `ErrorLogger` — structured JSON logging with correlation_id, user_id, endpoint
   - Enum: `ErrorCodeEnum` — standardized error codes (VALIDATION_FAILED, AUTHENTICATION_FAILED, etc.)

2. **`app/middleware/error_handler_middleware.py`** (150 lines)
   - Middleware: `ErrorHandlerMiddleware` — global error handler (catches ALL exceptions)
   - Middleware: `CorrelationIdMiddleware` — adds X-Correlation-ID to all requests
   - Utility: `ensure_session_cleanup()` — explicit cleanup if middleware fails
   - **Critical**: `finally` block guarantees `SESSION_CONTEXT.clear()`

3. **`app/schemas/request_validation.py`** (600+ lines)
   - Base schemas: `PaginationParams`, `SearchParams`, `DateRangeParams`
   - Auth schemas: `LoginRequest`, `ChangePasswordRequest`, `TokenRefreshRequest`
   - User schemas: `UserCreateRequest`, `UserUpdateRequest`, `BulkUserImportRequest`
   - Company schemas: `CompanyCreateRequest`, `CompanyUpdateRequest`
   - Role schemas: `RoleCreateRequest`, `RoleUpdateRequest`
   - Item schemas: `ItemCreateRequest`, `ItemUpdateRequest`, `BulkItemImportRequest`
   - Work order schemas: `WorkOrderCreateRequest`, `WorkOrderUpdateRequest`
   - Audit schemas: `AuditLogFilterRequest`, `ChangeRequestCreate`
   - Response schemas: `ErrorResponse`, `PaginatedResponse`
   - Decorator: `@validate_request(Schema)` — automatic validation + error conversion

## Phase 2: Integration with main.py

### Update FastAPI app initialization

**File**: `app/main.py`

```python
from fastapi import FastAPI
from app.middleware.error_handler_middleware import (
    CorrelationIdMiddleware,
    ErrorHandlerMiddleware,
)
from app.core.error_handler_unified import unified_error_handler

app = FastAPI()

# IMPORTANT: Order matters! Add middleware in reverse order
# Middleware executes BOTTOM-UP, so add innermost first

# 1. CorrelationIdMiddleware (innermost - runs first)
app.add_middleware(CorrelationIdMiddleware)

# 2. SessionContextMiddleware (if exists)
# app.add_middleware(SessionContextMiddleware)

# 3. ErrorHandlerMiddleware (outermost - catches all errors)
app.add_middleware(ErrorHandlerMiddleware)

# ... other middleware ...

# Include routers
app.include_router(users_router)
app.include_router(items_router)
# ... etc
```

## Phase 3: Route Handler Refactoring

### Before: Traditional try/except pattern

```python
# OLD: app/api/routes/users.py
@router.post("/users")
async def create_user(req: dict, current_user=Depends(get_current_user)):
    try:
        # Manual validation
        if not req.get("email"):
            return {"error": "Email required"}
        
        # Manual SQL building (VULNERABLE!)
        query = f"INSERT INTO dome_iam.users (email, name) VALUES ('{req['email']}', '{req['name']}')"
        result = await db.execute(query)
        
        return {"id": result.lastrowid}
    except Exception as e:
        logger.error(f"Error creating user: {e}")  # No correlation_id, no structure
        return {"error": str(e), "status": 500}  # Exposes internal details
    # BUG: SESSION_CONTEXT not cleaned up!
```

**Problems**:
- ❌ SQL injection vulnerability (f-string query)
- ❌ SESSION_CONTEXT not cleaned
- ❌ No correlation_id for tracking
- ❌ Error details exposed to client
- ❌ Unstructured logging
- ❌ No validation schema

### After: Unified error handler + schema validation

```python
# NEW: app/api/routes/users.py
from fastapi import APIRouter, Depends
from app.core.error_handler_unified import (
    unified_error_handler,
    ValidationError,
    BusinessLogicError,
)
from app.schemas.request_validation import (
    UserCreateRequest,
    validate_request,
    PaginationParams,
)
from app.database import SafeQuery
from starlette.requests import Request

router = APIRouter(prefix="/users", tags=["users"])


@router.post("/users")
@unified_error_handler  # Auto error handling + SESSION_CONTEXT cleanup
async def create_user(
    request: Request,
    req: UserCreateRequest,  # Auto validated, typed
    current_user=Depends(get_current_user),
):
    """Create new user with validation and error handling."""
    
    # Validation already done by Pydantic (req is typed UserCreateRequest)
    
    # Use SafeQuery for SQL injection protection
    query = SafeQuery(
        "INSERT INTO dome_iam.users (email, name, security_level) VALUES (?, ?, ?)",
        params=[req.email, f"{req.first_name} {req.last_name}", req.security_level],
    )
    
    try:
        result = await db.execute(query)
        return {
            "id": result.lastrowid,
            "email": req.email,
            "created_at": datetime.utcnow().isoformat(),
        }
    except IntegrityError as e:
        # Duplicate email
        raise ValidationError(
            message="Email already registered",
            detail=str(e),
            field="email",
            context={"email": req.email},
        )
    except Exception as e:
        # Unexpected error - @unified_error_handler catches and formats
        raise


@router.get("/users")
@unified_error_handler
async def list_users(
    request: Request,
    params: PaginationParams = Depends(),
    current_user=Depends(get_current_user),
):
    """List users with pagination."""
    
    # SafeQuery with parameterized WHERE
    query = SafeQuery(
        "SELECT * FROM dome_iam.users WHERE company_id = ? ORDER BY created_at DESC LIMIT ? OFFSET ?",
        params=[current_user.company_id, params.limit, params.skip],
    )
    
    users = await db.fetch_all(query)
    total = await db.fetch_one(
        SafeQuery("SELECT COUNT(*) as count FROM dome_iam.users WHERE company_id = ?",
                  params=[current_user.company_id])
    )
    
    return {
        "items": users,
        "total": total["count"],
        "skip": params.skip,
        "limit": params.limit,
    }
```

**Improvements**:
- ✅ Automatic validation via Pydantic schema
- ✅ Type hints work properly
- ✅ Parameterized SQL queries (no injection)
- ✅ SESSION_CONTEXT cleaned in finally block
- ✅ correlation_id auto-tracked
- ✅ Structured JSON logging
- ✅ Error codes for client handling
- ✅ PII masked in logs

## Phase 4: Bulk Route Refactoring (216 files)

### Auto-Migration Script

Python script to help with refactoring:

```python
# scripts/auto_migrate_routes.py
"""
Auto-migrate route files to use unified error handling.

Usage:
    python scripts/auto_migrate_routes.py --dry-run
    python scripts/auto_migrate_routes.py --apply
"""

import os
import re
import sys
from pathlib import Path
from typing import Tuple

def migrate_route_file(filepath: str, apply: bool = False) -> Tuple[str, bool]:
    """Migrate single route file. Returns (modified_content, changed)"""
    
    with open(filepath, 'r') as f:
        content = f.read()
    
    modified = content
    changed = False
    
    # 1. Add unified_error_handler import if not present
    if "from app.core.error_handler_unified import" not in modified:
        import_section = "from fastapi import"
        insert = "from app.core.error_handler_unified import unified_error_handler, ValidationError\n"
        if import_section in modified:
            modified = modified.replace(import_section, insert + import_section)
            changed = True
    
    # 2. Replace @router.get/@router.post patterns with @unified_error_handler
    # Before: @router.get("/users")
    # After:  @router.get("/users")
    #         @unified_error_handler
    pattern = r'(@router\.(get|post|put|delete|patch)\([^)]+\))(\s+async def)'
    replacement = r'\1\n@unified_error_handler\3'
    if re.search(pattern, modified):
        modified = re.sub(pattern, replacement, modified)
        changed = True
    
    # 3. Replace f-string SQL with SafeQuery
    # Before: f"WHERE user_id = '{user_id}'"
    # After: SafeQuery("WHERE user_id = ?", params=[user_id])
    # Note: This is complex and may need manual review
    
    # 4. Replace bare except with proper error handling
    # Before: except Exception as e:
    #             return {"error": str(e)}
    # After: except APIError:
    #             raise  # Let @unified_error_handler handle
    #         except Exception:
    #             raise  # Let @unified_error_handler handle
    
    if changed and apply:
        with open(filepath, 'w') as f:
            f.write(modified)
        return modified, True
    
    return modified, changed


def main():
    routes_dir = Path("app/api/routes")
    dry_run = "--dry-run" in sys.argv
    apply = "--apply" in sys.argv
    
    if not dry_run and not apply:
        print("Usage: python auto_migrate_routes.py [--dry-run|--apply]")
        sys.exit(1)
    
    py_files = list(routes_dir.glob("**/*.py"))
    print(f"Found {len(py_files)} route files")
    
    migrated = 0
    for filepath in py_files:
        _, changed = migrate_route_file(str(filepath), apply=apply)
        if changed:
            migrated += 1
            print(f"  ✓ {filepath.name}")
    
    print(f"\nMigrated {migrated}/{len(py_files)} files")
    if dry_run:
        print("(dry run - no files modified. Use --apply to write changes)")
```

### Manual Checklist per Route File

For each route file in `app/api/routes/`:

- [ ] Import `unified_error_handler`, `ValidationError`, `BusinessLogicError`, etc.
- [ ] Add `@unified_error_handler` decorator to all route handlers
- [ ] Remove manual try/except blocks (let decorator handle)
- [ ] Replace f-string SQL with `SafeQuery(query, params=[...])`
- [ ] Create Pydantic schema for request body if not exists
- [ ] Add type hints to all parameters
- [ ] Replace `return {"error": ...}` with `raise ValidationError(...)`
- [ ] Test route with both success and error cases
- [ ] Run `pytest app/tests/test_routes_<module>.py` to verify
- [ ] Commit individual file with message: "refactor: migrate <module> routes to unified error handling"

## Phase 5: Database SafeQuery Integration

### SafeQuery Class

Create `app/database/safe_query.py`:

```python
"""
SafeQuery: Parameterized SQL query builder (SQL injection protection).

Usage:
    query = SafeQuery("SELECT * FROM users WHERE id = ? AND company_id = ?",
                      params=[user_id, company_id])
    result = await db.fetch_one(query)
"""

class SafeQuery:
    def __init__(self, template: str, params: list = None):
        self.template = template
        self.params = params or []
    
    def compile(self):
        """Returns (template, params) tuple for driver"""
        return self.template, self.params
    
    def __str__(self):
        return f"SafeQuery(params={len(self.params)})"
```

### Migration Strategy

1. **Phase 5a** (Week 1): Audit all SQL queries in routes - identify f-string queries
2. **Phase 5b** (Week 2): Create SafeQuery for each identified query
3. **Phase 5c** (Week 3): Replace f-strings in route handlers
4. **Phase 5d** (Week 4): Create integration tests for SQL injection protection

**Priority**: Start with public/auth routes, then admin routes, then internal

## Testing Strategy

### Unit Tests

```python
# app/tests/test_error_handler_unified.py
def test_validation_error_format():
    error = ValidationError("Invalid email", field="email")
    assert error.status_code == 400
    assert error.error_code == ErrorCodeEnum.VALIDATION_FAILED
    assert "email" in error.context

def test_error_id_generation():
    error1 = ValidationError("Error 1")
    error2 = ValidationError("Error 2")
    assert error1.error_id != error2.error_id  # Unique

def test_pii_masking():
    from app.core.error_handler_unified import PiiMasker
    masked = PiiMasker.mask_dict(
        {"email": "john@example.com", "name": "John"},
        ["email"]
    )
    assert masked["email"] == "***MASKED***"
    assert masked["name"] == "John"
```

### Integration Tests

```python
# app/tests/test_routes_with_unified_handler.py
@pytest.mark.asyncio
async def test_create_user_validation_error(client):
    """Test ValidationError response format"""
    response = client.post("/users", json={"email": "invalid"})
    assert response.status_code == 400
    assert "error" in response.json()
    assert "id" in response.json()["error"]  # error_id present
    assert "correlation_id" in response.json()["error"]

@pytest.mark.asyncio
async def test_session_context_cleanup(client, mock_db):
    """Verify SESSION_CONTEXT is cleared after request"""
    response = client.get("/users")
    # Check that clear_dome_session_context was called
    assert mock_db.clear_dome_session_context.called
```

## Monitoring & Observability

### ELK Stack Integration

Errors are logged as structured JSON:

```json
{
  "timestamp": "2024-06-15T12:34:56.789Z",
  "level": "ERROR",
  "error_id": "1718463892150_a1b2c3d4",
  "error_code": "VALIDATION_FAILED",
  "status_code": 400,
  "message": "Invalid value for field 'email'",
  "endpoint": "POST /api/users",
  "user_id": "staff_123",
  "correlation_id": "req_abc123def456",
  "ip_address": "192.168.1.100",
  "context": {
    "field": "email",
    "pydantic_errors": ["value is not a valid email address"]
  }
}
```

### Kibana Queries

```
# Find all validation errors for specific endpoint
error_code: "VALIDATION_FAILED" AND endpoint: "POST /api/users"

# Find errors by user
user_id: "staff_123"

# Find errors in last hour by severity
status_code >= 500 AND @timestamp > now-1h
```

## Rollback Plan

If migration causes issues:

1. **Partial rollback**: Revert specific route files
   ```bash
   git checkout app/api/routes/<problematic_file>.py
   ```

2. **Full rollback**: Revert core changes
   ```bash
   git revert <commit_hash>
   ```

3. **Keep old and new side-by-side** (temporary):
   - Keep old route files as `_v27` suffix
   - Route both old and new to staging endpoints
   - Gradually migrate traffic

## Timeline

| Phase | Duration | Target |
|-------|----------|--------|
| 1. Core Infrastructure | Week 1 | ✅ Done |
| 2. main.py integration | 2 days | Week 2 |
| 3. Route refactoring | 4 weeks | 216 files |
| 4. Testing & QA | 1 week | 95%+ coverage |
| 5. Production deployment | 1 week | Full rollout |

## Success Criteria

- ✅ All 216 route files use `@unified_error_handler`
- ✅ SESSION_CONTEXT cleanup verified in all paths
- ✅ Error logging structured JSON in ELK
- ✅ 95%+ test coverage for error scenarios
- ✅ No SQL injection vulnerabilities in audited routes
- ✅ PII masked in all error logs
- ✅ correlation_id present in all responses
- ✅ Zero production errors related to cleanup

## References

- [FastAPI Error Handling](https://fastapi.tiangolo.com/tutorial/handling-errors/)
- [Pydantic Validation](https://docs.pydantic.dev/latest/concepts/validators/)
- [SQL Injection Prevention](https://owasp.org/www-community/attacks/SQL_Injection)
- [Structured Logging](https://www.kartar.net/2015/12/structured-logging/)
