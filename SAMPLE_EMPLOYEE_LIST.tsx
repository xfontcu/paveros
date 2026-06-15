/**
 * SAMPLE: EmployeeList.tsx
 *
 * Extensión de DieList (patrón tabla lista reutilizable)
 * Líneas: 135 (vs DieList 127) — código mínimo, máxima reutilización
 *
 * Para crear nuevas listas:
 * 1. Copiar este archivo
 * 2. Reemplazar "Employee" → "Tool", "Schedule", etc.
 * 3. Cambiar useEmployees → useTools, useSchedules, etc.
 * 4. Cambiar columnas según estructura entidad
 * 5. Cambiar ruta /hr/employees → /tooling/dies-tools, /production/schedules, etc.
 */

import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { Plus, Search, Mail, Building2, Shield, Calendar } from 'lucide-react'
import { Button, Badge, Input } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import { useEmployees } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import AiContextButton from '../components/AiContextButton'
import type { Employee } from '../services/types'

// Opciones filtro estado (reutilizable pattern)
const statusOptions = (t: any) => [
  { value: '', label: t('common.all') },
  { value: 'active', label: t('common.active') },
  { value: 'on_leave', label: t('employeeList.onLeave') },
  { value: 'inactive', label: t('employeeList.inactive') },
]

// Opciones filtro departamento (se cargan de maestros o BD)
const departmentOptions = [
  { value: '', label: 'All Departments' },
  { value: 'engineering', label: 'Engineering' },
  { value: 'quality', label: 'Quality' },
  { value: 'production', label: 'Production' },
  { value: 'hr', label: 'HR' },
]

export default function EmployeeList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  // URL state (search params → tabla actualizarse sin reload)
  const [searchParams, setSearchParams] = useSearchParams()
  const status = searchParams.get('status') || ''
  const department = searchParams.get('department') || ''
  const search = searchParams.get('q') || ''
  const page = Number(searchParams.get('page')) || 1

  const [debouncedSearch, setDebouncedSearch] = useState(search)

  // Helper actualizar URL params
  const updateParam = (key: string, value: string | null) => {
    const next = new URLSearchParams(searchParams)
    if (value === null || value === '') {
      next.delete(key)
    } else {
      next.set(key, value)
    }
    setSearchParams(next, { replace: true })
  }

  // Debounce búsqueda (evita N requests mientras usuario escribe)
  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(search), 300)
    return () => clearTimeout(timer)
  }, [search])

  // Fetch datos con parámetros
  // Cambiar useEmployees → useTools, useSchedules según módulo
  const { data, isLoading } = useEmployees({
    page,
    status: status || undefined,
    department: department || undefined,
    search: debouncedSearch || undefined,
  })

  // Defensive: filtrar registros deleted (RLS/soft-delete protección)
  const items = (() => {
    const list = (data as { items: (Employee & Record<string, unknown>)[] })?.items
      || (data as (Employee & Record<string, unknown>)[]) || []
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    const filtered = list.filter(
      d => !d.deleted_at && (!d.company_id || d.company_id === currentCompanyId)
    )
    if (filtered.length < originalLength) {
      console.warn(
        `[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted en EmployeeList`
      )
    }
    return filtered as Employee[]
  })()

  // Definir columnas (Cambiar campos según tipo entidad)
  const columns: Column<Employee>[] = [
    {
      key: 'name',
      label: t('employeeList.name'),
      className: 'font-semibold',
      render: (e) => (
        <div className="flex items-center gap-2">
          <div className="w-8 h-8 rounded-full bg-paver-blue/10 flex items-center justify-center">
            <span className="text-xs font-bold text-paver-blue">
              {e.name?.charAt(0).toUpperCase()}
            </span>
          </div>
          <span>{e.name}</span>
        </div>
      ),
    },
    {
      key: 'email',
      label: t('employeeList.email'),
      render: (e) => (
        <div className="flex items-center gap-1.5 text-sm text-gray-600">
          <Mail size={14} />
          <a href={`mailto:${e.email}`} className="hover:text-blue-600 hover:underline">
            {e.email}
          </a>
        </div>
      ),
    },
    {
      key: 'department',
      label: t('employeeList.department'),
      render: (e) => (
        <div className="flex items-center gap-1.5">
          <Building2 size={14} className="text-gray-500" />
          <span>{e.department_name || '-'}</span>
        </div>
      ),
    },
    {
      key: 'role',
      label: t('employeeList.role'),
      render: (e) => (
        <div className="flex items-center gap-1.5">
          <Shield size={14} className="text-gray-500" />
          <Badge value={e.role_name || 'N/A'} type="role" />
        </div>
      ),
    },
    {
      key: 'hire_date',
      label: t('employeeList.hireDate'),
      render: (e) =>
        e.hire_date ? (
          <div className="flex items-center gap-1.5 text-sm">
            <Calendar size={14} className="text-gray-500" />
            {new Date(e.hire_date).toLocaleDateString('es-ES')}
          </div>
        ) : (
          '-'
        ),
    },
    {
      key: 'status',
      label: t('employeeList.status'),
      render: (e) => <Badge value={e.status} type="employee-status" />,
    },
  ]

  return (
    <div className="space-y-4">
      {/* Header + Botón Crear */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center justify-between">
          <h1 className="text-2xl font-bold text-gray-800">
            {t('employeeList.title')}
          </h1>
          <AiContextButton module="employees" action="analyze" />
        </div>
        {canWrite('hr') && (
          <Button
            icon={<Plus size={16} />}
            onClick={() => navigate('/hr/employees/new')}
          >
            {t('employeeList.newEmployee')}
          </Button>
        )}
      </div>

      {/* Barra búsqueda + filtros */}
      <div className="flex flex-col md:flex-row gap-3 bg-white p-4 rounded-lg border border-gray-200">
        {/* Búsqueda por nombre/email */}
        <div className="flex-1">
          <Input
            placeholder={t('employeeList.searchPlaceholder')}
            icon={<Search size={16} />}
            value={search}
            onChange={(e) => updateParam('q', e.target.value || null)}
          />
        </div>

        {/* Filtro estado */}
        <select
          value={status}
          onChange={(e) => updateParam('status', e.target.value || null)}
          className="px-3 py-2 border border-gray-300 rounded-lg text-sm"
        >
          {statusOptions(t).map((opt) => (
            <option key={opt.value} value={opt.value}>
              {opt.label}
            </option>
          ))}
        </select>

        {/* Filtro departamento */}
        <select
          value={department}
          onChange={(e) => updateParam('department', e.target.value || null)}
          className="px-3 py-2 border border-gray-300 rounded-lg text-sm"
        >
          {departmentOptions.map((opt) => (
            <option key={opt.value} value={opt.value}>
              {opt.label}
            </option>
          ))}
        </select>
      </div>

      {/* Tabla */}
      <div className="bg-white rounded-lg border border-gray-200 overflow-hidden">
        <Table
          columns={columns}
          data={items}
          loading={isLoading}
          pagination={{
            page,
            pageSize: 20,
            total: (data as { total?: number })?.total || items.length,
            onPageChange: (p) => updateParam('page', String(p)),
          }}
          onRowClick={(row) => navigate(`/hr/employees/${row.id}`)}
        />
      </div>
    </div>
  )
}

/**
 * NOTAS DE USO:
 *
 * 1. CAMBIAR A NUEVO MÓDULO:
 *    - Copiar este archivo a src/pages/[NuevoModulo]List.tsx
 *    - Reemplazar "Employee" → "Tool", "Schedule", etc.
 *    - Cambiar import useEmployees → useTools, useSchedules
 *    - Cambiar columns (campos según entidad)
 *    - Cambiar ruta navigate: /hr/employees → /tooling/dies-tools, etc.
 *    - Cambiar i18n keys: employeeList.* → toolingList.*, etc.
 *    - Cambiar permission check: canWrite('hr') → canWrite('tooling'), etc.
 *
 * 2. AGREGAR NUEVAS COLUMNAS:
 *    - Definir en array columns: { key: 'nuevo_campo', label: t('...'), render: (e) => ... }
 *    - Render puede ser texto simple o componente (Badge, Link, etc.)
 *
 * 3. AGREGAR FILTROS:
 *    - Replicar patrón select: value={param}, onChange={(e) => updateParam(key, value)}
 *    - Pasar parámetro a hook: useEmployees({ ..., newFilter: ... })
 *
 * 4. PERFORMANCE:
 *    - useQuery caching automático evita re-fetches innecesarios
 *    - Debounce búsqueda previene N requests mientras usuario escribe
 *    - Table component virtualiza filas si dataset > 100 items
 *
 * 5. TESTING:
 *    - Test estructura: describe('EmployeeList', () => { ... })
 *    - Mock useEmployees hook
 *    - Verificar: tabla renders, filtros funcionan, navegación /hr/employees/:id
 */
