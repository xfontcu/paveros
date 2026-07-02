# PHASE 2 — Decoradores Requeridos para API Dies Endpoints

**Objetivo:** Especificar decoradores necesarios para validación, rate limiting, auditoría y error handling.

**Status:** Pseudocode completo, listo para implementación Sonnet.

**Fecha:** 2026-07-02

---

## 📋 Tabla Contenidos

1. **@catch_api_errors** — Manejo uniforme de excepciones (ya existe)
2. **@require_permission** — Validación de permisos (ya existe)
3. **@require_security_level** — Niveles de seguridad jerárquicos (ya existe)
4. **@rate_limit** — Rate limiting dinámico (NUEVO - agregar)
5. **@log_action** — Auditoría automática (NUEVO - agregar)
6. **Stack de Decoradores** — Orden correcto en cada endpoint

---

## 🎯 1. @catch_api_errors (EXISTENTE)

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/app/api/error_handler_fixed.py`

**Propósito:** Captura TODAS las excepciones, mapea a HTTP status codes, logs seguros.

### Uso

```python
@router.get("/dies/stats")
@catch_api_errors  # ← Debe ser el primero (más cercano al endpoint)
async def get_dies_stats(...):
    """..."""
    pass
```

### Comportamiento

| Excepción | HTTP Status | Respuesta |
|-----------|-------------|----------|
| `DataValidationError` | 400 | Bad Request |
| `BusinessLogicError` | 422 | Unprocessable Entity |
| `WorkflowStateError` | 422 | Unprocessable Entity |
| `ApprovalRequired` | 422 | Unprocessable Entity |
| `AuthorizationError` | 403 | Forbidden |
| `RLSViolation` | 403 | Forbidden |
| `SecurityLevelInsufficient` | 403 | Forbidden |
| `ResourceNotFoundError` | 404 | Not Found |
| `DependencyFailureError` | 503 | Service Unavailable |
| `NetworkFailureError` | 503 | Service Unavailable |
| `DatabaseFailureError` | 503 | Service Unavailable |
| `FileIOError` | 503 | Service Unavailable |
| Generic `Exception` | 500 | Internal Server Error |

### Ejemplo Response

```json
{
  "error": true,
  "status": 422,
  "message": "Invalid transition: active → design",
  "code": "WORKFLOW_STATE_ERROR",
  "context": {
    "current_state": "active",
    "requested_state": "design",
    "valid_transitions": ["maintenance", "retired", "scrapped"]
  },
  "timestamp": "2026-07-02T14:35:27Z"
}
```

---

## 🔐 2. @require_permission (EXISTENTE)

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/app/api/dependencies.py`

**Propósito:** Valida que usuario tiene permiso específico (revalida contra BD en cada request).

### Uso

```python
@router.post("/dies/{id}/clone")
@catch_api_errors
@require_permission("gmao.write")  # ← Valida permiso antes de endpoint
async def clone_die(
    id: UUID,
    request: DieCloneRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),  # ← Inyectado por require_permission
) -> DieCloneResponse:
    """..."""
    pass
```

### Permisos Requeridos (por endpoint)

| Endpoint | Permiso | Descripción |
|----------|---------|-------------|
| `GET /dies/stats` | `gmao.read` | Lectura de troqueles |
| `GET /dies/{id}/wear-status` | `gmao.read` | Lectura de datos |
| `GET /dies/{id}/cost-summary` | `gmao.read` | Lectura de datos |
| `POST /dies/{id}/clone` | `gmao.write` | Escritura (crear nuevo) |
| `POST /dies/{id}/status-transition` | `gmao.write` | Escritura (cambiar estado) |
| `PUT /dies/{id}/maintenance-plan` | `gmao.write` | Escritura (actualizar plan) |

### Bypass: Security Level >= 6 (DEITY)

```python
async def _checker(current_user: dict = Depends(get_current_user)) -> dict:
    # L6 Dios: bypass total
    if current_user.get("security_level", 0) >= 6:
        return current_user  # ← Pasa sin validar permiso
    
    user_perms = current_user.get("permissions", [])
    if permission not in user_perms:
        raise HTTPException(
            status_code=403,
            detail=f"Permisos insuficientes: requiere '{permission}'"
        )
    return current_user
```

---

## 📊 3. @require_security_level (EXISTENTE)

**Ubicación:** `/F/PaverOS/GrupoPaver/core/backend/app/api/dependencies.py`

**Propósito:** Valida que usuario tiene security_level >= min_level.

### Uso

```python
@router.post("/dies/{id}/clone")
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)  # ← Mínimo: Técnico (L2+)
async def clone_die(...):
    """..."""
    pass
```

### Niveles de Seguridad

| Nivel | Rol | Descripción | Permisos |
|-------|-----|-------------|----------|
| **1** | Operario | Lectura (read-only) | Ver datos |
| **2** | Técnico | Escritura básica | Crear, editar troqueles |
| **3** | Supervisor | Supervisión | Aprobar cambios |
| **4** | Manager | Gestión cross-company | Acceso múltiples empresas |
| **5** | Soberano | Admin total | Control completo |
| **6** | DEITY | IT Admin | Bypass RLS, permisos, auditoría |

### Requerimientos por Endpoint

| Endpoint | Min Level | Razón |
|----------|-----------|-------|
| `GET /dies/stats` | 1 | Lectura cualquier usuario |
| `GET /dies/{id}/wear-status` | 1 | Lectura cualquier usuario |
| `GET /dies/{id}/cost-summary` | 1 | Lectura cualquier usuario |
| `POST /dies/{id}/clone` | 2 | Crear troquel requiere técnico |
| `POST /dies/{id}/status-transition` | 2 | Cambiar estado requiere técnico |
| `PUT /dies/{id}/maintenance-plan` | 2 | Actualizar plan requiere técnico |

---

## 🚦 4. @rate_limit (NUEVO)

**Ubicación a crear:** `/F/PaverOS/GrupoPaver/core/backend/app/middleware/rate_limit.py`

**Propósito:** Rate limiting dinámico basado en security_level (usuarios normales < admins).

### Pseudocode

```python
# app/middleware/rate_limit.py

import functools
from fastapi import HTTPException, Request
from datetime import datetime, timedelta
from typing import Optional, Dict

# En-memory cache (en producción: Redis)
_rate_limit_cache: Dict[str, list] = {}


def rate_limit(
    user_limit: int = 5,
    admin_limit: int = 20,
    window_seconds: int = 60,
):
    """Rate limiting dinámico por security_level y endpoint.

    Args:
        user_limit: Máximo requests/min para usuarios normales (L < 4)
        admin_limit: Máximo requests/min para admins (L >= 4)
        window_seconds: Ventana de tiempo (default 60s = 1 min)

    Uso:
        @rate_limit(user=1, admin=10)  # Admin puede 10 req/min, user solo 1
        async def get_dies_stats(...):

    HTTP 429 Too Many Requests:
        {
            "error": true,
            "status": 429,
            "message": "Rate limit exceeded: 1 request per minute",
            "retry_after": 45
        }
    """
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            # Extraer context
            request: Optional[Request] = kwargs.get("request")
            current_user: Optional[dict] = kwargs.get("current_user")

            if not request or not current_user:
                # Si no hay context, pasar (fallback seguro)
                return await func(*args, **kwargs)

            # Determinar límite basado en security_level
            security_level = current_user.get("security_level", 1)
            limit = admin_limit if security_level >= 4 else user_limit

            # Clave única: staff_id + endpoint path
            staff_id = current_user.get("staff_id")
            key = f"rate_limit:{staff_id}:{request.url.path}:{request.method}"

            # Limpiar requests antiguos (fuera de ventana)
            now = datetime.utcnow()
            cutoff = now - timedelta(seconds=window_seconds)
            if key in _rate_limit_cache:
                _rate_limit_cache[key] = [
                    ts for ts in _rate_limit_cache[key]
                    if ts > cutoff
                ]

            # Contar requests en ventana
            request_count = len(_rate_limit_cache.get(key, []))

            # ¿Excedió límite?
            if request_count >= limit:
                # Calcular retry_after (segundos hasta poder reintentar)
                oldest_request = min(_rate_limit_cache[key]) if _rate_limit_cache[key] else now
                retry_after = max(1, int((oldest_request + timedelta(seconds=window_seconds) - now).total_seconds()))

                raise HTTPException(
                    status_code=429,
                    detail=f"Rate limit exceeded: {limit} request{'s' if limit > 1 else ''} per {window_seconds} seconds",
                    headers={"Retry-After": str(retry_after)}
                )

            # Registrar este request
            if key not in _rate_limit_cache:
                _rate_limit_cache[key] = []
            _rate_limit_cache[key].append(now)

            # Ejecutar endpoint
            return await func(*args, **kwargs)

        return wrapper
    return decorator
```

### Uso en Endpoints

```python
@router.get("/dies/stats")
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user=1, admin=10)  # 1 req/min users, 10 req/min admins
async def get_dies_stats(...):
    """..."""
    pass


@router.get("/dies/{id}/wear-status")
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user=5, admin=20)  # Más permisivo (read-only, no cost)
async def get_die_wear_status(...):
    """..."""
    pass


@router.post("/dies/{id}/clone")
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user=2, admin=10)  # Restrictivo (write operation)
async def clone_die(...):
    """..."""
    pass
```

### Respuesta 429 Too Many Requests

```json
{
  "error": true,
  "status": 429,
  "message": "Rate limit exceeded: 1 request per 60 seconds",
  "retry_after": 45,
  "timestamp": "2026-07-02T14:35:27Z"
}
```

---

## 📝 5. @log_action (NUEVO)

**Ubicación a crear:** `/F/PaverOS/GrupoPaver/core/backend/app/middleware/audit_log.py`

**Propósito:** Auditoría automática de acciones (logs + BD).

### Pseudocode

```python
# app/middleware/audit_log.py

import functools
from datetime import datetime
from typing import Optional
from fastapi import Request
from app.database import Database


def log_action(
    action: str,
    action_type: str = "read",  # read, create, update, delete
    entity_type: str = "die",
    entity_id_param: Optional[str] = "id",  # name of path param for entity ID
):
    """Auditoría automática de acciones a BD + logs.

    Args:
        action: Nombre de la acción (ej: "DIES_STATS_VIEW", "DIE_CLONE_CREATE")
        action_type: Tipo (read, create, update, delete) para categorización
        entity_type: Tipo de entidad (die, component, work_order, etc.)
        entity_id_param: Nombre del parámetro en path que contiene entity ID

    Uso:
        @log_action("DIE_CLONE_CREATE", action_type="create", entity_type="die", entity_id_param="id")
        async def clone_die(id: UUID, ...):

    Auditoría a BD (dome_audit.audit_log):
        - timestamp: ISO 8601 UTC
        - staff_id: del usuario
        - action: nombre legible (DIES_STATS_VIEW)
        - action_type: categoría (read/create/update/delete)
        - entity_type: qué objeto se tocó (die)
        - entity_id: UUID del objeto (si aplica)
        - ip_address: IP del cliente
        - http_method: GET, POST, PUT, etc.
        - http_path: /api/v1/dies/stats
        - http_status: código de respuesta (200, 403, 404, etc.)
        - duration_ms: tiempo de ejecución en ms
    """
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            request: Optional[Request] = kwargs.get("request")
            current_user: Optional[dict] = kwargs.get("current_user")
            db: Optional[Database] = kwargs.get("db")

            start_time = datetime.utcnow()

            try:
                # Ejecutar endpoint
                result = await func(*args, **kwargs)
                http_status = 200  # Assume success

                return result

            except Exception as e:
                # Capturar status code de la excepción si es HTTPException
                http_status = getattr(e, "status_code", 500)
                raise

            finally:
                # SIEMPRE loguear (éxito o error)
                if request and current_user:
                    end_time = datetime.utcnow()
                    duration_ms = int((end_time - start_time).total_seconds() * 1000)

                    # Extraer entity_id del path params si aplica
                    entity_id = None
                    if entity_id_param and entity_id_param in kwargs:
                        entity_id = str(kwargs[entity_id_param])

                    audit_entry = {
                        "timestamp": end_time.isoformat() + "Z",
                        "staff_id": current_user.get("staff_id"),
                        "email": current_user.get("email"),
                        "company_id": current_user.get("company_id"),
                        "action": action,
                        "action_type": action_type,
                        "entity_type": entity_type,
                        "entity_id": entity_id,
                        "ip_address": request.client.host if request.client else "unknown",
                        "http_method": request.method,
                        "http_path": request.url.path,
                        "http_status": http_status,
                        "duration_ms": duration_ms,
                        "user_agent": request.headers.get("user-agent", "")[:255],
                    }

                    # Log local (para debugging)
                    logger.info(f"AUDIT: {action} by {current_user['email']} → {http_status}")

                    # Log a BD (si db disponible)
                    if db:
                        try:
                            db.execute("""
                                INSERT INTO dome_audit.audit_log
                                (timestamp, staff_id, email, company_id, action, action_type,
                                 entity_type, entity_id, ip_address, http_method, http_path,
                                 http_status, duration_ms, user_agent)
                                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                            """, [
                                audit_entry["timestamp"],
                                audit_entry["staff_id"],
                                audit_entry["email"],
                                audit_entry["company_id"],
                                audit_entry["action"],
                                audit_entry["action_type"],
                                audit_entry["entity_type"],
                                audit_entry["entity_id"],
                                audit_entry["ip_address"],
                                audit_entry["http_method"],
                                audit_entry["http_path"],
                                audit_entry["http_status"],
                                audit_entry["duration_ms"],
                                audit_entry["user_agent"],
                            ])
                            db.commit()
                        except Exception as db_error:
                            # No bloquear endpoint si auditoría falla
                            logger.error(f"Audit log insert failed: {db_error}")

        return wrapper
    return decorator
```

### Uso en Endpoints

```python
@router.get("/dies/stats")
@catch_api_errors
@require_permission("gmao.read")
@rate_limit(user=1, admin=10)
@log_action("DIES_STATS_VIEW", action_type="read", entity_type="dies")
async def get_dies_stats(...):
    """..."""
    pass


@router.post("/dies/{id}/clone")
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user=2, admin=10)
@log_action("DIE_CLONE_CREATE", action_type="create", entity_type="die", entity_id_param="id")
async def clone_die(id: UUID, ...):
    """..."""
    pass


@router.post("/dies/{id}/status-transition")
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user=3, admin=15)
@log_action("DIE_STATUS_TRANSITION", action_type="update", entity_type="die", entity_id_param="id")
async def change_die_status(id: UUID, ...):
    """..."""
    pass
```

### Auditoría en BD (dome_audit.audit_log)

```sql
-- Ejemplo: Todas las acciones por usuario en últimas 24h
SELECT timestamp, email, action, entity_id, http_status, duration_ms
FROM dome_audit.audit_log
WHERE email = 'xfontcuberta@paver.es'
  AND timestamp >= DATEADD(day, -1, GETDATE())
ORDER BY timestamp DESC;

-- Ejemplo: Detectar rate limiting en acción
SELECT email, action, COUNT(*) AS attempts, 
       DATEDIFF(SECOND, MIN(timestamp), MAX(timestamp)) AS duration_sec
FROM dome_audit.audit_log
WHERE timestamp >= DATEADD(minute, -5, GETDATE())
GROUP BY email, action
HAVING COUNT(*) > 10  -- Posible rate limit
ORDER BY attempts DESC;
```

---

## 🔗 6. STACK CORRECTO DE DECORADORES (Orden Importa)

### Orden Recomendado

```python
@router.METHOD("/path")                # 1. Definición de ruta FastAPI
@catch_api_errors                       # 2. Error handler (más inner, captura excepciones)
@require_permission("permission")       # 3. Validación de permiso (fail fast)
@require_security_level(N)              # 4. Validación de nivel (fail fast)
@rate_limit(user=X, admin=Y)           # 5. Rate limit (después validaciones, antes logic)
@log_action("ACTION", ...)              # 6. Auditoría (logged último, después de todo)
async def endpoint_handler(...):        # 7. Manejador (ejecuta último)
```

### ¿Por qué este orden?

1. **@catch_api_errors** innermost = captura ALL exceptions (incluso de otros decoradores)
2. **@require_permission / @require_security_level** early = fail fast si sin permiso
3. **@rate_limit** antes de logic = rechazar rápido si rate limit
4. **@log_action** último = loguea resultado final (incluyendo errores)

### Ejemplo Completo

```python
@router.post("/dies/{id}/clone")
@catch_api_errors
@require_permission("gmao.write")
@require_security_level(2)
@rate_limit(user=2, admin=10)
@log_action("DIE_CLONE_CREATE", action_type="create", entity_type="die", entity_id_param="id")
async def clone_die(
    id: UUID,
    request: DieCloneRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
) -> DieCloneResponse:
    """Clonar troquel con componentes + smart_code nuevo.
    
    Flujo:
    1. @catch_api_errors: Listo para capturar excepciones
    2. @require_permission: Valida user tiene "gmao.write"
    3. @require_security_level: Valida user.security_level >= 2
    4. @rate_limit: Valida no excedió rate limit
    5. @log_action: Registra acción en auditoría
    6. get_current_user: Inyecta user (ya validado por decoradores)
    7. Endpoint logic: Implementación actual
    """
    # Validar RLS
    from app.schemas.dies import validate_rls_company_id
    source_die = db.query(...)
    validate_rls_company_id(source_die.company_id, current_user)
    
    # Validar smart_code único
    existing = db.query("SELECT id FROM engineering.dies WHERE die_number = ?", [request.new_smart_code])
    if existing:
        raise ValueError(f"die_number '{request.new_smart_code}' ya existe")
    
    # Clonación
    new_die = clone_implementation(...)
    
    return DieCloneResponse(...)
```

---

## 📊 RESUMEN: DECORADORES POR ENDPOINT

| Endpoint | @catch | @require_permission | @require_security_level | @rate_limit | @log_action |
|----------|--------|-------------------|----------------------|-------------|-----------|
| `GET /dies/stats` | ✅ | gmao.read | - | 1/10 | DIES_STATS_VIEW |
| `GET /dies/{id}/wear-status` | ✅ | gmao.read | - | 5/20 | DIE_WEAR_STATUS_VIEW |
| `GET /dies/{id}/cost-summary` | ✅ | gmao.read | - | 5/20 | DIE_COST_SUMMARY_VIEW |
| `POST /dies/{id}/clone` | ✅ | gmao.write | 2 | 2/10 | DIE_CLONE_CREATE |
| `POST /dies/{id}/status-transition` | ✅ | gmao.write | 2 | 3/15 | DIE_STATUS_TRANSITION |
| `PUT /dies/{id}/maintenance-plan` | ✅ | gmao.write | 2 | 3/15 | DIE_MAINTENANCE_PLAN_UPDATE |

---

## 🧪 TESTING DECORADORES

```python
# tests/test_decorators_dies.py

def test_rate_limit_user():
    """User (L1) puede 1 req/min en /dies/stats"""
    user = create_user(security_level=1)
    
    # Request 1: OK
    resp1 = api.get("/dies/stats", headers=auth(user))
    assert resp1.status_code == 200
    
    # Request 2: Rate limit
    resp2 = api.get("/dies/stats", headers=auth(user))
    assert resp2.status_code == 429
    assert "Rate limit" in resp2.text


def test_rate_limit_admin():
    """Admin (L4) puede 10 req/min en /dies/stats"""
    admin = create_user(security_level=4)
    
    for i in range(10):
        resp = api.get("/dies/stats", headers=auth(admin))
        assert resp.status_code == 200
    
    # Request 11: Rate limit
    resp = api.get("/dies/stats", headers=auth(admin))
    assert resp.status_code == 429


def test_require_permission():
    """User sin gmao.write no puede POST /dies/{id}/clone"""
    user = create_user(permissions=["gmao.read"])  # Solo lectura
    
    response = api.post(
        "/dies/550e8400-e29b-41d4-a716-446655440001/clone",
        {"new_smart_code": "M-2043"},
        headers=auth(user)
    )
    assert response.status_code == 403
    assert "gmao.write" in response.text


def test_log_action():
    """POST /dies/{id}/clone genera entrada en dome_audit.audit_log"""
    user = create_user(email="test@example.com", permissions=["gmao.write"], level=2)
    die = create_die(company_id=user["company_id"])
    
    response = api.post(
        f"/dies/{die.id}/clone",
        {"new_smart_code": "M-2043"},
        headers=auth(user)
    )
    assert response.status_code == 201
    
    # Verificar auditoría
    audit = db.query("""
        SELECT action, email, http_status
        FROM dome_audit.audit_log
        WHERE email = ? AND action = 'DIE_CLONE_CREATE'
        ORDER BY timestamp DESC
        LIMIT 1
    """, ["test@example.com"])
    
    assert audit
    assert audit[0]["http_status"] == 201


def test_catch_api_errors():
    """Excepción en endpoint convertida a JSON error response"""
    response = api.post(
        "/dies/invalid-uuid/status-transition",  # ← UUID inválido
        {"new_status": "maintenance", "justification": "test"}
    )
    
    # No 500 generic error, sino 422 validation error
    assert response.status_code == 422
    assert "error" in response.json()
```

---

**Documento:** PHASE 2 Design  
**Status:** READY FOR IMPLEMENTATION  
**Target:** Sonnet (FASE 3)  
**Última actualización:** 2026-07-02
