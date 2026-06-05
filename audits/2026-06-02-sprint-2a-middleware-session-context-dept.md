# Sprint 2.A — Middleware backend SESSION_CONTEXT dept-aware (brief técnico)

**Estado**: PROPOSED. Sonnets implementan post-reset 9:50pm Madrid.
**Autorización**: ADR-043 auth 3 capas Sprint 2.
**Pre-requisito**: V678 Sprint 1.B aplicado (FILTER 4-dim sobre 6 tablas piloto).

## Objetivo

Cuando un usuario hace login en PaverOS, el backend FastAPI debe **propagar** el contexto de identidad a SQL Server vía `EXEC sp_set_session_context` por cada conexión del pool. Esto activa los `FILTER PREDICATE` (V678) y los `BLOCK PREDICATE` (V679) que ya están aplicados a nivel BD para hacer cumplir el aislamiento dept+empresa+demo.

Sin este middleware, la función `fn_rls_dept_company_demo` opera en modo graceful (degrada a 2-dim sin filtrado dept). Con este middleware, el aislamiento 4-dim queda activo en producción.

## Cambios concretos

### 1. Endpoint login (existente)

`core/backend/app/api/v1/auth.py` ya retorna JWT con `staff_id` y `company_id`. Sprint 2.A añade al payload:

```python
# Pseudocódigo brief
{
  "staff_id": "<uuid>",
  "company_id": "<uuid>",
  "department_id": "<uuid>",          # NUEVO - desde staff_dept_assignments primary
  "security_level": 5,                 # ya existe pero confirmar inclusión JWT
  "see_demo_data": false,              # NUEVO - desde users.see_demo_data
  "effective_token_level": "DEPT"      # NUEVO - DEPT | EMPRESA | GRUPO (ADR-043)
}
```

### 2. Dependency `set_session_context` (NUEVO)

Crear archivo nuevo `core/backend/app/api/deps_session_context.py`:

```python
from fastapi import Depends, Request
from sqlalchemy.orm import Session
from sqlalchemy import text

def set_session_context_dept_aware(
    request: Request,
    db: Session = Depends(get_db),
):
    """
    Setea SESSION_CONTEXT en SQL Server por cada request autenticada.
    Activa fn_rls_dept_company_demo (V670) que filtra 4-dim.

    Llamado como dependency en routers que tocan tablas piloto V678/V679.
    """
    claims = request.state.jwt_claims  # set by existing auth middleware
    if not claims:
        return  # endpoints públicos no aplican

    db.execute(
        text("EXEC sp_set_session_context @key=:k, @value=:v, @read_only=:ro"),
        {"k": "user_company_id_guid",
         "v": str(claims.get("company_id") or ""),
         "ro": 1},
    )
    db.execute(
        text("EXEC sp_set_session_context @key=:k, @value=:v, @read_only=:ro"),
        {"k": "user_department_id_guid",
         "v": str(claims.get("department_id") or ""),
         "ro": 1},
    )
    db.execute(
        text("EXEC sp_set_session_context @key=:k, @value=:v, @read_only=:ro"),
        {"k": "user_security_level",
         "v": int(claims.get("security_level") or 0),
         "ro": 1},
    )
    db.execute(
        text("EXEC sp_set_session_context @key=:k, @value=:v, @read_only=:ro"),
        {"k": "see_demo_data",
         "v": "true" if claims.get("see_demo_data") else "false",
         "ro": 1},
    )
    db.execute(
        text("EXEC sp_set_session_context @key=:k, @value=:v, @read_only=:ro"),
        {"k": "effective_token_level",
         "v": str(claims.get("effective_token_level") or "DEPT"),
         "ro": 1},
    )
    db.commit()  # SESSION_CONTEXT requiere commit/transaction
```

### 3. Pool connection reset (CRÍTICO)

SQLAlchemy reusa conexiones del pool. Si una conexión queda con `SESSION_CONTEXT` de usuario A y vuelve al pool, el siguiente request de usuario B verá las variables de A.

Solución: hook `connect` o `checkout` que limpia SESSION_CONTEXT al sacar conexión del pool:

```python
from sqlalchemy import event

@event.listens_for(engine, "checkout")
def reset_session_context(dbapi_conn, connection_record, connection_proxy):
    cursor = dbapi_conn.cursor()
    cursor.execute("EXEC sp_set_session_context @key=N'user_company_id_guid', @value=NULL")
    cursor.execute("EXEC sp_set_session_context @key=N'user_department_id_guid', @value=NULL")
    cursor.execute("EXEC sp_set_session_context @key=N'user_security_level', @value=NULL")
    cursor.execute("EXEC sp_set_session_context @key=N'see_demo_data', @value=NULL")
    cursor.execute("EXEC sp_set_session_context @key=N'effective_token_level', @value=NULL")
    cursor.close()
```

⚠️ **CRÍTICO**: olvidar este reset → fuga cross-tenant grave (usuario B ve datos de A). Test obligatorio (ver §5).

### 4. Routers afectados (aplicar `Depends(set_session_context_dept_aware)`)

| Router | Tabla piloto |
|---|---|
| `app/api/v1/engineering.py` | engineering.die_components, engineering.dies |
| `app/api/v1/commercial.py` | commercial.orders |
| `app/api/v1/maintenance.py` | maintenance.work_orders |
| `app/api/v1/ai.py` | ai.conversations |
| `app/api/v1/production.py` | production.production_orders |

Aplicar globalmente en todos los routers que toquen Sprint 2.B (16 tablas más) en su momento. Por ahora, solo los 5 routers piloto.

### 5. Tests obligatorios

`core/backend/tests/test_session_context_pool_reset.py` (NUEVO):

```python
async def test_pool_reset_no_cross_tenant_leak(client_a, client_b):
    """
    Test crítico: usuario A login + query + logout; usuario B login + query
    sobre misma tabla NO debe ver rows de A.
    Reusa la misma conexión del pool entre A y B.
    """
    # Cliente A (Paver) crea OT
    resp_a = await client_a.post("/api/v1/maintenance/work-orders", json={...})
    assert resp_a.status_code == 200

    # Cliente B (Relem) lista OTs
    resp_b = await client_b.get("/api/v1/maintenance/work-orders")
    assert resp_b.status_code == 200
    # Ninguna OT de Paver debe aparecer en respuesta de Relem
    assert all(ot["company_id"] != PAVER_UUID for ot in resp_b.json()["items"])

async def test_director_override_security_level_7():
    """Director ROL47 ve cross-empresa."""
    resp = await client_director.get("/api/v1/maintenance/work-orders")
    # Debe ver OTs de Paver Y Relem Y Fontime
    companies = {ot["company_id"] for ot in resp.json()["items"]}
    assert len(companies) >= 2  # al menos 2 empresas
```

`core/backend/tests/test_dept_isolation.py` (NUEVO):

```python
async def test_dept_filter_blocks_cross_dept(operario_mantenimiento_client):
    """Operario Mantenimiento NO ve OTs de Mecanizados."""
    resp = await operario_mantenimiento_client.get("/api/v1/maintenance/work-orders")
    items = resp.json()["items"]
    assert all(ot["department_id"] == MANTENIMIENTO_DEPT_ID for ot in items)

async def test_dept_block_insert_cross_dept_fails():
    """Operario Mantenimiento NO puede crear OT con department_id Mecanizados."""
    resp = await operario_mantenimiento_client.post(
        "/api/v1/maintenance/work-orders",
        json={"department_id": MECANIZADOS_DEPT_ID, ...}
    )
    assert resp.status_code == 403  # RLS BLOCK fires
```

### 6. Concilio firmas

| Rol | Firma | Comentario |
|---|---|---|
| 1 Arquitecto BD | ✅ | SESSION_CONTEXT es la API oficial SQL Server para propagar identidad RLS. |
| 3 Ciberseguridad | ⚠️ | Pool reset es CRÍTICO. Test cross-tenant leak es gate de PR. Sin él NO merge. |
| 10 Backend FastAPI | ✅ | Dependency injection limpia. Event hooks SQLAlchemy estándar. |
| 18 Abogado GDPR | ✅ | Cumple Art.32 — propagación identidad cross-layer. |
| 19 QA Tester | ✅ | 2 tests críticos definidos (pool reset + dept isolation). |
| 38 ISO 25010 Mantenibilidad | ✅ | Dependency centralizada en deps_session_context.py — punto único cambio. |
| 44 Biometría | ✅ | security_level=7 override preserva Director ROL47 cross-empresa. |

### 7. Brief para Sonnet implementador (post-reset)

```
Implementa Sprint 2.A según F:\PaverOS\GrupoPaver\audits\2026-06-02-sprint-2a-middleware-session-context-dept.md.

Entregables:
1. core/backend/app/api/deps_session_context.py (dependency NUEVA)
2. Hook pool reset en core/backend/app/db/session.py (event listener "checkout")
3. Aplicar Depends(set_session_context_dept_aware) en 5 routers piloto
4. Extender JWT payload con department_id + see_demo_data + effective_token_level
5. 2 archivos test NUEVOS (test_session_context_pool_reset.py + test_dept_isolation.py)
6. pytest -k "session_context or dept_isolation" → todo PASS

Constraints:
- NO modificar fn_rls_dept_company_demo (V670) — usar tal cual
- NO tocar policies sp_rls_dept_* (V678/V679) — solo setear SESSION_CONTEXT
- @read_only=1 en sp_set_session_context (anti-tampering)
- COMMIT post-set (SESSION_CONTEXT persistirá solo dentro de la transacción)

Firma Concilio Sprint 2.A: 7-0 (1/3/10/18/19/38/44). Bloqueo crítico: test pool reset es gate PR.
```

### 8. Rollback Sprint 2.A

Si tests fallan o se detecta fuga cross-tenant:
1. Revertir commit Sprint 2.A en backend.
2. Reset BD: V678 Sprint 1.B sigue activo pero fn graceful degrada a 2-dim (sin SESSION_CONTEXT dept).
3. NO afecta INV ni datos — solo desactiva el filtrado activo dept-aware.

## Referencias

- ADR-043 reorganización GrupoPaver + auth 3 capas
- ADR-043-implementacion-auth-3-capas.md (Sonnet S sprint plan)
- V670 fn_rls_dept_company_demo + staff_dept_assignments
- V678 SECURITY POLICY paralela 6 tablas piloto (FILTER)
- V679 BLOCK PREDICATE 24 (Sprint 1.C)
- audits/2026-06-02-sprint-1b-runbook-rls-4dim-pilot.md
- [[feedback-claude-code-sin-admin-separation-of-duties]] — Claude no aplica, Director ejecuta
