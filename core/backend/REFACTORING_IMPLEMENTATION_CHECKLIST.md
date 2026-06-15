# Backend Refactoring: Implementation Checklist

**Proyecto:** Modular Backend Architecture (16 modules)  
**Fecha inicio:** 2026-06-14  
**Estimado:** 4-5 horas (paralelo)  
**Dificultad:** BAJA (organización, no reescritura)

---

## FASE 0: PREPARACIÓN (30 min)

### 0.1 Baseline & Documentation
- [ ] Leer `REFACTORING_PLAN_MODULAR_BACKEND.md` (9 min)
- [ ] Leer `SAMPLE_CODE_ENGINEERING_MODULE.md` (10 min)
- [ ] Leer `TESTING_STRATEGY_REFACTORING.md` (5 min)
- [ ] Ejecutar baseline tests: `pytest tests/ -v > baseline.log` (6 min)
- [ ] Capturar output: todos 36/36 PASS ✓
- [ ] Health check: `curl http://127.0.0.1:8012/admin/health` (0 min)

### 0.2 Setup Structure
```bash
# Crear directorios para 16 módulos
mkdir -p F:\PaverOS\GrupoPaver\core\backend\app\modules\{
  common,
  dome_iam,
  engineering,
  comercial,
  quality,
  production,
  supply_chain,
  maintenance,
  hr,
  finance,
  master_data,
  compliance,
  analytics,
  ai_lms,
  admin_system,
  knowledge,
  operations
}
```

- [ ] Directorios creados ✓
- [ ] `app/modules/__init__.py` con docstring 16 módulos ✓

### 0.3 Setup Common Module
- [ ] Crear `app/modules/common/__init__.py`
- [ ] Crear `app/modules/common/dependencies.py` (re-export de `app/api/dependencies.py`)
- [ ] Crear `app/modules/common/pagination.py` (re-export de `app/api/pagination.py`)
- [ ] Crear `app/modules/common/error_handlers.py` (si necesario)
- [ ] Verificar imports resuelven: `python -c "from app.modules.common.dependencies import get_current_user; print(callable(get_current_user))"`

---

## FASE 1: REFACTORIZACIÓN POR MÓDULO (2 horas, PARALELO)

### Para cada uno de los 16 módulos, seguir este patrón:

#### 1.1 DOME_IAM Module
**Files a consolidar:** auth.py, users.py, dome.py, rbac.py, security.py

- [ ] Crear `app/modules/dome_iam/__init__.py`
- [ ] Crear `app/modules/dome_iam/routes.py`
  - [ ] Copiar `app/api/routes/auth.py` → consolidar
  - [ ] Copiar `app/api/routes/users.py` → consolidar
  - [ ] Copiar `app/api/routes/dome.py` → consolidar
  - [ ] Copiar `app/api/routes/rbac.py` → consolidar
  - [ ] Copiar `app/api/routes/security.py` → consolidar
  - [ ] Actualizar imports: `from app.modules.common.dependencies import ...`
  - [ ] Combinar todos los routers en 1: `router = APIRouter()`
  - [ ] Verificar no hay conflictos de nombres en functions/endpoints
- [ ] Syntax check: `python -m py_compile app/modules/dome_iam/routes.py`
- [ ] Import test: `python -c "from app.modules.dome_iam.routes import router; print(len(router.routes))"`

#### 1.2 ENGINEERING Module
**Files a consolidar:** dies.py, components.py, machines.py, cnc_programs.py, engineering.py, engineering_workflow.py, geometry.py

- [ ] Crear `app/modules/engineering/__init__.py`
- [ ] Crear `app/modules/engineering/routes.py`
  - [ ] Copiar 7 archivos → consolidar
  - [ ] Actualizar imports
  - [ ] Combinar routers
  - [ ] Verificar RLS en cada endpoint
- [ ] Syntax check ✓
- [ ] Import test ✓

#### 1.3 COMERCIAL Module
**Files a consolidar:** commercial_v2.py, orders.py, shipping.py, invoices.py, quotations.py, payment_tracking.py

- [ ] Crear `app/modules/comercial/__init__.py`
- [ ] Crear `app/modules/comercial/routes.py`
  - [ ] Copiar 6 archivos → consolidar
  - [ ] Actualizar imports
  - [ ] Combinar routers
- [ ] Syntax check ✓
- [ ] Import test ✓

#### 1.4 QUALITY Module
**Files a consolidar:** quality_module.py, quality_advanced.py, quality_reactive.py, inspections.py, incoming_quality.py, quality_flags.py

- [ ] Crear `app/modules/quality/__init__.py`
- [ ] Crear `app/modules/quality/routes.py`
- [ ] (Same pattern as above)

#### 1.5 PRODUCTION Module
**Files a consolidar:** work_orders.py, work_order_operations.py, manufacturing_orders.py, production_orders.py, production_kiosk.py

- [ ] Crear `app/modules/production/__init__.py`
- [ ] Crear `app/modules/production/routes.py`
- [ ] (Same pattern)

#### 1.6 SUPPLY_CHAIN Module
**Files a consolidar:** stock.py, spare_parts.py, procurement.py, suppliers.py, supply_chain.py, raw_materials.py, normalized_components.py, spare_part_traceability.py, spare_part_approvals.py

- [ ] Crear `app/modules/supply_chain/__init__.py`
- [ ] Crear `app/modules/supply_chain/routes.py`
- [ ] (Same pattern)

#### 1.7 MAINTENANCE Module
**Files a consolidar:** maintenance.py, maintenance_bd.py, maintenance_kanban.py, maintenance_reports.py

- [ ] Crear `app/modules/maintenance/__init__.py`
- [ ] Crear `app/modules/maintenance/routes.py`
- [ ] (Same pattern)

#### 1.8 HR Module
**Files a consolidar:** rrhh.py, rrhh_empleados.py, rrhh_training.py, rrhh_wellbeing.py, rrhh_assignments.py, rrhh_iluo.py, staff_management.py, convenio.py

- [ ] Crear `app/modules/hr/__init__.py`
- [ ] Crear `app/modules/hr/routes.py`
- [ ] (Same pattern)

#### 1.9 FINANCE Module
**Files a consolidar:** accounting.py, financial_module.py, financial_controller.py, costing_module.py

- [ ] Crear `app/modules/finance/__init__.py`
- [ ] Crear `app/modules/finance/routes.py`
- [ ] (Same pattern)

#### 1.10 MASTER_DATA Module
**Files a consolidar:** masters.py, products.py, product_versions.py, component_creation.py, master.py

- [ ] Crear `app/modules/master_data/__init__.py`
- [ ] Crear `app/modules/master_data/routes.py`
- [ ] (Same pattern)

#### 1.11 COMPLIANCE Module
**Files a consolidar:** audit_portal.py, preaudit.py, compliance.py, gdpr.py, gap*.py (3 files), triple_check.py, sgc_records.py, legal_records.py, governance_records.py

- [ ] Crear `app/modules/compliance/__init__.py`
- [ ] Crear `app/modules/compliance/routes.py`
- [ ] (Same pattern)

#### 1.12 ANALYTICS Module
**Files a consolidar:** analytics.py, reports.py, dashboards_v243.py, dimensional_reports.py, metrics_prometheus.py

- [ ] Crear `app/modules/analytics/__init__.py`
- [ ] Crear `app/modules/analytics/routes.py`
- [ ] (Same pattern)

#### 1.13 AI_LMS Module
**Files a consolidar:** ai_chat.py, ai_vision.py, concilio_v27.py, ingenieria_chat.py, ai_analysis.py, ai_copilot.py, ai_voice.py, ai_zero_typing.py

- [ ] Crear `app/modules/ai_lms/__init__.py`
- [ ] Crear `app/modules/ai_lms/routes.py`
- [ ] (Same pattern)

#### 1.14 ADMIN_SYSTEM Module
**Files a consolidar:** admin_database.py, health.py, system_health_full.py, system_health_executive.py, backup.py, cascade.py

- [ ] Crear `app/modules/admin_system/__init__.py`
- [ ] Crear `app/modules/admin_system/routes.py`
- [ ] (Same pattern)

#### 1.15 KNOWLEDGE Module
**Files a consolidar:** rdi.py, documents.py, docvault.py, knowledge.py, him.py, document_chain.py

- [ ] Crear `app/modules/knowledge/__init__.py`
- [ ] Crear `app/modules/knowledge/routes.py`
- [ ] (Same pattern)

#### 1.16 OPERATIONS Module
**Files a consolidar:** iot.py, andon_iot.py, visi_integration.py, visi_import_v479.py, notifications.py, lifecycle.py, external_projects.py, nexus_queues.py

- [ ] Crear `app/modules/operations/__init__.py`
- [ ] Crear `app/modules/operations/routes.py`
- [ ] (Same pattern)

### Checkpoint: Syntax & Imports
```bash
# Verify all 16 modules compile
for module in dome_iam engineering comercial quality production supply_chain maintenance hr finance master_data compliance analytics ai_lms admin_system knowledge operations; do
  python -m py_compile app/modules/$module/routes.py
  echo "✓ $module"
done
```

- [ ] Todos compilan sin error ✓

---

## FASE 2: ACTUALIZAR main.py (15 min)

### 2.1 Reemplazar imports
- [ ] **Abrir** `app/main.py`
- [ ] **Encontrar** líneas 70-250 (imports de routes)
- [ ] **Reemplazar** con 16 imports:
  ```python
  from app.modules.dome_iam.routes import router as dome_iam_router
  from app.modules.engineering.routes import router as engineering_router
  # ... (14 más)
  from app.modules.operations.routes import router as operations_router
  ```
- [ ] Guardar archivo

### 2.2 Reemplazar include_router
- [ ] **Encontrar** secciones con `app.include_router(...)` (muchas líneas)
- [ ] **Reemplazar** con 16 include_router:
  ```python
  app.include_router(dome_iam_router, prefix="/dome", tags=["dome"])
  app.include_router(engineering_router, prefix="/engineering", tags=["engineering"])
  # ... (14 más)
  app.include_router(operations_router, prefix="/operations", tags=["operations"])
  ```
- [ ] Guardar archivo

### 2.3 Verify main.py
- [ ] Syntax check: `python -m py_compile app/main.py`
- [ ] Import test: `python -c "from app.main import app; print('OK')"`

- [ ] main.py compilar sin error ✓
- [ ] Imports resuelven ✓

---

## FASE 3: TESTING (45 min)

### 3.1 Unit Tests (No cambios)
```bash
cd F:\PaverOS\GrupoPaver\core\backend
pytest tests/ -v --tb=short
```

**Expected:**
```
============== test session starts ==============
collected 36 items

tests/test_auth.py::test_login PASSED
tests/test_dies.py::test_list_dies PASSED
...
tests/test_health.py::test_health_check PASSED

============== 36 passed in X.XXs ==============
```

- [ ] Ejecutar tests ✓
- [ ] 36/36 PASS ✓
- [ ] Capturar output: `pytest tests/ -v > after_refactor.log`

### 3.2 Comparison
```bash
# Compare baseline vs after
diff baseline.log after_refactor.log
```

**Expected:** Mismo resultado, mismo tiempo (~12s)

- [ ] Comparar baselines ✓
- [ ] Sin regresión ✓

### 3.3 Health Check
```bash
# Start backend
python -m uvicorn app.main:app --host 127.0.0.1 --port 8012

# In another terminal:
curl http://127.0.0.1:8012/admin/health
```

**Expected:**
```json
{"status": "ok", "timestamp": "2026-06-14T..."}
```

- [ ] Backend inicia ✓
- [ ] Health 200 OK ✓

### 3.4 Integration Tests
```bash
pytest tests/integration/ -v --tb=short
```

**Expected:** All integration tests PASS

- [ ] Integration tests PASS ✓

### 3.5 Frontend Compatibility (TypeScript)
```bash
cd F:\PaverOS\GrupoPaver\core\frontend
npm run build
```

**Expected:** 0 errors (or same warnings as before)

- [ ] Frontend compila ✓
- [ ] TypeScript OK ✓

### 3.6 Frontend Smoke Test
```bash
# Start frontend
npm run dev

# Open browser to http://localhost:3001
# Try some basic flows:
#   - Login
#   - Navigate to Engineering → Dies
#   - List should show with RLS filter
```

- [ ] Frontend inicia ✓
- [ ] Login funciona ✓
- [ ] Engineering/Dies list visible ✓
- [ ] RLS filter activo (solo empresa del usuario) ✓

---

## FASE 4: DOCUMENTATION (15 min)

### 4.1 Update API Reference
- [ ] Crear `docs/API_REFERENCE_MODULAR.md` con estructura:
  ```markdown
  # API Reference (Modular Architecture)
  
  ## Modules
  1. **DOME_IAM** - `/dome/*`
     - Auth, Users, RBAC
     - Routes: GET/POST /dome/auth/*, GET/POST /dome/users/*, etc.
  
  2. **Engineering** - `/engineering/*`
     - Troqueles, Componentes, Máquinas
     - Routes: GET/POST /engineering/dies/*, etc.
  
  ... (14 módulos más)
  ```

### 4.2 Create Module READMEs
- [ ] Crear `app/modules/dome_iam/README.md`
- [ ] Crear `app/modules/engineering/README.md`
- [ ] ... (14 módulos más)

**Template:**
```markdown
# Engineering Module

## Overview
Gestión de troqueles, componentes, máquinas, programas CNC.

## Routes
- GET /engineering/dies
- POST /engineering/dies
- ...

## Services
- `die_number_generator.generate_die_number()`
- ...

## Tests
- tests/test_engineering.py

## Dependencies
- engineering.models
- engineering.schemas
- app.modules.common.dependencies
- app.modules.supply_chain (para stock)
```

### 4.3 Update Developer Guide
- [ ] Crear `docs/DEVELOPER_GUIDE_MODULAR.md`
  - Cómo agregar nuevo endpoint
  - Cómo crear nuevo módulo
  - Estructura de carpetas

- [ ] API reference completada ✓
- [ ] Module READMEs completos ✓
- [ ] Developer guide actualizado ✓

---

## FASE 5: CLEANUP & FINAL CHECKS (15 min)

### 5.1 Deprecate Old Routes
- [ ] Renombrar `app/api/routes/` → `app/api/routes.deprecated/` (para referencia)
  OR
- [ ] Eliminar archivos .py individuales (guardados en git history)

- [ ] Old routes archivadas ✓

### 5.2 Update .gitignore
- [ ] Add to `.gitignore`: `app/api/routes.deprecated/`

### 5.3 Verify No Loose Ends
- [ ] Confirmar que NO hay imports de `app.api.routes.` en nuevo código:
  ```bash
  grep -r "from app.api.routes import" app/modules/
  # Expected: 0 results
  ```

- [ ] Confirmar que NO hay old routes importadas en main.py:
  ```bash
  grep -r "from app.api.routes import" app/main.py
  # Expected: 0 results
  ```

- [ ] No hay imports viejos ✓

### 5.4 Performance Check
```bash
# Measure startup time
time python -m uvicorn app.main:app --host 127.0.0.1 --port 8012 &
# Expected: <3s to startup (no significant change from before)
```

- [ ] Startup time OK ✓

### 5.5 Git Commit
```bash
git add app/modules/ app/main.py docs/
git commit -m "Refactor: Modular backend architecture (197 routes → 16 modules)

- Consolidate 197 route files into 16 domain modules
- dome_iam, engineering, comercial, quality, production, supply_chain,
  maintenance, hr, finance, master_data, compliance, analytics, ai_lms,
  admin_system, knowledge, operations
- Re-export common dependencies via app.modules.common
- Update main.py: 250+ imports → 16 module routers
- All 36 tests PASS, health check OK, RLS functional
- Zero breaking changes, 100% reversible via git

Co-Authored-By: Backend Architecture <backend@paverbd.local>"
```

- [ ] Código committeado ✓

---

## FINAL VERIFICATION CHECKLIST

- [ ] ✅ 36/36 unit tests PASS
- [ ] ✅ Health check 200 OK
- [ ] ✅ RLS activo (company_id filtrado)
- [ ] ✅ Company_id en responses
- [ ] ✅ JWT auth funciona
- [ ] ✅ Frontend TypeScript compila sin error
- [ ] ✅ Frontend smoke test PASS
- [ ] ✅ No syntax errors
- [ ] ✅ No import errors
- [ ] ✅ Performance: no regression
- [ ] ✅ Memory usage: stable
- [ ] ✅ Documentación actualizada
- [ ] ✅ Git commit completo
- [ ] ✅ Reversible (git reset --hard)

---

## SIGN-OFF

**Refactoring Completado:** ___________  
**Fecha:** ___________  
**Ejecutado por:** ___________  
**Verificado por:** ___________

**Status:**
- [ ] 🟢 READY FOR PRODUCTION
- [ ] 🟡 NEEDS MINOR FIXES (especificar)
- [ ] 🔴 REQUIRES ROLLBACK (razón)

---

## ROLLBACK PROCEDURE (if needed)

```bash
# 1. Stop backend
# Ctrl+C in terminal

# 2. Revert to previous commit
git reset --hard HEAD~1
git clean -fd

# 3. Verify rollback
pytest tests/ -v
curl http://127.0.0.1:8012/admin/health

# 4. Expected: 36/36 PASS, health 200 OK (same as before)
```

---

## NEXT STEPS (Post-refactoring)

1. **Monitoring:** Watch backend logs for 24h (no error spikes)
2. **Integration tests:** Run full regression suite on staging
3. **Performance baseline:** Compare API response times
4. **Documentation:** Publish modular architecture docs to wiki
5. **Training:** Brief dev team on new structure
6. **Plan Ola 3B:** Centralize schemas/models by module (optional)

---

**Document Version:** 1.0  
**Last Updated:** 2026-06-14  
**Next Review:** After refactoring completion
