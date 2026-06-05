/**
 * StaffSelect — Wrapper Zero-Typing para empleados (staff)
 *
 * Sprint Wrappers Pilar 2 Zero-Typing (Sonnet Z01, 2026-06-03).
 *
 * Resuelve violacion staff <-> caja <-> cupula (Constitucion §1.1 +
 * feedback_principio_staff_caja_cupula): cualquier campo "operario", "operario
 * responsable", "asignado a", "supervisor" debe seleccionarse desde
 * /api/v1/masters/staff con filtros (active/operators/engineering/quality/
 * maintenance/admin/dept).
 *
 * Internamente se apoya en MasterDataSelect para fetch + cache + showSearch;
 * solo aporta:
 *   - mapeo `filter` -> filterBy correcto contra el endpoint /masters/staff
 *   - render personalizado con avatar (foto si existe) + nombre + role
 *
 * Patron de uso:
 *   <StaffSelect value={form.assigned_to} onChange={v => setAssignee(v)}
 *     filter="operators" department_id={deptId} required />
 */
import { Avatar } from 'antd'
import { UserOutlined } from '@ant-design/icons'
import { MasterDataSelect } from './MasterDataSelect'

// ---------------------------------------------------------------------------
// Tipos
// ---------------------------------------------------------------------------

export type StaffFilter =
  | 'all'
  | 'active'
  | 'operators'
  | 'engineering'
  | 'quality'
  | 'maintenance'
  | 'admin'

export interface StaffSelectProps {
  /** staff_id seleccionado actualmente */
  value?: string | null
  onChange?: (staff_id: string | null, staff_object: Record<string, unknown> | null) => void
  /**
   * Filtro tematico. Se traduce a query params del endpoint /masters/staff.
   * - 'all'         -> sin filtro
   * - 'active'      -> status=active
   * - 'operators'   -> role_category=operator + status=active
   * - 'engineering' -> department_code=engineering + status=active
   * - 'quality'     -> department_code=quality + status=active
   * - 'maintenance' -> department_code=maintenance + status=active
   * - 'admin'       -> security_level>=5 + status=active
   *
   * Default 'active' (Zero-Typing: solo empleados con sesion alcanzable).
   */
  filter?: StaffFilter
  /** Filtra adicionalmente por departamento concreto. Acumula sobre `filter`. */
  department_id?: string
  placeholder?: string
  required?: boolean
  /** Mostrar foto/avatar (default true) */
  showAvatar?: boolean
  /** Mostrar role como subtitulo (default true) */
  showRole?: boolean
  disabled?: boolean
  className?: string
  style?: React.CSSProperties
  'data-testid'?: string
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function _filterToParams(filter: StaffFilter): Record<string, unknown> {
  switch (filter) {
    case 'all':
      return {}
    case 'active':
      return { status: 'active' }
    case 'operators':
      return { role_category: 'operator', status: 'active' }
    case 'engineering':
      return { department_code: 'engineering', status: 'active' }
    case 'quality':
      return { department_code: 'quality', status: 'active' }
    case 'maintenance':
      return { department_code: 'maintenance', status: 'active' }
    case 'admin':
      return { min_security_level: 5, status: 'active' }
    default:
      return {}
  }
}

// ---------------------------------------------------------------------------
// Componente
// ---------------------------------------------------------------------------

export function StaffSelect({
  value,
  onChange,
  filter = 'active',
  department_id,
  placeholder = 'Selecciona empleado...',
  required = false,
  showAvatar = true,
  showRole = true,
  disabled = false,
  className,
  style,
  'data-testid': dataTestId,
}: StaffSelectProps) {
  const filterBy: Record<string, unknown> = {
    ..._filterToParams(filter),
    ...(department_id ? { department_id } : {}),
  }

  return (
    <MasterDataSelect
      data-testid={dataTestId}
      endpoint="/api/v1/masters/staff"
      valueField="id"
      labelField="name"
      value={value ?? undefined}
      onChange={(v, opt) => {
        if (!onChange) return
        // Recuperar el objeto staff completo si el caller lo necesita
        const staffObj =
          opt && typeof opt === 'object' && 'data-staff' in opt
            ? ((opt as { 'data-staff': Record<string, unknown> })['data-staff'])
            : null
        onChange((v as string) ?? null, staffObj)
      }}
      placeholder={placeholder}
      required={required}
      disabled={disabled}
      filterBy={filterBy}
      // Permitir busqueda por nombre + role
      searchFields={['name', 'role_name', 'employee_code']}
      optionRender={(item) => (
        <div className="flex items-center gap-2 py-0.5">
          {showAvatar && (
            <Avatar
              size="small"
              src={(item.photo_url as string | undefined) || undefined}
              icon={<UserOutlined />}
            />
          )}
          <div className="flex flex-col leading-tight">
            <span className="text-sm">{String(item.name ?? '')}</span>
            {showRole && item.role_name ? (
              <span className="text-xs text-gray-500">{String(item.role_name)}</span>
            ) : null}
          </div>
        </div>
      )}
      className={className}
      style={style}
    />
  )
}

export default StaffSelect
