# Frontend Extensión SIN Reescritura — Plan Reutilización 100%

**Objetivo**: Extender React con 3 módulos nuevos (HR, Tooling, Production) usando patrones existentes. Cero código duplicado, 0 rewrites.

---

## 1. PATRONES REUTILIZABLES IDENTIFICADOS

### 1.1 Patrón **Tabla Lista** (DieList → EmployeeList, ToolList, etc.)
**Archivo origen**: `src/pages/DieList.tsx` (127 líneas)

**Estructura**:
```tsx
// 1. Hooks estándar
const { t } = useTranslation()
const navigate = useNavigate()
const { canWrite } = usePermissions()
const { user } = useAuth()

// 2. Search params (URL state)
const [searchParams, setSearchParams] = useSearchParams()
const status = searchParams.get('status') || ''
const search = searchParams.get('q') || ''
const page = Number(searchParams.get('page')) || 1

// 3. API data hook
const { data, isLoading } = useHook({ page, status, search })

// 4. Tabla con columnas dinámicas
<Table columns={columns} data={items} loading={isLoading} />

// 5. Botón crear (si permiso)
{canWrite('module') && <Button onClick={() => navigate('/path/new')} />}
```

**Aplicable a**:
- ✅ HR: `/hr/employees` (tabla empleados con filtro by department, rol)
- ✅ Tooling: `/tooling/dies-tools` (tabla troqueles+herramientas)
- ✅ Production: `/production/schedules` (tabla de schedules)

**Cambios mínimos**:
1. Renombrar hook: `useDies` → `useEmployees`, `useTools`, `useSchedules`
2. Cambiar columnas (campos específicos)
3. Cambiar ruta creación: `/dies/new` → `/hr/employees/new`
4. Traducción i18n: `dieList.*` → `employeeList.*`, etc.

---

### 1.2 Patrón **Detalle Entidad** (DieDetail → EmployeeDetail, ToolDetail, etc.)
**Archivo origen**: `src/pages/DieDetail.tsx` (800+ líneas, estructura tabbed)

**Estructura**:
```tsx
// 1. ID from URL + API fetch
const { id } = useParams()
const { data: entity, isLoading } = useHook(id)

// 2. Tabs (general, components, orders, history)
type Tab = 'general' | 'components' | 'orders' | 'history'
const [activeTab, setActiveTab] = useState<Tab>('general')

// 3. Lazy-load tab content
<Tabs activeTab={activeTab}>
  <Tab name="general"><GeneralInfo /></Tab>
  <Tab name="components"><ComponentsList /></Tab>
  <Tab name="orders"><OrdersList /></Tab>
</Tabs>

// 4. Edit modal (reutilizable)
<ComponentEditModal component={selected} onSave={handleSave} />

// 5. Actions (Edit, Delete, Export)
{canWrite('gmao') && <Button onClick={handleEdit} />}
```

**Aplicable a**:
- ✅ HR: `/hr/employees/:id` (Tabs: perfil, roles, evaluaciones, contratos)
- ✅ Tooling: `/tooling/dies-tools/:id` (Tabs: especificación, historial mantenimiento, inspecciones)
- ✅ Production: `/production/runs/:id` (Tabs: general, tareas, KPIs, historial)

**Cambios mínimos**:
1. Cambiar campos en Tab `general` (salario, department, hire_date vs. cavities, parts_per_stroke)
2. Cambiar Tab names y componentes internos
3. Reutilizar `ComponentEditModal` con props genéricos (o crear `EntityEditModal`)
4. Traducción i18n

---

### 1.3 Patrón **Modal Editar** (ComponentEditModal)
**Archivo origen**: `src/components/ComponentEditModal.tsx` (150+ líneas)

**Estructura**:
```tsx
interface EditModalProps<T> {
  entity: T | null
  onClose: () => void
  onSave: (entity: T) => Promise<void>
}

export default function EntityEditModal<T>({ entity, onClose, onSave }: EditModalProps<T>) {
  const [formData, setFormData] = useState<Partial<T>>(entity || {})
  const [isSaving, setIsSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const handleSave = async () => {
    try {
      setIsSaving(true)
      await onSave(formData as T)
      onClose()
    } catch (err: any) {
      setError(err.message)
    } finally {
      setIsSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
      <div className="bg-white max-w-2xl w-full rounded-lg shadow-xl">
        {/* Header, Form Fields, Save/Cancel buttons */}
      </div>
    </div>
  )
}
```

**Aplicable a**:
- ✅ HR: Editar salary, department, role (mis campos: salary, department_id, role_id)
- ✅ Tooling: Editar nombre, descripción, calibración (campos: name, description, next_calibration_date)
- ✅ Production: Editar schedule, prioridad, estado (campos: scheduled_date, priority, status)

**Cambios = 0** (genérico, reutilizable directo, solo cambiar campos Form)

---

### 1.4 Patrón **API Service** (api.ts)
**Archivo origen**: `src/services/api.ts` (400+ líneas)

**Estructura por módulo**:
```ts
// dies
export const dies = {
  list: (params?) => api.get('/dies/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/dies/${id}`).then(r => r.data),
  create: (data: DieCreate) => api.post('/dies/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/dies/${id}`, data).then(r => r.data),
}

// components
export const components = {
  list: (params?) => api.get('/components/', { params }).then(r => r.data),
  // ...
}
```

**Aplicable a**:
- ✅ HR: `employees`, `evaluations`, `roles` (endpoints: /employees/, /evaluations/, /roles/)
- ✅ Tooling: `tools`, `maintenance_logs` (endpoints: /tooling/tools/, /tooling/maintenance/)
- ✅ Production: `schedules`, `runs` (endpoints: /production/schedules/, /production/runs/)

**Cambios mínimos**:
```ts
// Copiar estructura, cambiar path y tipos
export const employees = {
  list: (params?) => api.get('/employees/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/employees/${id}`).then(r => r.data),
  create: (data: EmployeeCreate) => api.post('/employees/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/employees/${id}`, data).then(r => r.data),
}
```

---

## 2. NUEVAS PÁGINAS (Checklist Implementación)

### 2.1 HR MÓDULO

#### `/hr/employees` (Lista empleados)
**Base**: DieList pattern
- [ ] Archivo: `src/pages/EmployeeList.tsx` (copiar DieList, cambiar nombres)
- [ ] Columnas: id, name, email, department, role, hire_date, status
- [ ] Hook: `useEmployees(params)` (copiar `useDies` en `useApi.ts`)
- [ ] Filtros: department, role, status
- [ ] Traducción i18n: `employeeList.*`
- [ ] Botón crear: `/hr/employees/new` (→ `EmployeeFormPage`)

#### `/hr/employees/:id` (Detalle empleado)
**Base**: DieDetail pattern
- [ ] Archivo: `src/pages/EmployeeDetail.tsx` (copiar DieDetail, cambiar tabs)
- [ ] Tabs:
  - `general` — perfil, salary, hire_date, status
  - `roles` — roles asignados (tabla)
  - `evaluations` — evaluaciones (tabla linked)
  - `contracts` — contratos (tabla linked)
  - `history` — cambios (audit log)
- [ ] Hook: `useEmployee(id)`, `useEmployeeEvaluations(id)`
- [ ] Modal editar: Reutilizar `ComponentEditModal` (renombrar a `EntityEditModal`)
- [ ] Traducción i18n: `employeeDetail.*`

#### `/hr/employees/new` (Crear empleado)
**Base**: DieDetail form or FormPage pattern
- [ ] Archivo: `src/pages/EmployeeForm.tsx` (nuevo, o reutilizar componente)
- [ ] Form fields: name, email, department_id, role_id, hire_date, salary
- [ ] Validación: email único, department exists
- [ ] Hook: `useCreateEmployee(data)`
- [ ] Success: redirigir a `/hr/employees/:id`

#### `/hr/evaluations` (Tabla evaluaciones)
**Base**: DieList pattern
- [ ] Archivo: `src/pages/EvaluationList.tsx`
- [ ] Columnas: employee_name, evaluation_date, score, reviewer, status
- [ ] Filtros: employee, date_range, status
- [ ] Hook: `useEvaluations(params)`
- [ ] Traducción i18n: `evaluationList.*`

---

### 2.2 TOOLING MÓDULO

#### `/tooling/dies-tools` (Tabla troqueles + herramientas)
**Base**: DieList pattern
- [ ] Archivo: `src/pages/DiesToolsList.tsx`
- [ ] Columnas: name, type, manufacturer, last_calibration, next_calibration, status
- [ ] Filtros: type, manufacturer, calibration_status
- [ ] Hook: `useTooling(params)` (endpoint: /tooling/tools/)
- [ ] Traducción i18n: `toolingList.*`

#### `/tooling/dies-tools/:id` (Detalle herramienta)
**Base**: DieDetail pattern
- [ ] Archivo: `src/pages/ToolDetail.tsx`
- [ ] Tabs:
  - `general` — especificación, calibración, estado
  - `maintenance` — historial mantenimiento
  - `inspections` — inspecciones de calidad
  - `lifecycle` — ciclo de vida
- [ ] Hook: `useTool(id)`, `useToolMaintenance(id)`
- [ ] Traducción i18n: `toolDetail.*`

#### `/tooling/maintenance-log` (Tabla historial)
**Base**: DieList pattern
- [ ] Archivo: `src/pages/ToolMaintenanceLog.tsx`
- [ ] Columnas: tool_name, maintenance_type, date, performed_by, notes, status
- [ ] Filtros: tool, maintenance_type, date_range
- [ ] Hook: `useToolMaintenanceLogs(params)`
- [ ] Traducción i18n: `toolMaintenanceLog.*`

---

### 2.3 PRODUCTION MÓDULO

#### `/production/schedules` (Tabla schedules)
**Base**: DieList pattern
- [ ] Archivo: `src/pages/ProductionScheduleList.tsx`
- [ ] Columnas: schedule_id, machine, die, start_date, end_date, priority, status
- [ ] Filtros: machine, priority, status, date_range
- [ ] Hook: `useSchedules(params)`
- [ ] Traducción i18n: `scheduleList.*`

#### `/production/runs/:id` (Detalle run)
**Base**: DieDetail pattern
- [ ] Archivo: `src/pages/ProductionRunDetail.tsx`
- [ ] Tabs:
  - `general` — info básica, máquina, troquel, estado
  - `tasks` — tareas de producción
  - `kpis` — OEE, ciclo tiempo, defects
  - `history` — cambios
- [ ] Hook: `useProductionRun(id)`, `useRunKPIs(id)`
- [ ] Traducción i18n: `runDetail.*`

---

## 3. RUTA IMPLEMENTACIÓN (SIN REESCRITURA)

### Paso 1: Extensión API Service (10 min)
**Archivo**: `src/services/api.ts`
```ts
// Agregar estos exports al final (copiar/pegar dies, cambiar paths)
export const employees = { list: ..., get: ..., create: ..., update: ... }
export const evaluations = { list: ..., get: ..., create: ... }
export const tools = { list: ..., get: ..., create: ..., update: ... }
export const schedules = { list: ..., get: ..., create: ..., update: ... }
export const productionRuns = { list: ..., get: ..., create: ... }
```

### Paso 2: Extensión useApi.ts (20 min)
**Archivo**: `src/hooks/useApi.ts`
```ts
// Copiar useDies, cambiar nombres:
export const useEmployees = (params?: ListParams) => 
  useQuery({
    queryKey: [QUERY_KEYS.employees, params],
    queryFn: () => employees.list(params)
  })

export const useEmployee = (id: string) =>
  useQuery({
    queryKey: [QUERY_KEYS.employee, id],
    queryFn: () => employees.get(id)
  })

// ... repetir para evaluations, tools, schedules, etc.
```

### Paso 3: Nuevas Páginas (60 min)
**Cada página**:
1. Copiar `src/pages/DieList.tsx` → `src/pages/EmployeeList.tsx`
2. Reemplazar:
   - `useDies` → `useEmployees`
   - `Die` → `Employee`
   - `dieList.*` → `employeeList.*`
   - Cambiar columnas
3. Repetir para todos los módulos (8-10 páginas totales)

### Paso 4: Routing (15 min)
**Archivo**: `src/main.tsx` o `src/routes/index.ts`
```tsx
// Agregar estas rutas
{
  path: '/hr',
  children: [
    { path: 'employees', element: <EmployeeList /> },
    { path: 'employees/:id', element: <EmployeeDetail /> },
    { path: 'employees/new', element: <EmployeeForm /> },
    { path: 'evaluations', element: <EvaluationList /> },
  ]
},
{
  path: '/tooling',
  children: [
    { path: 'dies-tools', element: <DiesToolsList /> },
    { path: 'dies-tools/:id', element: <ToolDetail /> },
    { path: 'maintenance-log', element: <ToolMaintenanceLog /> },
  ]
},
{
  path: '/production',
  children: [
    { path: 'schedules', element: <ProductionScheduleList /> },
    { path: 'runs/:id', element: <ProductionRunDetail /> },
  ]
}
```

### Paso 5: Traducción i18n (30 min)
**Archivos**: `src/locales/{es,ca,en,pt}.json`

Agregar vocabulario (template):
```json
{
  "employeeList": {
    "title": "Empleados",
    "name": "Nombre",
    "email": "Email",
    "department": "Departamento",
    "role": "Rol",
    "hireDate": "Fecha Contratación",
    "newEmployee": "Nuevo Empleado"
  },
  "employeeDetail": {
    "title": "Detalle Empleado",
    "salary": "Salario",
    "status": "Estado",
    "roles": "Roles",
    "evaluations": "Evaluaciones"
  }
}
```

---

## 4. BUILD & VERIFICATION CHECKLIST

- [ ] **npm run build** → 0 errors, 0 warnings TypeScript
- [ ] **npm test** → 36/36 tests pass (+ nuevos tests si aplica)
- [ ] **npm run lint** → 0 eslint errors
- [ ] **Dev server**: `npm run dev` → port 3001 funciona
- [ ] **Nginx**: `npm run build && nginx serve dist/` → funciona
- [ ] **Todos los enlaces de nav** → funcionan sin 404
- [ ] **Permisos**: Botones crear/editar aparecen solo si `canWrite('module')`
- [ ] **Traducciones**: Todos los `t('key.*')` tienen valor en al menos 1 idioma
- [ ] **TypeScript**: `tsc --noEmit` → 0 errors

---

## 5. COMPONENTES GENÉRICOS (REUTILIZABLES)

### `src/components/EntityEditModal.tsx` (NEW — Generalización de ComponentEditModal)
```tsx
interface EntityEditModalProps<T> {
  entity: T | null
  onClose: () => void
  onSave: (entity: T) => Promise<void>
  fields: Array<{ key: keyof T; label: string; type: 'text' | 'email' | 'select' | 'date' }>
}

export default function EntityEditModal<T>({
  entity, onClose, onSave, fields
}: EntityEditModalProps<T>) {
  // Mismo código que ComponentEditModal pero con fields dinámicos
  // Usado por: ComponentEditModal, EmployeeEditModal, ToolEditModal, etc.
}
```

### `src/components/EntityDetailTabs.tsx` (Componente base para tabs)
```tsx
interface Tab { name: string; label: string; component: React.ReactNode }

export function EntityDetailTabs({ tabs, activeTab, onTabChange }: {
  tabs: Tab[]
  activeTab: string
  onTabChange: (tab: string) => void
}) {
  return (
    <div>
      <div className="flex gap-2 border-b">
        {tabs.map(t => (
          <button
            key={t.name}
            onClick={() => onTabChange(t.name)}
            className={activeTab === t.name ? 'border-b-2 border-blue-500' : ''}
          >
            {t.label}
          </button>
        ))}
      </div>
      <div className="mt-4">
        {tabs.find(t => t.name === activeTab)?.component}
      </div>
    </div>
  )
}
```

---

## 6. SAMPLE COMPONENT: EmployeeList.tsx (Ejemplo Completo)

Ver archivo `SAMPLE_EMPLOYEE_LIST.tsx` en este mismo directorio.

---

## 7. MAPEO DIRECTO CAMBIOS

| Concepto | Dies | HR (Empleados) | Tooling (Herramientas) | Production (Schedules) |
|----------|------|----------------|------------------------|------------------------|
| **Entidad** | Die | Employee | Tool | Schedule |
| **Ruta list** | /dies | /hr/employees | /tooling/dies-tools | /production/schedules |
| **Ruta detail** | /dies/:id | /hr/employees/:id | /tooling/dies-tools/:id | /production/runs/:id |
| **API endpoint** | /dies/ | /employees/ | /tooling/tools/ | /production/schedules/ |
| **Hook list** | useDies | useEmployees | useTools | useSchedules |
| **Hook detail** | useDie | useEmployee | useTool | useSchedule |
| **Edit Modal** | ComponentEditModal | EntityEditModal | EntityEditModal | EntityEditModal |
| **i18n key** | dieList.* | employeeList.* | toolingList.* | scheduleList.* |

---

## 8. NOTAS IMPORTANTES

1. **Cero Duplicación**: Todos los patrones reutilizan componentes base (Table, Modal, Button, Card)
2. **TypeScript**: Mantener tipos genéricos `<T>` donde sea posible
3. **API Consistency**: Todos los endpoints siguen patrón REST CRUD (`list`, `get`, `create`, `update`, `delete`)
4. **i18n**: Agregar claves antes de build para evitar fallback a claves no traducidas
5. **Testing**: Cada componente heredará tests de su base (DieList → EmployeeList tests, etc.)
6. **Reversibilidad**: Si backend cambia endpoint, cambiar SOLO `api.ts` y reutilizar todo más arriba
7. **Performance**: useQuery con caching automático en todos los módulos

---

## ETA Total: 2.5-3 horas

- Análisis: ✅ 30 min (hecho)
- API Service: 10 min
- useApi hooks: 20 min
- Páginas (8-10): 60 min
- Routing: 15 min
- i18n: 30 min
- Testing + Build: 15 min
- **Buffer**: 15 min

---

**Deliverables**:
1. ✅ Este documento (FRONTEND_EXTENSION_PLAN.md)
2. ✅ Ejemplo componente (SAMPLE_EMPLOYEE_LIST.tsx)
3. ✅ Build checklist
