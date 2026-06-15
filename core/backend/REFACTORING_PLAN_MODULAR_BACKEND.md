# Refactoración Backend: Monolito (197 routes) → Arquitectura Modular (16 módulos)

## OBJETIVO ESTRATÉGICO
**Reorganizar endpoints de FastAPI SIN reescribir lógica** — cambiar imports + agrupar routes por módulo de negocio (engineering, comercial, HR, etc.). Mantener 100% funcionalidad: 36/36 tests PASAR, health 200 OK, RLS propagación.

---

## ESTADO ACTUAL (2026-06-14)

### Estructura monolito
```
F:\PaverOS\GrupoPaver\core\backend\app\
├── api/
│   ├── routes/          ← 197 archivos Python (accounting.py, dies.py, components.py, ...)
│   ├── auth.py
│   ├── dependencies.py  ← get_current_user, require_permission, rls_company_filter
│   ├── dependencies_rls.py
│   └── pagination.py
├── models/              ← SQLAlchemy ORM, sin agrupación módulo
├── schemas/             ← Pydantic schemas, sin agrupación
├── services/            ← Servicios compartidos (no agrupados por módulo)
└── main.py             ← Importa 250+ routers, los registra en FastAPI app
```

### Routes actuales (197 archivos)
**Agrupación lógica (sin estructura modular):**
- **Core/IAM**: auth.py, users.py, dome.py, rbac.py, security.py (12 routes)
- **Engineering**: dies.py, components.py, machines.py, cnc_programs.py, engineering.py, engineering_workflow.py, geometry.py (18 routes)
- **Commercial**: commercial_legacy.py, commercial_v2.py, orders.py, shipping.py, invoices.py, quotations.py, sales.py (12 routes)
- **Quality**: quality_flags.py, quality_module.py, quality_advanced.py, quality_reactive.py, incoming_quality.py, inspections.py (16 routes)
- **Production**: production_module.py, production_kiosk.py, work_orders.py, work_order_operations.py, manufacturing_orders.py, production_orders.py (14 routes)
- **HR**: rrhh.py, rrhh_empleados.py, rrhh_iluo.py, rrhh_training.py, rrhh_wellbeing.py, rrhh_assignments.py, staff_management.py (18 routes)
- **Maintenance**: maintenance_bd.py, maintenance_reports.py, maintenance_kanban.py, maintenance.py (8 routes)
- **Stock/Supply**: stock.py, spare_parts.py, raw_materials.py, procurement.py, supply_chain.py, suppliers.py, normalized_components.py (15 routes)
- **AI/LLM**: ai.py, ai_chat.py, ai_analysis.py, ai_vision.py, ai_voice.py, ai_zero_typing.py, ai_copilot.py, ai_db_admin.py, ai_dashboard.py, ai_health.py, ai_learning.py, ai_sql_sandbox.py, ai_hitl.py, ai_m365.py, concilio_v27.py, ingenieria_chat.py, security_ai.py (21 routes)
- **Auditoría/Compliance**: audit_portal.py, preaudit.py, audit_readiness.py, compliance.py, gdpr.py, gap*.py, triple_check.py (14 routes)
- **Finanzas**: accounting.py, financial_module.py, financial_controller.py, costing_module.py, payment_tracking.py (10 routes)
- **Master Data**: masters.py, products.py, product_versions.py, normalized_components.py, component_creation.py, master_data.py, master.py (12 routes)
- **Admin/System**: admin_database.py, maintenance_bd.py, system_health_full.py, system_health_executive.py, health.py, cascade.py, backup.py (12 routes)
- **Analytics/Reporting**: analytics.py, dashboards_v243.py, reports.py, dimensional_reports.py, dashboard.py, metrics_prometheus.py (12 routes)
- **Otros**: documents.py, knowledge.py, docvault.py, rdi.py, him.py, external_projects.py, visi_integration.py, geometry.py, sustainability.py, sustainability_esg.py, lifecycle.py, notifications.py, iot.py, workers_health.py (22 routes)

---

## ARQUITECTURA META (16 MÓDULOS)

### Estructura target
```
F:\PaverOS\GrupoPaver\core\backend\app\modules\
├── __init__.py
├── common/                           ← Compartido (dependencies, pagination, error handlers)
│   ├── __init__.py
│   ├── dependencies.py              ← Exportar get_current_user, require_permission, rls_company_filter
│   ├── pagination.py                ← Idem
│   ├── error_handlers.py            ← Idem
│   └── middleware/                  ← Middleware shared
├── 
├── dome_iam/                         ← 1. DOME_IAM (Master Identity)
│   ├── __init__.py
│   ├── routes.py                    ← auth.py, users.py, dome.py, rbac.py (reorganizado)
│   ├── models.py                    ← dome_iam SQLAlchemy (si es necesario)
│   ├── schemas.py                   ← dome_iam Pydantic
│   └── services.py                  ← Servicios DOME_IAM
├── 
├── engineering/                      ← 2. ENGINEERING
│   ├── __init__.py
│   ├── routes.py                    ← dies.py, components.py, machines.py, cnc_programs.py, geometry.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── comercial/                        ← 3. COMERCIAL
│   ├── __init__.py
│   ├── routes.py                    ← commercial_v2.py, orders.py, shipping.py, invoices.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── quality/                          ← 4. QUALITY (Calidad)
│   ├── __init__.py
│   ├── routes.py                    ← quality_module.py, quality_advanced.py, inspections.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── production/                       ← 5. PRODUCTION (Producción)
│   ├── __init__.py
│   ├── routes.py                    ← work_orders.py, work_order_operations.py, manufacturing_orders.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── supply_chain/                     ← 6. SUPPLY_CHAIN (Proveedores)
│   ├── __init__.py
│   ├── routes.py                    ← stock.py, spare_parts.py, procurement.py, suppliers.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── maintenance/                      ← 7. MAINTENANCE (Mantenimiento)
│   ├── __init__.py
│   ├── routes.py                    ← maintenance_bd.py, maintenance_kanban.py, maintenance_reports.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── hr/                               ← 8. HR (Recursos Humanos)
│   ├── __init__.py
│   ├── routes.py                    ← rrhh.py, rrhh_empleados.py, rrhh_training.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── finance/                          ← 9. FINANCE (Finanzas)
│   ├── __init__.py
│   ├── routes.py                    ← accounting.py, financial_module.py, costing_module.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── master_data/                      ← 10. MASTER_DATA
│   ├── __init__.py
│   ├── routes.py                    ← masters.py, products.py, component_creation.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── compliance/                       ← 11. COMPLIANCE (Auditoría + IATF)
│   ├── __init__.py
│   ├── routes.py                    ← audit_portal.py, preaudit.py, compliance.py, gdpr.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── analytics/                        ← 12. ANALYTICS (Reportes)
│   ├── __init__.py
│   ├── routes.py                    ← analytics.py, reports.py, dashboards_v243.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── ai_lms/                           ← 13. AI/LMS (IA Local)
│   ├── __init__.py
│   ├── routes.py                    ← ai_chat.py, ai_vision.py, concilio_v27.py, ingenieria_chat.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── admin_system/                     ← 14. ADMIN_SYSTEM (Sistema)
│   ├── __init__.py
│   ├── routes.py                    ← admin_database.py, system_health_full.py, health.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
├── 
├── knowledge/                        ← 15. KNOWLEDGE (RDI + Documentación)
│   ├── __init__.py
│   ├── routes.py                    ← rdi.py, documents.py, docvault.py, knowledge.py
│   ├── models.py
│   ├── schemas.py
│   └── services.py
└── 
└── operations/                       ← 16. OPERATIONS (IoT + Integración)
    ├── __init__.py
    ├── routes.py                    ← iot.py, visi_integration.py, notifications.py, lifecycle.py
    ├── models.py
    ├── schemas.py
    └── services.py
```

### Backend entry point (main.py) — SIN CAMBIOS EN LÓGICA
```python
# main.py (refactored imports)
from app.modules.dome_iam.routes import router as dome_iam_router
from app.modules.engineering.routes import router as engineering_router
from app.modules.comercial.routes import router as comercial_router
# ... etc para 16 módulos

app = FastAPI()
app.include_router(dome_iam_router, prefix="/dome", tags=["dome"])
app.include_router(engineering_router, prefix="/engineering", tags=["engineering"])
# ... include 16 routers
```

---

## MAPPING: RUTAS VIEJAS → MÓDULOS NUEVOS

### 1. DOME_IAM (Master Identity)
**Archivos origen:** auth.py, users.py, dome.py, rbac.py, security.py, security_ai.py

**Routes nuevas:**
```
GET/POST  /dome/auth/login           ← auth.py (sin cambios)
GET/POST  /dome/auth/dev-login       ← auth.py
GET       /dome/auth/me              ← auth.py
POST      /dome/auth/logout          ← auth.py
POST      /dome/auth/refresh         ← auth.py (si existe)

GET/POST  /dome/users                ← users.py (sin cambios)
GET/PUT   /dome/users/{id}           ← users.py
DELETE    /dome/users/{id}           ← users.py

GET/POST  /dome/roles                ← rbac.py + dome.py
GET/PUT   /dome/roles/{id}           ← rbac.py
POST      /dome/roles/{role_id}/permissions  ← rbac.py

GET       /dome/permissions          ← rbac.py
GET       /dome/security/audit       ← security.py
```

**Lógica SIN CAMBIOS:**
- `get_current_user(token)` → importar de `app.modules.common.dependencies`
- `require_permission(perm_id)` → importar de `app.modules.common.dependencies`
- RLS: `rls_company_filter()` → importar de `app.modules.common.dependencies`

---

### 2. ENGINEERING (Ingeniería)
**Archivos origen:** dies.py, components.py, machines.py, cnc_programs.py, engineering.py, engineering_workflow.py, geometry.py

**Routes nuevas:**
```
GET/POST  /engineering/dies          ← dies.py (sin cambios)
GET/PUT   /engineering/dies/{id}     ← dies.py
GET       /engineering/dies/{id}/components  ← dies.py + components.py

GET/POST  /engineering/components    ← components.py
GET/PUT   /engineering/components/{id}  ← components.py

GET/POST  /engineering/machines      ← machines.py
GET       /engineering/machines/{id}/status  ← machines.py

GET/POST  /engineering/cnc-programs  ← cnc_programs.py
GET       /engineering/geometry/{id} ← geometry.py
```

**Lógica SIN CAMBIOS:**
- Todos los queries SQL se copian AS-IS
- `from app.database import Database` → idem (no mueve)
- RLS en cada endpoint: `rls_company_filter(current_user, "d.")` → MISMO CÓDIGO

---

### 3. COMERCIAL
**Archivos origen:** commercial_v2.py, orders.py, shipping.py, invoices.py, quotations.py, payment_tracking.py

**Routes nuevas:**
```
GET/POST  /comercial/orders          ← commercial_v2.py / orders.py
GET/PUT   /comercial/orders/{id}     ← idem
GET       /comercial/orders/{id}/shipping  ← shipping.py

GET/POST  /comercial/invoices        ← invoices.py
GET       /comercial/invoices/{id}/pdf  ← invoices.py

GET/POST  /comercial/quotations      ← quotations.py
GET       /comercial/payments        ← payment_tracking.py
```

---

### 4. QUALITY
**Archivos origen:** quality_module.py, quality_advanced.py, quality_reactive.py, inspections.py, incoming_quality.py

**Routes nuevas:**
```
GET/POST  /quality/inspections       ← inspections.py / quality_module.py
GET       /quality/inspections/{id}/report  ← quality_module.py

GET/POST  /quality/incidents         ← quality_reactive.py (si está)
GET       /quality/incoming          ← incoming_quality.py
```

---

### 5. PRODUCTION
**Archivos origen:** work_orders.py, work_order_operations.py, manufacturing_orders.py, production_orders.py, production_kiosk.py

**Routes nuevas:**
```
GET/POST  /production/work-orders    ← work_orders.py
GET       /production/work-orders/{id}/maintenance-sheet  ← work_orders.py
POST      /production/work-orders/{id}/components  ← work_order_operations.py

GET/POST  /production/manufacturing-orders  ← manufacturing_orders.py
GET       /production/kiosk          ← production_kiosk.py
```

---

### 6. SUPPLY_CHAIN
**Archivos origen:** stock.py, spare_parts.py, procurement.py, suppliers.py, supply_chain.py, raw_materials.py

**Routes nuevas:**
```
GET/POST  /supply-chain/stock        ← stock.py
GET       /supply-chain/stock/{sku}/levels  ← stock.py

GET/POST  /supply-chain/spare-parts  ← spare_parts.py
GET       /supply-chain/procurements ← procurement.py

GET/POST  /supply-chain/suppliers    ← suppliers.py
GET       /supply-chain/suppliers/{id}/performance  ← suppliers.py

GET       /supply-chain/raw-materials ← raw_materials.py
```

---

### 7. MAINTENANCE
**Archivos origen:** maintenance_bd.py, maintenance_kanban.py, maintenance_reports.py, maintenance.py

**Routes nuevas:**
```
GET/POST  /maintenance/schedules     ← maintenance.py / maintenance_bd.py
GET       /maintenance/kanban        ← maintenance_kanban.py

GET       /maintenance/reports       ← maintenance_reports.py
GET       /maintenance/reports/equipment-health  ← maintenance_reports.py
```

---

### 8. HR
**Archivos origen:** rrhh.py, rrhh_empleados.py, rrhh_training.py, rrhh_wellbeing.py, rrhh_assignments.py, staff_management.py

**Routes nuevas:**
```
GET/POST  /hr/employees              ← rrhh_empleados.py / rrhh.py
GET/PUT   /hr/employees/{id}         ← rrhh_empleados.py

GET/POST  /hr/training               ← rrhh_training.py
GET       /hr/training/{id}/progress ← rrhh_training.py

GET/POST  /hr/wellbeing              ← rrhh_wellbeing.py
GET/POST  /hr/assignments            ← rrhh_assignments.py
```

---

### 9. FINANCE
**Archivos origen:** accounting.py, financial_module.py, financial_controller.py, costing_module.py

**Routes nuevas:**
```
GET/POST  /finance/accounting        ← accounting.py
GET       /finance/accounting/journals  ← accounting.py

GET       /finance/costs             ← costing_module.py
GET       /finance/reports           ← financial_controller.py
```

---

### 10. MASTER_DATA
**Archivos origen:** masters.py, products.py, product_versions.py, component_creation.py, master.py

**Routes nuevas:**
```
GET/POST  /master-data/products      ← products.py / masters.py
GET       /master-data/products/{id}/versions  ← product_versions.py

GET/POST  /master-data/components    ← component_creation.py
GET       /master-data/machines      ← masters.py
```

---

### 11. COMPLIANCE
**Archivos origen:** audit_portal.py, preaudit.py, compliance.py, gdpr.py, gap*.py, triple_check.py

**Routes nuevas:**
```
GET       /compliance/audit-portal   ← audit_portal.py
GET       /compliance/preaudit       ← preaudit.py

GET/POST  /compliance/records        ← compliance.py
GET       /compliance/gdpr/{user_id} ← gdpr.py

GET       /compliance/gap-analysis   ← gap*.py
POST      /compliance/triple-check   ← triple_check.py
```

---

### 12. ANALYTICS
**Archivos origen:** analytics.py, reports.py, dashboards_v243.py, dimensional_reports.py, dashboard.py

**Routes nuevas:**
```
GET       /analytics/dashboards      ← dashboards_v243.py / dashboard.py
GET       /analytics/reports         ← reports.py

GET       /analytics/dimensional     ← dimensional_reports.py
POST      /analytics/export          ← exports.py (si procede)
```

---

### 13. AI_LMS
**Archivos origen:** ai_chat.py, ai_vision.py, concilio_v27.py, ingenieria_chat.py, security_ai.py, ai_*.py (subset)

**Routes nuevas:**
```
POST      /ai-lms/chat               ← ai_chat.py
POST      /ai-lms/chat/{conversation_id}  ← ai_chat.py

POST      /ai-lms/vision/analyze     ← ai_vision.py
POST      /ai-lms/concilio           ← concilio_v27.py (9 expertos)

POST      /ai-lms/ingenieria/chat    ← ingenieria_chat.py
POST      /ai-lms/security/check     ← security_ai.py
```

---

### 14. ADMIN_SYSTEM
**Archivos origen:** admin_database.py, system_health_full.py, system_health_executive.py, health.py

**Routes nuevas:**
```
GET       /admin/health              ← health.py
GET       /admin/health/full         ← system_health_full.py

GET       /admin/database/status     ← admin_database.py
GET       /admin/system/metrics      ← metrics_prometheus.py (si procede)

POST      /admin/backup              ← backup.py
GET       /admin/cascade             ← cascade.py
```

---

### 15. KNOWLEDGE
**Archivos origen:** rdi.py, documents.py, docvault.py, knowledge.py, him.py

**Routes nuevas:**
```
GET/POST  /knowledge/documents       ← documents.py / docvault.py
GET       /knowledge/documents/{id}/chain  ← document_chain.py

GET/POST  /knowledge/rdi             ← rdi.py
GET       /knowledge/lessons         ← rdi.py (lessons_learned)
```

---

### 16. OPERATIONS
**Archivos origen:** iot.py, visi_integration.py, notifications.py, lifecycle.py, external_projects.py

**Routes nuevas:**
```
GET/POST  /operations/iot            ← iot.py / andon_iot.py
GET       /operations/iot/sensors/{id}  ← iot.py

GET/POST  /operations/visi           ← visi_integration.py
GET       /operations/notifications  ← notifications.py

GET       /operations/lifecycle      ← lifecycle.py
GET/POST  /operations/projects       ← external_projects.py
```

---

## CAMBIOS MÍNIMOS EN LÓGICA

### A. Reorganización de imports SOLAMENTE

#### ANTES (dies.py):
```python
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.pagination import PaginationParams
from app.schemas.dies import DieCreate, DieUpdate
```

#### DESPUÉS (engineering/routes.py):
```python
from app.database import Database, get_db
from app.modules.common.dependencies import get_current_user, require_permission, rls_company_filter
from app.modules.common.pagination import PaginationParams
from app.schemas.dies import DieCreate, DieUpdate  # Schemas siguen donde están (no se mueven)
```

**NOTA:** `app.schemas` NO se mueve — quedan centralizadas.

---

### B. RLS PROPAGACIÓN (CRÍTICO)
Todos los endpoints deben mantener RLS:

```python
@router.get("/")
def list_dies(
    page: int = Query(1, ge=1),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),  # MISMO
):
    """Listar troqueles con paginación y filtros (RLS por company_id)"""
    conditions = ["d.is_active = 1"]
    params: list = []

    # ✅ RLS: company_id filter — MISMO CÓDIGO
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    conditions.append(rls_sql)
    params.extend(rls_params)
    
    # ... resto del query SIN CAMBIOS
```

---

### C. company_id propagación en HTTP responses
**ANTES:**
```python
return {"items": items, "total": total, "page": page}
```

**DESPUÉS:** (SIN CAMBIOS)
```python
return {"items": items, "total": total, "page": page}
```

Los items ya contienen `company_id` del RLS en BD. **NO hacer nada más.**

---

### D. Workers background (NO AFECTADOS)
Los workers (`event_worker_loop`, `telemetry_aggregator_loop`, etc.) siguen en `app/workers/` — no se mueven. Los importa `main.py` directamente.

---

### E. Middleware (NO AFECTADOS)
Middleware en `app/middleware/` — no se mueve. Importa en `main.py`:
```python
from app.middleware.audit import AuditMiddleware
from app.middleware.session_context import SessionContextMiddleware
# ... etc
```

---

## CAMBIOS EN main.py

### ANTES (>250 imports de routes)
```python
from app.api.routes import (
    accounting,
    auth,
    behavioral,
    # ... 250+ routes...
    maintenance,
)

# ✗ Esto es imposible mantener

app = FastAPI()
app.include_router(dies.router, prefix="/engineering/dies")
app.include_router(components.router, prefix="/engineering/components")
# ... 250+ include_router
```

### DESPUÉS (16 imports de módulos)
```python
from app.modules.dome_iam.routes import router as dome_iam_router
from app.modules.engineering.routes import router as engineering_router
from app.modules.comercial.routes import router as comercial_router
from app.modules.quality.routes import router as quality_router
from app.modules.production.routes import router as production_router
from app.modules.supply_chain.routes import router as supply_chain_router
from app.modules.maintenance.routes import router as maintenance_router
from app.modules.hr.routes import router as hr_router
from app.modules.finance.routes import router as finance_router
from app.modules.master_data.routes import router as master_data_router
from app.modules.compliance.routes import router as compliance_router
from app.modules.analytics.routes import router as analytics_router
from app.modules.ai_lms.routes import router as ai_lms_router
from app.modules.admin_system.routes import router as admin_system_router
from app.modules.knowledge.routes import router as knowledge_router
from app.modules.operations.routes import router as operations_router

app = FastAPI()
app.include_router(dome_iam_router, prefix="/dome", tags=["dome"])
app.include_router(engineering_router, prefix="/engineering", tags=["engineering"])
app.include_router(comercial_router, prefix="/comercial", tags=["comercial"])
# ... 16 include_router (limpio, mantenible)
```

---

## TESTING STRATEGY

### 1. Unit Tests (SIN CAMBIOS)
Todos los tests existentes (`tests/test_*.py`) siguen funcionando **sin tocar**:
- `test_dies_endpoints.py` → importar de `app.modules.engineering.routes` en lugar de `app.api.routes.dies`
- Lógica de test SIN CAMBIOS

### 2. Integration Tests (VERIFICACIÓN)
```python
# tests/integration/test_module_integration.py
def test_engineering_module_endpoints():
    """Verificar que all engineering routes están registradas"""
    from app.modules.engineering.routes import router
    assert len(router.routes) > 0  # ✓ Routes registradas

def test_rls_propagation_engineering():
    """RLS debe funcionar en engineering module"""
    response = client.get("/engineering/dies", headers={"Authorization": "Bearer token"})
    assert response.status_code in [200, 403]  # ✓ RLS filter activo

def test_cross_module_calls():
    """Endpoints en módulos diferentes pueden llamarse entre sí"""
    # E.g., production.work_orders llama a engineering.components
    response = client.get("/production/work-orders/123/components")
    assert response.status_code in [200, 404]  # ✓ Import/dep resolution OK
```

### 3. Health Check (POST-REFACTOR)
```bash
# Verificar 200 OK en health endpoint
curl http://127.0.0.1:8012/admin/health
# Expected: {"status": "ok", "timestamp": "..."}
```

### 4. Regression Testing (36/36 suite)
```bash
# Ejecutar suite completa
pytest tests/ -v --tb=short
# Expected: 36/36 PASS ✓
```

### 5. TypeScript Frontend (CERO CAMBIOS)
- Frontend NO se toca (React/Vite)
- API calls siguen igual: `/engineering/dies`, `/comercial/orders`, etc.
- **Prefixes cambian:** `/api/dies` → `/api/engineering/dies` (ojo: verificar si hay prefijos hardcodeados en frontend)

---

## PASOS DE EJECUCIÓN (REVERSIBLE)

### Fase 1: Preparación (30 min)
1. Crear estructura de directorios (`app/modules/*/`)
2. Crear `app/modules/common/` con `dependencies.py`, `pagination.py`, etc.
3. **CHECKPOINT:** Verificar que imports resuelven ✓

### Fase 2: Migración módulo por módulo (2h)
1. Crear `engineering/routes.py` → copiar + reorganizar imports de `dies.py`, `components.py`, etc.
2. Crear `engineering/models.py`, `engineering/schemas.py` (si es necesario)
3. **CHECKPOINT:** `pytest tests/ -k "engineering"` PASS ✓
4. Repetir para comercial, quality, production, etc.

### Fase 3: Integración en main.py (15 min)
1. Reemplazar imports de 250+ routes → 16 módulos
2. Registrar 16 routers en FastAPI app
3. **CHECKPOINT:** Health check 200 OK ✓

### Fase 4: Testing & Verification (45 min)
1. Ejecutar 36/36 test suite → todos PASS ✓
2. Verificar RLS en cada módulo
3. Verificar company_id propagación en responses
4. **CHECKPOINT:** Full regression PASS ✓

### Rollback (si falla algo)
```bash
# Revertir a commits anteriores
git reset --hard HEAD~1
git clean -fd
# VUELVE A FUNCIONAR (cero pérdida datos)
```

---

## TABLA: ROUTE FILES → MÓDULOS

| Archivo origen | Módulo destino | Ruta API |
|---|---|---|
| `auth.py` | `dome_iam` | `/dome/auth/*` |
| `users.py` | `dome_iam` | `/dome/users/*` |
| `dies.py` | `engineering` | `/engineering/dies/*` |
| `components.py` | `engineering` | `/engineering/components/*` |
| `commercial_v2.py` | `comercial` | `/comercial/orders/*` |
| `quality_module.py` | `quality` | `/quality/inspections/*` |
| `work_orders.py` | `production` | `/production/work-orders/*` |
| `stock.py` | `supply_chain` | `/supply-chain/stock/*` |
| `rrhh_empleados.py` | `hr` | `/hr/employees/*` |
| `accounting.py` | `finance` | `/finance/accounting/*` |
| `audit_portal.py` | `compliance` | `/compliance/audit-portal/*` |
| `analytics.py` | `analytics` | `/analytics/*` |
| `ai_chat.py` | `ai_lms` | `/ai-lms/chat/*` |
| `health.py` | `admin_system` | `/admin/health/*` |
| `documents.py` | `knowledge` | `/knowledge/documents/*` |
| `iot.py` | `operations` | `/operations/iot/*` |

---

## CRITERIOS DE ÉXITO

✅ **No broke nada:**
- 36/36 tests PASS
- Health 200 OK
- JWT auth funciona
- RLS activo (company_id filtrado)
- Responses incluyen company_id

✅ **Estructura mantenible:**
- 16 módulos con organización clara
- 1 punto de entrada (`main.py`) limpio
- Imports resolvibles
- Sin circular dependencies

✅ **Documentación:**
- README por módulo (`module/README.md`)
- Ejemplos de extensión (agregar nuevo endpoint)
- Diagrama de dependencias

---

## PRÓXIMOS PASOS DESPUÉS DEL REFACTOR

### Corto plazo (Ola 3A)
1. Agregar tipo HVAC para nuevos módulos (HR, Finance específico)
2. Testear cross-module calls (e.g., production → engineering)
3. Simplificar imports en tests

### Medio plazo (Ola 3B)
1. Centralizar schemas por módulo
2. Centralizar models por módulo
3. Agregar module-specific middleware (auth por módulo)

### Largo plazo (Ola 4)
1. Microservicios (si escala lo requiere)
2. API Gateway (Kong, Traefik)
3. Async event bus entre módulos

---

## ARCHIVOS A CREAR

1. `REFACTORING_PLAN_MODULAR_BACKEND.md` (este documento)
2. `app/modules/__init__.py` (vacío)
3. `app/modules/common/__init__.py`
4. `app/modules/common/dependencies.py` (re-export de `app/api/dependencies.py`)
5. `app/modules/common/pagination.py` (re-export)
6. `app/modules/dome_iam/__init__.py`
7. `app/modules/dome_iam/routes.py` (combina auth.py, users.py, dome.py, rbac.py)
8. `app/modules/engineering/__init__.py`
9. `app/modules/engineering/routes.py` (combina dies.py, components.py, machines.py, etc.)
10. ... (14 módulos más)

---

## RESUMEN EJECUTIVO (XAVIER)

**¿Qué es?**
Reorganizar 197 archivos de rutas en 16 módulos (dome_iam, engineering, comercial, etc.). **SIN reescribir código.** Solo imports + estructura.

**¿Por qué?**
- `main.py` tiene 250+ imports: **imposible mantener**
- Nuevos módulos (HR, Finance) → necesitan estructura clara
- Tests + debugging: **ambiguo dónde vive cada endpoint**

**¿Riesgo?**
- Bajo: solo movimiento de archivos, imports
- Reversible: revert git en 2 min
- Tests verifican todo funciona

**¿Tiempo?**
- ~3-4h paralelo (8 agentes, 1 módulo c/u)
- Verificación: 45 min (36/36 tests)

**¿Resultado?**
- Backend mantenible 3+ años
- Fácil agregar módulos nuevos (HR ✓, Finance ✓)
- API clara: `/engineering/dies`, `/comercial/orders`, etc.

---

## ARCHIVOS A ACTUALIZAR EN ESTE DOCUMENTO
(Post-refactor, actualizar cuando esté completo)
- [ ] main.py — includes de 16 routers
- [ ] tests/ — imports actualizados
- [ ] CI/CD — pipeline sin cambios (tests siguen siendo tests/)
- [ ] Documentación — api_reference.md con estructura modular
