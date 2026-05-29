# ADR-010 — Vulnerabilidades frontend + problemas de acceso/navegación PaverOS

**Status**: proposed_v1
**Date**: 2026-05-20
**Authors**: Director Xavier Fontcuberta (mandato) + Concilio (dictamen) + Opus (análisis + redacción)
**Supersedes**: nada
**Related**: ADR-008 (BD Perfecta), ADR-009 (rol Director único), `[[project-paveros-vuln-6-findings]]`, `VULNERABILITY_ASSESSMENT_CRITICAL_6_FINDINGS.md` (2026-04-20)

## Contexto

Auditoría 47 expertos 2026-04-20 identificó 6 vulnerabilidades críticas en el sistema
PaverOS (entonces PaverBD). Re-auditoría express 2026-05-20 (sesión cierre hilo #13)
mostró que tras 1 mes, **4 de las 6 siguen abiertas o parcialmente abiertas**.

Adicionalmente, el Director pidió explícitamente "solucionar todos los problemas de
acceso y navegación por el frontend de PaverOS" (sesión 2026-05-20, hilo #15 autónomo).
Análisis del routing + sidebar + auth identificó **6 problemas concretos de acceso/nav**
no contemplados en el doc 2026-04-20.

Este ADR consolida ambos diagnósticos y propone una **épica frontend** (paralela a ADR-008
BD Perfecta) para llevar PaverOS a "0,00% fallos" también a nivel aplicación.

## Inventario de problemas

### A. Vulnerabilidades del doc 2026-04-20 (estado al 2026-05-20)

| # | Vuln | Severidad | Estado actual | Evidencia |
|---|---|---|---|---|
| V1 | Cross-Company Data Leakage | 🔴 Crítico | 🟡 Backend OK, frontend sin defensa 2ª | RLS backend pasa (INV-RLS-100, INV-NO-XTENANT). `WorkOrderList.tsx` y similares NO filtran `company_id` en cliente |
| V2 | N+1 Query Pattern | 🟠 Alto | 🔴 NO resuelto | 0 ocurrencias de `joinedload`/`selectinload` en `backend/app/` |
| V3 | Concurrency Last Write Wins | 🟠 Alto | 🔴 NO resuelto | 0 `If-Match`/`ETag`/`row_version` |
| V4 | Soft-Delete Filtering Missing | 🟠 Alto | 🔴 NO resuelto | Solo 1 archivo frontend (`MasterData.tsx`) filtra `deleted_at` |
| V5 | Incomplete Backend Validation | 🟠 Alto | ✅ Resuelto | 1562 `Field(gt/ge/lt/le/min_length/...)` en 104 schemas |
| V6 | State Loss on Navigation | 🟡 Medio | 🟡 Parcial | 12 `useSearchParams` en 6 páginas (la mayoría no persiste filtros) |

### B. Problemas de acceso/navegación detectados 2026-05-20

| # | Problema | Severidad | Hallazgo |
|---|---|---|---|
| A1 | Rutas sin `minLevel` en `App.tsx` | 🟠 Alto | ~40 rutas (`/dies`, `/products`, `/work-orders`, `/cnc-programs`, `/stock`, `/oee-dashboard`, `/iot-monitor`, etc.) solo verifican `isAuthenticated`. Cualquier autenticado entra por URL directa, aunque el sidebar lo oculte por su `minLevel` |
| A2 | Docstring DashboardRouter desactualizado | 🟡 Bajo | `pages/DashboardRouter.tsx:5-21` describe niveles 1-5 como tope. Tras V387/ADR-009 existe L7. Cosmético pero engañoso para nuevos colaboradores |
| A3 | Logout fire-and-forget | 🟡 Medio | `AuthContext.tsx:127-134` llama `api.post('/auth/logout')` sin esperar respuesta. Si backend falla a borrar cookie, frontend cree que cerró sesión pero la cookie persiste |
| A4 | Sidebar fallback "mostrar todo" | 🟡 Medio | `useActiveSidebarRoutes.ts:39-47`: si `/sidebar/tree` falla o BD vacía, sidebar muestra TODO (no filtra por BD). Failsafe inverso al safe-by-default |
| A5 | Inactividad 30 min hardcoded | 🟡 Bajo | `AuthContext.tsx:51`: `INACTIVITY_TIMEOUT_MS = 30 * 60 * 1000`. No configurable por rol ni por entorno. Operario L1 puede necesitar más, admin L7 menos |
| A6 | DashboardRouter sin redirect a /portal cuando no aplica ninguno | 🟡 Bajo | Si `getDefaultDashboard()` cae en `'general'` (línea 127), muestra `Dashboard.tsx` sin contexto departamental. Mejor redirect a `/portal` con landing page con grandes botones |

## Decisión

Crear **épica "PaverOS Frontend Perfecto"** paralela a ADR-008 (BD Perfecta), con
4 categorías de acciones:

### Categoría P (Privacidad / Cross-tenant)
- **P1**: Añadir defense in depth `company_id` filter en frontend en componentes que listan datos cross-tenant (`WorkOrderList`, `EmployeeList`, `OrderList`, `IncidentList`, etc.). Aprox 20-30 componentes. (Resuelve V1)
- **P2**: Reforzar gate backend listas: validar que `current_user.company_id` matchea con resultados antes de devolver. (Defense in depth back+front)

### Categoría R (Reliability / Concurrencia + performance)
- **R1**: Añadir columna `row_version` (SQL Server `rowversion`/`timestamp`) a tablas editables (~15-20: `staff`, `work_orders`, `dies`, `products`, `quotations`, etc.). Backend valida `If-Match` header en PUT/PATCH. (Resuelve V3)
- **R2**: Refactor endpoints listados pesados a stored procedures con JOIN o eager loading. Identificar top-10 endpoints por latencia. (Resuelve V2)

### Categoría A (Acceso / Navegación)
- **A1.1**: Mapeo de cada ruta a `minLevel` mínimo. Decisión Director con organigrama:
  - `/dies`, `/dies/:id` → ¿operarios L1 ven troqueles?
  - `/products`, `/products/:id` → ¿operarios L1 ven productos?
  - `/work-orders`, `/work-orders/new`, `/work-orders/:id` → ¿quién crea?
  - `/cnc-programs`, `/cam-import` → ¿técnicos CNC L3?
  - `/kpi` → ¿gerencia L4+?
  - `/oee-dashboard`, `/iot-monitor` → ¿operarios L1 ven KPIs?
  - `/incidents`, `/traceability` → ¿todos L1?
  - `/raw-materials`, `/external-projects` → ¿comerciales L2+?
- **A2.1**: Actualizar comments `DashboardRouter.tsx` para reflejar L7 (Director) post-V387.
- **A3.1**: Refactor `logout` para `await` la respuesta backend antes de limpiar estado.
- **A4.1**: Cambiar fallback `useActiveSidebarRoutes` de "mostrar todo" a "mostrar core mínimo" (`/`, `/portal`, `/change-password`, logout). Seguridad sobre comodidad.
- **A5.1**: Mover `INACTIVITY_TIMEOUT_MS` a `.env` y permitir override por rol (futuro).
- **A6.1**: Si `getDefaultDashboard()` retorna `'general'` Y `security_level <= 2`, redirect a `/portal` en lugar de `/dashboard`.

### Categoría D (Data integrity / UX)
- **D1**: Frontend filtra `deleted_at` defensivamente en componentes que listan (~10-15). Backend ya filtra; añadir warn log si llegan deleted. (Resuelve V4)
- **D2**: `useSearchParams` en TODAS las páginas con filtros (`WorkOrderList`, `EmployeeList`, `IncidentList`, etc.). Aprox 10-15 componentes. (Resuelve V6)

## Mini-dictamen Concilio

- 🔐 **CISO**: V1 (cross-company) es crítico para GDPR. P1 + P2 = prioridad 0. Las rutas sin `minLevel` (A1) son **fuga de funcionalidad**: un operario L1 puede navegar a `/admin/system` directamente (RequireAuth solo verifica isAuthenticated, pero ese SÍ tiene minLevel=6). Verificar caso por caso.
- 🧠 **Arquitecto BD/Backend**: R1 requiere migración BD (V394+). R2 requiere refactor backend (~5-10 endpoints). Conservar API actual; rolling deployment posible.
- 🧾 **CFO**: SoD se refuerza con A1.1 (minLevel a cada ruta). Sin esto, "control de acceso" es solo cosmético del sidebar.
- 🔬 **QA**: Cada categoría requiere test suite. Reusar marco `TESTING_PLAN_47_EXPERTS_47000_CASES.md` migrado a `F:/PaverOS/docs/frontend/`.
- 📚 **DPO**: V4 (soft-delete) es requisito GDPR. Si un usuario solicita borrado y aparece en reportes, multa potencial. Prioridad alta.
- 🤖 **CIO/IA**: IA local puede detectar V1/V4 en runtime (observabilidad PaverOS ya en sitio: schema `ai` con 29 tablas). Útil como capa adicional defense in depth mientras se cierran código.

## Plan de remediación por sprints

Orden sugerido (P0 antes que F):

| Sprint | Acciones | Duración estimada | Resuelve |
|---|---|---|---|
| S1 (P0) | A1.1 mapeo minLevel + parche App.tsx | 1 día (Director decide niveles) | A1 (parcial V1) |
| S2 (P0) | P1 defense in depth frontend | 2-3 días | V1 completo |
| S3 (D) | D1 soft-delete filtering frontend + warn log | 1 día | V4 |
| S4 (D) | D2 useSearchParams universal | 1-2 días | V6 |
| S5 (R) | R1 row_version migration + If-Match backend | 2-3 días | V3 |
| S6 (A) | A2.1 + A3.1 + A4.1 + A5.1 + A6.1 (acceso/nav) | 1 día | A2-A6 |
| S7 (R) | R2 N+1 refactor endpoints top-10 | 3-5 días | V2 |

Total: **9-15 días** para PaverOS Frontend Perfecto.

## Consecuencias

### Positivas
- Sistema cumple GDPR + IATF con defensa en profundidad
- Operarios L1 ya no acceden a funcionalidad de gerencia por URL directa
- Rendimiento listas mejora 10-100× tras R2
- Concurrencia segura tras R1 (no más "uno pisa al otro")

### Negativas
- Sprint 1 (mapeo minLevel) requiere **decisión Director** del organigrama. Sin esto, todo bloqueado
- R1 introduce campo `row_version` en muchas tablas; clientes legacy que ignoren `If-Match` empezarán a recibir 409 Conflict (UX cambio visible)
- Test suite 47 expertos necesita ejecutarse end-to-end (47.000 casos) → 12-16h de cómputo

### Mitigaciones
- Sprint 1 puede arrancar con valores propuestos (este ADR sugiere por ruta) + Director valida en sesión 1 día
- R1 puede ser opt-in por tabla (no big bang)
- Test suite paralelizable (5 grupos de expertos × 100 casos cada uno)

## Decisiones pendientes Director

### D1 (bloqueante para Sprint 1)
¿Quieres revisar el mapeo de `minLevel` por ruta o lo decido yo basándome en convenciones razonables (`/work-orders` → L2, `/admin/*` → L6, `/kpi` → L4, etc.)?

### D2 (no bloqueante)
¿Sprint 7 (V2 N+1) entra en alcance ahora o lo dejamos para cuando llegue carga real (operarios reales)?

### D3 (no bloqueante)
¿`INACTIVITY_TIMEOUT_MS` configurable por rol queda fuera de alcance MVP?

## Sign-off

| Rol | Voto | Nota |
|---|---|---|
| Director | pending | Mandato confirmado, decisiones D1-D3 pendientes |
| CISO | ✅ | Aprobado, V1+V4 prioridad 0 |
| Arquitecto BD | ✅ | R1 viable con rolling deployment |
| CFO | ✅ | SoD reforzada con A1.1 |
| DPO | ✅ | GDPR cubierto por V4+D1 |
| QA | ✅ | Marco testing ya disponible |
| PM | ✅ | 9-15 días alcanzable |

## Artefactos relacionados

- `F:/PaverOS/docs/security/VULNERABILITY_ASSESSMENT_CRITICAL_6_FINDINGS.md` (doc original 47 expertos)
- `[[project-paveros-vuln-6-findings]]` (memoria auditoría express 2026-05-20)
- `F:/PaverOS/frontend/src/App.tsx` (routing y RequireAuth)
- `F:/PaverOS/frontend/src/contexts/AuthContext.tsx` (logout, inactividad)
- `F:/PaverOS/frontend/src/hooks/useActiveSidebarRoutes.ts` (fallback sidebar)
- `F:/PaverOS/frontend/src/pages/DashboardRouter.tsx` (redirect post-login)
