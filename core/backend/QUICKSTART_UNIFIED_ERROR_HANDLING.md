# Quick Start: Unified Error Handling for PaverOS Backend

**Status**: Ready to integrate  
**Files Created**: 4 core modules + 1 migration guide  
**Estimated Integration Time**: 2-3 hours for main.py + basic routes

## 5-Minute Overview

### What You Get

1. **Centralized error handling** - No more scattered try/except blocks
2. **Automatic SESSION_CONTEXT cleanup** - Guaranteed in finally block
3. **Structured error logging** - JSON with correlation_id, user_id, endpoint
4. **SQL injection protection** - SafeQuery for all database queries
5. **PII masking** - Email, phone, SSN masked in logs automatically
6. **Client-friendly errors** - Error IDs for tracking, no internal details exposed

### Quick Example: Before vs. After

**BEFORE** (Current code - VULNERABLE):
```python
@router.post("/users")
async def create_user(req: dict, current_user=Depends(get_current_user)):
    try:
        # SQL INJECTION VULNERABILITY!
        query = f"INSERT INTO users (email) VALUES ('{req['email']}')"
        await db.execute(query)
        return {"success": True}
    except Exception as e:
        return {"error": str(e)}  # EXPOSES INTERNAL DETAILS
    # BUG: SESSION_CONTEXT never cleaned up!
```

**AFTER** (Using unified error handling):
```python
@router.post("/users")
@unified_error_handler  # Auto error handling + cleanup
async def create_user(request: Request, req: UserCreateRequest):
    # Validation already done by Pydantic ✓
    query = SafeQuery(  # SQL injection safe ✓
        "INSERT INTO users (email) VALUES (?)",
        params=[req.email]
    )
    await db.execute(query)
    return {"success": True}
    # SESSION_CONTEXT auto-cleaned in finally ✓
```

## Installation Steps

### Step 1: Copy Files

All files are already created. Ensure these exist:

```bash
# Core error handling
✓ app/core/error_handler_unified.py       (500 lines)

# Middleware
✓ app/middleware/error_handler_middleware.py  (150 lines)

# Schemas
✓ app/schemas/request_validation.py       (600+ lines)

# Database
✓ app/database/safe_query.py             (400 lines)

# Documentation
✓ MIGRATION.md                            (Refactoring guide)
✓ QUICKSTART_UNIFIED_ERROR_HANDLING.md   (This file)
```

### Step 2: Update main.py

**File**: `app/main.py`

```python
from fastapi import FastAPI
from fastapi.responses import JSONResponse
from starlette.requests import Request

# IMPORT ORDER MATTERS - Add these imports
from app.middleware.error_handler_middleware import (
    CorrelationIdMiddleware,
    ErrorHandlerMiddleware,
)

app = FastAPI(
    title="PaverOS Backend",
    description="Centralized error handling, SESSION_CONTEXT cleanup, SQL injection protection",
)

# ============= MIDDLEWARE SETUP =============
# Order matters: Add middleware in REVERSE order (innermost first)
# Middleware executes BOTTOM-UP, so first added = outermost = runs last

# 1. Add CorrelationIdMiddleware FIRST (innermost, runs first on request)
app.add_middleware(CorrelationIdMiddleware)

# 2. Keep existing SessionContextMiddleware if present
# app.add_middleware(SessionContextMiddleware)  # Already exists

# 3. Add ErrorHandlerMiddleware LAST (outermost, catches all errors)
app.add_middleware(ErrorHandlerMiddleware)

# ... rest of existing middleware ...

# ============= INCLUDE ROUTERS =============
# (existing code - no changes needed)
from app.api.routes import users, items, companies, work_orders
app.include_router(users.router)
app.include_router(items.router)
# ... etc
```

### Step 3: Test Integration

Run health check to verify middleware loads:

```bash
# Start backend
cd F:\PaverOS\GrupoPaver\core\backend
python -m uvicorn app.main:app --reload --port 8012

# Test in another terminal
curl -v http://localhost:8012/health
# Expected response:
# < HTTP/1.1 200 OK
# < x-correlation-id: 550e8400-e29b-41d4-a716-446655440000
# {
#   "status": "healthy",
#   "timestamp": "2024-06-15T12:34:56.789Z"
# }
```

## Usage Guide

### 1. Basic Route with Unified Error Handling

**File**: `app/api/routes/users.py`

```python
from fastapi import APIRouter, Depends
from starlette.requests import Request

from app.core.error_handler_unified import (
    unified_error_handler,
    ValidationError,
    BusinessLogicError,
    ResourceNotFoundError,
)
from app.schemas.request_validation import (
    UserCreateRequest,
    UserUpdateRequest,
    PaginationParams,
)
from app.database.safe_query import SafeQuery

router = APIRouter(prefix="/users", tags=["users"])


@router.post("/users", status_code=201)
@unified_error_handler  # Catches errors + cleans SESSION_CONTEXT
async def create_user(request: Request, req: UserCreateRequest):
    """
    Create new user.
    
    - Validation: Automatic via Pydantic (req: UserCreateRequest)
    - Errors: Caught and formatted by @unified_error_handler
    - Cleanup: SESSION_CONTEXT cleared in finally
    """
    
    # Check for duplicates (example)
    query = SafeQuery(
        "SELECT COUNT(*) as count FROM dome_iam.users WHERE email = ? AND company_id = ?",
        params=[req.email, request.state.company_id]
    )
    existing = await db.fetch_one(query)
    
    if existing["count"] > 0:
        # Raise ValidationError - will be caught and formatted
        raise ValidationError(
            message="Email already registered",
            field="email",
            context={"email": req.email}
        )
    
    # Insert new user (safe SQL)
    insert_query = SafeQuery(
        """
        INSERT INTO dome_iam.users 
        (email, first_name, last_name, security_level, company_id)
        VALUES (?, ?, ?, ?, ?)
        """,
        params=[
            req.email,
            req.first_name,
            req.last_name,
            req.security_level,
            request.state.company_id
        ]
    )
    
    result = await db.execute(insert_query)
    
    return {
        "id": result.lastrowid,
        "email": req.email,
        "first_name": req.first_name,
        "last_name": req.last_name,
    }


@router.get("/users/{user_id}")
@unified_error_handler
async def get_user(request: Request, user_id: int):
    """Get user by ID"""
    
    query = SafeQuery(
        "SELECT * FROM dome_iam.users WHERE user_id = ? AND company_id = ?",
        params=[user_id, request.state.company_id]
    )
    user = await db.fetch_one(query)
    
    if not user:
        # Raise ResourceNotFoundError - will return 404
        raise ResourceNotFoundError(
            resource_type="User",
            resource_id=user_id,
            context={"company_id": request.state.company_id}
        )
    
    return user


@router.put("/users/{user_id}")
@unified_error_handler
async def update_user(
    request: Request,
    user_id: int,
    req: UserUpdateRequest
):
    """Update user"""
    
    # Build UPDATE query dynamically
    from app.database.safe_query import UpdateBuilder
    
    builder = UpdateBuilder("dome_iam.users")
    
    if req.email:
        builder.set("email", req.email)
    if req.first_name:
        builder.set("first_name", req.first_name)
    if req.security_level:
        builder.set("security_level", req.security_level)
    
    builder.where("user_id", "=", user_id)
    builder.where("company_id", "=", request.state.company_id)
    
    query = builder.build()
    
    # Execute
    result = await db.execute(query)
    
    if result.rowcount == 0:
        raise ResourceNotFoundError("User", user_id)
    
    return {"success": True, "updated": result.rowcount}


@router.get("/users")
@unified_error_handler
async def list_users(
    request: Request,
    params: PaginationParams = Depends()
):
    """List users with pagination"""
    
    # Fetch users
    from app.database.safe_query import SelectBuilder
    
    query = (SelectBuilder("dome_iam.users")
             .select(["user_id", "email", "first_name", "last_name", "created_at"])
             .where("company_id", "=", request.state.company_id)
             .order_by("created_at", "DESC")
             .limit(params.limit)
             .offset(params.skip)
             .build())
    
    users = await db.fetch_all(query)
    
    # Count total
    count_query = SafeQuery(
        "SELECT COUNT(*) as total FROM dome_iam.users WHERE company_id = ?",
        params=[request.state.company_id]
    )
    count_result = await db.fetch_one(count_query)
    
    return {
        "items": users,
        "total": count_result["total"],
        "skip": params.skip,
        "limit": params.limit,
    }
```

### 2. Error Responses

When an error is raised, it's automatically caught and formatted:

```python
# Raise ValidationError → 400 response
raise ValidationError(
    message="Invalid email format",
    field="email",
    context={"provided": "not-an-email"}
)

# Response JSON:
{
  "error": {
    "id": "1718463892150_a1b2c3d4",
    "code": "VALIDATION_FAILED",
    "message": "Invalid email format",
    "status": 400,
    "timestamp": "2024-06-15T12:34:56.789Z",
    "correlation_id": "550e8400-e29b-41d4-a716-446655440000",
    "context": {
      "field": "email",
      "provided": "not-an-email"
    }
  }
}
```

### 3. PII Masking in Logs

Decorator automatically masks sensitive fields:

```python
from app.core.error_handler_unified import mask_pii

@mask_pii(['email', 'phone', 'ssn'])
async def process_employee(data: dict):
    # email, phone, ssn are masked in logged data
    logger.info(f"Processing employee: {data}")
    # Logs: {"email": "***MASKED***", "phone": "***MASKED***", ...}
```

### 4. SafeQuery Examples

**SELECT queries**:
```python
from app.database.safe_query import SafeQuery

# Simple SELECT
query = SafeQuery(
    "SELECT * FROM users WHERE id = ? AND is_active = ?",
    params=[123, True]
)

# Using SelectBuilder for complex queries
from app.database.safe_query import SelectBuilder

query = (SelectBuilder("users")
         .select(["id", "email", "name"])
         .where("company_id", "=", 10)
         .where("is_active", "=", True)
         .order_by("created_at", "DESC")
         .limit(100)
         .build())
```

**INSERT queries**:
```python
from app.database.safe_query import InsertBuilder

query = (InsertBuilder("users")
         .add_value("email", "john@example.com")
         .add_value("name", "John Doe")
         .add_value("company_id", 10)
         .build())
```

**UPDATE queries**:
```python
from app.database.safe_query import UpdateBuilder

query = (UpdateBuilder("users")
         .set("last_login", datetime.utcnow())
         .set("login_count", 42)
         .where("user_id", "=", 123)
         .where("company_id", "=", 10)
         .build())
```

## Testing Your Changes

### Unit Test Example

```python
# app/tests/test_users_with_unified_error_handler.py
import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


def test_create_user_success():
    """Test successful user creation"""
    response = client.post("/users", json={
        "username": "john.doe",
        "email": "john@example.com",
        "first_name": "John",
        "last_name": "Doe",
        "security_level": 2,
    })
    assert response.status_code == 201
    data = response.json()
    assert "id" in data
    assert data["email"] == "john@example.com"
    assert "X-Correlation-ID" in response.headers


def test_create_user_validation_error():
    """Test validation error response format"""
    response = client.post("/users", json={
        "username": "john",
        "email": "invalid-email",  # Invalid email format
        "first_name": "John",
    })
    assert response.status_code == 400
    error_data = response.json()
    assert "error" in error_data
    assert error_data["error"]["code"] == "VALIDATION_FAILED"
    assert "id" in error_data["error"]  # error_id present
    assert "correlation_id" in error_data["error"]
    assert "timestamp" in error_data["error"]


def test_create_user_duplicate_email():
    """Test duplicate email error"""
    # Create first user
    client.post("/users", json={
        "username": "john.doe",
        "email": "john@example.com",
        "first_name": "John",
        "last_name": "Doe",
    })
    
    # Try to create second user with same email
    response = client.post("/users", json={
        "username": "jane.doe",
        "email": "john@example.com",  # Duplicate
        "first_name": "Jane",
        "last_name": "Doe",
    })
    assert response.status_code == 400
    error_data = response.json()
    assert error_data["error"]["code"] == "VALIDATION_FAILED"
    assert "already registered" in error_data["error"]["message"]


def test_get_nonexistent_user():
    """Test 404 not found error"""
    response = client.get("/users/99999")
    assert response.status_code == 404
    error_data = response.json()
    assert error_data["error"]["code"] == "RESOURCE_NOT_FOUND"
    assert "id" in error_data["error"]
    assert "correlation_id" in error_data["error"]


def test_correlation_id_propagated():
    """Test correlation_id in response headers"""
    custom_correlation_id = "test_req_12345"
    response = client.get(
        "/users",
        headers={"X-Correlation-ID": custom_correlation_id}
    )
    assert response.headers["X-Correlation-ID"] == custom_correlation_id
```

### Run Tests

```bash
# Run all unified error handler tests
pytest app/tests/test_users_with_unified_error_handler.py -v

# Run with coverage
pytest app/tests/test_users_with_unified_error_handler.py --cov=app.core --cov-report=html
```

## Common Patterns

### Pattern 1: Validate Before Processing

```python
@unified_error_handler
async def approve_work_order(request: Request, req: ApprovalRequest):
    # Validate work order exists
    wo = await get_work_order(req.work_order_id)
    if not wo:
        raise ResourceNotFoundError("WorkOrder", req.work_order_id)
    
    # Validate current state allows approval
    if wo.status != "PENDING":
        raise BusinessLogicError(
            message="Can only approve pending work orders",
            reason="workflow_state_invalid",
            context={"current_status": wo.status}
        )
    
    # Validate user has permission
    if request.state.security_level < 3:
        raise AuthorizationError(
            message="Insufficient permissions to approve",
            required_level=3,
            user_level=request.state.security_level
        )
    
    # Process approval
    ...
```

### Pattern 2: Database Transaction with Error Handling

```python
@unified_error_handler
async def transfer_stock(request: Request, req: StockTransferRequest):
    try:
        # Start transaction
        async with db.transaction():
            # Check source has quantity
            query = SafeQuery(
                "SELECT quantity FROM stock WHERE sku = ? AND company_id = ? FOR UPDATE",
                params=[req.sku, request.state.company_id]
            )
            stock = await db.fetch_one(query)
            
            if not stock or stock["quantity"] < req.quantity:
                raise ValidationError(
                    message="Insufficient stock",
                    context={"requested": req.quantity, "available": stock["quantity"] if stock else 0}
                )
            
            # Deduct from source
            deduct_query = SafeQuery(
                "UPDATE stock SET quantity = quantity - ? WHERE sku = ? AND company_id = ?",
                params=[req.quantity, req.sku, request.state.company_id]
            )
            await db.execute(deduct_query)
            
            # Add to destination
            add_query = SafeQuery(
                "UPDATE stock SET quantity = quantity + ? WHERE sku = ? AND company_id = ?",
                params=[req.quantity, req.sku, req.destination_company_id]
            )
            await db.execute(add_query)
            
            # Log movement
            log_query = InsertBuilder("stock_movements").add_value(...).build()
            await db.execute(log_query)
            
            return {"success": True, "transferred": req.quantity}
    
    except SQLError as e:
        # Database error
        raise BusinessLogicError(
            message="Failed to transfer stock",
            detail=str(e),
            context={"sku": req.sku}
        )
```

### Pattern 3: External Service Call with Fallback

```python
@unified_error_handler
async def process_payment(request: Request, req: PaymentRequest):
    try:
        # Try payment gateway
        payment_result = await call_payment_service(req.amount, req.token)
        return payment_result
    
    except TimeoutError:
        raise ServiceUnavailableError(
            message="Payment service temporarily unavailable",
            service="payment_gateway",
            detail="Connection timeout after 30s"
        )
    
    except InvalidTokenError:
        raise ValidationError(
            message="Invalid payment token",
            field="token",
            context={"token_type": "credit_card"}
        )
```

## Monitoring & Debugging

### View Error Logs

Logs are structured JSON - easy to parse:

```bash
# Tail live error logs
tail -f app.log | grep ERROR | jq .

# Find all validation errors in last hour
cat app.log | jq 'select(.error_code == "VALIDATION_FAILED" and .timestamp > now-3600)' | head -20

# Find errors by user
cat app.log | jq 'select(.user_id == "staff_123")' | head -20

# Find errors by endpoint
cat app.log | jq 'select(.endpoint == "POST /api/users")' | head -20
```

### Correlation ID Tracking

Use correlation_id to trace full request:

```bash
# Find all logs for this request
CORR_ID="550e8400-e29b-41d4-a716-446655440000"
cat app.log | jq "select(.correlation_id == \"$CORR_ID\")"

# In CloudWatch/ELK:
# correlation_id: "550e8400-e29b-41d4-a716-446655440000"
```

## Troubleshooting

### Issue: SESSION_CONTEXT still leaking

**Symptom**: RLS violations showing data from other companies

**Solution**: Check middleware order in main.py - ErrorHandlerMiddleware must be outermost (added last)

```python
# ✗ WRONG ORDER (ErrorHandlerMiddleware first)
app.add_middleware(ErrorHandlerMiddleware)
app.add_middleware(SessionContextMiddleware)

# ✓ CORRECT ORDER (ErrorHandlerMiddleware last)
app.add_middleware(SessionContextMiddleware)
app.add_middleware(ErrorHandlerMiddleware)
```

### Issue: Pydantic validation not running

**Symptom**: Invalid data reaching route handler

**Solution**: Ensure route handler parameter is typed with schema:

```python
# ✗ WRONG (dict type - no validation)
async def create_user(req: dict):

# ✓ CORRECT (Pydantic schema - auto validation)
async def create_user(req: UserCreateRequest):
```

### Issue: SQL query failing with "?" placeholder

**Symptom**: `pyodbc.ProgrammingError: Invalid parameter marker`

**Solution**: SafeQuery must be compiled before execution:

```python
# ✗ WRONG (passing SafeQuery directly)
query = SafeQuery("SELECT * FROM users WHERE id = ?", params=[123])
result = await db.execute(query)  # ← fails

# ✓ CORRECT (compile first)
query = SafeQuery("SELECT * FROM users WHERE id = ?", params=[123])
template, params = query.compile()
result = await db.execute(template, params)
```

## Next Steps

1. **Update main.py** with middleware (5 min)
2. **Test health endpoint** (2 min)
3. **Refactor 1-2 route files** as pilot (30 min)
4. **Run unit tests** to verify (10 min)
5. **Full rollout** using MIGRATION.md (ongoing)

## References

- **Core module**: `app/core/error_handler_unified.py`
- **Middleware**: `app/middleware/error_handler_middleware.py`
- **Schemas**: `app/schemas/request_validation.py`
- **Safe SQL**: `app/database/safe_query.py`
- **Migration guide**: `MIGRATION.md`
- **This document**: `QUICKSTART_UNIFIED_ERROR_HANDLING.md`
