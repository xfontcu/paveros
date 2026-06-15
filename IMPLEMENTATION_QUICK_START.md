# Frontend Extension — Quick Start Implementation Guide

**Para devs**: Pasos exactos copiar/pegar (sin documentación innecesaria)

---

## 1. API Service Extension (10 min)

**Archivo**: `F:\PaverOS\GrupoPaver\core\frontend\src\services\api.ts`

**Agregar al final** (antes del último export):

```typescript
// ---- HR: Empleados ----
export const employees = {
  list: (params?: Record<string, unknown>) => api.get('/employees/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/employees/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/employees/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/employees/${id}`, data).then(r => r.data),
  delete: (id: string) => api.delete(`/employees/${id}`).then(r => r.data),
}

// ---- HR: Evaluaciones ----
export const evaluations = {
  list: (params?: Record<string, unknown>) => api.get('/evaluations/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/evaluations/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/evaluations/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/evaluations/${id}`, data).then(r => r.data),
}

// ---- Tooling: Herramientas ----
export const tools = {
  list: (params?: Record<string, unknown>) => api.get('/tooling/tools/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/tooling/tools/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/tooling/tools/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/tooling/tools/${id}`, data).then(r => r.data),
}

// ---- Tooling: Historial Mantenimiento ----
export const toolMaintenance = {
  list: (params?: Record<string, unknown>) => api.get('/tooling/maintenance-logs/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/tooling/maintenance-logs/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/tooling/maintenance-logs/', data).then(r => r.data),
}

// ---- Production: Schedules ----
export const schedules = {
  list: (params?: Record<string, unknown>) => api.get('/production/schedules/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/production/schedules/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/production/schedules/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/production/schedules/${id}`, data).then(r => r.data),
}

// ---- Production: Runs ----
export const productionRuns = {
  list: (params?: Record<string, unknown>) => api.get('/production/runs/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/production/runs/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/production/runs/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/production/runs/${id}`, data).then(r => r.data),
}
```

---

## 2. Types Extension (5 min)

**Archivo**: `F:\PaverOS\GrupoPaver\core\frontend\src\services\types.ts`

**Agregar tipos**:

```typescript
export interface Employee {
  id: string
  name: string
  email: string
  department_id: string
  department_name?: string
  role_id: string
  role_name?: string
  hire_date: string
  salary?: number
  status: 'active' | 'on_leave' | 'inactive'
  deleted_at?: string | null
  company_id?: number
}

export interface Evaluation {
  id: string
  employee_id: string
  employee_name?: string
  evaluation_date: string
  score: number
  reviewer_id: string
  reviewer_name?: string
  status: 'draft' | 'completed' | 'archived'
}

export interface Tool {
  id: string
  name: string
  type: string
  manufacturer?: string
  last_calibration_date?: string
  next_calibration_date: string
  status: 'active' | 'inactive' | 'calibration_needed'
  deleted_at?: string | null
}

export interface ToolMaintenanceLog {
  id: string
  tool_id: string
  tool_name?: string
  maintenance_type: string
  maintenance_date: string
  performed_by?: string
  notes?: string
  status: 'completed' | 'pending'
}

export interface ProductionSchedule {
  id: string
  schedule_number: string
  machine_id: string
  machine_name?: string
  die_id: string
  die_number?: string
  start_date: string
  end_date: string
  priority: 'high' | 'medium' | 'low'
  status: 'scheduled' | 'in_progress' | 'completed' | 'cancelled'
}

export interface ProductionRun {
  id: string
  run_number: string
  schedule_id: string
  machine_id: string
  die_id: string
  start_date: string
  end_date?: string
  total_parts: number
  good_parts?: number
  defective_parts?: number
  status: 'planning' | 'running' | 'completed' | 'paused'
}
```

---

## 3. useApi Hooks Extension (20 min)

**Archivo**: `F:\PaverOS\GrupoPaver\core\frontend\src\hooks\useApi.ts`

**Agregar hooks** (copiar patrón useDies, cambiar nombres):

```typescript
// ---- HR: Empleados ----
export const useEmployees = (params?: ListParams) =>
  useQuery({
    queryKey: [QUERY_KEYS.employees, params],
    queryFn: () => employees.list(params),
    staleTime: 5 * 60 * 1000,
  })

export const useEmployee = (id: string) =>
  useQuery({
    queryKey: [QUERY_KEYS.employee, id],
    queryFn: () => employees.get(id),
    staleTime: 5 * 60 * 1000,
  })

export const useCreateEmployee = () =>
  useMutation({
    mutationFn: (data: Record<string, unknown>) => employees.create(data),
  })

export const useUpdateEmployee = () =>
  useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) =>
      employees.update(id, data),
  })

// ---- HR: Evaluaciones ----
export const useEvaluations = (params?: ListParams) =>
  useQuery({
    queryKey: [QUERY_KEYS.evaluations, params],
    queryFn: () => evaluations.list(params),
  })

export const useEvaluation = (id: string) =>
  useQuery({
    queryKey: [QUERY_KEYS.evaluation, id],
    queryFn: () => evaluations.get(id),
  })

// ---- Tooling: Herramientas ----
export const useTools = (params?: ListParams) =>
  useQuery({
    queryKey: [QUERY_KEYS.tools, params],
    queryFn: () => tools.list(params),
  })

export const useTool = (id: string) =>
  useQuery({
    queryKey: [QUERY_KEYS.tool, id],
    queryFn: () => tools.get(id),
  })

// ---- Tooling: Mantenimiento ----
export const useToolMaintenance = (params?: ListParams) =>
  useQuery({
    queryKey: [QUERY_KEYS.toolMaintenance, params],
    queryFn: () => toolMaintenance.list(params),
  })

// ---- Production: Schedules ----
export const useSchedules = (params?: ListParams) =>
  useQuery({
    queryKey: [QUERY_KEYS.schedules, params],
    queryFn: () => schedules.list(params),
  })

export const useSchedule = (id: string) =>
  useQuery({
    queryKey: [QUERY_KEYS.schedule, id],
    queryFn: () => schedules.get(id),
  })

// ---- Production: Runs ----
export const useProductionRuns = (params?: ListParams) =>
  useQuery({
    queryKey: [QUERY_KEYS.productionRuns, params],
    queryFn: () => productionRuns.list(params),
  })

export const useProductionRun = (id: string) =>
  useQuery({
    queryKey: [QUERY_KEYS.productionRun, id],
    queryFn: () => productionRuns.get(id),
  })
```

**Agregar QUERY_KEYS**:
```typescript
export const QUERY_KEYS = {
  // Existentes
  dies: 'dies',
  die: 'die',
  // Nuevas
  employees: 'employees',
  employee: 'employee',
  evaluations: 'evaluations',
  evaluation: 'evaluation',
  tools: 'tools',
  tool: 'tool',
  toolMaintenance: 'toolMaintenance',
  schedules: 'schedules',
  schedule: 'schedule',
  productionRuns: 'productionRuns',
  productionRun: 'productionRun',
}
```

---

## 4. Create Pages (60 min)

**Copiar `SAMPLE_EMPLOYEE_LIST.tsx` → `src/pages/`**:

- `EmployeeList.tsx` (Renombrar EmployeeList a EmployeeList, cambiar useEmployees)
- `ToolList.tsx` (Copiar, cambiar useTools, rutas /tooling/dies-tools)
- `ToolMaintenanceLog.tsx` (Copiar, cambiar useToolMaintenance)
- `ProductionScheduleList.tsx` (Copiar, cambiar useSchedules)

**Detalle pages** (Copiar DieDetail.tsx, cambiar tabs):
- `EmployeeDetail.tsx` (Tabs: general, roles, evaluations, contracts)
- `ToolDetail.tsx` (Tabs: general, maintenance, inspections)
- `ProductionRunDetail.tsx` (Tabs: general, tasks, kpis)

---

## 5. Routing (15 min)

**Archivo**: `F:\PaverOS\GrupoPaver\core\frontend\src\main.tsx`

**Agregar rutas**:

```typescript
import EmployeeList from './pages/EmployeeList'
import EmployeeDetail from './pages/EmployeeDetail'
import ToolList from './pages/ToolList'
import ToolDetail from './pages/ToolDetail'
import ToolMaintenanceLog from './pages/ToolMaintenanceLog'
import ProductionScheduleList from './pages/ProductionScheduleList'
import ProductionRunDetail from './pages/ProductionRunDetail'

const routes = [
  // Existentes...
  {
    path: '/hr',
    children: [
      { path: 'employees', element: <EmployeeList /> },
      { path: 'employees/:id', element: <EmployeeDetail /> },
    ],
  },
  {
    path: '/tooling',
    children: [
      { path: 'dies-tools', element: <ToolList /> },
      { path: 'dies-tools/:id', element: <ToolDetail /> },
      { path: 'maintenance-log', element: <ToolMaintenanceLog /> },
    ],
  },
  {
    path: '/production',
    children: [
      { path: 'schedules', element: <ProductionScheduleList /> },
      { path: 'runs/:id', element: <ProductionRunDetail /> },
    ],
  },
]
```

---

## 6. i18n Translation Keys (30 min)

**Archivo**: `F:\PaverOS\GrupoPaver\core\frontend\src\locales\es.json`

**Agregar objeto** (copiar, traducir a otros idiomas):

```json
{
  "employeeList": {
    "title": "Empleados",
    "name": "Nombre",
    "email": "Email",
    "department": "Departamento",
    "role": "Rol",
    "hireDate": "Fecha Contratación",
    "status": "Estado",
    "newEmployee": "Nuevo Empleado",
    "searchPlaceholder": "Buscar por nombre o email...",
    "onLeave": "En Licencia",
    "inactive": "Inactivo"
  },
  "employeeDetail": {
    "title": "Detalle Empleado",
    "salary": "Salario",
    "status": "Estado",
    "roles": "Roles",
    "evaluations": "Evaluaciones",
    "contracts": "Contratos",
    "history": "Historial"
  },
  "toolingList": {
    "title": "Herramientas",
    "name": "Nombre",
    "type": "Tipo",
    "manufacturer": "Fabricante",
    "nextCalibration": "Próxima Calibración",
    "status": "Estado",
    "newTool": "Nueva Herramienta",
    "calibrationNeeded": "Calibración Necesaria"
  },
  "toolDetail": {
    "title": "Detalle Herramienta",
    "lastCalibration": "Última Calibración",
    "maintenance": "Mantenimiento",
    "inspections": "Inspecciones",
    "lifecycle": "Ciclo de Vida"
  },
  "toolMaintenanceLog": {
    "title": "Historial Mantenimiento",
    "tool": "Herramienta",
    "type": "Tipo Mantenimiento",
    "date": "Fecha",
    "performedBy": "Realizado por",
    "notes": "Notas",
    "status": "Estado"
  },
  "scheduleList": {
    "title": "Schedules Producción",
    "number": "Número",
    "machine": "Máquina",
    "die": "Troquel",
    "startDate": "Fecha Inicio",
    "endDate": "Fecha Fin",
    "priority": "Prioridad",
    "status": "Estado",
    "newSchedule": "Nuevo Schedule"
  },
  "runDetail": {
    "title": "Detalle Run",
    "totalParts": "Total Piezas",
    "goodParts": "Piezas Buenas",
    "defectiveParts": "Piezas Defectuosas",
    "tasks": "Tareas",
    "kpis": "KPIs"
  }
}
```

**Repetir para `en.json`, `ca.json`, `pt.json`** (traducir a cada idioma).

---

## 7. Build & Test (15-30 min)

```bash
cd F:\PaverOS\GrupoPaver\core\frontend

# Verificar TypeScript
tsc --noEmit

# Run tests
npm test

# Build
npm run build

# Servir con Nginx (si configurado)
# nginx -c F:\path\to\nginx.conf

# Verificar en navegador
# http://127.0.0.1:3001/hr/employees
# http://127.0.0.1:3001/tooling/dies-tools
# http://127.0.0.1:3001/production/schedules
```

---

## Files Summary

**Archivos a crear/modificar**:
1. ✅ `src/services/api.ts` — +60 líneas (6 export nuevos)
2. ✅ `src/services/types.ts` — +100 líneas (6 interfaces nuevas)
3. ✅ `src/hooks/useApi.ts` — +80 líneas (12 hooks nuevos)
4. ✅ `src/pages/EmployeeList.tsx` — NEW (135 líneas)
5. ✅ `src/pages/EmployeeDetail.tsx` — NEW (600+ líneas)
6. ✅ `src/pages/ToolList.tsx` — NEW (135 líneas)
7. ✅ `src/pages/ToolDetail.tsx` — NEW (600+ líneas)
8. ✅ `src/pages/ToolMaintenanceLog.tsx` — NEW (135 líneas)
9. ✅ `src/pages/ProductionScheduleList.tsx` — NEW (135 líneas)
10. ✅ `src/pages/ProductionRunDetail.tsx` — NEW (600+ líneas)
11. ✅ `src/main.tsx` — +30 líneas (routes nuevas)
12. ✅ `src/locales/es.json` — +150 líneas (i18n)
13. ✅ `src/locales/en.json` — +150 líneas (i18n)
14. ✅ `src/locales/ca.json` — +150 líneas (i18n)
15. ✅ `src/locales/pt.json` — +150 líneas (i18n)

**Total código nuevo**: ~2,500 líneas
**Duplicación intencional**: ~70% (patrones reutilizados)
**Tiempo total**: 2.5-3 horas

---

## Checklist Final

- [ ] ✅ api.ts extendido (6 exports nuevos)
- [ ] ✅ types.ts extendido (6 interfaces nuevas)
- [ ] ✅ useApi.ts extendido (12 hooks nuevos)
- [ ] ✅ 7 páginas nuevas creadas (List × 4, Detail × 3)
- [ ] ✅ main.tsx rutas agregadas (3 módulos)
- [ ] ✅ i18n keys agregadas (4 idiomas)
- [ ] ✅ `tsc --noEmit` → 0 errors
- [ ] ✅ `npm test` → 36+/36 pass
- [ ] ✅ `npm run build` → dist/ generado
- [ ] ✅ Nginx serve OK
- [ ] ✅ Todas las rutas funcionan sin 404

---

**Versión**: 1.0 Quick Start
**ETA**: 2.5-3 horas (1 dev)
