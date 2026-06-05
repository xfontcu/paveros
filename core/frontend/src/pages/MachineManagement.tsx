/**
 * MachineManagement — Gestión del Parque de Maquinaria.
 * CRUD completo sobre master.machines + v_machine_status.
 * Incluye alertas mantenimiento/calibración, categorias, fases asignadas.
 * Requiere security_level >= 3.
 */
import { Fragment, useState } from 'react'
import {
  Plus, Pencil, Trash2, Save, X, Check, AlertTriangle,
  Wrench, Shield, ChevronDown, ChevronUp, Activity, Settings2,
} from 'lucide-react'
import { Button, Card } from '../components/ui'
import { PageHeader } from '../components/ui/PageHeader'
import {
  useMachines, useCreateMachine, useUpdateMachine, useDeleteMachine,
  useLookupCompanies, useLookupDepartments, useMachineCategorySpecs,
} from '../hooks/useApi'
import MachineSpecsTab from '../components/machines/MachineSpecsTab'
import DynamicSpecsForm from '../components/machines/DynamicSpecsForm'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { useTranslation } from 'react-i18next'

interface Machine {
  id: string
  company_id: number
  company_name: string | null
  department_id: string | null
  department_name: string | null
  asset_code: string
  name: string
  machine_category: string
  manufacturer: string | null
  model: string | null
  serial_number: string | null
  status: string
  machine_rate_eur_hour: number
  location_name: string | null
  work_cell_name: string | null
  num_axes: number | null
  max_dim_x_mm: number | null
  max_dim_y_mm: number | null
  max_dim_z_mm: number | null
  max_spindle_rpm: number | null
  positioning_accuracy_mm: number | null
  repeatability_mm: number | null
  total_hours_operated: number
  maintenance_alert: string | null
  days_to_maintenance: number | null
  calibration_alert: string | null
  days_to_calibration: number | null
  target_oee_pct: number | null
  assigned_phases: string | null
  rated_power_kw: number | null
  energy_class: string | null
  purchase_cost_eur: number | null
  annual_depreciation_eur: number | null
  is_iot_connected: boolean | number
  notes: string | null
}

// Note: CATEGORIES, STATUSES, and helper functions will be inside the component to use t()

/** Small hint showing how many spec fields are defined for the selected category */
function CategorySpecsHint({ category }: { category: string }) {
  const { data, isLoading } = useMachineCategorySpecs(category)
  if (isLoading || !data) return null
  const count = Array.isArray(data) ? data.length : 0
  if (count === 0) return null
  return (
    <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-1 flex items-center gap-1">
      <Settings2 size={9} />
      {count} campos de especificación disponibles — se completarán tras crear la máquina
    </p>
  )
}

const emptyForm = {
  company_id: '',
  department_id: '',
  asset_code: '',
  name: '',
  machine_category: 'cnc_mill',
  manufacturer: '',
  model: '',
  serial_number: '',
  status: 'available',
  machine_rate_eur_hour: '0',
  num_axes: '',
  max_dim_x_mm: '',
  max_dim_y_mm: '',
  max_dim_z_mm: '',
  max_spindle_rpm: '',
  positioning_accuracy_mm: '',
  repeatability_mm: '',
  rated_power_kw: '',
  purchase_cost_eur: '',
  depreciation_years: '',
  residual_value_eur: '',
  target_oee_pct: '85',
  notes: '',
}

export default function MachineManagement() {
  const { t } = useTranslation()

  // Define CATEGORIES and STATUSES inside component to use t()
  const CATEGORIES = [
    { value: 'cnc_mill', label: t('machineManagement.cnc_mill') },
    { value: 'cnc_lathe', label: t('machineManagement.cnc_lathe') },
    { value: 'grinder', label: t('machineManagement.grinder') },
    { value: 'edm_wire', label: t('machineManagement.edm_wire') },
    { value: 'edm_sink', label: t('machineManagement.edm_sink') },
    { value: 'saw', label: t('machineManagement.saw') },
    { value: 'press_mechanical', label: t('machineManagement.press_mechanical') },
    { value: 'press_hydraulic', label: t('machineManagement.press_hydraulic') },
    { value: 'press_servo', label: t('machineManagement.press_servo') },
    { value: 'feeder', label: t('machineManagement.feeder') },
    { value: 'cmm', label: t('machineManagement.cmm') },
    { value: 'bench', label: t('machineManagement.bench') },
    { value: 'welder', label: t('machineManagement.welder') },
    { value: 'degreaser', label: t('machineManagement.degreaser') },
    { value: 'vibratory_finisher', label: t('machineManagement.vibratory_finisher') },
    { value: 'tumbler', label: t('machineManagement.tumbler') },
    { value: 'fixture', label: t('machineManagement.fixture') },
    { value: 'other', label: t('machineManagement.other') },
  ]

  const STATUSES = [
    { value: 'available', label: t('machineManagement.available'), color: 'bg-green-100 text-green-700' },
    { value: 'in_use', label: t('machineManagement.in_use'), color: 'bg-blue-100 text-blue-700' },
    { value: 'maintenance', label: t('machineManagement.maintenance'), color: 'bg-amber-100 text-amber-700' },
    { value: 'breakdown', label: t('machineManagement.breakdown'), color: 'bg-red-100 text-red-700' },
    { value: 'retired', label: t('machineManagement.retired'), color: 'bg-gray-100 text-gray-600 dark:text-gray-300' },
    { value: 'decommissioned', label: t('machineManagement.decommissioned'), color: 'bg-gray-200 text-gray-500 dark:text-gray-400' },
  ]

  const getCategoryLabel = (val: string) => {
    return CATEGORIES.find(c => c.value === val)?.label ?? val
  }

  const getStatusBadge = (status: string) => {
    const s = STATUSES.find(st => st.value === status)
    return s ? (
      <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium ${s.color}`}>
        {s.label}
      </span>
    ) : <span className="text-xs text-gray-500 dark:text-gray-400">{status}</span>
  }

  const getAlertBadge = (alert: string | null, type: 'maint' | 'calib') => {
    if (!alert || alert === 'ok' || alert === 'no_schedule' || alert === 'not_required') return null
    const isUrgent = alert === 'overdue' || alert === 'expired'
    const alertLabel = type === 'maint'
      ? (alert === 'overdue' ? t('machineManagement.maintenanceOverdue') : t('machineManagement.maintenanceSoon'))
      : (alert === 'expired' ? t('machineManagement.calibrationExpired') : t('machineManagement.calibrationSoon'))
    return (
      <span className={`inline-flex items-center gap-1 px-1.5 py-0.5 rounded text-xs ${isUrgent ? 'bg-red-100 text-red-700' : 'bg-amber-100 text-amber-700'}`}>
        <AlertTriangle size={10} /> {alertLabel}
      </span>
    )
  }

  const [filterCategory, setFilterCategory] = useState<string>('')
  const [filterStatus, setFilterStatus] = useState<string>('')
  const { data: machinesData, isLoading } = useMachines(
    { ...(filterCategory ? { category: filterCategory } : {}), ...(filterStatus ? { status: filterStatus } : {}) }
  )
  const createMut = useCreateMachine()
  const updateMut = useUpdateMachine()
  const deleteMut = useDeleteMachine()
  const { data: companiesData } = useLookupCompanies()
  const companies = (companiesData as { company_id: number; name: string }[]) || []
  const [createDeptCompany, setCreateDeptCompany] = useState<number>(20)
  const [editDeptCompany, setEditDeptCompany] = useState<number>(20)
  const { data: createDeptsData } = useLookupDepartments(createDeptCompany)
  const { data: editDeptsData } = useLookupDepartments(editDeptCompany)
  const createDepts = (createDeptsData as { id: string; name: string; company_id: number }[]) || []
  const editDepts = (editDeptsData as { id: string; name: string; company_id: number }[]) || []

  const [showCreate, setShowCreate] = useState(false)
  const [createForm, setCreateForm] = useState(emptyForm)
  const [editingId, setEditingId] = useState<string | null>(null)
  const [editForm, setEditForm] = useState(emptyForm)
  const [deleteConfirm, setDeleteConfirm] = useState<string | null>(null)
  const [expandedId, setExpandedId] = useState<string | null>(null)

  const items: Machine[] = Array.isArray(machinesData) ? machinesData : ((machinesData as Record<string, unknown>)?.items as Machine[] ?? [])

  const handleCreate = () => {
    if (!createForm.asset_code.trim() || !createForm.name.trim()) return
    if (!createForm.company_id) {
      // DT-MACHINE-MGMT-COMPANY-FALLBACK: validar required en lugar de fallback 20.
      alert('Selecciona empresa antes de crear máquina')
      return
    }
    createMut.mutate({
      company_id: parseInt(createForm.company_id),
      department_id: createForm.department_id || null,
      asset_code: createForm.asset_code.trim().toUpperCase(),
      name: createForm.name.trim(),
      machine_category: createForm.machine_category,
      manufacturer: createForm.manufacturer.trim() || null,
      model: createForm.model.trim() || null,
      serial_number: createForm.serial_number.trim() || null,
      status: createForm.status,
      machine_rate_eur_hour: parseFloat(createForm.machine_rate_eur_hour) || 0,
      num_axes: createForm.num_axes ? parseInt(createForm.num_axes) : null,
      max_dim_x_mm: createForm.max_dim_x_mm ? parseFloat(createForm.max_dim_x_mm) : null,
      max_dim_y_mm: createForm.max_dim_y_mm ? parseFloat(createForm.max_dim_y_mm) : null,
      max_dim_z_mm: createForm.max_dim_z_mm ? parseFloat(createForm.max_dim_z_mm) : null,
      max_spindle_rpm: createForm.max_spindle_rpm ? parseInt(createForm.max_spindle_rpm) : null,
      positioning_accuracy_mm: createForm.positioning_accuracy_mm ? parseFloat(createForm.positioning_accuracy_mm) : null,
      repeatability_mm: createForm.repeatability_mm ? parseFloat(createForm.repeatability_mm) : null,
      rated_power_kw: createForm.rated_power_kw ? parseFloat(createForm.rated_power_kw) : null,
      purchase_cost_eur: createForm.purchase_cost_eur ? parseFloat(createForm.purchase_cost_eur) : null,
      depreciation_years: createForm.depreciation_years ? parseInt(createForm.depreciation_years) : null,
      residual_value_eur: createForm.residual_value_eur ? parseFloat(createForm.residual_value_eur) : null,
      target_oee_pct: createForm.target_oee_pct ? parseFloat(createForm.target_oee_pct) : 85,
      notes: createForm.notes.trim() || null,
    }, {
      onSuccess: (data: unknown) => {
        setShowCreate(false)
        setCreateForm(emptyForm)
        // Auto-expand the new machine so specs can be filled immediately
        const created = data as { id?: string }
        if (created?.id) setExpandedId(created.id)
      },
    })
  }

  const startEdit = (m: Machine) => {
    setEditingId(m.id)
    setEditDeptCompany(m.company_id)
    setEditForm({
      company_id: String(m.company_id),
      department_id: m.department_id || '',
      asset_code: m.asset_code,
      name: m.name,
      machine_category: m.machine_category,
      manufacturer: m.manufacturer || '',
      model: m.model || '',
      serial_number: m.serial_number || '',
      status: m.status,
      machine_rate_eur_hour: String(m.machine_rate_eur_hour ?? 0),
      num_axes: m.num_axes != null ? String(m.num_axes) : '',
      max_dim_x_mm: m.max_dim_x_mm != null ? String(m.max_dim_x_mm) : '',
      max_dim_y_mm: m.max_dim_y_mm != null ? String(m.max_dim_y_mm) : '',
      max_dim_z_mm: m.max_dim_z_mm != null ? String(m.max_dim_z_mm) : '',
      max_spindle_rpm: m.max_spindle_rpm != null ? String(m.max_spindle_rpm) : '',
      positioning_accuracy_mm: m.positioning_accuracy_mm != null ? String(m.positioning_accuracy_mm) : '',
      repeatability_mm: m.repeatability_mm != null ? String(m.repeatability_mm) : '',
      rated_power_kw: m.rated_power_kw != null ? String(m.rated_power_kw) : '',
      purchase_cost_eur: m.purchase_cost_eur != null ? String(m.purchase_cost_eur) : '',
      depreciation_years: '',
      residual_value_eur: '',
      target_oee_pct: m.target_oee_pct != null ? String(m.target_oee_pct) : '85',
      notes: m.notes || '',
    })
  }

  const handleUpdate = () => {
    if (!editingId || !editForm.asset_code.trim() || !editForm.name.trim()) return
    if (!editForm.company_id) {
      alert('Selecciona empresa antes de guardar')
      return
    }
    const payload: Record<string, unknown> = {
      company_id: parseInt(editForm.company_id),
      department_id: editForm.department_id || null,
      asset_code: editForm.asset_code.trim().toUpperCase(),
      name: editForm.name.trim(),
      machine_category: editForm.machine_category,
      status: editForm.status,
      machine_rate_eur_hour: parseFloat(editForm.machine_rate_eur_hour) || 0,
      notes: editForm.notes.trim() || null,
    }
    if (editForm.manufacturer.trim()) payload.manufacturer = editForm.manufacturer.trim()
    if (editForm.model.trim()) payload.model = editForm.model.trim()
    if (editForm.serial_number.trim()) payload.serial_number = editForm.serial_number.trim()
    if (editForm.num_axes) payload.num_axes = parseInt(editForm.num_axes)
    if (editForm.max_dim_x_mm) payload.max_dim_x_mm = parseFloat(editForm.max_dim_x_mm)
    if (editForm.max_dim_y_mm) payload.max_dim_y_mm = parseFloat(editForm.max_dim_y_mm)
    if (editForm.max_dim_z_mm) payload.max_dim_z_mm = parseFloat(editForm.max_dim_z_mm)
    if (editForm.max_spindle_rpm) payload.max_spindle_rpm = parseInt(editForm.max_spindle_rpm)
    if (editForm.positioning_accuracy_mm) payload.positioning_accuracy_mm = parseFloat(editForm.positioning_accuracy_mm)
    if (editForm.repeatability_mm) payload.repeatability_mm = parseFloat(editForm.repeatability_mm)
    if (editForm.rated_power_kw) payload.rated_power_kw = parseFloat(editForm.rated_power_kw)
    if (editForm.purchase_cost_eur) payload.purchase_cost_eur = parseFloat(editForm.purchase_cost_eur)
    if (editForm.target_oee_pct) payload.target_oee_pct = parseFloat(editForm.target_oee_pct)

    updateMut.mutate({ id: editingId, data: payload }, {
      onSuccess: () => setEditingId(null),
    })
  }

  const handleDelete = (id: string) => {
    deleteMut.mutate(id, {
      onSuccess: () => setDeleteConfirm(null),
    })
  }

  const alertCount = items.filter(m =>
    (m.maintenance_alert === 'overdue' || m.maintenance_alert === 'due_soon') ||
    (m.calibration_alert === 'expired' || m.calibration_alert === 'expiring_soon')
  ).length

  return (
    <div className="space-y-4">
      {/* Header */}
      <PageHeader
        title={t('machineManagement.title')}
        subtitle={<>
          {t('machineManagement.activeMachines', '{count} maquinas activas').replace('{count}', String(items.length))}
          {alertCount > 0 && (
            <span className="inline-flex items-center gap-1 text-amber-600">
              <AlertTriangle size={12} /> {t('machineManagement.activeAlerts', '{count} alertas activas').replace('{count}', String(alertCount))}
            </span>
          )}
        </>}
        actions={<div className="flex items-center gap-2">
          <select className="border rounded-lg p-2 text-sm" value={filterCategory}
            onChange={e => setFilterCategory(e.target.value)}>
            <option value="">{t('machineManagement.allCategories', 'Todas categorias')}</option>
            {CATEGORIES.map(c => <option key={c.value} value={c.value}>{c.label}</option>)}
          </select>
          <select className="border rounded-lg p-2 text-sm" value={filterStatus}
            onChange={e => setFilterStatus(e.target.value)}>
            <option value="">{t('machineManagement.allStatuses', 'Todos estados')}</option>
            {STATUSES.map(s => <option key={s.value} value={s.value}>{s.label}</option>)}
          </select>
          <Button onClick={() => { setShowCreate(true); setCreateForm(emptyForm) }} icon={<Plus size={16} />}>
            {t('machineManagement.newMachine', 'Nueva Maquina')}
          </Button>
        </div>}
      />

      {/* Create form */}
      {showCreate && (
        <Card title={t('machineManagement.createTitle', 'Crear Maquina')}>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.company')}</label>
              <select className="w-full border rounded-lg p-2 text-sm" value={createForm.company_id}
                onChange={e => { setCreateForm({ ...createForm, company_id: e.target.value, department_id: '' }); setCreateDeptCompany(parseInt(e.target.value)) }}>
                {companies.filter(c => c.company_id !== 10).map(c => <option key={c.company_id} value={c.company_id}>{c.name}</option>)}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.department')}</label>
              {createDepts.length === 0 ? (
                <EmptyDropdownNotice
                  entity="departamentos"
                  masterPath="/master-data"
                  hint="Crea departamentos antes de asignar máquinas"
                />
              ) : (
                <select className="w-full border rounded-lg p-2 text-sm" value={createForm.department_id}
                  onChange={e => setCreateForm({ ...createForm, department_id: e.target.value })}>
                  <option value="">{t('machineManagement.notAssigned')}</option>
                  {createDepts.map(d => <option key={d.id} value={d.id}>{d.name}</option>)}
                </select>
              )}
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.assetCode')}</label>
              <input type="text" maxLength={20} className="w-full border rounded-lg p-2 text-sm"
                value={createForm.asset_code} placeholder={t('machineManagement.exampleAssetCode')}
                onChange={e => setCreateForm({ ...createForm, asset_code: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.name')}</label>
              <input type="text" maxLength={150} className="w-full border rounded-lg p-2 text-sm"
                value={createForm.name} placeholder={t('machineManagement.exampleMachineName')}
                onChange={e => setCreateForm({ ...createForm, name: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.category')}</label>
              <select className="w-full border rounded-lg p-2 text-sm" value={createForm.machine_category}
                onChange={e => setCreateForm({ ...createForm, machine_category: e.target.value })}>
                {CATEGORIES.map(c => <option key={c.value} value={c.value}>{c.label}</option>)}
              </select>
              <CategorySpecsHint category={createForm.machine_category} />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.status')}</label>
              <select className="w-full border rounded-lg p-2 text-sm" value={createForm.status}
                onChange={e => setCreateForm({ ...createForm, status: e.target.value })}>
                {STATUSES.map(s => <option key={s.value} value={s.value}>{s.label}</option>)}
              </select>
            </div>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 mt-3">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.manufacturer')}</label>
              <input type="text" maxLength={100} className="w-full border rounded-lg p-2 text-sm"
                value={createForm.manufacturer} placeholder={t('machineManagement.exampleManufacturer')}
                onChange={e => setCreateForm({ ...createForm, manufacturer: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.model')}</label>
              <input type="text" maxLength={100} className="w-full border rounded-lg p-2 text-sm"
                value={createForm.model} placeholder={t('machineManagement.exampleModel')}
                onChange={e => setCreateForm({ ...createForm, model: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.serialNumber')}</label>
              <input type="text" maxLength={100} className="w-full border rounded-lg p-2 text-sm"
                value={createForm.serial_number}
                onChange={e => setCreateForm({ ...createForm, serial_number: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.machineRateEurHour')}</label>
              <input type="number" min="0" step="0.01" className="w-full border rounded-lg p-2 text-sm"
                value={createForm.machine_rate_eur_hour}
                onChange={e => setCreateForm({ ...createForm, machine_rate_eur_hour: e.target.value })}
              />
            </div>
          </div>

          <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-8 gap-3 mt-3">
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.axes')}</label>
              <input type="number" min="1" max="9" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.num_axes}
                onChange={e => setCreateForm({ ...createForm, num_axes: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.dimensionX')}</label>
              <input type="number" min="0" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.max_dim_x_mm}
                onChange={e => setCreateForm({ ...createForm, max_dim_x_mm: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.dimensionY')}</label>
              <input type="number" min="0" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.max_dim_y_mm}
                onChange={e => setCreateForm({ ...createForm, max_dim_y_mm: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.dimensionZ')}</label>
              <input type="number" min="0" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.max_dim_z_mm}
                onChange={e => setCreateForm({ ...createForm, max_dim_z_mm: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.maxSpindleRpm')}</label>
              <input type="number" min="0" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.max_spindle_rpm}
                onChange={e => setCreateForm({ ...createForm, max_spindle_rpm: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.positioningAccuracy')}</label>
              <input type="number" min="0" step="0.001" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.positioning_accuracy_mm}
                onChange={e => setCreateForm({ ...createForm, positioning_accuracy_mm: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.ratedPower')}</label>
              <input type="number" min="0" step="0.1" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.rated_power_kw}
                onChange={e => setCreateForm({ ...createForm, rated_power_kw: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('machineManagement.targetOee')}</label>
              <input type="number" min="0" max="100" className="w-full border rounded-lg p-1.5 text-sm text-center"
                value={createForm.target_oee_pct}
                onChange={e => setCreateForm({ ...createForm, target_oee_pct: e.target.value })}
              />
            </div>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-4 mt-3">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.purchaseCost')}</label>
              <input type="number" min="0" step="0.01" className="w-full border rounded-lg p-2 text-sm"
                value={createForm.purchase_cost_eur}
                onChange={e => setCreateForm({ ...createForm, purchase_cost_eur: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.depreciationYears')}</label>
              <input type="number" min="1" className="w-full border rounded-lg p-2 text-sm"
                value={createForm.depreciation_years}
                onChange={e => setCreateForm({ ...createForm, depreciation_years: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.residualValue')}</label>
              <input type="number" min="0" step="0.01" className="w-full border rounded-lg p-2 text-sm"
                value={createForm.residual_value_eur}
                onChange={e => setCreateForm({ ...createForm, residual_value_eur: e.target.value })}
              />
            </div>
          </div>

          <div className="mt-3">
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('machineManagement.notes')}</label>
            <textarea className="w-full border rounded-lg p-2 text-sm" rows={2}
              value={createForm.notes} placeholder={t('machineManagement.observacionesAdicionales')}
              onChange={e => setCreateForm({ ...createForm, notes: e.target.value })}
            />
          </div>

          <div className="flex gap-2 justify-end mt-4">
            <Button variant="ghost" onClick={() => setShowCreate(false)}>
              <X size={14} /> Cancelar
            </Button>
            <Button loading={createMut.isPending}
              disabled={!createForm.asset_code.trim() || !createForm.name.trim()}
              onClick={handleCreate}>
              <Save size={14} /> Crear Maquina
            </Button>
          </div>
          {createMut.isError && (
            <p className="text-sm text-red-600 mt-2">
              {(createMut.error as { response?: { data?: { detail?: string } } })?.response?.data?.detail || 'Error al crear'}
            </p>
          )}
        </Card>
      )}

      {/* Machine Table */}
      <Card title={`Maquinas (${items.length})`}>
        {isLoading ? (
          <div className="animate-pulse h-32 bg-gray-50 rounded" />
        ) : items.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">
            No hay maquinas registradas. Crea la primera con "Nueva Maquina".
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                  <th className="py-2 pr-2 w-8"></th>
                  <th className="py-2 pr-3">{t('machineManagement.code')}</th>
                  <th className="py-2 pr-3">{t('machineManagement.name2')}</th>
                  <th className="py-2 pr-3">{t('machineManagement.company2')}</th>
                  <th className="py-2 pr-3">{t('machineManagement.department2')}</th>
                  <th className="py-2 pr-3">{t('machineManagement.category2')}</th>
                  <th className="py-2 pr-3">Fabricante / Modelo</th>
                  <th className="py-2 pr-3 text-center">{t('machineManagement.statusCol')}</th>
                  <th className="py-2 pr-3 text-right">EUR/h</th>
                  <th className="py-2 pr-3 text-center">{t('machineManagement.alertsCol')}</th>
                  <th className="py-2 pr-3">{t('machineManagement.phasesCol')}</th>
                  <th className="py-2 w-24">{t('machineManagement.actionsCol')}</th>
                </tr>
              </thead>
              <tbody>
                {items.map(m => (
                  editingId === m.id ? (
                    /* ── Fila edición ── */
                    <Fragment key={m.id}>
                    <tr className="border-b bg-blue-50/50">
                      <td className="py-2 pr-2"></td>
                      <td className="py-2 pr-3">
                        <input type="text" maxLength={20} className="w-28 border rounded p-1 text-sm font-mono"
                          value={editForm.asset_code}
                          onChange={e => setEditForm({ ...editForm, asset_code: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3">
                        <input type="text" maxLength={150} className="w-full border rounded p-1 text-sm"
                          value={editForm.name}
                          onChange={e => setEditForm({ ...editForm, name: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3">
                        <select className="border rounded p-1 text-xs" value={editForm.company_id}
                          onChange={e => { setEditForm({ ...editForm, company_id: e.target.value, department_id: '' }); setEditDeptCompany(parseInt(e.target.value)) }}>
                          {companies.filter(c => c.company_id !== 10).map(c => <option key={c.company_id} value={c.company_id}>{c.name}</option>)}
                        </select>
                      </td>
                      <td className="py-2 pr-3">
                        <select className="border rounded p-1 text-xs" value={editForm.department_id}
                          onChange={e => setEditForm({ ...editForm, department_id: e.target.value })}>
                          <option value="">—</option>
                          {editDepts.map(d => <option key={d.id} value={d.id}>{d.name}</option>)}
                        </select>
                      </td>
                      <td className="py-2 pr-3">
                        <select className="border rounded p-1 text-sm" value={editForm.machine_category}
                          onChange={e => setEditForm({ ...editForm, machine_category: e.target.value })}>
                          {CATEGORIES.map(c => <option key={c.value} value={c.value}>{c.label}</option>)}
                        </select>
                      </td>
                      <td className="py-2 pr-3">
                        <input type="text" maxLength={100} className="w-full border rounded p-1 text-sm mb-1"
                          value={editForm.manufacturer} placeholder="{t('machineManagement.manufacturer')}"
                          onChange={e => setEditForm({ ...editForm, manufacturer: e.target.value })}
                        />
                        <input type="text" maxLength={100} className="w-full border rounded p-1 text-sm"
                          value={editForm.model} placeholder="{t('machineManagement.model')}"
                          onChange={e => setEditForm({ ...editForm, model: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3 text-center">
                        <select className="border rounded p-1 text-xs" value={editForm.status}
                          onChange={e => setEditForm({ ...editForm, status: e.target.value })}>
                          {STATUSES.map(s => <option key={s.value} value={s.value}>{s.label}</option>)}
                        </select>
                      </td>
                      <td className="py-2 pr-3 text-right">
                        <input type="number" min="0" step="0.01" className="w-20 border rounded p-1 text-sm text-right"
                          value={editForm.machine_rate_eur_hour}
                          onChange={e => setEditForm({ ...editForm, machine_rate_eur_hour: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3"></td>
                      <td className="py-2 pr-3"></td>
                      <td className="py-2">
                        <div className="flex gap-1">
                          <button onClick={handleUpdate} disabled={updateMut.isPending || !editForm.asset_code.trim() || !editForm.name.trim()}
                            className="p-1 hover:bg-green-50 rounded text-green-600 disabled:opacity-40" title={t('machineManagement.guardar')} aria-label={t('machineManagement.guardar')}>
                            <Check size={16} />
                          </button>
                          <button onClick={() => setEditingId(null)}
                            className="p-1 hover:bg-gray-100 rounded text-gray-600 dark:text-gray-300" title={t('machineManagement.cancelar')} aria-label={t('machineManagement.cancelar')}>
                            <X size={16} />
                          </button>
                        </div>
                      </td>
                    </tr>
                    {/* Specs panel during edit — machine already exists, show full form */}
                    <tr className="bg-blue-50/30 border-b">
                      <td colSpan={12} className="px-4 pb-3 pt-1">
                        <div className="flex items-center gap-2 mb-2">
                          <Settings2 size={13} className="text-paver-blue" />
                          <span className="text-xs font-semibold text-gray-600 uppercase tracking-wide">
                            Especificaciones técnicas — {m.name}
                          </span>
                          {editForm.machine_category !== m.machine_category && (
                            <span className="text-[10px] text-amber-600 bg-amber-50 border border-amber-200 px-2 py-0.5 rounded-full">
                              Categoría cambiada: guarda primero para actualizar specs
                            </span>
                          )}
                        </div>
                        <DynamicSpecsForm
                          machineCategory={editForm.machine_category}
                          machineId={m.id}
                        />
                      </td>
                    </tr>
                    </Fragment>
                  ) : (
                    /* ── Fila normal + expandible ── */
                    <Fragment key={m.id}>
                    <tr className="border-b last:border-0 hover:bg-gray-50 cursor-pointer"
                      onClick={() => setExpandedId(expandedId === m.id ? null : m.id)}>
                      <td className="py-2 pr-2 text-gray-500 dark:text-gray-400">
                        {expandedId === m.id ? <ChevronUp size={14} /> : <ChevronDown size={14} />}
                      </td>
                      <td className="py-2 pr-3">
                        <span className="font-mono font-medium bg-gray-100 px-2 py-0.5 rounded text-xs">
                          {m.asset_code}
                        </span>
                      </td>
                      <td className="py-2 pr-3 font-medium">{m.name}</td>
                      <td className="py-2 pr-3 text-xs text-gray-600 dark:text-gray-300">{m.company_name || '—'}</td>
                      <td className="py-2 pr-3 text-xs text-gray-600 dark:text-gray-300">{m.department_name || '—'}</td>
                      <td className="py-2 pr-3 text-xs text-gray-600 dark:text-gray-300">{getCategoryLabel(m.machine_category)}</td>
                      <td className="py-2 pr-3 text-xs text-gray-600 dark:text-gray-300">
                        {m.manufacturer && m.model ? `${m.manufacturer} ${m.model}` : m.manufacturer || m.model || '—'}
                      </td>
                      <td className="py-2 pr-3 text-center">{getStatusBadge(m.status)}</td>
                      <td className="py-2 pr-3 text-right font-mono text-xs">
                        {m.machine_rate_eur_hour > 0 ? `${m.machine_rate_eur_hour.toFixed(2)}` : '—'}
                      </td>
                      <td className="py-2 pr-3 text-center">
                        <div className="flex flex-col gap-0.5">
                          {getAlertBadge(m.maintenance_alert, 'maint')}
                          {getAlertBadge(m.calibration_alert, 'calib')}
                        </div>
                      </td>
                      <td className="py-2 pr-3 text-xs text-gray-600 dark:text-gray-300 max-w-[120px] truncate" title={m.assigned_phases || ''}>
                        {m.assigned_phases || '—'}
                      </td>
                      <td className="py-2" onClick={e => e.stopPropagation()}>
                        <div className="flex gap-1">
                          <button onClick={() => startEdit(m)}
                            className="p-1 hover:bg-blue-50 rounded text-blue-600" title={t('machineManagement.editar')}>
                            <Pencil size={14} />
                          </button>
                          {deleteConfirm === m.id ? (
                            <>
                              <button onClick={() => handleDelete(m.id)} disabled={deleteMut.isPending}
                                className="p-1 hover:bg-red-50 rounded text-red-600 font-bold text-xs" title={t('machineManagement.confirmar')}>
                                <Check size={14} />
                              </button>
                              <button onClick={() => setDeleteConfirm(null)}
                                className="p-1 hover:bg-gray-100 rounded text-gray-600 dark:text-gray-300" title={t('machineManagement.cancelar')}>
                                <X size={14} />
                              </button>
                            </>
                          ) : (
                            <button onClick={() => setDeleteConfirm(m.id)}
                              className="p-1 hover:bg-red-50 rounded text-red-400" title={t('machineManagement.eliminar')}>
                              <Trash2 size={14} />
                            </button>
                          )}
                        </div>
                        {deleteMut.isError && deleteConfirm === m.id && (
                          <p className="text-xs text-red-500 mt-1">
                            {(deleteMut.error as { response?: { data?: { detail?: string } } })?.response?.data?.detail || 'Error'}
                          </p>
                        )}
                      </td>
                    </tr>
                    {/* Expanded detail row */}
                    {expandedId === m.id && (
                      <tr key={`${m.id}-detail`} className="bg-gray-50/80">
                        <td colSpan={12} className="px-4 py-3">
                          <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-6 gap-4 text-xs">
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">Num. Serie</span>
                              <span className="font-medium">{m.serial_number || '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.locationLabel')}</span>
                              <span className="font-medium">{m.location_name || '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.cellLabel')}</span>
                              <span className="font-medium">{m.work_cell_name || '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.axesLabel')}</span>
                              <span className="font-medium">{m.num_axes ?? '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">Recorridos (X/Y/Z)</span>
                              <span className="font-medium">
                                {m.max_dim_x_mm ?? '?'} x {m.max_dim_y_mm ?? '?'} x {m.max_dim_z_mm ?? '?'} mm
                              </span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">RPM husillo</span>
                              <span className="font-medium">{m.max_spindle_rpm ? m.max_spindle_rpm.toLocaleString() : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.positioningPrecision')}</span>
                              <span className="font-medium">{m.positioning_accuracy_mm ? `${m.positioning_accuracy_mm} mm` : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.repeatabilityLabel')}</span>
                              <span className="font-medium">{m.repeatability_mm ? `${m.repeatability_mm} mm` : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.operatedHours')}</span>
                              <span className="font-medium">{m.total_hours_operated?.toLocaleString() ?? '0'} h</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.powerLabel')}</span>
                              <span className="font-medium">{m.rated_power_kw ? `${m.rated_power_kw} kW` : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">OEE objetivo</span>
                              <span className="font-medium">{m.target_oee_pct != null ? `${m.target_oee_pct}%` : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.energyClassLabel')}</span>
                              <span className="font-medium">{m.energy_class || '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.purchaseCost')}</span>
                              <span className="font-medium">{m.purchase_cost_eur ? `${m.purchase_cost_eur.toLocaleString()} EUR` : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.annualDepreciationLabel')}</span>
                              <span className="font-medium">{m.annual_depreciation_eur ? `${m.annual_depreciation_eur.toLocaleString()} EUR/ano` : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block flex items-center gap-1"><Activity size={10} /> IoT</span>
                              <span className="font-medium">{m.is_iot_connected ? 'Conectada' : 'No'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block flex items-center gap-1"><Wrench size={10} /> Mto. dias</span>
                              <span className="font-medium">{m.days_to_maintenance != null ? m.days_to_maintenance : '—'}</span>
                            </div>
                            <div>
                              <span className="text-gray-500 dark:text-gray-400 block flex items-center gap-1"><Shield size={10} /> Cal. dias</span>
                              <span className="font-medium">{m.days_to_calibration != null ? m.days_to_calibration : '—'}</span>
                            </div>
                            {m.notes && (
                              <div className="col-span-full">
                                <span className="text-gray-500 dark:text-gray-400 block">{t('machineManagement.notesLabel')}</span>
                                <span className="font-medium">{m.notes}</span>
                              </div>
                            )}
                          </div>
                          <MachineSpecsTab
                            machineId={m.id}
                            machineCategory={m.machine_category}
                            machineName={m.name}
                          />
                        </td>
                      </tr>
                    )}
                    </Fragment>
                  )
                ))}
              </tbody>
            </table>
          </div>
        )}
        {updateMut.isError && (
          <p className="text-sm text-red-600 mt-2">
            {(updateMut.error as { response?: { data?: { detail?: string } } })?.response?.data?.detail || 'Error al actualizar'}
          </p>
        )}
      </Card>
    </div>
  )
}
