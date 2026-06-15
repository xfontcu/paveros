# PaverOS Backend - Unified Error Handling Documentation

> **Quick Links**: 
> - **Getting Started?** → [`QUICKSTART_UNIFIED_ERROR_HANDLING.md`](#quickstart)
> - **Need to Refactor Routes?** → [`MIGRATION.md`](#migration)
> - **Want Details?** → [`IMPLEMENTATION_SUMMARY.md`](#summary)
> - **Looking at Code?** → [Core Modules](#modules)

---

## Overview

Complete centralized error handling system for PaverOS backend with:

- ✅ SESSION_CONTEXT cleanup guarantee
- ✅ Structured JSON logging with correlation_id
- ✅ SQL injection protection (SafeQuery)
- ✅ PII masking in logs
- ✅ Automatic request validation
- ✅ Unique error tracking

**Status**: Production-ready, waiting for integration with main.py

---

## Core Modules

### 1. `app/core/error_handler_unified.py` (500 lines)

**Main error handling module** - Core of the system.

**Key Classes**:
- `APIError` - Base class for all API errors
- `ValidationError` (400)
- `AuthenticationError` (401)
- `AuthorizationError` (403)
- `BusinessLogicError` (422)
- `ResourceNotFoundError` (404)

**Key Decorators**:
- `@unified_error_handler` - Auto error handling + SESSION_CONTEXT cleanup
- `@mask_pii(['email', 'phone', 'ssn'])` - PII masking in logs

**Key Classes**:
- `ErrorLogger` - Structured JSON logging
- `PiiMasker` - PII field masking
- `ErrorCodeEnum` - Standardized error codes (20+ codes)

**Usage**:
```python
from app.core.error_handler_unified import (
    unified_error_handler,
    ValidationError,
    APIError,
)

@router.post("/users")
@unified_error_handler  # One decorator handles it all!
async def create_user(request: Request, req: UserCreateRequest):
    # Validation: automatic (Pydantic)
    # Errors: caught and formatted automatically
    # Logging: structured JSON with correlation_id
    # Cleanup: SESSION_CONTEXT cleared in finally
    pass
```

---

### 2. `app/middleware/error_handler_middleware.py` (150 lines)

**Global middleware** for error handling and SESSION_CONTEXT cleanup.

**Key Classes**:
- `ErrorHandlerMiddleware` - Catches ALL exceptions
- `CorrelationIdMiddleware` - Adds request ID tracking

**Critical Feature**: 
```python
finally:
    # GUARANTEES SESSION_CONTEXT cleanup
    clear_dome_session_context()
```

**Setup in main.py**:
```python
from app.middleware.error_handler_middleware import (
    ErrorHandlerMiddleware,
    CorrelationIdMiddleware,
)

app.add_middleware(CorrelationIdMiddleware)
app.add_middleware(ErrorHandlerMiddleware)  # Must be last!
```

---

### 3. `app/schemas/request_validation.py` (600+ lines)

**Pydantic schemas** for automatic request validation.

**Included Schemas** (50+):
- `PaginationParams`, `SearchParams`, `DateRangeParams`
- `LoginRequest`, `ChangePasswordRequest`, `TokenRefreshRequest`
- `UserCreateRequest`, `UserUpdateRequest`, `BulkUserImportRequest`
- `CompanyCreateRequest`, `CompanyUpdateRequest`
- `RoleCreateRequest`, `RoleUpdateRequest`
- `ItemCreateRequest`, `ItemUpdateRequest`, `BulkItemImportRequest`
- `WorkOrderCreateRequest`, `WorkOrderUpdateRequest`
- And more...

**Usage**:
```python
from app.schemas.request_validation import UserCreateRequest

@router.post("/users")
async def create_user(req: UserCreateRequest):  # Auto validated!
    # req.email is validated EmailStr
    # req.security_level is validated int(1-5)
    # Invalid data → automatic 400 error
    pass
```

---

### 4. `app/database/safe_query.py` (400 lines)

**SQL injection protection** via parameterized queries.

**Key Classes**:
- `SafeQuery` - Parameterized SQL query builder
- `SelectBuilder` - Fluent builder for SELECT
- `InsertBuilder` - Fluent builder for INSERT
- `UpdateBuilder` - Fluent builder for UPDATE

**Usage**:
```python
from app.database.safe_query import SafeQuery, SelectBuilder, UpdateBuilder

# Simple query
query = SafeQuery(
    "SELECT * FROM users WHERE id = ? AND company_id = ?",
    params=[user_id, company_id]
)

# Using builder
query = (SelectBuilder("users")
         .select(["id", "email"])
         .where("company_id", "=", 10)
         .order_by("created_at", "DESC")
         .limit(100)
         .build())

# Execute
result = await db.fetch_one(query)  # Safe!
```

**Protection Against**:
- SQL injection (parameterized only)
- Format string attacks
- String concatenation attacks
- Parameter type errors
- Quote escaping issues

---

## Documentation Files

<a name="quickstart"></a>

### `QUICKSTART_UNIFIED_ERROR_HANDLING.md` (Recommended starting point)

**For**: Developers getting started with unified error handling

**Includes**:
- 5-minute overview
- Installation steps (main.py setup)
- Usage examples for common patterns
- Testing examples
- Common patterns (validation, transactions, external services)
- Troubleshooting guide
- Next steps

**Start here if**: You want to understand and implement unified error handling

---

<a name="migration"></a>

### `MIGRATION.md` (For refactoring routes)

**For**: Refactoring existing routes to use unified error handling

**Includes**:
- Phase-by-phase migration strategy
- Before/after code examples
- Auto-migration script template
- Manual checklist per file
- Database SafeQuery integration
- Testing strategy
- Timeline (5 phases, 7-8 weeks)
- Success criteria

**Start here if**: You need to refactor 216 route files

---

<a name="summary"></a>

### `IMPLEMENTATION_SUMMARY.md` (Comprehensive reference)

**For**: Understanding the complete system

**Includes**:
- All features explained
- Code examples (simple, complex, advanced)
- Integration checklist
- Testing strategy
- Monitoring & observability
- Rollback procedures
- FAQ
- Success metrics

**Start here if**: You want deep understanding and reference material

---

## Quick Reference

### Error Response Format

All errors follow this format:

```json
{
  "error": {
    "id": "1718463892150_a1b2c3d4",
    "code": "VALIDATION_FAILED",
    "message": "Invalid value for field 'email'",
    "status": 400,
    "timestamp": "2024-06-15T12:34:56.789Z",
    "correlation_id": "550e8400-e29b-41d4-a716-446655440000",
    "context": {
      "field": "email",
      "pydantic_errors": ["value is not a valid email address"]
    }
  }
}
```

### Error Codes

| Code | Status | When | How to Use |
|------|--------|------|-----------|
| `VALIDATION_FAILED` | 400 | Invalid data format | `raise ValidationError(...)` |
| `AUTHENTICATION_FAILED` | 401 | Auth failed | `raise AuthenticationError(...)` |
| `AUTHORIZATION_FAILED` | 403 | No permission | `raise AuthorizationError(...)` |
| `BUSINESS_RULE_VIOLATION` | 422 | Business rule broken | `raise BusinessLogicError(...)` |
| `RESOURCE_NOT_FOUND` | 404 | Resource missing | `raise ResourceNotFoundError(...)` |
| `INTERNAL_SERVER_ERROR` | 500 | Unexpected error | Raised automatically |

### HTTP Status Codes

| Status | Error Class | When |
|--------|------------|------|
| 400 | `ValidationError` | Bad request data |
| 401 | `AuthenticationError` | Not authenticated |
| 403 | `AuthorizationError` | Not authorized |
| 404 | `ResourceNotFoundError` | Resource doesn't exist |
| 422 | `BusinessLogicError` | Business rule violated |
| 500 | `APIError` | Unexpected error |

---

## Integration Steps

### Step 1: Setup Middleware (30 minutes)

```python
# app/main.py
from app.middleware.error_handler_middleware import (
    CorrelationIdMiddleware,
    ErrorHandlerMiddleware,
)

app.add_middleware(CorrelationIdMiddleware)
app.add_middleware(ErrorHandlerMiddleware)  # Last!
```

### Step 2: Test Health Check (5 minutes)

```bash
# Start backend
python -m uvicorn app.main:app --reload --port 8012

# Test correlation_id header
curl -v http://localhost:8012/health
# Should see: X-Correlation-ID: ...
```

### Step 3: Refactor First Route (30-60 minutes)

```python
# Before: Old try/except with f-string SQL
@router.post("/users")
async def create_user(req: dict):
    try:
        query = f"INSERT INTO users (email) VALUES ('{req['email']}')"
        await db.execute(query)
        return {"success": True}
    except Exception as e:
        return {"error": str(e)}

# After: Unified error handling with SafeQuery
@router.post("/users")
@unified_error_handler
async def create_user(request: Request, req: UserCreateRequest):
    query = SafeQuery(
        "INSERT INTO users (email) VALUES (?)",
        params=[req.email]
    )
    await db.execute(query)
    return {"success": True}
```

### Step 4: Run Tests (10 minutes)

```bash
pytest app/tests/test_unified_error_handler.py -v
pytest app/api/routes/test_users.py -v
```

### Step 5: Deploy (Gradual rollout)

- Deploy to dev environment
- Deploy to staging
- Monitor error logs
- Deploy to production

---

## File Locations

```
F:\PaverOS\GrupoPaver\core\backend\

├── app/
│   ├── core/
│   │   └── error_handler_unified.py       ← Core module
│   ├── middleware/
│   │   └── error_handler_middleware.py    ← Global middleware
│   ├── schemas/
│   │   └── request_validation.py          ← Request schemas
│   ├── database/
│   │   └── safe_query.py                  ← SQL protection
│   └── tests/
│       └── test_unified_error_handler.py  ← Tests
│
├── QUICKSTART_UNIFIED_ERROR_HANDLING.md   ← START HERE
├── MIGRATION.md                           ← For refactoring
├── IMPLEMENTATION_SUMMARY.md              ← Full reference
└── ERROR_HANDLING_README.md               ← This file
```

---

## Common Tasks

### Task 1: Add Unified Error Handling to a Route

1. Import error classes: `from app.core.error_handler_unified import ...`
2. Add decorator: `@unified_error_handler`
3. Import schema: `from app.schemas.request_validation import ...`
4. Update parameter: `req: YourSchema` (not `req: dict`)
5. Replace SQL: `SafeQuery(...)` instead of f-strings
6. Raise errors: `raise ValidationError(...)` instead of `return {"error": ...}`
7. Test: `pytest app/tests/...`

**Time: 30-60 minutes per route**

### Task 2: Create New Endpoint

1. Create Pydantic schema in `app/schemas/request_validation.py`
2. Create route handler with `@unified_error_handler`
3. Use SafeQuery for database access
4. Raise errors using error classes
5. Write tests using `test_unified_error_handler.py` as template
6. Done! Error handling and validation automatic

**Time: 15-30 minutes per endpoint**

### Task 3: Debug an Error

1. Find correlation_id in response
2. Search logs: `correlation_id: "550e8400..."`
3. View all logs for that request
4. See error_code, error_id, message, context
5. Find root cause in context

**Time: 2-5 minutes per error**

---

## Key Benefits

| Benefit | Before | After |
|---------|--------|-------|
| **Error Handling** | Scattered try/except | Centralized @decorator |
| **SESSION_CONTEXT** | Often leaked | Guaranteed cleanup |
| **SQL Injection** | f-string vulnerable | SafeQuery safe |
| **Validation** | Manual checks | Automatic Pydantic |
| **Logging** | Unstructured text | Structured JSON |
| **Correlation** | No tracking | correlation_id |
| **PII Masking** | Not done | Automatic |
| **Error Codes** | Random strings | Standardized enum |
| **Client Errors** | Exposed internals | Safe messages |
| **Error ID** | None | Unique per error |

---

## Testing

### Run All Tests

```bash
# Core error handler tests
pytest app/tests/test_unified_error_handler.py -v

# With coverage report
pytest app/tests/ --cov=app.core --cov=app.middleware --cov-report=html

# Run specific test
pytest app/tests/test_unified_error_handler.py::TestAPIError::test_create_basic_error -v
```

### Test Results

Expected: 40+ tests, 95%+ coverage, all passing

```
test_create_basic_error PASSED                    [ 2%]
test_error_with_context PASSED                    [ 5%]
test_error_id_unique PASSED                       [ 7%]
...
========================= 40 passed in 2.34s =========================
```

---

## Support

### Documentation

- **Quick start**: See [`QUICKSTART_UNIFIED_ERROR_HANDLING.md`](#quickstart)
- **Refactoring**: See [`MIGRATION.md`](#migration)
- **Deep dive**: See [`IMPLEMENTATION_SUMMARY.md`](#summary)
- **Module details**: Check docstrings in source files

### Troubleshooting

**Problem**: SESSION_CONTEXT leaking → RLS violations

**Solution**: Check middleware order in main.py (ErrorHandlerMiddleware must be added last)

---

**Problem**: Validation not working

**Solution**: Ensure parameter is typed with Pydantic schema, not dict

---

**Problem**: SQL errors with ?

**Solution**: Call `query.compile()` before execution

---

### Need More Help?

1. Check docstrings in source code
2. Review code examples in QUICKSTART
3. Look at test file for usage patterns
4. Check MIGRATION guide for refactoring help

---

## Status & Timeline

| Phase | Status | Time |
|-------|--------|------|
| ✅ Core modules ready | Complete | N/A |
| ✅ Tests written | Complete | N/A |
| ✅ Documentation | Complete | N/A |
| ⏳ main.py integration | Pending | 2-3 hours |
| ⏳ Pilot routes (1-2) | Pending | 4-6 hours |
| ⏳ Full rollout (216) | Pending | 4 weeks |

**Ready for immediate integration!**

---

## Quick Start (TL;DR)

1. Read [`QUICKSTART_UNIFIED_ERROR_HANDLING.md`](QUICKSTART_UNIFIED_ERROR_HANDLING.md) (15 minutes)
2. Update `app/main.py` with middleware (5 minutes)
3. Test health endpoint (2 minutes)
4. Refactor 1 route as pilot (30 minutes)
5. Run tests (5 minutes)
6. Deploy to staging (5 minutes)
7. Monitor logs (ongoing)

**Total: ~1 hour to get started**

---

**Version**: 1.0 (Production Ready)  
**Last Updated**: 2024-06-15  
**Status**: ✅ All Files Generated & Ready

