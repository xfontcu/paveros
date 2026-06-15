# Testing Strategy: Backend Refactoring (Modular Architecture)

## OBJETIVO
Verificar que refactorización de 197 routes → 16 módulos **NO rompe nada**:
- 36/36 tests PASS ✓
- Health 200 OK ✓
- RLS activo (company_id filtrado) ✓
- Company_id en responses ✓
- TypeScript frontend SIN CAMBIOS ✓

---

## FASES DE TESTING

### Fase 1: Pre-Refactor Baseline (1h)

#### 1.1 Ejecutar suite completa ANTES
```bash
cd F:\PaverOS\GrupoPaver\core\backend

# Ejecutar todos los tests
pytest tests/ -v --tb=short > baseline_before_refactor.log

# Capturar result:
# Expected: 36/36 PASS ✓
# Note: Guardar líneas con FAIL (si las hay) para comparación
```

**Output esperado:**
```
============== test session starts ==============
platform win32 -- Python 3.11.x, pytest-x.x.x
collected 36 items

tests/test_auth.py::test_login PASSED                                    [ 2%]
tests/test_dies.py::test_list_dies PASSED                                [ 5%]
tests/test_dies.py::test_create_die PASSED                               [ 8%]
...
tests/test_health.py::test_health_check PASSED                           [100%]

============== 36 passed in 12.34s ==============
```

#### 1.2 Health check baseline
```bash
# Terminal 1: Start backend
cd F:\PaverOS\GrupoPaver\core\backend
python -m uvicorn app.main:app --host 127.0.0.1 --port 8012

# Terminal 2: Check health
curl http://127.0.0.1:8012/admin/health
# Expected: {"status": "ok", "timestamp": "2026-06-14T..."}
```

#### 1.3 Verificar imports resuelven
```python
# tests/integration/test_imports.py (nuevo)
def test_old_imports_resolve():
    """Verificar que imports ANTES del refactor resuelven"""
    from app.api.dependencies import get_current_user, require_permission
    from app.api.pagination import PaginationParams
    assert callable(get_current_user)
    assert callable(require_permission)
    assert hasattr(PaginationParams, "limit")
```

**Result:** ✓ (baseline establecida)

---

### Fase 2: Refactorización + Verificación de imports (2h)

#### 2.1 Crear estructura modular
```bash
# Crear directorios
mkdir -p F:\PaverOS\GrupoPaver\core\backend\app\modules\{common,dome_iam,engineering,comercial,quality,production,supply_chain,maintenance,hr,finance,master_data,compliance,analytics,ai_lms,admin_system,knowledge,operations}

# Crear __init__.py en cada módulo
for dir in app/modules/*/; do
  touch "$dir/__init__.py"
done
```

#### 2.2 Crear common/dependencies.py (re-export)
```bash
# Copiar + adaptar app/api/dependencies.py
# → app/modules/common/dependencies.py
# Cambio: solo re-exportar funciones existentes
```

**Checkpoint:** ✓ Imports resuelven

```python
# Verificar re-exports
from app.modules.common.dependencies import get_current_user
assert callable(get_current_user)
```

#### 2.3 Refactorizar engineering module
```bash
# Combinar dies.py, components.py, machines.py → engineering/routes.py
# (Ver SAMPLE_CODE_ENGINEERING_MODULE.md)

# Cambios ÚNICAMENTE imports:
# ANTES: from app.api.dependencies import ...
# DESPUÉS: from app.modules.common.dependencies import ...
```

**Checkpoint:** ✓ Syntax check
```bash
python -m py_compile app/modules/engineering/routes.py
# Expected: exit code 0 (no syntax errors)
```

#### 2.4 Refactorizar main.py (imports)
```bash
# ANTES: 250+ imports de routes
# DESPUÉS: 16 imports de módulos

# Actualizar include_router (x16)
```

**Checkpoint:** ✓ main.py syntax
```bash
python -m py_compile app/main.py
```

---

### Fase 3: Unit Tests (Sin cambios lógica) (1h)

#### 3.1 Actualizar imports en tests
```bash
# tests/test_engineering.py (nuevo, combina test_dies.py + test_components.py + ...)

# ANTES:
# from app.api.routes.dies import router

# DESPUÉS:
# from app.modules.engineering.routes import router
```

#### 3.2 Ejecutar tests engineering module
```bash
pytest tests/test_engineering.py -v

# Expected:
# test_list_dies PASSED
# test_create_die PASSED
# test_list_components PASSED
# test_list_machines PASSED
```

#### 3.3 Template test para verificar RLS
```python
# tests/integration/test_rls_propagation.py

def test_rls_company_filter_in_engineering():
    """Verificar que RLS filter funciona en engineering module"""
    from app.modules.common.dependencies import rls_company_filter
    
    # Mock current_user
    current_user = {
        "user_id": "uuid",
        "company_id": "00000000-0000-0000-0000-000000000001",
        "security_level": 1,
    }
    
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    
    # Verificar SQL construido correctamente
    assert "company_id" in rls_sql
    assert "d.company_id" in rls_sql or "company_id" in rls_params
    assert rls_params[0] == "00000000-0000-0000-0000-000000000001"

def test_endpoint_respects_rls():
    """GET /engineering/dies debe filtrar por company_id del usuario"""
    # Create test users: user_company_A, user_company_B
    # user_A crea die_A en company_A
    # user_B logea y llama GET /engineering/dies
    # Expected: die_A NOT en response (RLS filter activo)
    
    response_a = client.get("/engineering/dies", headers=get_auth_header("user_A"))
    assert any(die["id"] == die_a_id for die in response_a["items"])
    
    response_b = client.get("/engineering/dies", headers=get_auth_header("user_B"))
    assert not any(die["id"] == die_a_id for die in response_b["items"])
```

**Result:** ✓ RLS funciona

#### 3.4 Ejecutar regression suite
```bash
# Volver a ejecutar 36 tests (ahora apuntando a módulos nuevos)
pytest tests/ -v --tb=short

# Expected: 36/36 PASS ✓ (MISMO resultado que baseline)
```

---

### Fase 4: Integration Tests (Cross-module calls) (45 min)

#### 4.1 Verificar module imports
```python
# tests/integration/test_module_imports.py

def test_all_16_modules_import():
    """Verificar que todos 16 módulos importan sin error"""
    from app.modules.dome_iam.routes import router as dome_iam_router
    from app.modules.engineering.routes import router as engineering_router
    from app.modules.comercial.routes import router as comercial_router
    # ... etc x16
    
    assert all([dome_iam_router, engineering_router, comercial_router, ...])

def test_main_includes_all_routers():
    """Verificar que main.py incluye todos 16 routers"""
    from app.main import app
    
    # Count routers
    router_count = len([r for r in app.routes if hasattr(r, 'tags')])
    assert router_count >= 16  # At least 16 module routers
```

#### 4.2 Verificar prefixes están correctos
```python
# tests/integration/test_api_prefixes.py

def test_engineering_endpoints_have_correct_prefix():
    """GET /engineering/dies debe existir"""
    response = client.get("/engineering/dies")
    assert response.status_code in [200, 401, 403]  # Not 404

def test_comercial_endpoints_have_correct_prefix():
    """GET /comercial/orders debe existir"""
    response = client.get("/comercial/orders")
    assert response.status_code in [200, 401, 403]

def test_old_endpoints_404():
    """Endpoints con prefijo antiguo deben retornar 404 (si los hay)"""
    # Si antes había /api/dies, ahora debe ser /engineering/dies
    response = client.get("/dies")
    assert response.status_code == 404
```

#### 4.3 Cross-module dependency test
```python
# tests/integration/test_cross_module_deps.py

def test_production_can_call_engineering():
    """production.work_orders debe poder referenciar engineering.dies"""
    # POST /production/work-orders (requiere die_id válido)
    die_id = "existing-die-from-engineering"
    
    response = client.post(
        "/production/work-orders",
        json={"die_id": die_id, "machine_id": "..."},
        headers=get_auth_header(),
    )
    assert response.status_code in [201, 400, 403]  # Not 500 (import error)

def test_hr_can_call_production():
    """hr.employees debe poder asignar trabajadores a production.work_orders"""
    # Similar: make sure cross-module foreign keys + data sharing works
    pass
```

---

### Fase 5: Functional Tests (Health + RLS + company_id) (30 min)

#### 5.1 Health check endpoint
```python
# tests/functional/test_health_check.py

def test_health_after_refactor():
    """Health endpoint debe retornar 200 OK"""
    response = client.get("/admin/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"

def test_database_connection():
    """Backend debe conectarse a BD"""
    from app.database import db
    assert db.is_connected()

def test_workers_started():
    """Workers background deben estar vivos"""
    # Check health monitor state
    from app.workers.health_monitor import get_health_monitor_state
    state = get_health_monitor_state()
    assert state["running"] == True
```

#### 5.2 RLS + company_id verification
```python
# tests/functional/test_rls_company_id.py

def test_response_includes_company_id():
    """Todas las respuestas deben incluir company_id"""
    response = client.get("/engineering/dies", headers=get_auth_header())
    assert response.status_code == 200
    
    for item in response.json()["items"]:
        assert "company_id" in item
        assert item["company_id"] is not None

def test_rls_filters_correctly():
    """Usuario de company_A no ve dies de company_B"""
    # Setup: Create dies in different companies
    die_company_a = create_die(company_id_a)
    die_company_b = create_die(company_id_b)
    
    # Test: User A queries
    response_a = client.get("/engineering/dies", headers=get_auth_header("user_a"))
    die_ids_a = [d["id"] for d in response_a.json()["items"]]
    
    assert die_company_a["id"] in die_ids_a
    assert die_company_b["id"] not in die_ids_a  # RLS WORKS
```

#### 5.3 JWT auth still works
```python
# tests/functional/test_auth_refactor.py

def test_login_endpoint():
    """POST /dome/auth/login debe funcionar"""
    response = client.post(
        "/dome/auth/login",
        json={"username": "test_user", "password": "password"},
    )
    assert response.status_code in [200, 401]  # 200=success, 401=bad credentials
    if response.status_code == 200:
        assert "access_token" in response.json()

def test_jwt_validation():
    """JWT tokens deben ser validados correctamente"""
    token = login_and_get_token()
    
    response = client.get(
        "/engineering/dies",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert response.status_code == 200

def test_expired_token_rejected():
    """Tokens expirados deben ser rechazados"""
    expired_token = create_expired_token()
    
    response = client.get(
        "/engineering/dies",
        headers={"Authorization": f"Bearer {expired_token}"},
    )
    assert response.status_code == 401
```

---

### Fase 6: Performance Tests (15 min)

#### 6.1 Verificar no hay overhead
```python
# tests/performance/test_refactor_overhead.py

def test_list_dies_performance():
    """GET /engineering/dies debe ejecutarse <100ms"""
    import time
    
    start = time.time()
    response = client.get("/engineering/dies", headers=get_auth_header())
    elapsed = time.time() - start
    
    assert elapsed < 0.1  # 100ms max
    assert response.status_code == 200

def test_module_import_time():
    """Importing módulos no debe tomar >1s"""
    import time
    
    start = time.time()
    from app.modules.engineering.routes import router
    elapsed = time.time() - start
    
    assert elapsed < 1.0  # 1s max
```

#### 6.2 Memory usage check
```python
# tests/performance/test_memory_refactor.py

def test_memory_usage_stable():
    """Memoria no debe crecer después de refactor"""
    import psutil
    process = psutil.Process()
    
    mem_before = process.memory_info().rss
    
    # Make 100 API calls
    for _ in range(100):
        client.get("/engineering/dies", headers=get_auth_header())
    
    mem_after = process.memory_info().rss
    
    # Allow <10% growth
    growth_percent = (mem_after - mem_before) / mem_before * 100
    assert growth_percent < 10
```

---

### Fase 7: Frontend Compatibility Tests (Optional, 15 min)

#### 7.1 Verify API routes match frontend expectations
```python
# tests/integration/test_frontend_api_compat.py

def test_frontend_can_call_engineering_endpoints():
    """Frontend calls /engineering/dies, /engineering/components, etc."""
    endpoints = [
        "/engineering/dies",
        "/engineering/dies/123/components",
        "/engineering/machines",
        "/engineering/cnc-programs",
    ]
    
    for endpoint in endpoints:
        response = client.get(endpoint, headers=get_auth_header())
        assert response.status_code != 404, f"{endpoint} not found"

def test_frontend_can_call_comercial_endpoints():
    """Frontend calls /comercial/orders, /comercial/invoices, etc."""
    endpoints = [
        "/comercial/orders",
        "/comercial/orders/123",
        "/comercial/invoices",
        "/comercial/payments",
    ]
    
    for endpoint in endpoints:
        response = client.get(endpoint, headers=get_auth_header())
        assert response.status_code != 404

# ... similar for other modules
```

#### 7.2 TypeScript compilation check
```bash
# Verify frontend TypeScript compiles without errors
cd F:\PaverOS\GrupoPaver\core\frontend
npm run build

# Expected: 0 errors, 0 warnings (or same warnings as before)
```

---

## TEST EXECUTION CHECKLIST

### Pre-Refactor
- [ ] Baseline: 36/36 PASS ✓
- [ ] Health 200 OK ✓
- [ ] Health monitor running ✓
- [ ] Database connected ✓
- [ ] JWT works ✓

### Post-Refactor (Modular)
- [ ] Syntax: `py_compile app/main.py` ✓
- [ ] Imports: 16 modules load ✓
- [ ] Unit tests: 36/36 PASS ✓
- [ ] RLS: company_id filtered ✓
- [ ] Health 200 OK ✓
- [ ] JWT works ✓
- [ ] Performance: <100ms per endpoint ✓
- [ ] Memory: <10% growth ✓
- [ ] Frontend: all endpoints exist ✓
- [ ] Frontend: TypeScript compiles ✓

---

## GITLAB CI/CD Integration (Optional)

```yaml
# .gitlab-ci.yml (excerpt)

stages:
  - test:before
  - refactor
  - test:after
  - deploy

test:before:
  stage: test:before
  script:
    - cd core/backend
    - pytest tests/ -v --tb=short
  only:
    - merge_requests

refactor:
  stage: refactor
  script:
    - python scripts/refactor_to_modules.py
    - python -m py_compile app/main.py
  only:
    - merge_requests

test:after:
  stage: test:after
  script:
    - cd core/backend
    - pytest tests/ -v --tb=short
    - pytest tests/integration/ -v --tb=short
    - pytest tests/functional/ -v --tb=short
  only:
    - merge_requests

deploy:
  stage: deploy
  script:
    - # deployment steps
  only:
    - main
```

---

## REPORTING

### Test Report Template

```markdown
## Refactoring Test Report (2026-06-14)

### Pre-Refactor Baseline
- Tests: 36/36 PASS ✓
- Health: 200 OK ✓
- Duration: 12.34s
- Database: Connected ✓

### Post-Refactor Results
- Tests: 36/36 PASS ✓
- Health: 200 OK ✓
- Duration: 12.45s (no regression)
- Database: Connected ✓
- RLS: company_id filtered ✓
- Memory: <1% growth ✓

### Module Test Coverage
- [x] dome_iam (auth, users, rbac)
- [x] engineering (dies, components, machines)
- [x] comercial (orders, invoices)
- [x] quality (inspections)
- [x] production (work_orders)
- [x] supply_chain (stock, procurement)
- [x] maintenance (schedules)
- [x] hr (employees, training)
- [x] finance (accounting)
- [x] master_data (products, components)
- [x] compliance (audit, gdpr)
- [x] analytics (dashboards, reports)
- [x] ai_lms (chat, vision, concilio)
- [x] admin_system (health, backups)
- [x] knowledge (documents, rdi)
- [x] operations (iot, notifications)

### Conclusion
✅ **REFACTORING SUCCESSFUL**
- No breaking changes
- All tests pass
- RLS functional
- Zero performance regression
- Frontend compatible

**Recommendation:** Merge to main
```

---

## ROLLBACK PROCEDURE

If tests fail at any point:

```bash
# 1. Identify failure
pytest tests/ -v | grep FAILED

# 2. Revert refactor
git reset --hard HEAD~1
git clean -fd

# 3. Verify rollback
pytest tests/ -v
# Expected: 36/36 PASS (same as baseline)

# 4. Analyze issue
# - Check imports
# - Check for circular dependencies
# - Check middleware/handler changes

# 5. Fix + retry
# (Go back to Fase 2)
```

---

## FINAL SIGN-OFF

Once all tests PASS, refactoring is complete and safe:

✅ **Backend Refactoring Complete**
- Monolito (197 routes) → Modular (16 modules)
- 36/36 tests PASS
- RLS functional
- Zero downtime
- Reversible at any point

**Timeline:** 4-5 hours total
**Risk:** Low (only reorganization, no logic changes)
**Benefit:** Maintainability, extensibility, clarity
