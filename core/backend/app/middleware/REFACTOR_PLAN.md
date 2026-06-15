# Middleware Stack Refactor Plan

## Overview

This document describes the refactoring of PaverOS's overly complex middleware stack (14+ undocumented layers with critical but fragile execution order) into a clean 3-layer architecture with explicit dependencies.

**Problem Statement:**
- Current middleware is added to `app.main.py:803-847` in an ad-hoc manner
- Execution order is CRITICAL but not documented:
  - SessionContextMiddleware MUST run before route handlers (RLS setup)
  - ErrorHandlerMiddleware MUST be outermost (catches all exceptions)
  - CSRF MUST run after SessionContext but before rate limiting
- No clear layer separation or dependency tracking
- Hard to add/remove/test middleware without breaking others
- Makes it impossible to understand request flow

**Solution: 3-Layer Architecture**
- **Layer 1 (INPUT):** Request sanitization & validation (fail-fast)
- **Layer 2 (AUTH):** Authentication, authorization, session context (RLS)
- **Layer 3 (OUTPUT):** Response handling, auditing, caching (side effects)

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│ HTTP Request Arrives                                        │
├─────────────────────────────────────────────────────────────┤
│ Layer 3 (OUTPUT)    ← ErrorHandlerMiddleware (outermost)   │
│  ↓                     Catches ALL exceptions               │
│                                                             │
│ Layer 3 (OUTPUT)    ← CacheMiddleware                       │
│  ↓                     Caches GET responses                 │
│                                                             │
│ Layer 3 (OUTPUT)    ← AuditMiddleware                       │
│  ↓                     Logs all requests                    │
│                                                             │
│ Layer 2 (AUTH)      ← CSRFMiddleware                        │
│  ↓                     Validates tokens                     │
│                                                             │
│ Layer 2 (AUTH)      ← SessionContextMiddleware (CRITICAL)   │
│  ↓                     Sets SQL SESSION_CONTEXT for RLS     │
│                                                             │
│ Layer 2 (AUTH)      ← AuthMiddleware                        │
│  ↓                     Extracts JWT claims                  │
│                                                             │
│ Layer 1 (INPUT)     ← RateLimitMiddleware (optional)        │
│  ↓                     Path-based rate limits               │
│                                                             │
│ Layer 1 (INPUT)     ← ValidateMiddleware                    │
│  ↓                     Checks Content-Type, size limits     │
│                                                             │
│ Layer 1 (INPUT)     ← SanitizeMiddleware (innermost)        │
│  ↓                     Removes control chars                │
│                                                             │
│ [Route Handler Executes with full RLS context]             │
│  ↓                                                          │
│ Response Propagates Back Through Layers                     │
│  (Audit logs response, ErrorHandler wraps exceptions)       │
└─────────────────────────────────────────────────────────────┘
```

### Execution Order (LIFO)

FastAPI/Starlette applies middleware in LIFO (Last In, First Out):
- **Last to register** = **first to dispatch** (outermost)
- **First to register** = **last to dispatch** (innermost)

Therefore, we register **in reverse order**:
1. OUTPUT layer first (ErrorHandlerMiddleware → CacheMiddleware → AuditMiddleware)
2. AUTH layer second (CSRFMiddleware → SessionContextMiddleware → AuthMiddleware)
3. INPUT layer last (ValidateMiddleware → SanitizeMiddleware)

---

## Layer Specifications

### Layer 1: INPUT (Request Preparation)

**Purpose:** Clean and validate incoming requests before authentication.
**Principle:** Fail fast on malformed input (don't waste CPU on auth/RLS if request is invalid)
**Side Effects:** None (read-only on request.state)

#### Middleware

##### SanitizeMiddleware
```python
Removes control characters from request body and headers.
- Target: JSON string fields, headers (X-Forwarded-For, User-Agent)
- Removes: NUL, VT, FF, SO, SI characters
- Logs: Warning if body is modified
- Does NOT modify Content-Length (caller's responsibility)
```

**Key Functions:**
- `_is_json()` — Check Content-Type
- `_sanitize_body()` — Remove control chars from decoded JSON
- `_sanitize_header()` — Remove control chars from header values

**Errors Passed to Next Layer:**
- JSONDecodeError (if body is malformed) → caught by ErrorHandlerMiddleware

---

##### ValidateMiddleware
```python
Validates request compliance with constraints.
- Content-Length ≤ MAX_BODY_SIZE (10 MB default)
- Content-Type header present for mutations (POST/PUT/PATCH)
- Content-Type = application/json (not form-data, xml, etc.)
- Request method is valid HTTP verb
```

**Key Functions:**
- `_validate_body_size()` — Check Content-Length header
- `_validate_content_type()` — Require application/json for mutations

**Returns:**
- **400 Bad Request** — Missing/invalid Content-Type
- **413 Payload Too Large** — Body exceeds limit
- **None** → Sets request.state.validated = True

**Side Effects:**
- request.state.validated = True (if passed)

---

### Layer 2: AUTH (Security Context Establishment)

**Purpose:** Authenticate user, establish security context for route handlers (RLS, tenant isolation).
**Principle:** Set all security state before route handler executes.
**Side Effects:** request.state.user, request.state.user_id, request.state.company_id, DATABASE SESSION_CONTEXT

**CRITICAL DEPENDENCY:** SessionContextMiddleware MUST run in this layer BEFORE route handlers execute.

#### Middleware

##### AuthMiddleware
```python
Extracts JWT token and populates security claims.
- Token source: httpOnly cookie (production) or Authorization header (Bearer)
- Claims extracted: user_id, email, company_id, security_level, role
- For public endpoints (no token): request.state.user = None (continues)
- For protected routes: get_current_user dependency raises 401
```

**Key Functions:**
- `_extract_token()` — Get token from cookie or header
- `_decode_token()` — Decode JWT (signature verification in real impl)

**Side Effects:**
- request.state.user = {decoded JWT claims}
- request.state.user_id = claims['user_id']
- request.state.company_id = claims['company_id']
- request.state.security_level = claims['security_level']

**Logs:**
- Debug: "user {email} authenticated"
- Warning: "invalid token" (doesn't block)

---

##### SessionContextMiddleware **[CRITICAL]**
```python
Sets SQL Server SESSION_CONTEXT for Row-Level Security (DOME SEC-05/06).

MUST RUN IN THIS LAYER before route handlers execute.
Failure to run here = RLS policies will not filter rows correctly.

Flow:
  1. Read request.state.user_id (set by AuthMiddleware)
  2. Call set_dome_session_context(user_id, company_id, security_level)
  3. Route handler executes → database.py uses SESSION_CONTEXT for RLS
  4. finally block: clear_dome_session_context()
```

**Key Integration Points:**
- Imports from `app.database` module:
  - `set_dome_session_context(user_id, company_id, security_level)`
  - `clear_dome_session_context()`
- These functions use ContextVar to propagate context to DB connection pool

**Side Effects:**
- Sets ContextVar in database module (thread-local)
- SQL Server SESSION_CONTEXT keys:
  - N'user_id' → user_id (string)
  - N'company_id' → company_id (string)
  - N'security_level' → security_level (int 1-5)
- Logs: "set context user_id=... company_id=..."

**Errors:**
- Logs warning if context setup fails (doesn't block request)
- Route handler then executes without RLS context (will fail if RLS policy depends on it)

---

##### CSRFMiddleware
```python
Validates CSRF tokens for mutation requests (POST, PUT, PATCH, DELETE).

Pattern: Double-submit token (token in cookie and header must match)

Token lifecycle (handled elsewhere, not in this middleware):
  1. Route endpoint GET /csrf-token:
     - Generate random token
     - Set as Set-Cookie: csrf-token=<value>
     - Return in response body
  2. Frontend stores token
  3. On mutation: Include X-CSRF-Token: <value> header
  4. This middleware validates: header token == cookie token
```

**Skips Validation For:**
- GET, HEAD, OPTIONS (no state change)
- /health, /auth/*, /api/auth/dev-login (public endpoints)
- Requests with Authorization header (API clients are exempt)

**Side Effects:**
- request.state.csrf_valid = True/False

**Returns:**
- **403 Forbidden** — Token mismatch or missing (for non-exempt mutations)
- Logs: "CSRF token mismatch"

---

### Layer 3: OUTPUT (Response Processing & Side Effects)

**Purpose:** Handle responses, log requests, catch errors.
**Principle:** Outermost layer, catches all exceptions, logs everything.
**Side Effects:** Exception handling, audit logging, response caching

#### Middleware

##### ErrorHandlerMiddleware **[OUTERMOST/CRITICAL]**
```python
Catches ALL unhandled exceptions and returns sanitized JSON.

MUST be applied first (last middleware added) so it's outermost in request chain.
If not outermost, exceptions from inner layers will bypass it.
```

**Transforms Exceptions:**
- SQL Server errors (code + message mapping) → user-friendly Spanish
  - 547 (CHECK) → "Dato no válido"
  - 2627 (UNIQUE) → "Registro ya existe"
  - 515 (NOT NULL) → "Falta campo obligatorio"
  - 1205 (LOCK TIMEOUT) → "Conflicto temporal, reintente" [transient]
  - 28709 (DISPATCHER THREAD) → "Sistema sobrecargado" [transient]
  - 701, 17300 (MEMORY/DISK) → [transient]
- Pydantic ValidationError → 422 with field errors
- ValueError → 400 Bad Request
- Generic Exception → 500 Internal Server Error

**Returns:**
```json
{
  "error": "Error Type",
  "detail": "User-friendly message (ES)",
  "support_code": "SUP-1718284927123",
  "transient": false
}
```

**Side Effects:**
- Logs FULL exception + traceback to `logger.error()` (for IT)
- Generates unique support_code for incident correlation
- Marks transient errors (client should retry)

**Key Functions:**
- `_generate_support_code()` — Timestamp-based unique ID
- `_extract_sql_error_code()` — Parse pyodbc exception
- `_transform_exception()` — Map exception → JSON response

---

##### AuditMiddleware
```python
Logs all requests for compliance and traceability.

Fields logged per request:
  - timestamp (ISO 8601, auto)
  - method, path, query_string
  - user_id (from request.state)
  - company_id (tenant)
  - status_code (response)
  - duration_ms (measured)
  - ip_address (X-Forwarded-For or remote)
  - user_agent (first 100 chars)
```

**Skips Logging For:**
- /health (liveness probe)
- /metrics (Prometheus)

**Side Effects:**
- Logs to `logging.getLogger("app.audit")`
- Sets response header: X-Response-Time: {duration_ms}

**Log Format:**
```
AUDIT | GET /api/dashboard | status=200 | duration=45.2ms | user=abc123... | company=comp-01 | ip=192.168.1.100 | ua=Mozilla/5.0...
```

**Integration:**
In production, configure audit logger to file/database:
```python
# settings.py
AUDIT_LOG = "logs/audit.log"
AUDIT_RETENTION = 90  # days

# logging.config.dictConfig
"app.audit": {
    "handlers": ["file", "database"],
    "level": "INFO",
}
```

---

##### CacheMiddleware
```python
Caches GET responses (optional, requires Redis).

Behavior:
  - Cache key: {method}:{path}:{query_string}
  - TTL: Respect Cache-Control: max-age header
  - Store: Redis
  - ETag: Compute from response fingerprint

Caches only:
  - GET requests
  - Status 200 responses
  - Non-authenticated endpoints (or per-user cache key)
  - Not in CACHE_EXEMPT_PATHS
```

**Skips Caching For:**
- /auth (session-sensitive)
- /api/me (user-dependent)
- /health (ephemeral)

**Side Effects:**
- Sets Cache-Control header (if not present)
- Sets ETag header

**Integration:**
Requires Redis configured in settings:
```python
REDIS_URL = "redis://localhost:6379/0"
```

**Note:** OPTIONAL middleware — can be disabled if Redis unavailable.

---

## Implementation Guide

### Step 1: Create MiddlewareStack Instance

In `app/main.py`:

```python
from app.middleware.middleware_stack import MiddlewareStack, MiddlewareLayer
from app.middleware.input_layer import SanitizeMiddleware, ValidateMiddleware
from app.middleware.auth_layer import AuthMiddleware, SessionContextMiddleware, CSRFMiddleware
from app.middleware.output_layer import ErrorHandlerMiddleware, AuditMiddleware, CacheMiddleware

app = FastAPI(...)

stack = MiddlewareStack()
```

### Step 2: Register Middleware

```python
# Layer 1 (INPUT)
stack.register(
    SanitizeMiddleware,
    MiddlewareLayer.INPUT,
    "sanitize",
    documentation="Remove control chars from request body/headers"
)

stack.register(
    ValidateMiddleware,
    MiddlewareLayer.INPUT,
    "validate",
    documentation="Check Content-Type, body size limits"
)

# Layer 2 (AUTH)
stack.register(
    AuthMiddleware,
    MiddlewareLayer.AUTH,
    "auth",
    documentation="Extract JWT token, populate request.state.user"
)

stack.register(
    SessionContextMiddleware,
    MiddlewareLayer.AUTH,
    "session_context",
    depends_on=["auth"],
    documentation="[CRITICAL] Set SQL SESSION_CONTEXT for RLS"
)

stack.register(
    CSRFMiddleware,
    MiddlewareLayer.AUTH,
    "csrf",
    depends_on=["session_context"],
    documentation="Validate CSRF tokens for mutations"
)

# Layer 3 (OUTPUT)
stack.register(
    ErrorHandlerMiddleware,
    MiddlewareLayer.OUTPUT,
    "error_handler",
    documentation="[CRITICAL] Catch all exceptions, return sanitized JSON"
)

stack.register(
    AuditMiddleware,
    MiddlewareLayer.OUTPUT,
    "audit",
    documentation="Log all requests for compliance/traceability"
)

stack.register(
    CacheMiddleware,
    MiddlewareLayer.OUTPUT,
    "cache",
    enabled=False,  # Optional, enable if Redis available
    documentation="Cache GET responses"
)

# Apply to FastAPI app
stack.apply(app)
```

### Step 3: Remove Old Middleware Code

Delete from `app/main.py` (lines 803-847):
```python
# ── DELETE THIS SECTION ──
app.add_middleware(CORSMiddleware, ...)
app.add_middleware(PathRateLimitMiddleware)
app.add_middleware(SecurityHeadersMiddleware)
app.add_middleware(CacheHeadersMiddleware)
app.add_middleware(SanitizeMiddleware)
# ... etc
```

Replace with:
```python
# ── NEW: 3-Layer Architecture ──
# See middleware_stack.py for detailed documentation
from app.middleware.middleware_stack import MiddlewareStack
stack = MiddlewareStack()
# ... register middleware (see Step 2 above)
stack.apply(app)
```

### Step 4: Test Dependency Order

Run the application and check logs:
```
INFO: ======================================================================
INFO: MIDDLEWARE EXECUTION PLAN
INFO: ======================================================================
INFO: 
INFO: Layer: OUTPUT
INFO: ──────────────────────────────────────────────────────────────────────
INFO:   error_handler
INFO:     [CRITICAL] Catch all exceptions, return sanitized JSON
INFO:   audit
INFO:     Log all requests for compliance/traceability
INFO:   cache
INFO:     Cache GET responses
...
```

---

## Migration Checklist

- [ ] Create `app/middleware/middleware_stack.py`
- [ ] Create `app/middleware/input_layer.py`
- [ ] Create `app/middleware/auth_layer.py`
- [ ] Create `app/middleware/output_layer.py`
- [ ] Update `app/main.py`: Replace old middleware code with MiddlewareStack
- [ ] Update `app/middleware/__init__.py`: Export new classes
- [ ] Test all endpoints:
  - [ ] Unauthenticated (GET /health)
  - [ ] Authenticated (GET /api/dashboard)
  - [ ] Mutation (POST /api/something with CSRF)
  - [ ] Invalid request (POST without Content-Type)
  - [ ] Large payload (>10MB)
  - [ ] SQL error (e.g., duplicate key)
- [ ] Verify SessionContextMiddleware logs "set context user_id=..."
- [ ] Verify ErrorHandlerMiddleware catches exceptions
- [ ] Verify AuditMiddleware logs all requests
- [ ] Run integration tests (no regression)
- [ ] Update CLAUDE.md documentation

---

## Testing

### Unit Tests

```python
# tests/test_middleware_stack.py
def test_middleware_stack_execution_order():
    stack = MiddlewareStack()
    stack.register(..., "a")
    stack.register(..., "b", depends_on=["a"])
    order = stack._compute_execution_order()
    assert order == ["a", "b"]

def test_circular_dependency_detection():
    stack = MiddlewareStack()
    stack.register(..., "a", depends_on=["b"])
    stack.register(..., "b", depends_on=["a"])
    with pytest.raises(ValueError, match="Circular"):
        stack._validate_dependencies()
```

### Integration Tests

```python
# tests/test_middleware_integration.py
@pytest.mark.asyncio
async def test_sanitize_removes_control_chars(client):
    response = client.post(
        "/api/test",
        json={"field": "test\x00value"},
        headers={"Content-Type": "application/json"}
    )
    # Verify control char removed

@pytest.mark.asyncio
async def test_session_context_sets_rls():
    # Verify SESSION_CONTEXT is set for authenticated requests
    # Verify RLS policies filter correctly

@pytest.mark.asyncio
async def test_error_handler_sanitizes_exceptions(client):
    response = client.get("/api/error")
    # Verify response doesn't contain traceback or raw SQL error
    assert "Support Code" in response.json()
```

---

## Monitoring & Observability

### Logs to Monitor

- **app.audit** — All requests (for compliance)
- **app.middleware.error_handler** — All exceptions (for IT)
- **app.middleware.session_context** — RLS context setup (for security)

### Metrics to Track

- Request count by path
- Response time distribution (via X-Response-Time header)
- Error rate by SQL error code
- RLS context setup time

### Alerts

- ErrorHandlerMiddleware error rate > 1% → investigate
- SessionContextMiddleware failures → RLS broken
- Audit log write delays → logging bottleneck

---

## Future Enhancements

1. **Rate Limiting Layer 1.5** — PathRateLimitMiddleware (between INPUT and AUTH)
2. **Compression Layer 3.5** — GzipMiddleware (before CacheMiddleware)
3. **Request ID Tracking** — X-Request-ID for distributed tracing
4. **Performance Profiling** — Measure time per layer
5. **Conditional Middleware** — Enable/disable per environment (dev/prod)
6. **Hot Reload** — Reload middleware without restart (in development)

---

## References

- **Middleware Ordering:** https://docs.starlette.io/middleware/
- **RLS (DOME SEC-05/06):** See `app/database.py`
- **JWT Authentication:** See `app/api/dependencies.py`
- **Error Handling:** See `app/middleware/error_handler.py` (existing implementation)
