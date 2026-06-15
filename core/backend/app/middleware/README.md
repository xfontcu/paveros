# Middleware Stack — 3-Layer Architecture

## Quick Reference

### Architecture

```
REQUEST → ErrorHandler (L3) → Audit (L3) → Cache (L3) → CSRF (L2)
       → SessionContext (L2) → Auth (L2) → Validate (L1)
       → Sanitize (L1) → ROUTE HANDLER
       (with RLS context set)
```

### Layer 1: INPUT
Clean & validate requests before auth. Fail-fast on malformed input.

| Middleware | Purpose | Returns |
|-----------|---------|---------|
| **SanitizeMiddleware** | Remove control chars (NUL, VT, FF) from body/headers | 200 or transformed body |
| **ValidateMiddleware** | Check Content-Type, body size (≤10 MB) | 400/413 if invalid |

### Layer 2: AUTH
Establish security context (user, RLS, tenant isolation).

| Middleware | Purpose | Returns | Side Effects |
|-----------|---------|---------|---|
| **AuthMiddleware** | Extract JWT token from cookie/header | 200 | request.state.user, request.state.user_id |
| **SessionContextMiddleware** ⚠️ | Set SQL SERVER SESSION_CONTEXT for RLS | 200 | ContextVar in database module |
| **CSRFMiddleware** | Validate CSRF tokens (double-submit) | 403 if invalid | request.state.csrf_valid |

⚠️ = CRITICAL: Must run before route handlers for RLS to work

### Layer 3: OUTPUT
Handle responses, log requests, catch errors.

| Middleware | Purpose | Returns | Side Effects |
|-----------|---------|---------|---|
| **ErrorHandlerMiddleware** ⚠️ | Catch ALL exceptions, return sanitized JSON | 400/500 + JSON | Logs full traceback, generates support_code |
| **AuditMiddleware** | Log all requests (compliance/traceability) | 200 | Logs to app.audit, sets X-Response-Time |
| **CacheMiddleware** | Cache GET responses (optional) | 200 cached | Sets ETag, Cache-Control |

⚠️ = CRITICAL: Must be outermost (first applied) to catch exceptions

---

## Usage

### 1. Register Middleware (in app/main.py)

```python
from app.middleware import MiddlewareStack, MiddlewareLayer
from app.middleware.input_layer import SanitizeMiddleware, ValidateMiddleware
from app.middleware.auth_layer import AuthMiddleware, SessionContextMiddleware, CSRFMiddleware
from app.middleware.output_layer import ErrorHandlerMiddleware, AuditMiddleware

stack = MiddlewareStack()

# Layer 1
stack.register(SanitizeMiddleware, MiddlewareLayer.INPUT, "sanitize")
stack.register(ValidateMiddleware, MiddlewareLayer.INPUT, "validate")

# Layer 2
stack.register(AuthMiddleware, MiddlewareLayer.AUTH, "auth")
stack.register(
    SessionContextMiddleware,
    MiddlewareLayer.AUTH,
    "session_context",
    depends_on=["auth"]
)
stack.register(
    CSRFMiddleware,
    MiddlewareLayer.AUTH,
    "csrf",
    depends_on=["session_context"]
)

# Layer 3
stack.register(ErrorHandlerMiddleware, MiddlewareLayer.OUTPUT, "error_handler")
stack.register(AuditMiddleware, MiddlewareLayer.OUTPUT, "audit")

stack.apply(app)
```

### 2. Access Security Context in Route Handler

```python
from fastapi import Request

@app.get("/api/dashboard")
async def get_dashboard(request: Request):
    user_id = request.state.user_id        # Set by AuthMiddleware
    company_id = request.state.company_id  # Set by AuthMiddleware
    # SQL queries now use SESSION_CONTEXT for RLS filtering
```

### 3. Disable Middleware Conditionally

```python
# Disable caching in development
if ENVIRONMENT == "development":
    stack.disable("cache")

stack.apply(app)
```

---

## Request Flow Example

### Authenticated Request to /api/data

```
1. HTTP POST /api/data
   ↓
2. ErrorHandlerMiddleware.dispatch()
   │ try: call_next()
   ├─→ 3. AuditMiddleware.dispatch()
   │   │ start_time = now
   │   ├─→ 4. CacheMiddleware.dispatch()
   │   │   ├─→ 5. CSRFMiddleware.dispatch()
   │   │   │   │ Check X-CSRF-Token header
   │   │   │   ├─→ 6. SessionContextMiddleware.dispatch()
   │   │   │   │   │ Call set_dome_session_context()
   │   │   │   │   ├─→ 7. AuthMiddleware.dispatch()
   │   │   │   │   │   │ Extract JWT, set request.state.user
   │   │   │   │   │   ├─→ 8. ValidateMiddleware.dispatch()
   │   │   │   │   │   │   │ Check Content-Type
   │   │   │   │   │   │   ├─→ 9. SanitizeMiddleware.dispatch()
   │   │   │   │   │   │   │   │ Remove control chars from body
   │   │   │   │   │   │   │   ├─→ 10. ROUTE HANDLER
   │   │   │   │   │   │   │   │    async def create_data(request):
   │   │   │   │   │   │   │   │    user_id = request.state.user_id  ✓
   │   │   │   │   │   │   │   │    # RLS active: SESSION_CONTEXT set
   │   │   │   │   │   │   │   │
   │   │   │   │   │   │   │   │    # Query database
   │   │   │   │   │   │   │   │    data = db.query(Data).filter(...).all()
   │   │   │   │   │   │   │   │    # RLS policy applies:
   │   │   │   │   │   │   │   │    # WHERE company_id = SESSION_CONTEXT(N'company_id')
   │   │   │   │   │   │   │   │
   │   │   │   │   │   │   │   │    return {"status": "ok"}
   │   │   │   │   │   │   │   │
   │   │   │   │   │   │   │   ←─ Response: {"status": "ok"}, status=200
   │   │   │   │   │   │   │
   │   │   │   │   │   │   ←─ Response propagates back
   │   │   │   │   │   │
   │   │   │   │   │   finally: clear_dome_session_context()
   │   │   │   │   │
   │   │   │   │   ←─ Response
   │   │   │   │
   │   │   │   ←─ Response
   │   │   │
   │   │   ←─ Response
   │   │
   │   finally: duration_ms = (now - start_time) * 1000
   │   Log: "AUDIT | POST /api/data | status=200 | duration=42.5ms | user=abc... | company=..."
   │   Set header: X-Response-Time: 42.5
   │
   ←─ Response
 except Exception as e:
   │ Log: "ErrorHandlerMiddleware: Support Code: SUP-1234567890"
   │ Log: "Exception: ValueError: ..."
   │ Log: "Traceback: ..."
   │
   │ Return: {
   │   "error": "Bad Request",
   │   "detail": "User-friendly message",
   │   "support_code": "SUP-1234567890"
   │ }, status=400

HTTP 200 OK
X-Response-Time: 42.5
{
  "status": "ok"
}
```

---

## Testing

### Unit Test: Middleware Order

```python
def test_middleware_execution_order():
    stack = MiddlewareStack()
    stack.register(AuthMiddleware, MiddlewareLayer.AUTH, "auth")
    stack.register(
        SessionContextMiddleware,
        MiddlewareLayer.AUTH,
        "session_context",
        depends_on=["auth"]
    )
    order = stack._compute_execution_order()
    assert order.index("auth") < order.index("session_context")
```

### Integration Test: RLS Context

```python
@pytest.mark.asyncio
async def test_session_context_sets_rls(client):
    response = client.get(
        "/api/data",
        headers={"Authorization": "Bearer valid_token"}
    )
    assert response.status_code == 200
    # Verify rows are filtered by company_id (RLS applied)
```

### Integration Test: Error Handling

```python
def test_error_handler_catches_exceptions(client):
    response = client.get("/api/endpoint-that-errors")
    
    assert response.status_code == 500
    body = response.json()
    assert "support_code" in body
    assert "detail" in body
    assert "Traceback" not in str(body)  # No sensitive info
```

---

## Monitoring

### Logs to Watch

**app.audit** — All requests
```
AUDIT | GET /api/dashboard | status=200 | duration=45.2ms | user=abc123... | company=comp-01
```

**app.middleware.session_context** — RLS setup
```
SessionContextMiddleware: set context user_id=abc123... company_id=comp-01
```

**app.middleware.error_handler** — Exceptions
```
ErrorHandlerMiddleware: POST /api/data
Support Code: SUP-1718284927123
Exception: ValueError: ...
Traceback: ...
```

### Headers to Check

- **X-Response-Time** — Set by AuditMiddleware (request duration in ms)
- **X-CSRF-Token** — Required for mutations (sent by frontend in request)
- **X-Forwarded-For** — Client IP (set by load balancer)

---

## Troubleshooting

### Problem: "CSRF token mismatch" on every POST

**Cause:** Frontend not including X-CSRF-Token header
**Solution:** Ensure frontend calls GET /csrf-token first, stores token in cookie and state

### Problem: RLS policies not filtering rows

**Cause:** SessionContextMiddleware didn't run or failed silently
**Solution:** Check logs for "set context" message. Verify request.state.user_id is populated.

### Problem: "Payload Too Large" on valid request

**Cause:** Request body exceeds 10 MB default
**Solution:** Increase MAX_BODY_SIZE in ValidateMiddleware constructor, or stream large uploads

### Problem: Authentication works but JWT claims missing

**Cause:** AuthMiddleware couldn't decode JWT
**Solution:** Verify JWT is valid, check secret_key matches, enable logging to see decode error

### Problem: Exceptions not being caught

**Cause:** ErrorHandlerMiddleware not outermost (not applied first)
**Solution:** Verify ErrorHandlerMiddleware is registered LAST (applied first in LIFO order)

---

## Files

| File | Purpose |
|------|---------|
| **middleware_stack.py** | MiddlewareStack orchestrator + dependency validation |
| **input_layer.py** | SanitizeMiddleware, ValidateMiddleware |
| **auth_layer.py** | AuthMiddleware, SessionContextMiddleware, CSRFMiddleware |
| **output_layer.py** | ErrorHandlerMiddleware, AuditMiddleware, CacheMiddleware |
| **REFACTOR_PLAN.md** | Detailed architecture, implementation guide, testing |
| **INTEGRATION_EXAMPLE.py** | Complete example setup_middleware_stack() function |
| **README.md** | This file |

---

## Related Documentation

- **RLS Implementation:** See `app/database.py` (set_dome_session_context)
- **JWT Authentication:** See `app/api/dependencies.py` (get_current_user)
- **Error Handling:** See `app/middleware/error_handler.py` (existing implementation)
- **Architecture:** See `REFACTOR_PLAN.md` (detailed design document)

---

## Questions?

- How do I add a new middleware? → Register it with MiddlewareStack.register()
- How do I check execution order? → Look at logs when app starts ("MIDDLEWARE EXECUTION PLAN")
- How do I test middleware? → See REFACTOR_PLAN.md "Testing" section
- How do I monitor middleware? → Check X-Response-Time header and app.audit log
