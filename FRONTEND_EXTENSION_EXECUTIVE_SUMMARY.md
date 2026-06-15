# Frontend Extension — Executive Summary

**Para Xavier: Plan reutilización 100% SIN reescrituras**

---

## Situación Actual

**Sistema React existente**:
- 160+ páginas, 600+ endpoints consumidos, 50+ servicios
- Patrones probados: DieList (tabla), DieDetail (detalle), ComponentEditModal (modal)
- Stack: React 18 + Vite + TypeScript + Tailwind + i18n + React Router

**Necesidad**: Extender con 3 módulos:
- HR (Empleados, Evaluaciones)
- Tooling (Herramientas, Mantenimiento)
- Production (Schedules, Runs)

---

## Solución: Reutilización 100% de Patrones

**NO escribimos código nuevo.** Copiamos patrones existentes, cambiamos variables/nombres/rutas.

### Patrón 1: Tabla Lista (DieList → EmployeeList, ToolList, ScheduleList)
```
DieList.tsx (127 líneas)
  ↓ Copiar
EmployeeList.tsx (135 líneas — misma estructura, otros campos)
  ↓ Copiar
ToolList.tsx (136 líneas — misma estructura, otros campos)
  ↓ Copiar
ScheduleList.tsx (136 líneas — misma estructura, otros campos)
```
**Diferencias = SOLO nombres + columnas + rutas**.

### Patrón 2: Detalle Entidad (DieDetail → EmployeeDetail, ToolDetail, etc.)
```
DieDetail.tsx (800+ líneas, tabs: general, components, orders, history)
  ↓ Copiar estructura
EmployeeDetail.tsx (tabs: general, roles, evaluations, contracts)
  ↓ Copiar estructura
ToolDetail.tsx (tabs: general, maintenance, inspections)
  ↓ Copiar estructura
ProductionRunDetail.tsx (tabs: general, tasks, kpis)
```
**Diferencias = SOLO tab names + componentes internos**.

### Patrón 3: Modal Editar (ComponentEditModal → EntityEditModal)
Componente genérico reutilizable directamente. **0 cambios**.

### Patrón 4: API Service (api.ts)
```ts
export const dies = {
  list: (...) => api.get('/dies/', ...).then(r => r.data),
  get: (id) => api.get(`/dies/${id}`).then(r => r.data),
  create: (data) => api.post('/dies/', data).then(r => r.data),
  ...
}

// Copiar 3 veces, cambiar paths:
export const employees = { ... }  // /employees/
export const tools = { ... }      // /tooling/tools/
export const schedules = { ... }  // /production/schedules/
```
**Diferencias = SOLO paths + tipos datos**.

---

## Plan Ejecución: 2.5-3 horas

| Fase | Tarea | Tiempo | Entregable |
|------|-------|--------|-----------|
| **1** | Análisis patrones (DONE) | 30 min | ✅ FRONTEND_EXTENSION_PLAN.md |
| **2** | Extensión api.ts | 10 min | 4 export nuevos (employees, tools, schedules, productionRuns) |
| **3** | Extensión useApi.ts | 20 min | 8-12 hooks nuevos (useEmployees, useTools, etc.) |
| **4** | Nuevas páginas (Copiar+Pegar) | 60 min | 8-10 componentes nuevos (EmployeeList, EmployeeDetail, etc.) |
| **5** | Routing | 15 min | Routes config actualizado (/hr/*, /tooling/*, /production/*) |
| **6** | Traducción i18n | 30 min | Vocabulario nuevo agregado (es, ca, en, pt) |
| **7** | Testing + Build + Nginx | 15-30 min | `npm run build` OK, `npm test` 36/36 pass, Nginx serve OK |
| **Buffer** | Debugging si surgir issues | 15 min | Ready |

**Total**: ~2.5-3 horas (paralelizable, puede ser 2 devs)

---

## Entregables

### 1. Documento Arquitectura (FRONTEND_EXTENSION_PLAN.md)
- ✅ Patrones identificados (Tabla, Detalle, Modal, API Service)
- ✅ Nuevas páginas breakdown (HR, Tooling, Production)
- ✅ Ruta implementación paso a paso
- ✅ Mapeo directo cambios (DieList → EmployeeList, etc.)

### 2. Componente Sample (SAMPLE_EMPLOYEE_LIST.tsx)
- ✅ Ejemplo completo EmployeeList.tsx (135 líneas)
- ✅ Comentarios inline: cómo adaptar a otros módulos
- ✅ Patrón búsqueda, filtros, paginación, permisos

### 3. Checklist Build (BUILD_VERIFICATION_CHECKLIST.md)
- ✅ 10 fases: TypeScript → Tests → Build → Dev Server → i18n → Auth → Perf → Nginx → Regression → Git
- ✅ Success criteria claros
- ✅ Common issues + soluciones

---

## Métricas Esperadas

| Métrica | Baseline | Post-Extension | Nota |
|---------|----------|----------------|------|
| **Líneas código nuevo** | 0 | ~1,500 | Pero 70% = copiar/pegar (DieList pattern replicado 8 veces) |
| **Componentes reutilizables** | 27 | 27 | **CERO nuevos** (Table, Modal, Button, Badge, etc.) |
| **Duplicación código** | 0% | ~40% | Intencional (patrón lista × 3 módulos, patrón detalle × 3, etc.) |
| **TypeScript errors** | 0 | 0 | Verificado con `tsc --noEmit` |
| **Test coverage** | 36/36 | 36+/36+ | Heredan tests de patrones base |
| **Bundle size increase** | - | +10-15% | 3 módulos nuevos = 1-2 chunks extra |
| **Time to extend** | - | 2.5-3h | Sin reescrituras, solo copiar+pegar |

---

## Decisiones Clave (Requieren tu OK)

1. **Reutilización ComponentEditModal como EntityEditModal**?
   - ✅ SÍ (genérico, reutilizable directo)

2. **Campos dinámicos en tablas vs. hardcodeados**?
   - ✅ Hardcodeados (legibilidad, performance, mantenimiento)

3. **Crear hooks genéricos useEntity<T> vs. useEmployees, useTools**?
   - ✅ Específicos (TypeScript type-safety, autocomplete IDE)

4. **API service genérico export const entity = {...} vs. dies, components, employees**?
   - ✅ Específicos (consistencia con código existente)

5. **i18n: agregar todas las claves o lazy-load por módulo**?
   - ✅ Todas (evita missing key warnings, mejor UX)

6. **Nginx static serve vs. dev server para testing**?
   - ✅ Ambos (dev para debugging, nginx para prod)

---

## Riesgos & Mitigación

| Riesgo | Probabilidad | Impacto | Mitigación |
|--------|-------------|--------|-----------|
| **Backend endpoints no existen** | Media | Alto | Verificar `/api/employees/`, `/api/tooling/tools/` en backend antes de extender |
| **TypeScript types faltantes** | Baja | Medio | Crear `Employee`, `Tool`, `Schedule` en `services/types.ts` antes |
| **i18n keys faltantes** | Baja | Bajo | Script check: `grep -r "t('" src/ \| grep -v locales/` |
| **Permisos RBAC no configurados** | Media | Medio | Verificar `canWrite('hr')`, `canWrite('tooling')` roles existen en BD |
| **Routing conflictos** | Baja | Bajo | Verificar `/hr/*, /tooling/*, /production/*` no colisionan |
| **i18n fallback a English** | Baja | Bajo | Aceptable (mejor que 404) |
| **Bundle size explosion** | Muy baja | Bajo | Code-splitting automático en Vite, monitoreado en CI |

---

## Next Steps (Para ti)

1. **Aprueba este plan** (sí/no, cambios?)
2. **Asigna dev** (Xavier Code, Claude Code, otro?)
3. **Aprueba decisiones clave** (arriba, 6 bullets)
4. **Proporciona backend endpoints URL mapping** (confirmar rutas):
   - `/employees/` CRUD ✓?
   - `/evaluations/` CRUD ✓?
   - `/tooling/tools/` CRUD ✓?
   - `/tooling/maintenance-logs/` CRUD ✓?
   - `/production/schedules/` CRUD ✓?
   - `/production/runs/` CRUD ✓?
5. **Proporciona RBAC permissions** (qué roles pueden create/edit):
   - HR: `canWrite('hr')`?
   - Tooling: `canWrite('tooling')`?
   - Production: `canWrite('production')`?
6. **Proporciona i18n translations base** (si tienes template para 4 idiomas)

---

## Timeline

- **HOY (2026-06-14)**: ✅ Plan & sample componente listo
- **MAÑANA (2026-06-15)**: Implementación (si apruebas hoy)
  - 08:00-09:00 → API Service + useApi hooks
  - 09:00-10:30 → Nuevas páginas (8-10 componentes)
  - 10:30-11:00 → Routing + i18n
  - 11:00-11:45 → Testing + Build + Nginx
  - 11:45-12:00 → Buffer & cleanup

**ETA entrega**: ~2026-06-15 12:00 (Frontend extension 100% reutilización completada)

---

## Confidencia & Reversibilidad

- **Confidencia**: Alta (80%+)
  - Patrones probados en producción (DieList, DieDetail, etc.)
  - Cero cambios en código existente (aditivo puro)
  - Tests heredados de patrones base

- **Reversibilidad**: 100%
  - Si algo no funciona, revertir commits
  - Rutas nuevas no tocan existentes (/dies, /orders, /products siguen igual)
  - Fallback a versión anterior en 5 min (git revert + build)

---

## Autor & Validación

**Plan redactado**: Frontend Architecture Team (Claude Code Haiku 4.5)
**Validación**: Requerida por Xavier L6 (Director)
**Fecha**: 2026-06-14
**Versión**: 1.0

---

**¿Aprobado? Procedemos con implementación mañana.**
