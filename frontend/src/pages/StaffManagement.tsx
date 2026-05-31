/**
 * StaffManagement - Gestión de Personal PaverBD
 * 4 tabs: Directorio, Equipos Informáticos, Asignaciones, Coste Hora.
 * Acceso: Nivel 3+.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useSearchParams } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import {
  Shield, Monitor, Users, DollarSign, UserX,
  Search, X, ChevronDown, AlertTriangle, CheckCircle,
  Clock, Plus, Laptop, RotateCcw,
} from 'lucide-react'
import { clsx } from 'clsx'
import { staffManagementApi } from '../services/api'
import { getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { PageHeader } from '../components/ui/PageHeader'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'

// ── Types ──────────────────────────────────────────────────────────────────────

interface StaffDirectoryEntry {
  id: string
  employee_number: number
  employee_code: string
  first_name: string
  last_name: string
  full_name: string
  email: string
  company_id: string
  company_name: string
  is_active: boolean
  is_anonymized: boolean
  anonymized_at: string | null
  created_at: string
  data_retention_years: number
  eligible_for_anonymization: boolean
}

interface GdprStatus {
  id: string
  employee_number: number
  is_anonymized: boolean
  anonymized_at: string | null
  data_retention_years: number
  is_active: boolean
  modified_at: string | null
  eligible_for_anonymization: boolean
}

interface Computer {
  id: string
  machine_code: string
  machine_name: string
  machine_category: string
  status: string
  department_id: string | null
  purchase_date: string | null
  purchase_price_eur: number | null
  serial_number: string | null
  amortization_months: number | null
  monthly_amortization_eur: number | null
  annual_amortization_eur: number | null
}

interface EquipmentAssignment {
  id: string
  staff_id: string
  staff_name: string
  employee_number: string
  equipment_id: string
  equipment_name: string
  equipment_type: string
  assigned_date: string
  return_date: string | null
  cost_eur: number
  notes: string | null
}

interface StaffCost {
  id: string
  concept: string
  category: string
  amount_eur: number
  year: number
  notes: string | null
}

interface HourlyCostBreakdown {
  staff_id: string
  full_name: string
  annual_gross_salary: number
  ss_employer_pct: number
  ss_employer_eur: number
  epi_annual: number
  training_annual: number
  it_annual: number
  other_annual: number
  total_annual_cost: number
  billable_hours_per_year: number
  hourly_cost: number
}

// ── Tab definitions ────────────────────────────────────────────────────────────

type TabId = 'directorio' | 'equipos' | 'asignaciones' | 'coste'

const TABS: { id: TabId; label: string; icon: React.ComponentType<Record<string, unknown>> }[] = [
  { id: 'directorio', label: 'Directorio', icon: Users },
  { id: 'equipos', label: 'Equipos Informáticos', icon: Monitor },
  { id: 'asignaciones', label: 'Asignaciones', icon: Laptop },
  { id: 'coste', label: 'Coste Hora', icon: DollarSign },
]

// ── Helper components ──────────────────────────────────────────────────────────

function TabSpinner() {
  return (
    <div className="flex justify-center py-16">
      <div className="animate-spin h-8 w-8 border-2 border-paver-blue border-t-transparent rounded-full" />
    </div>
  )
}

// ── GDPR Modal ─────────────────────────────────────────────────────────────────

function GdprModal({
  staffId,
  onClose,
}: {
  staffId: string
  onClose: () => void
}) {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const { data: gdpr, isLoading } = useQuery<GdprStatus>({
    queryKey: ['gdpr-status', staffId],
    queryFn: () => staffManagementApi.gdprStatus(staffId),
  })

  const anonymizeMut = useMutation({
    mutationFn: () => staffManagementApi.anonymize(staffId),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['staff-directory'] })
      qc.invalidateQueries({ queryKey: ['gdpr-status', staffId] })
      onClose()
    },
  })

  const retentionMut = useMutation({
    mutationFn: (years: number) => staffManagementApi.updateRetention(staffId, years),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['gdpr-status', staffId] }),
  })

  const [retentionYears, setRetentionYears] = useState<number>(5)

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40">
      <div className="bg-white rounded-xl shadow-2xl w-full max-w-lg p-6 space-y-5">
        {/* Header */}
        <div className="flex items-center justify-between">
          <h2 className="text-lg font-bold text-gray-800 flex items-center gap-2">
            <Shield size={20} className="text-orange-500" />
            {t('staffManagement.gdprStatus', 'Estado RGPD')}
          </h2>
          <button onClick={onClose} className="p-1 rounded hover:bg-gray-100">
            <X size={18} />
          </button>
        </div>

        {isLoading && <TabSpinner />}

        {gdpr && !isLoading && (
          <div className="space-y-4">
            <div className="grid grid-cols-2 gap-3 text-sm">
              <div>
                <p className="text-gray-600 dark:text-gray-300">{t('staffManagement.employeeNumber', 'N° Empleado')}</p>
                <p className="font-medium font-mono">{gdpr.employee_number}</p>
              </div>
              <div>
                <p className="text-gray-600 dark:text-gray-300">{t('staffManagement.status', 'Estado')}</p>
                <span className={`px-2 py-0.5 text-xs rounded-full font-medium ${gdpr.is_active ? 'bg-green-50 text-green-700' : 'bg-red-50 text-red-700'}`}>
                  {gdpr.is_active ? t('staffManagement.active', 'Activo') : t('staffManagement.inactive', 'Inactivo')}
                </span>
              </div>
              <div>
                <p className="text-gray-600 dark:text-gray-300">{t('staffManagement.currentRetention', 'Retención actual')}</p>
                <p className="font-medium">{gdpr.data_retention_years ?? 5} {t('staffManagement.years', 'años')}</p>
              </div>
              <div>
                <p className="text-gray-600 dark:text-gray-300">{t('staffManagement.canAnonymize', 'Anonimizable')}</p>
                <span className={`px-2 py-0.5 text-xs rounded-full font-medium ${gdpr.eligible_for_anonymization ? 'bg-amber-50 text-amber-700' : 'bg-gray-50 text-gray-600 dark:text-gray-300'}`}>
                  {gdpr.eligible_for_anonymization ? t('staffManagement.yesPending', 'Sí — pendiente') : t('staffManagement.no', 'No')}
                </span>
              </div>
            </div>

            {gdpr.is_anonymized && gdpr.anonymized_at && (
              <div className="flex items-center gap-2 p-3 bg-green-50 rounded-lg text-sm text-green-700">
                <CheckCircle size={16} />
                {t('staffManagement.anonymizedOn', `Anonimizado el ${gdpr.anonymized_at.slice(0, 10)}`)}
              </div>
            )}

            {/* Cambiar retención */}
            <div className="border-t pt-4 space-y-2">
              <p className="text-sm font-medium text-gray-700">{t('staffManagement.updateRetention', 'Actualizar retención')}</p>
              <div className="flex items-center gap-2">
                <input
                  type="number"
                  min={1}
                  max={20}
                  value={retentionYears}
                  onChange={e => setRetentionYears(Number(e.target.value))}
                  className="w-20 border rounded px-2 py-1 text-sm"
                />
                <span className="text-sm text-gray-600 dark:text-gray-300">{t('staffManagement.years', 'años')}</span>
                <button
                  onClick={() => retentionMut.mutate(retentionYears)}
                  disabled={retentionMut.isPending}
                  className="px-3 py-1 bg-blue-600 text-white text-sm rounded hover:bg-blue-700 disabled:opacity-50"
                >
                  {retentionMut.isPending ? t('staffManagement.saving', 'Guardando...') : t('staffManagement.save', 'Guardar')}
                </button>
              </div>
            </div>

            {/* Anonimizar */}
            {gdpr.eligible_for_anonymization && !gdpr.is_anonymized && (
              <div className="border-t pt-4">
                <div className="flex items-start gap-2 p-3 bg-orange-50 rounded-lg text-sm text-orange-700 mb-3">
                  <AlertTriangle size={16} className="mt-0.5 shrink-0" />
                  <span>{t('staffManagement.anonymizeWarning', 'Esta acción es irreversible. Se eliminarán todos los datos personales identificables del empleado.')}</span>
                </div>
                <button
                  onClick={() => {
                    if (window.confirm(t('staffManagement.confirmAnonymize', '¿Confirma la anonimización? Esta acción no puede deshacerse.'))) {
                      anonymizeMut.mutate()
                    }
                  }}
                  disabled={anonymizeMut.isPending}
                  className="flex items-center gap-2 px-4 py-2 bg-red-600 text-white text-sm rounded hover:bg-red-700 disabled:opacity-50"
                >
                  <UserX size={14} />
                  {anonymizeMut.isPending ? t('staffManagement.anonymizing', 'Anonimizando...') : t('staffManagement.anonymizeEmployee', 'Anonimizar empleado')}
                </button>
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  )
}

// ── Tab 1: Directorio ──────────────────────────────────────────────────────────

function DirectorioTab() {
  const { t } = useTranslation()
  const [searchParams, setSearchParams] = useSearchParams()
  const search = searchParams.get('q') || ''
  const [gdprStaffId, setGdprStaffId] = useState<string | null>(null)

  const updateSearch = (value: string) => {
    const next = new URLSearchParams(searchParams)
    if (value === '') { next.delete('q') } else { next.set('q', value) }
    setSearchParams(next, { replace: true })
  }

  const { data: staff = [], isLoading } = useQuery<StaffDirectoryEntry[]>({
    queryKey: ['staff-directory'],
    queryFn: () => staffManagementApi.directory(),
  })

  const filtered = staff.filter(s => {
    const q = search.toLowerCase()
    return (
      s.full_name?.toLowerCase().includes(q) ||
      String(s.employee_number ?? '').includes(q) ||
      s.company_name?.toLowerCase().includes(q) ||
      s.email?.toLowerCase().includes(q) ||
      s.employee_code?.toLowerCase().includes(q)
    )
  })

  return (
    <div className="space-y-4">
      {/* Search bar */}
      <div className="relative max-w-sm">
        <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
        <input
          type="text"
          placeholder={t('staffManagement.searchEmployee', 'Buscar empleado, empresa, departamento...')}
          value={search}
          onChange={e => updateSearch(e.target.value)}
          className="w-full pl-9 pr-4 py-2 border rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
        />
        {search && (
          <button onClick={() => updateSearch('')} className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400 hover:text-gray-600">
            <X size={14} />
          </button>
        )}
      </div>

      {isLoading ? (
        <TabSpinner />
      ) : (
        <div className="overflow-x-auto rounded-lg border border-gray-200">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600">
              <tr>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.employeeNumberCol')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.nameCol')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.emailCol')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.companyCol')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.statusCol')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.gdprCol')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={6} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">
                    {search ? t('staffManagement.noResults', 'Sin resultados para la búsqueda') : t('staffManagement.noEmployees', 'No hay empleados registrados')}
                  </td>
                </tr>
              ) : (
                filtered.map(s => (
                  <tr
                    key={s.id}
                    className="hover:bg-blue-50 cursor-pointer transition-colors"
                    onClick={() => setGdprStaffId(s.id)}
                  >
                    <td className="px-4 py-3 font-mono text-gray-600 dark:text-gray-300">{s.employee_number}</td>
                    <td className="px-4 py-3 font-medium text-gray-800">{s.full_name}</td>
                    <td className="px-4 py-3 text-gray-600">{s.email}</td>
                    <td className="px-4 py-3 text-gray-600">{s.company_name}</td>
                    <td className="px-4 py-3">
                      <span className={`px-2 py-0.5 text-xs rounded-full font-medium ${s.is_active ? 'bg-green-50 text-green-700' : 'bg-red-50 text-red-700'}`}>
                        {s.is_active ? t('staffManagement.active', 'Activo') : t('staffManagement.inactive', 'Inactivo')}
                      </span>
                    </td>
                    <td className="px-4 py-3">
                      {s.is_anonymized ? (
                        <span className="px-2 py-0.5 text-xs rounded-full bg-purple-50 text-purple-700 font-medium">{t('staffManagement.anonymized')}</span>
                      ) : s.eligible_for_anonymization ? (
                        <span className="px-2 py-0.5 text-xs rounded-full bg-amber-50 text-amber-700 font-medium">{t('staffManagement.pending')}</span>
                      ) : (
                        <span className="px-2 py-0.5 text-xs rounded-full bg-gray-50 text-gray-600 dark:text-gray-300 font-medium">{t('staffManagement.ok')}</span>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      )}

      <p className="text-xs text-gray-500 dark:text-gray-400">
        {t('staffManagement.employeeCount', `${filtered.length} de ${staff.length} empleados`)} — {t('staffManagement.clickToSeeGdpr', 'Clic en fila para ver estado RGPD')}
      </p>

      {gdprStaffId && (
        <GdprModal staffId={gdprStaffId} onClose={() => setGdprStaffId(null)} />
      )}
    </div>
  )
}

// ── Tab 2: Equipos Informáticos ────────────────────────────────────────────────

function AssignComputerModal({
  computer,
  staff,
  onClose,
  onAssigned,
}: {
  computer: Computer
  staff: StaffDirectoryEntry[]
  onClose: () => void
  onAssigned: () => void
}) {
  const { t } = useTranslation()
  const [selectedStaffId, setSelectedStaffId] = useState('')
  const [notes, setNotes] = useState('')

  const assignMut = useMutation({
    mutationFn: () =>
      staffManagementApi.assignEquipment({
        staff_id: selectedStaffId,
        machine_id: computer.id,
        assignment_type: 'computer',
        notes,
      }),
    onSuccess: () => {
      onAssigned()
      onClose()
    },
  })

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40">
      <div className="bg-white rounded-xl shadow-2xl w-full max-w-md p-6 space-y-4">
        <div className="flex items-center justify-between">
          <h2 className="text-lg font-bold text-gray-800 flex items-center gap-2">
            <Monitor size={18} className="text-paver-blue" />
            {t('staffManagement.assignEquipmentTitle')}
          </h2>
          <button onClick={onClose} className="p-1 rounded hover:bg-gray-100"><X size={18} /></button>
        </div>

        <div className="p-3 bg-gray-50 rounded-lg text-sm space-y-1">
          <p className="font-medium text-gray-800">{computer.machine_name}</p>
          <p className="text-gray-600 dark:text-gray-300">{computer.machine_code} · {computer.serial_number ?? '—'}</p>
        </div>

        <div className="space-y-3">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('staffManagement.employee')}</label>
            {staff.filter(s => s.is_active).length === 0 ? (
              <EmptyDropdownNotice
                entity="empleados activos"
                masterPath="/staff"
                hint="Da de alta empleados antes de asignar equipos informáticos"
              />
            ) : (
              <select
                value={selectedStaffId}
                onChange={e => setSelectedStaffId(e.target.value)}
                className="w-full border rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
              >
                <option value="">{t('staffManagement.selectEmployee')}</option>
                {staff
                  .filter(s => s.is_active)
                  .map(s => (
                    <option key={s.id} value={s.id}>
                      {s.employee_number} — {s.full_name}
                    </option>
                  ))}
              </select>
            )}
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('staffManagement.notes')}</label>
            <input
              type="text"
              value={notes}
              onChange={e => setNotes(e.target.value)}
              placeholder={t('staffManagement.notesPlaceholder')}
              className="w-full border rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
            />
          </div>
        </div>

        {assignMut.isError && (
          <p className="text-sm text-red-600">{getErrorMessage(assignMut.error)}</p>
        )}

        <div className="flex justify-end gap-2 pt-2">
          <button onClick={onClose} className="px-4 py-2 text-sm border rounded-lg hover:bg-gray-50">{t('staffManagement.cancel')}</button>
          <button
            onClick={() => assignMut.mutate()}
            disabled={!selectedStaffId || assignMut.isPending}
            className="px-4 py-2 text-sm bg-paver-blue text-white rounded-lg hover:bg-blue-700 disabled:opacity-50"
          >
            {assignMut.isPending ? t('staffManagement.assigning') : t('staffManagement.assign')}
          </button>
        </div>
      </div>
    </div>
  )
}

function EquiposTab() {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [assignTarget, setAssignTarget] = useState<Computer | null>(null)

  const { data: computers = [], isLoading } = useQuery<Computer[]>({
    queryKey: ['staff-computers'],
    queryFn: () => staffManagementApi.computers(),
  })

  const { data: staff = [] } = useQuery<StaffDirectoryEntry[]>({
    queryKey: ['staff-directory'],
    queryFn: () => staffManagementApi.directory(),
  })

  const totalCost = computers.reduce((s, c) => s + (c.purchase_price_eur ?? 0), 0)
  const totalMonthly = computers.reduce((s, c) => s + ((c.annual_amortization_eur ?? 0) / 12), 0)
  const inUse = computers.filter(c => c.status === 'in_use').length

  return (
    <div className="space-y-4">
      {/* KPI cards */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        {[
          { label: t('staffManagement.totalEquipment', 'Total equipos'), value: computers.length, color: 'text-blue-600' },
          { label: t('staffManagement.inUse', 'En uso'), value: inUse, color: 'text-green-600' },
          { label: t('staffManagement.available', 'Disponibles'), value: computers.length - inUse, color: 'text-gray-600' },
          { label: t('staffManagement.monthlyAmort', 'Amort. mensual'), value: `${totalMonthly.toFixed(0)} €`, color: 'text-orange-600' },
        ].map(kpi => (
          <div key={kpi.label} className="bg-white border rounded-lg p-3">
            <p className="text-xs text-gray-600 dark:text-gray-300">{kpi.label}</p>
            <p className={clsx('text-xl font-bold mt-1', kpi.color)}>{kpi.value}</p>
          </div>
        ))}
      </div>

      {isLoading ? (
        <TabSpinner />
      ) : (
        <div className="overflow-x-auto rounded-lg border border-gray-200">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600">
              <tr>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.equipment')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.code')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.serialNumber')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.cost')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.monthlyAmortization')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.status')}</th>
                <th className="px-4 py-3 text-left font-medium">{t('staffManagement.actions')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {computers.length === 0 ? (
                <tr><td colSpan={7} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{t('staffManagement.noEquipment', 'Sin equipos registrados')}</td></tr>
              ) : (
                computers.map(c => (
                  <tr key={c.id} className="hover:bg-gray-50">
                    <td className="px-4 py-3 font-medium"><EntityLink type="machine" id={c.id} label={c.machine_name} /></td>
                    <td className="px-4 py-3 font-mono text-gray-600 dark:text-gray-300 text-xs">{c.machine_code}</td>
                    <td className="px-4 py-3 text-gray-600 text-xs">{c.serial_number ?? '—'}</td>
                    <td className="px-4 py-3 text-gray-700">{c.purchase_price_eur?.toFixed(0) ?? '—'} €</td>
                    <td className="px-4 py-3 text-gray-700">{c.monthly_amortization_eur?.toFixed(2) ?? '—'} €</td>
                    <td className="px-4 py-3">
                      <span className={clsx('px-2 py-0.5 text-xs rounded-full font-medium',
                        c.status === 'available' ? 'bg-green-50 text-green-700' :
                        c.status === 'in_use' ? 'bg-blue-50 text-blue-700' :
                        'bg-gray-50 text-gray-600 dark:text-gray-300'
                      )}>
                        {c.status === 'available' ? t('staffManagement.available') : c.status === 'in_use' ? t('staffManagement.inUse') : c.status}
                      </span>
                    </td>
                    <td className="px-4 py-3">
                      {c.status === 'available' && (
                        <button
                          onClick={() => setAssignTarget(c)}
                          className="flex items-center gap-1 px-2 py-1 text-xs bg-blue-50 text-blue-700 rounded hover:bg-blue-100"
                        >
                          <Plus size={12} /> {t('staffManagement.assign')}
                        </button>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      )}

      <p className="text-xs text-gray-500 dark:text-gray-400">{t('staffManagement.totalInventoryValue', `Valor total inventario: ${totalCost.toLocaleString('es-ES')} €`)}</p>

      {assignTarget && (
        <AssignComputerModal
          computer={assignTarget}
          staff={staff}
          onClose={() => setAssignTarget(null)}
          onAssigned={() => {
            qc.invalidateQueries({ queryKey: ['staff-computers'] })
            qc.invalidateQueries({ queryKey: ['staff-assignments'] })
          }}
        />
      )}
    </div>
  )
}

// ── Tab 3: Asignaciones ────────────────────────────────────────────────────────

function AsignacionesTab() {
  const { t } = useTranslation()
  const qc = useQueryClient()

  const { data: assignments = [], isLoading } = useQuery<EquipmentAssignment[]>({
    queryKey: ['staff-assignments'],
    queryFn: () => staffManagementApi.equipmentAssignments(),
  })

  const returnMut = useMutation({
    mutationFn: (id: string) => staffManagementApi.returnEquipment(id),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['staff-assignments'] })
      qc.invalidateQueries({ queryKey: ['staff-computers'] })
    },
  })

  const active = assignments.filter(a => !a.return_date)
  const returned = assignments.filter(a => !!a.return_date)

  const getTypeLabel = (type: string) => {
    const labels: Record<string, string> = {
      computer: t('staffManagement.typeComputer'),
      phone: t('staffManagement.typePhone'),
      tablet: t('staffManagement.typeTablet'),
      tool: t('staffManagement.typeTool'),
      other: t('staffManagement.typeOther'),
    }
    return labels[type] ?? type
  }

  return (
    <div className="space-y-5">
      {/* KPI strip */}
      <div className="grid grid-cols-3 gap-3">
        {[
          { label: t('staffManagement.activeAssignments', 'Asignaciones activas'), value: active.length, color: 'text-green-600' },
          { label: t('staffManagement.returned', 'Devueltos'), value: returned.length, color: 'text-gray-500' },
          { label: t('staffManagement.totalAssignedCost', 'Coste total asignado'), value: `${active.reduce((s, a) => s + (a.cost_eur ?? 0), 0).toLocaleString('es-ES')} €`, color: 'text-paver-blue' },
        ].map(k => (
          <div key={k.label} className="bg-white border rounded-lg p-3">
            <p className="text-xs text-gray-600 dark:text-gray-300">{k.label}</p>
            <p className={clsx('text-xl font-bold mt-1', k.color)}>{k.value}</p>
          </div>
        ))}
      </div>

      {isLoading ? (
        <TabSpinner />
      ) : (
        <>
          <h3 className="text-sm font-semibold text-gray-700">{t('staffManagement.activeAssignments', 'Asignaciones activas')}</h3>
          <div className="overflow-x-auto rounded-lg border border-gray-200">
            <table className="w-full text-sm">
              <thead className="bg-gray-50 text-gray-600">
                <tr>
                  <th className="px-4 py-3 text-left font-medium">{t('staffManagement.employee')}</th>
                  <th className="px-4 py-3 text-left font-medium">{t('staffManagement.equipment')}</th>
                  <th className="px-4 py-3 text-left font-medium">{t('staffManagement.type')}</th>
                  <th className="px-4 py-3 text-left font-medium">{t('staffManagement.assignmentDate')}</th>
                  <th className="px-4 py-3 text-left font-medium">{t('staffManagement.cost')}</th>
                  <th className="px-4 py-3 text-left font-medium">{t('staffManagement.actions')}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {active.length === 0 ? (
                  <tr><td colSpan={6} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{t('staffManagement.noActiveAssignments', 'Sin asignaciones activas')}</td></tr>
                ) : (
                  active.map(a => (
                    <tr key={a.id} className="hover:bg-gray-50">
                      <td className="px-4 py-3">
                        <EntityLink type="staff" id={a.staff_id} label={a.staff_name} />
                        <p className="text-xs text-gray-500 dark:text-gray-400">{a.employee_number}</p>
                      </td>
                      <td className="px-4 py-3"><EntityLink type="machine" id={a.equipment_id} label={a.equipment_name} /></td>
                      <td className="px-4 py-3">
                        <span className="px-2 py-0.5 bg-blue-50 text-blue-700 text-xs rounded">{getTypeLabel(a.equipment_type)}</span>
                      </td>
                      <td className="px-4 py-3 text-gray-600 dark:text-gray-300 text-xs">{a.assigned_date?.slice(0, 10) ?? '—'}</td>
                      <td className="px-4 py-3 text-gray-700">{a.cost_eur?.toFixed(0) ?? '—'} €</td>
                      <td className="px-4 py-3">
                        <button
                          onClick={() => {
                            if (window.confirm(`¿Registrar devolución de "${a.equipment_name}" por ${a.staff_name}?`)) {
                              returnMut.mutate(a.id)
                            }
                          }}
                          disabled={returnMut.isPending}
                          className="flex items-center gap-1 px-2 py-1 text-xs bg-orange-50 text-orange-700 rounded hover:bg-orange-100 disabled:opacity-50"
                        >
                          <RotateCcw size={12} /> Devolver
                        </button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>

          {returned.length > 0 && (
            <>
              <h3 className="text-sm font-semibold text-gray-600 dark:text-gray-300 mt-4">{t('staffManagement.returnHistory', 'Histórico devoluciones')}</h3>
              <div className="overflow-x-auto rounded-lg border border-gray-200">
                <table className="w-full text-sm">
                  <thead className="bg-gray-50 text-gray-600">
                    <tr>
                      <th className="px-4 py-3 text-left font-medium">{t('staffManagement.employee')}</th>
                      <th className="px-4 py-3 text-left font-medium">{t('staffManagement.equipment')}</th>
                      <th className="px-4 py-3 text-left font-medium">{t('staffManagement.assigned')}</th>
                      <th className="px-4 py-3 text-left font-medium">{t('staffManagement.returned')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-100">
                    {returned.map(a => (
                      <tr key={a.id} className="text-gray-600 dark:text-gray-300">
                        <td className="px-4 py-2"><EntityLink type="staff" id={a.staff_id} label={a.staff_name} /></td>
                        <td className="px-4 py-2"><EntityLink type="machine" id={a.equipment_id} label={a.equipment_name} /></td>
                        <td className="px-4 py-2 text-xs">{a.assigned_date?.slice(0, 10)}</td>
                        <td className="px-4 py-2 text-xs">{a.return_date?.slice(0, 10)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </>
          )}
        </>
      )}
    </div>
  )
}

// ── Tab 4: Coste Hora ──────────────────────────────────────────────────────────

function CosteHoraTab() {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [selectedStaffId, setSelectedStaffId] = useState('')
  const [year, setYear] = useState(new Date().getFullYear())

  // New cost form
  const [showForm, setShowForm] = useState(false)
  const [newConcept, setNewConcept] = useState('')
  const [newCategory, setNewCategory] = useState('salary')
  const [newAmount, setNewAmount] = useState('')
  const [newNotes, setNewNotes] = useState('')

  const { data: staff = [] } = useQuery<StaffDirectoryEntry[]>({
    queryKey: ['staff-directory'],
    queryFn: () => staffManagementApi.directory(),
  })

  const { data: hourly, isLoading: loadingHourly } = useQuery<HourlyCostBreakdown>({
    queryKey: ['staff-hourly-cost', selectedStaffId],
    queryFn: () => staffManagementApi.hourlyCost(selectedStaffId),
    enabled: !!selectedStaffId,
  })

  const { data: costs = [], isLoading: loadingCosts } = useQuery<StaffCost[]>({
    queryKey: ['staff-costs', selectedStaffId, year],
    queryFn: () => staffManagementApi.staffCosts(selectedStaffId, year),
    enabled: !!selectedStaffId,
  })

  const addCostMut = useMutation({
    mutationFn: () =>
      staffManagementApi.addCost(selectedStaffId, {
        cost_category: newCategory,
        description: newConcept,
        annual_cost_eur: parseFloat(newAmount),
        fiscal_year: year,
        notes: newNotes || null,
      }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['staff-costs', selectedStaffId] })
      qc.invalidateQueries({ queryKey: ['staff-hourly-cost', selectedStaffId] })
      setShowForm(false)
      setNewConcept('')
      setNewAmount('')
      setNewNotes('')
    },
  })

  const getCostCategoryLabels = (): Record<string, string> => ({
    salary: t('staffManagement.categorySalary'),
    ss: t('staffManagement.categorySs'),
    epi: t('staffManagement.categoryEpi'),
    training: t('staffManagement.categoryTraining'),
    it: t('staffManagement.categoryIt'),
    travel: t('staffManagement.categoryTravel'),
    other: t('staffManagement.categoryOther'),
  })

  const costCategoryColors: Record<string, string> = {
    salary: 'bg-blue-100 text-blue-700',
    ss: 'bg-purple-100 text-purple-700',
    epi: 'bg-yellow-100 text-yellow-700',
    training: 'bg-green-100 text-green-700',
    it: 'bg-cyan-100 text-cyan-700',
    travel: 'bg-orange-100 text-orange-700',
    other: 'bg-gray-100 text-gray-600',
  }

  return (
    <div className="space-y-5">
      {/* Selector */}
      <div className="flex flex-wrap items-center gap-3">
        <div>
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('staffManagement.employee')}</label>
          {staff.length === 0 ? (
            <EmptyDropdownNotice
              entity="empleados"
              masterPath="/staff"
              hint="Da de alta empleados para gestionar su coste hora"
            />
          ) : (
            <select
              value={selectedStaffId}
              onChange={e => setSelectedStaffId(e.target.value)}
              className="border rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue min-w-[220px]"
            >
              <option value="">{t('staffManagement.selectEmployee')}</option>
              {staff.map(s => (
                <option key={s.id} value={s.id}>
                  {s.employee_number} — {s.full_name}
                </option>
              ))}
            </select>
          )}
        </div>
        <div>
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('staffManagement.year')}</label>
          <input
            type="number"
            value={year}
            onChange={e => setYear(Number(e.target.value))}
            min={2020}
            max={2035}
            className="border rounded-lg px-3 py-2 text-sm w-24 focus:outline-none focus:ring-2 focus:ring-paver-blue"
          />
        </div>
      </div>

      {!selectedStaffId && (
        <div className="flex items-center gap-2 p-6 bg-gray-50 rounded-lg text-gray-500 dark:text-gray-400 text-sm">
          <Users size={20} />
          {t('staffManagement.selectEmployeeForCost', 'Selecciona un empleado para ver su desglose de coste hora')}
        </div>
      )}

      {selectedStaffId && (
        <>
          {/* Hourly cost summary card */}
          {loadingHourly ? (
            <TabSpinner />
          ) : hourly ? (
            <div className="bg-gradient-to-br from-paver-blue to-blue-700 rounded-xl p-5 text-white">
              <p className="text-blue-100 text-sm mb-1">{hourly.full_name}</p>
              <div className="flex items-end gap-3">
                <p className="text-4xl font-bold">{hourly.hourly_cost?.toFixed(2) ?? '—'} €/h</p>
                <p className="text-blue-200 text-sm mb-1">{t('staffManagement.totalHourlyCost', 'coste total hora')}</p>
              </div>
              <div className="mt-4 grid grid-cols-2 sm:grid-cols-4 gap-3">
                {[
                  { label: t('staffManagement.grossSalary', 'Salario bruto'), value: `${(hourly.annual_gross_salary ?? 0).toLocaleString('es-ES')} €` },
                  { label: t('staffManagement.employerSS', 'S.S. empresa'), value: `${(hourly.ss_employer_eur ?? 0).toLocaleString('es-ES')} €` },
                  { label: t('staffManagement.totalAnnualCost', 'Coste total anual'), value: `${(hourly.total_annual_cost ?? 0).toLocaleString('es-ES')} €` },
                  { label: t('staffManagement.billableHours', 'Horas facturables'), value: `${hourly.billable_hours_per_year ?? 0} h/año` },
                ].map(item => (
                  <div key={item.label} className="bg-white/10 rounded-lg p-2">
                    <p className="text-blue-100 text-xs">{item.label}</p>
                    <p className="font-semibold mt-0.5">{item.value}</p>
                  </div>
                ))}
              </div>
            </div>
          ) : (
            <div className="p-4 bg-yellow-50 rounded-lg text-yellow-700 text-sm flex items-center gap-2">
              <AlertTriangle size={16} /> Sin datos de coste hora para este empleado
            </div>
          )}

          {/* Cost items table */}
          <div className="flex items-center justify-between">
            <h3 className="text-sm font-semibold text-gray-700">{t('staffManagement.costItems')} — {year}</h3>
            <button
              onClick={() => setShowForm(v => !v)}
              className="flex items-center gap-1 px-3 py-1.5 text-sm bg-paver-blue text-white rounded-lg hover:bg-blue-700"
            >
              <Plus size={14} /> Nueva partida
              <ChevronDown size={14} className={clsx('transition-transform', showForm && 'rotate-180')} />
            </button>
          </div>

          {/* Add cost form */}
          {showForm && (
            <div className="border border-blue-200 rounded-lg p-4 bg-blue-50 space-y-3">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs text-gray-600 mb-1">Concepto *</label>
                  <input
                    type="text"
                    value={newConcept}
                    onChange={e => setNewConcept(e.target.value)}
                    placeholder={t('staffManagement.descripcionDeLaPartida')}
                    className="w-full border rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
                  />
                </div>
                <div>
                  <label className="block text-xs text-gray-600 mb-1">{t('staffManagement.categoryLabel')}</label>
                  <select
                    value={newCategory}
                    onChange={e => setNewCategory(e.target.value)}
                    className="w-full border rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
                  >
                    {Object.entries(getCostCategoryLabels()).map(([k, v]) => (
                      <option key={k} value={k}>{v}</option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="block text-xs text-gray-600 mb-1">{t('staffManagement.annualAmount')}</label>
                  <input
                    type="number"
                    value={newAmount}
                    onChange={e => setNewAmount(e.target.value)}
                    placeholder="0.00"
                    min={0}
                    step={0.01}
                    className="w-full border rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
                  />
                </div>
                <div>
                  <label className="block text-xs text-gray-600 mb-1">{t('staffManagement.notes')}</label>
                  <input
                    type="text"
                    value={newNotes}
                    onChange={e => setNewNotes(e.target.value)}
                    placeholder={t('staffManagement.observacionesOpcionales')}
                    className="w-full border rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
                  />
                </div>
              </div>

              {addCostMut.isError && (
                <p className="text-sm text-red-600">{getErrorMessage(addCostMut.error)}</p>
              )}

              <div className="flex gap-2 justify-end">
                <button
                  onClick={() => setShowForm(false)}
                  className="px-3 py-1.5 text-sm border rounded hover:bg-gray-100"
                >
                  {t('staffManagement.cancel')}
                </button>
                <button
                  onClick={() => addCostMut.mutate()}
                  disabled={!newConcept || !newAmount || addCostMut.isPending}
                  className="px-4 py-1.5 text-sm bg-paver-blue text-white rounded hover:bg-blue-700 disabled:opacity-50"
                >
                  {addCostMut.isPending ? 'Guardando...' : 'Guardar partida'}
                </button>
              </div>
            </div>
          )}

          {loadingCosts ? (
            <TabSpinner />
          ) : (
            <div className="overflow-x-auto rounded-lg border border-gray-200">
              <table className="w-full text-sm">
                <thead className="bg-gray-50 text-gray-600">
                  <tr>
                    <th className="px-4 py-3 text-left font-medium">{t('staffManagement.concept')}</th>
                    <th className="px-4 py-3 text-left font-medium">{t('staffManagement.category')}</th>
                    <th className="px-4 py-3 text-left font-medium">{t('staffManagement.annualAmount')}</th>
                    <th className="px-4 py-3 text-left font-medium">{t('staffManagement.estimatedPerHour')}</th>
                    <th className="px-4 py-3 text-left font-medium">{t('staffManagement.notes')}</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {costs.length === 0 ? (
                    <tr><td colSpan={5} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{t('staffManagement.noCostItems')} {year}</td></tr>
                  ) : (
                    costs.map(c => {
                      const hph = hourly?.billable_hours_per_year
                        ? (c.amount_eur / hourly.billable_hours_per_year).toFixed(3)
                        : '—'
                      return (
                        <tr key={c.id} className="hover:bg-gray-50">
                          <td className="px-4 py-3 font-medium text-gray-800">{c.concept}</td>
                          <td className="px-4 py-3">
                            <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', costCategoryColors[c.category] ?? 'bg-gray-100 text-gray-600')}>
                              {getCostCategoryLabels()[c.category] ?? c.category}
                            </span>
                          </td>
                          <td className="px-4 py-3 font-medium text-gray-800">{c.amount_eur?.toLocaleString('es-ES')} €</td>
                          <td className="px-4 py-3 text-gray-600 dark:text-gray-300">{hph} €/h</td>
                          <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{c.notes ?? '—'}</td>
                        </tr>
                      )
                    })
                  )}
                </tbody>
                {costs.length > 0 && (
                  <tfoot className="bg-gray-50">
                    <tr>
                      <td colSpan={2} className="px-4 py-2 font-semibold text-gray-700">{t('staffManagement.totalLabel')}</td>
                      <td className="px-4 py-2 font-bold text-paver-blue">
                        {costs.reduce((s, c) => s + (c.amount_eur ?? 0), 0).toLocaleString('es-ES')} €
                      </td>
                      <td colSpan={2} />
                    </tr>
                  </tfoot>
                )}
              </table>
            </div>
          )}
        </>
      )}
    </div>
  )
}

// ── Main page ──────────────────────────────────────────────────────────────────

export default function StaffManagement() {
  const { t } = useTranslation()
  const [searchParams, setSearchParams] = useSearchParams()
  const activeTab = (searchParams.get('tab') as TabId) || 'directorio'

  const setActiveTab = (tab: TabId) => {
    const next = new URLSearchParams(searchParams)
    if (tab === 'directorio') { next.delete('tab') } else { next.set('tab', tab) }
    // Clear directorio search when switching tabs
    next.delete('q')
    setSearchParams(next, { replace: true })
  }

  return (
    <div className="space-y-5">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('staffManagement.title')}
        subtitle={<>{t('staffManagement.subtitle')}</>}
        badges={<>
          <span className="inline-flex items-center gap-1 px-3 py-1.5 bg-orange-50 text-orange-700 text-xs font-medium rounded-full">
            <Shield size={12} /> {t('staffManagement.gdprActive', 'RGPD activo')}
          </span>
          <span className="inline-flex items-center gap-1 px-3 py-1.5 bg-blue-50 text-blue-700 text-xs font-medium rounded-full">
            <Clock size={12} /> {t('staffManagement.level3Plus', 'Nivel 3+')}
          </span>
        </>}
      />

      {/* Tab bar */}
      <div className="flex items-center gap-1 border-b border-gray-200">
        {TABS.map(tab => {
          const Icon = tab.icon
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              className={clsx(
                'flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 -mb-px transition-colors',
                activeTab === tab.id
                  ? 'border-paver-blue text-paver-blue'
                  : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700 hover:border-gray-300',
              )}
            >
              <Icon size={16} />
              {tab.label}
            </button>
          )
        })}
      </div>

      {/* Tab content */}
      <div>
        {activeTab === 'directorio' && <SectionErrorBoundary fallbackTitle={t('staffManagement.errorLoadingDirectory')}><DirectorioTab /></SectionErrorBoundary>}
        {activeTab === 'equipos' && <SectionErrorBoundary fallbackTitle={t('staffManagement.errorLoadingEquipment')}><EquiposTab /></SectionErrorBoundary>}
        {activeTab === 'asignaciones' && <SectionErrorBoundary fallbackTitle={t('staffManagement.errorLoadingAssignments')}><AsignacionesTab /></SectionErrorBoundary>}
        {activeTab === 'coste' && <SectionErrorBoundary fallbackTitle={t('staffManagement.errorLoadingCost')}><CosteHoraTab /></SectionErrorBoundary>}
      </div>
    </div>
  )
}
