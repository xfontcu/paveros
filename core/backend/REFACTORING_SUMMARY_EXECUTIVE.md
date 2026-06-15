# Backend Refactoring: Executive Summary

**Para:** Director Xavier  
**De:** Backend Architecture  
**Fecha:** 2026-06-14  
**Estado:** Plan COMPLETO + Sample Code + Testing Strategy

---

## EL PROBLEMA

**Hoy:** Backend tiene 197 archivos de rutas en `app/api/routes/`

```
app/api/routes/
├── dies.py
├── components.py
├── commercial_v2.py
├── quality_module.py
├── rrhh_empleados.py
└── ... 192 más (IMPOSIBLE MANTENER)
```

**main.py tiene 250+ imports** → **línea 70-250 es solo imports**

```python
from app.api.routes import (
    accounting, auth, behavioral, system_status, dies, components,
    tonnage_gate, work_orders, work_order_operations, stock, masters,
    dashboard, dome, exports, users, bulk, crud_generic, db_explorer,
    # ... 192 rutas más ...
)
```

**Problema:** Cuando agregamos nuevos módulos (HR ✓, Finance ✓), la estructura se vuelve inmantenible.

---

## LA SOLUCIÓN

**Reorganizar 197 routes en 16 módulos** (sin reescribir código):

```
app/modules/
├── dome_iam/           ← Auth, Users, RBAC
├── engineering/        ← Troqueles, Componentes, Máquinas
├── comercial/          ← Órdenes, Facturas, Envíos
├── quality/            ← Inspecciones, Control Calidad
├── production/         ← Work Orders, Fabricación
├── supply_chain/       ← Stock, Compras, Proveedores
├── maintenance/        ← Mantenimiento, Planificación
├── hr/                 ← Empleados, Nómina, Capacitación
├── finance/            ← Contabilidad, Costos
├── master_data/        ← Productos, Máquinas, Componentes
├── compliance/         ← Auditoría, IATF, GDPR
├── analytics/          ← Reportes, Dashboards
├── ai_lms/             ← IA Local, Concilio, Vision
├── admin_system/       ← Health, Backups, Monitoreo
├── knowledge/          ← Documentación, RDI
└── operations/         ← IoT, Integraciones, Notificaciones
```

**main.py limpio:** 16 imports, 16 include_router

```python
from app.modules.dome_iam.routes import router as dome_iam_router
from app.modules.engineering.routes import router as engineering_router
# ... 14 más ...

app.include_router(dome_iam_router, prefix="/dome")
app.include_router(engineering_router, prefix="/engineering")
# ... 14 más ...
```

---

## ¿QUÉ CAMBIA? ¿QUÉ NO?

### ✅ SIN CAMBIOS (Lógica 100% preservada)
- **Código en routes:** Copiamos tal cual (`dies.py` → `engineering/routes.py`)
- **RLS funcionamiento:** Igual, `rls_company_filter()` se mantiene
- **Company_id propagación:** Automática (BD filtra via RLS)
- **Tests:** 36/36 siguen pasando
- **Frontend:** Endpoints siguen en `/engineering/dies`, `/comercial/orders`, etc.
- **Database:** Sin cambios
- **Workers:** Sin cambios
- **Middleware:** Sin cambios

### ✏️ SOLO CAMBIOS DE IMPORTS
```
ANTES:
  from app.api.dependencies import get_current_user, rls_company_filter
  from app.api.routes.dies import router

DESPUÉS:
  from app.modules.common.dependencies import get_current_user, rls_company_filter
  from app.modules.engineering.routes import router
```

---

## ESTRUCTURA POR MÓDULO (EJEMPLO: ENGINEERING)

```
app/modules/engineering/
├── __init__.py          (pequeño, solo importa router)
├── routes.py            (✅ dies.py + components.py + machines.py combinados)
├── models.py            (opcional, si hay ORM específico)
├── schemas.py           (opcional, si hay schemas específicos)
└── services.py          (opcional, si hay servicios específicos)
```

**routes.py contenido:**
- `GET /engineering/dies` ← dies.py original
- `POST /engineering/dies` ← dies.py original
- `GET /engineering/components` ← components.py original
- `GET /engineering/machines` ← machines.py original
- `GET /engineering/cnc-programs` ← cnc_programs.py original
- ... (todo lo de engineering.py, engineering_workflow.py, geometry.py)

**Lógica IDÉNTICA,** solo organizados en 1 archivo.

---

## IMPACTO RLS + COMPANY_ID

### ✅ RLS SIGUE FUNCIONANDO

Cada endpoint mantiene:
```python
@router.get("/dies")
def list_dies(..., current_user: dict = Depends(get_current_user)):
    conditions = ["d.is_active = 1"]
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    conditions.append(rls_sql)
    # ... resto del código SIN CAMBIOS
```

**Resultado:**
- Usuario de Pàver (company A) ve SOLO dies de Pàver
- Usuario de Relem (company B) ve SOLO dies de Relem
- Usuario de Fontime (company C) ve SOLO dies de Fontime
- **Director Xavier** (ROL24, admin) ve TODO (bypass RLS) + puede conmutar `system_mode`

### ✅ COMPANY_ID EN RESPONSES

Los queries ya traen `company_id`:
```sql
SELECT d.id, d.company_id, d.die_number, ...
FROM engineering.dies d
WHERE {rls_filter}
```

**Respuesta:**
```json
{
  "items": [
    {"id": "123", "company_id": "20", "die_number": "M-2395", ...}
  ]
}
```

**No hay que hacer nada extra** — RLS en BD filtra, company_id viene automáticamente.

---

## BENEFICIOS

| Aspecto | Hoy | Después |
|---|---|---|
| **Mantenibilidad** | 197 archivos dispersos | 16 módulos claros |
| **Onboarding** | "Dónde vive `/dies`?" | "/engineering/dies → engineering module" |
| **Agregar módulo** | Agregás archivo, editas main.py (250+ líneas) | Creas carpeta, 1 línea en main.py |
| **Debugging** | Grep en 197 archivos | Grep en 1 módulo |
| **Testing** | Tests para 197 rutas | Tests por módulo |
| **Futuro** | Microservicios imposible | Fácil extraer módulo |

---

## RIESGO (BAJO)

| Escenario | Mitigación |
|---|---|
| **Syntax errors** | Verificar con `py_compile` antes de ejecutar |
| **Broken imports** | Ejecutar 36 tests → todos deben PASS |
| **RLS broken** | Unit test `test_rls_propagation.py` verifica |
| **Performance drop** | Performance test (`<100ms` por endpoint) |
| **Something goes wrong** | `git reset --hard` revierte en 2 min |

---

## TIMELINE

| Fase | Tiempo | Qué |
|---|---|---|
| **Preparación** | 30 min | Crear estructura directorios, common/dependencies.py |
| **Refactorización** | 2h | Refactorizar 16 módulos (paralelo: 8 agentes) |
| **Testing** | 45 min | 36 tests + RLS + health |
| **Integración** | 15 min | Actualizar main.py, frontend verify |
| **Total** | **~4h** | (paralelo: 8 agentes, ~1h real time) |

---

## DECISIONES REQUERIDAS

### 1. ¿Aprobamos estructura? 
- [ ] SÍ (16 módulos como se describe)
- [ ] NO (dejar como está)
- [ ] MODIFICAR (especificar cambios)

### 2. ¿Timeline?
- [ ] AHORA (próximas 4h)
- [ ] DESPUÉS DE (especificar fecha)
- [ ] NO HACE FALTA

### 3. ¿Reversibilidad?
- [ ] OK (aceptar reversión via git)
- [ ] REQUERIDA (hacer backup BD antes de empezar)

---

## DOCUMENTACIÓN ENTREGADA

1. **REFACTORING_PLAN_MODULAR_BACKEND.md** (9 páginas)
   - Estructura modular detallada
   - Mapping: 197 routes → 16 módulos
   - Cambios mínimos en lógica
   - Pasos de ejecución

2. **SAMPLE_CODE_ENGINEERING_MODULE.md** (15 páginas)
   - Cómo se ve 1 módulo completo refactorizado
   - Code examples: dies.py, components.py, machines.py refactorizados
   - Imports actualizados
   - Testing examples

3. **TESTING_STRATEGY_REFACTORING.md** (18 páginas)
   - Phases 1-7: Pre-refactor → Post-refactor
   - Unit, integration, functional tests
   - RLS verification
   - Performance checks
   - Rollback procedure

4. **Este documento** (REFACTORING_SUMMARY_EXECUTIVE.md)
   - Overview para decisiones

---

## PRÓXIMO PASO

**Opción A: APROBADO**
→ Comenzar refactorización (Fase 2 en testing strategy)

**Opción B: PENDIENTE**
→ Preguntas / clarificaciones

**Opción C: NO PROCEDE**
→ Mantener estructura actual (197 routes en api/)

---

## CONTACTO

Cualquier duda: Backend Architecture Team

**Documento preparado:** 2026-06-14  
**Estado:** Listo para ejecución  
**Reversibilidad:** 100% (git)  
**Riesgo:** BAJO  
**Impacto XPath:** Cero (lógica idéntica)
