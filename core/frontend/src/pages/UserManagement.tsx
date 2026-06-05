/**
 * UserManagement — Gestión de Usuarios del sistema
 * PaverBD
 *
 * CRUD de staff con asignación de roles de la Cúpula Cuántica.
 * Acceso restringido por nivel de seguridad (L4+ para crear/editar).
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Users, Plus, Search, Shield, UserCheck, UserX, Edit2, X, Check,
} from 'lucide-react'
import { Button, Modal } from '../components/ui'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { PageHeader } from '../components/ui/PageHeader'
import {
  useStaffList, useCreateStaff, useUpdateStaff,
  useDeactivateStaff, useActivateStaff, useAssignRole, useDomeRoles,
} from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

interface StaffItem {
  id: string
  first_name: string
  last_name: string
  email: string
  job_title: string | null
  phone: string | null
  role_code: string | null
  role_name: string | null
  security_level: number
  is_active: boolean
  created_at: string
}

interface Role {
  id: string
  role_code: string
  role_name: string
  security_level: number
}

interface StaffFormData {
  first_name: string
  last_name: string
  email: string
  job_title: string
  phone: string
  [key: string]: unknown
}

const emptyForm: StaffFormData = {
  first_name: '',
  last_name: '',
  email: '',
  job_title: '',
  phone: '',
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

const levelColors: Record<number, { bg: string; text: string; ring: string }> = {
  1: { bg: 'bg-gray-100', text: 'text-gray-700', ring: 'ring-gray-300' },
  2: { bg: 'bg-blue-100', text: 'text-blue-700', ring: 'ring-blue-300' },
  3: { bg: 'bg-yellow-100', text: 'text-yellow-700', ring: 'ring-yellow-300' },
  4: { bg: 'bg-orange-100', text: 'text-orange-700', ring: 'ring-orange-300' },
  5: { bg: 'bg-red-100', text: 'text-red-700', ring: 'ring-red-300' },
}

// levelLabels moved to component for i18n access

function getInitials(first: string, last: string): string {
  return `${first.charAt(0)}${last.charAt(0)}`.toUpperCase()
}

function getLevelStyle(level: number) {
  return levelColors[level] ?? levelColors[1]
}

// ---------------------------------------------------------------------------
// Sub-components
// ---------------------------------------------------------------------------

function RoleBadge({ roleName, level }: { roleName: string | null; level: number }) {
  const { t } = useTranslation()
  const style = getLevelStyle(level)
  return (
    <span className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-medium ${style.bg} ${style.text}`}>
      <Shield size={12} />
      {roleName ?? t('userManagement.noRole')}
    </span>
  )
}

function StatusBadge({ active }: { active: boolean }) {
  const { t } = useTranslation()
  return active ? (
    <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-700">
      <UserCheck size={12} /> {t('userManagement.active')}
    </span>
  ) : (
    <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-600 dark:text-gray-300">
      <UserX size={12} /> {t('userManagement.inactive')}
    </span>
  )
}

// ---------------------------------------------------------------------------
// Main Component
// ---------------------------------------------------------------------------

export default function UserManagement() {
  const { t } = useTranslation()
  const { isManager, isAdmin } = usePermissions()

  // Level labels for i18n
  const levelLabels: Record<number, string> = {
    1: t('userManagement.levelOperario'),
    2: t('userManagement.levelTecnico'),
    3: t('userManagement.levelSupervisor'),
    4: t('userManagement.levelGerente'),
    5: t('userManagement.levelSoberano'),
  }

  // Filters
  const [searchTerm, setSearchTerm] = useState('')
  const [showOnlyActive, setShowOnlyActive] = useState(true)

  // Modals
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [editingStaff, setEditingStaff] = useState<StaffItem | null>(null)
  const [assigningStaff, setAssigningStaff] = useState<StaffItem | null>(null)

  // Form state
  const [form, setForm] = useState<StaffFormData>(emptyForm)
  const [selectedRoleId, setSelectedRoleId] = useState<string>('')

  // Queries
  const { data: staffData, isLoading } = useStaffList()
  const { data: rolesData } = useDomeRoles()
  const createStaff = useCreateStaff()
  const updateStaff = useUpdateStaff()
  const deactivateStaff = useDeactivateStaff()
  const activateStaff = useActivateStaff()
  const assignRole = useAssignRole()

  const rawStaff = staffData as Record<string, unknown> | undefined
  // Memoizamos: la expresion logica devolveria una referencia nueva en cada
  // render aunque `staffData` no cambie, lo que dispararia recalculos en hooks
  // dependientes (filteredStaff, etc.).
  const staffList: StaffItem[] = useMemo(
    () => (rawStaff?.staff ?? rawStaff?.data ?? rawStaff?.items ?? []) as StaffItem[],
    [rawStaff]
  )
  const totalCount = (rawStaff?.total ?? staffList.length) as number
  const rawRoles = rolesData as Record<string, unknown> | undefined
  const roles: Role[] = (rawRoles?.roles ?? rawRoles?.data ?? rawRoles?.items ?? []) as Role[]

  // Filtering
  const filteredStaff = useMemo(() => {
    let list = staffList
    if (showOnlyActive) {
      list = list.filter(s => s.is_active)
    }
    if (searchTerm.trim()) {
      const q = searchTerm.toLowerCase()
      list = list.filter(s =>
        `${s.first_name} ${s.last_name}`.toLowerCase().includes(q) ||
        s.email.toLowerCase().includes(q)
      )
    }
    return list
  }, [staffList, showOnlyActive, searchTerm])

  // Handlers
  const openCreate = () => {
    setForm(emptyForm)
    setShowCreateModal(true)
  }

  const openEdit = (staff: StaffItem) => {
    setForm({
      first_name: staff.first_name,
      last_name: staff.last_name,
      email: staff.email,
      job_title: staff.job_title ?? '',
      phone: staff.phone ?? '',
    })
    setEditingStaff(staff)
  }

  const openAssignRole = (staff: StaffItem) => {
    setSelectedRoleId('')
    setAssigningStaff(staff)
  }

  const closeModals = () => {
    setShowCreateModal(false)
    setEditingStaff(null)
    setAssigningStaff(null)
    setForm(emptyForm)
    setSelectedRoleId('')
  }

  const handleFormChange = (field: keyof StaffFormData, value: string) => {
    setForm(prev => ({ ...prev, [field]: value }))
  }

  const handleCreate = () => {
    if (!form.first_name.trim() || !form.last_name.trim() || !form.email.trim()) return
    createStaff.mutate(form, { onSuccess: closeModals })
  }

  const handleUpdate = () => {
    if (!editingStaff) return
    if (!form.first_name.trim() || !form.last_name.trim() || !form.email.trim()) return
    updateStaff.mutate({ id: editingStaff.id, data: form }, { onSuccess: closeModals })
  }

  const handleToggleActive = (staff: StaffItem) => {
    if (staff.is_active) {
      deactivateStaff.mutate(staff.id)
    } else {
      activateStaff.mutate(staff.id)
    }
  }

  const handleAssignRole = () => {
    if (!assigningStaff || selectedRoleId === '') return
    assignRole.mutate(
      { staffId: String(assigningStaff.id), roleId: String(selectedRoleId) },
      { onSuccess: closeModals },
    )
  }

  const isFormValid = form.first_name.trim() !== '' && form.last_name.trim() !== '' && form.email.trim() !== ''

  // ---------------------------------------------------------------------------
  // Render
  // ---------------------------------------------------------------------------

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        title={t('userManagement.title')}
        subtitle={`${totalCount} usuario${totalCount !== 1 ? 's' : ''} registrado${totalCount !== 1 ? 's' : ''}`}
        actions={isManager ? (
          <Button icon={<Plus size={16} />} onClick={openCreate}>
            {t('userManagement.newUser', 'Nuevo Usuario')}
          </Button>
        ) : undefined}
      />

      {/* Search + Toggle */}
      <div className="flex flex-col sm:flex-row gap-3">
        <div className="relative flex-1">
          <Search size={18} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
          <input
            type="text"
            placeholder={t('userManagement.buscarPorNombreOEmail')}
            value={searchTerm}
            onChange={e => setSearchTerm(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/50 focus:border-paver-blue"
          />
          {searchTerm && (
            <button
              onClick={() => setSearchTerm('')}
              className="absolute right-3 top-1/2 -translate-y-1/2 p-0.5 hover:bg-gray-100 rounded"
            >
              <X size={14} className="text-gray-500 dark:text-gray-400" />
            </button>
          )}
        </div>
        <button
          onClick={() => setShowOnlyActive(prev => !prev)}
          className={`inline-flex items-center gap-2 px-4 py-2.5 rounded-lg border text-sm font-medium transition-colors ${
            showOnlyActive
              ? 'border-paver-blue bg-paver-blue/5 text-paver-blue'
              : 'border-gray-200 text-gray-600 hover:bg-gray-50'
          }`}
        >
          {showOnlyActive ? <UserCheck size={16} /> : <Users size={16} />}
          {showOnlyActive ? t('userManagement.activeOnly', 'Solo activos') : t('userManagement.all', 'Todos')}
        </button>
      </div>

      {/* Users Table */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-200 overflow-hidden">
        {isLoading ? (
          <div className="animate-pulse p-6 space-y-4">
            {Array.from({ length: 5 }).map((_, i) => (
              <div key={i} className="h-12 bg-gray-100 rounded-lg" />
            ))}
          </div>
        ) : filteredStaff.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
            <Users size={40} className="mb-3 opacity-50" />
            <p className="text-sm">
              {searchTerm ? t('userManagement.noResults', 'No se encontraron usuarios con ese criterio') : t('userManagement.noUsers', 'No hay usuarios registrados')}
            </p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 bg-gray-50/50">
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('userManagement.nombre')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('userManagement.email')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300 hidden md:table-cell">{t('userManagement.codigo')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('userManagement.rol')}</th>
                  <th className="text-center px-4 py-3 font-medium text-gray-600 dark:text-gray-300 hidden lg:table-cell">{t('userManagement.nivel')}</th>
                  <th className="text-center px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('userManagement.estado')}</th>
                  <th className="text-right px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('userManagement.acciones')}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-50">
                {filteredStaff.map(staff => {
                  const style = getLevelStyle(staff.security_level)
                  return (
                    <tr key={staff.id} className="hover:bg-gray-50/50 transition-colors">
                      {/* Avatar + Name */}
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-3">
                          <div
                            className={`w-9 h-9 rounded-full flex items-center justify-center text-xs font-bold ${style.bg} ${style.text} ring-2 ${style.ring}`}
                          >
                            {getInitials(staff.first_name, staff.last_name)}
                          </div>
                          <div className="min-w-0">
                            <p className="font-medium text-gray-800 truncate">
                              {staff.first_name} {staff.last_name}
                            </p>
                            {staff.job_title && (
                              <p className="text-xs text-gray-500 dark:text-gray-400 truncate">{staff.job_title}</p>
                            )}
                          </div>
                        </div>
                      </td>

                      {/* Email */}
                      <td className="px-4 py-3 text-gray-600 truncate max-w-[200px]">
                        {staff.email}
                      </td>

                      {/* Role code */}
                      <td className="px-4 py-3 hidden md:table-cell">
                        <span className="font-mono text-xs text-gray-600 dark:text-gray-300">
                          {staff.role_code ?? '-'}
                        </span>
                      </td>

                      {/* Role badge */}
                      <td className="px-4 py-3">
                        <RoleBadge roleName={staff.role_name} level={staff.security_level} />
                      </td>

                      {/* Security level */}
                      <td className="px-4 py-3 text-center hidden lg:table-cell">
                        <span
                          className={`inline-flex items-center justify-center w-7 h-7 rounded-full text-xs font-bold ${style.bg} ${style.text}`}
                          title={levelLabels[staff.security_level] ?? `Nivel ${staff.security_level}`}
                        >
                          L{staff.security_level}
                        </span>
                      </td>

                      {/* Status */}
                      <td className="px-4 py-3 text-center">
                        <StatusBadge active={staff.is_active} />
                      </td>

                      {/* Actions */}
                      <td className="px-4 py-3">
                        <div className="flex items-center justify-end gap-1">
                          {isManager && (
                            <button
                              onClick={() => openEdit(staff)}
                              className="p-1.5 rounded-lg text-gray-500 dark:text-gray-400 hover:text-paver-blue hover:bg-paver-blue/5 transition-colors"
                              title={t('userManagement.editarUsuario')}
                            >
                              <Edit2 size={15} />
                            </button>
                          )}
                          {isManager && (
                            <button
                              onClick={() => handleToggleActive(staff)}
                              className={`p-1.5 rounded-lg transition-colors ${
                                staff.is_active
                                  ? 'text-gray-500 dark:text-gray-400 hover:text-red-600 hover:bg-red-50'
                                  : 'text-gray-500 dark:text-gray-400 hover:text-green-600 hover:bg-green-50'
                              }`}
                              title={staff.is_active ? t('userManagement.deactivateUser') : t('userManagement.activateUser')}
                            >
                              {staff.is_active ? <UserX size={15} /> : <UserCheck size={15} />}
                            </button>
                          )}
                          {isAdmin && (
                            <button
                              onClick={() => openAssignRole(staff)}
                              className="p-1.5 rounded-lg text-gray-500 dark:text-gray-400 hover:text-paver-gold hover:bg-paver-gold/10 transition-colors"
                              title={t('userManagement.assignRole')}
                            >
                              <Shield size={15} />
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Filtered count footer */}
      {!isLoading && filteredStaff.length > 0 && (
        <p className="text-xs text-gray-500 dark:text-gray-400 text-right">
          {t('userManagement.showing', `Mostrando ${filteredStaff.length} de ${staffList.length} usuario${staffList.length !== 1 ? 's' : ''}${searchTerm && ` (filtrado por "${searchTerm}")`}`)}
        </p>
      )}

      {/* ----------------------------------------------------------------- */}
      {/* Create / Edit Modal                                                */}
      {/* ----------------------------------------------------------------- */}
      <Modal
        isOpen={showCreateModal || editingStaff !== null}
        onClose={closeModals}
        title={editingStaff ? t('userManagement.editUser', 'Editar Usuario') : t('userManagement.newUser', 'Nuevo Usuario')}
        footer={
          <>
            <Button variant="ghost" onClick={closeModals}>
              {t('userManagement.cancel', 'Cancelar')}
            </Button>
            <Button
              icon={<Check size={16} />}
              disabled={!isFormValid}
              loading={createStaff.isPending || updateStaff.isPending}
              onClick={editingStaff ? handleUpdate : handleCreate}
            >
              {editingStaff ? t('userManagement.saveChanges', 'Guardar Cambios') : t('userManagement.createUser', 'Crear Usuario')}
            </Button>
          </>
        }
      >
        <div className="space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <FormField
              label={t('userManagement.nombre')}
              value={form.first_name}
              onChange={v => handleFormChange('first_name', v)}
              placeholder={t('userManagement.nombre')}
            />
            <FormField
              label={t('userManagement.apellido')}
              value={form.last_name}
              onChange={v => handleFormChange('last_name', v)}
              placeholder={t('userManagement.apellido')}
            />
          </div>
          <FormField
            label={t('userManagement.email')}
            type="email"
            value={form.email}
            onChange={v => handleFormChange('email', v)}
            placeholder={t('userManagement.emailPlaceholder')}
          />
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <FormField
              label={t('userManagement.cargo')}
              value={form.job_title}
              onChange={v => handleFormChange('job_title', v)}
              placeholder={t('userManagement.cargoPlaceholder')}
            />
            <FormField
              label={t('userManagement.telefono')}
              type="tel"
              value={form.phone}
              onChange={v => handleFormChange('phone', v)}
              placeholder={t('userManagement.telefonoPlaceholder')}
            />
          </div>
        </div>
      </Modal>

      {/* ----------------------------------------------------------------- */}
      {/* Assign Role Modal                                                  */}
      {/* ----------------------------------------------------------------- */}
      <Modal
        isOpen={assigningStaff !== null}
        onClose={closeModals}
        title={t('userManagement.assignRole', 'Asignar Rol')}
        size="sm"
        footer={
          <>
            <Button variant="ghost" onClick={closeModals}>
              {t('userManagement.cancel', 'Cancelar')}
            </Button>
            <Button
              icon={<Shield size={16} />}
              disabled={selectedRoleId === ''}
              loading={assignRole.isPending}
              onClick={handleAssignRole}
            >
              {t('userManagement.assign', 'Asignar')}
            </Button>
          </>
        }
      >
        {assigningStaff && (
          <div className="space-y-4">
            <div className="flex items-center gap-3 p-3 bg-gray-50 rounded-lg">
              <div
                className={`w-10 h-10 rounded-full flex items-center justify-center text-sm font-bold ${
                  getLevelStyle(assigningStaff.security_level).bg
                } ${getLevelStyle(assigningStaff.security_level).text}`}
              >
                {getInitials(assigningStaff.first_name, assigningStaff.last_name)}
              </div>
              <div>
                <p className="font-medium text-gray-800">
                  {assigningStaff.first_name} {assigningStaff.last_name}
                </p>
                <p className="text-xs text-gray-600 dark:text-gray-300">
                  {t('userManagement.currentRole')}: {assigningStaff.role_name ?? t('userManagement.noRole')}
                </p>
              </div>
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1.5">
                {t('userManagement.newRole', 'Nuevo Rol')}
              </label>
              {roles.length === 0 ? (
                <EmptyDropdownNotice
                  entity="roles de la Cúpula"
                  masterPath="/master-data"
                  hint="Configura roles antes de asignar permisos"
                />
              ) : (
                <select
                  value={selectedRoleId}
                  onChange={e => setSelectedRoleId(e.target.value)}
                  className="w-full border border-gray-200 rounded-lg px-3 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/50 focus:border-paver-blue bg-white"
                >
                  <option value="">{t('userManagement.selectRole', 'Selecciónar rol...')}</option>
                  {roles.map(role => {
                    return (
                      <option key={role.id} value={role.id}>
                        {role.role_name} ({role.role_code}) — L{role.security_level} {levelLabels[role.security_level] ?? ''}
                      </option>
                    )
                  })}
                </select>
              )}
              {selectedRoleId !== '' && (() => {
                const selected = roles.find(r => String(r.id) === selectedRoleId)
                if (!selected) return null
                const style = getLevelStyle(selected.security_level)
                return (
                  <div className={`mt-3 p-3 rounded-lg ${style.bg} border ${style.ring}`}>
                    <div className="flex items-center gap-2">
                      <Shield size={14} className={style.text} />
                      <span className={`text-sm font-medium ${style.text}`}>
                        {selected.role_name}
                      </span>
                    </div>
                    <p className={`text-xs mt-1 ${style.text} opacity-75`}>
                      {t('userManagement.securityLevel', `Nivel de seguridad: L${selected.security_level}`)} — {levelLabels[selected.security_level] ?? `Nivel ${selected.security_level}`}
                    </p>
                  </div>
                )
              })()}
            </div>
          </div>
        )}
      </Modal>
    </div>
  )
}

// ---------------------------------------------------------------------------
// Form Field helper
// ---------------------------------------------------------------------------

function FormField({
  label,
  value,
  onChange,
  placeholder,
  type = 'text',
}: {
  label: string
  value: string
  onChange: (v: string) => void
  placeholder?: string
  type?: string
}) {
  return (
    <div>
      <label className="block text-sm font-medium text-gray-700 mb-1.5">{label}</label>
      <input
        type={type}
        value={value}
        onChange={e => onChange(e.target.value)}
        placeholder={placeholder}
        className="w-full border border-gray-200 rounded-lg px-3 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/50 focus:border-paver-blue"
      />
    </div>
  )
}
