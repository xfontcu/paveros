/**
 * HimInterventions - PaverBD
 * Formulario digital HIM0003 v2.0 — Hoja de Intervención de Matriceria.
 * Reemplaza el formulario en papel de los matriceros (die-makers).
 *
 * Dos vistas:
 *  1) Lista: tabla páginada de HIMs con filtros
 *  2) Detalle/Creación: formulario digital completo
 */
import { useState, useEffect, useMemo, useCallback } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useHimList, useHimDetail, useHimDropdowns, useCreateHim, useUpdateHim, useAddHimTask, useApproveHim, useVerifyHim } from '../hooks/useApi'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import {
  Wrench, Plus, Search, ArrowLeft, ChevronDown, ChevronUp,
  CheckCircle, XCircle, Clock, AlertTriangle, FileText, Save,
  ClipboardList, Settings, Shield, Eye,
} from 'lucide-react'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'
import EntityLink from '../components/ui/EntityLink'
import { DropdownWithAddButton } from '../components/ui/DropdownWithAddButton'
import { MasterDataSelect } from '../components/ui/MasterDataSelect'
import { VoiceInputField } from '../components/ui/VoiceInputField'

// ── Types ────────────────────────────────────────────────────────────────────

interface HimIntervention {
  id: string
  him_number: string
  him_version: string
  incident_date: string
  die_id: string
  die_number: string
  die_description?: string
  product_reference?: string
  machine_id?: string
  machine_code?: string
  production_order_id?: string
  production_order_number?: string
  location?: string
  strokes_at_intervention?: number
  incident_type: string
  incident_description?: string
  affected_module?: string
  frequency?: string
  times_occurred?: number
  production_stopped: boolean
  pieces_affected?: number
  root_cause_category?: string
  root_cause_detail?: string
  ot_type: number
  component_def_id?: string
  component_position?: string
  component_instance_id?: string
  component_smart_code?: string
  action_taken?: string
  action_detail?: string
  result?: string
  status: string
  reported_by_name?: string
  created_at: string
  tasks?: HimTask[]
  approvals?: HimApproval[]
  verifications?: HimVerification[]
  die_components?: DieComponent[]
}

interface HimTask {
  id: string
  task_order: number
  operator_id: string
  operator_name?: string
  operator_name_full?: string
  operator_chr_eur_h?: number
  machine_id?: string
  machine_code?: string
  task_date: string
  started_at?: string
  ended_at?: string
  duration_minutes?: number
  duration_computed?: number
  task_type: string
  task_description?: string
  component_def_id?: string
  component_position?: string
  labor_cost_eur?: number
  notes?: string
}

interface HimApproval {
  id: string
  approval_step: number
  step_name: string
  status: string
  approved_by?: string
  approved_by_name?: string
  approved_at?: string
  observations?: string
}

interface HimVerification {
  id: string
  verification_of_number?: string
  verification_date?: string
  verified_by?: string
  verified_by_name?: string
  result?: string
  pieces_checked?: number
  observations?: string
}

interface DieComponent {
  id: string
  component_code: string
  component_name: string
  position: string
  instance_id?: string
  serial_number?: string
  total_strokes?: number
}

interface DropdownItem {
  value: string | number
  label: string
}

interface DropdownData {
  dies: Array<{ id: string; die_number: string; description?: string }>
  staff: Array<{ id: string; full_name: string; employee_code?: string }>
  machines: Array<{ id: string; machine_code: string; machine_name?: string }>
  incident_types: DropdownItem[]
  affected_modules: DropdownItem[]
  root_cause_categories: DropdownItem[]
  ot_types: DropdownItem[]
  priorities: DropdownItem[]
  task_types: DropdownItem[]
  action_taken_options: DropdownItem[]
  frequencies: DropdownItem[]
  verification_results: DropdownItem[]
}

// ── Status config ────────────────────────────────────────────────────────────

// Status labels will be pulled from t() in components that use them
const statusConfig: Record<string, { bg: string; text: string }> = {
  abierta:                 { bg: 'bg-red-100',    text: 'text-red-700' },
  en_matriceria:           { bg: 'bg-yellow-100', text: 'text-yellow-700' },
  pendiente_aprobación:    { bg: 'bg-orange-100', text: 'text-orange-700' },
  pendiente_verificación:  { bg: 'bg-blue-100',   text: 'text-blue-700' },
  cerrada:                 { bg: 'bg-green-100',  text: 'text-green-700' },
  rechazada:               { bg: 'bg-gray-100',   text: 'text-gray-700' },
}

// Approval step config icons (labels will be pulled from t() in components)
const approvalStepConfig: Record<string, { icon: typeof Wrench; labelKey: string }> = {
  matriceria: { icon: Wrench, labelKey: 'himInterventions.step_matriceria' },
  Producción: { icon: Settings, labelKey: 'himInterventions.step_production' },
  eficacia:   { icon: Eye, labelKey: 'himInterventions.step_efficacy' },
  calidad:    { icon: Shield, labelKey: 'himInterventions.step_quality' },
}

function StatusBadge({ status }: { status: string }) {
  const { t } = useTranslation()
  const cfg = statusConfig[status]
  const statusLabelKey = `himInterventions.status_${status}`
  const label = t(statusLabelKey)
  const bgText = cfg ? cfg : { bg: 'bg-gray-100', text: 'text-gray-700' }
  return <span className={clsx('px-2 py-0.5 rounded-full text-xs font-medium', bgText.bg, bgText.text)}>{label}</span>
}

function ApprovalBadge({ status }: { status: string }) {
  const { t } = useTranslation()
  if (status === 'aprobado') return <span className="text-green-600 text-xs font-medium flex items-center gap-1"><CheckCircle className="w-3.5 h-3.5" /> {t('himInterventions.aprobado')}</span>
  if (status === 'rechazado') return <span className="text-red-600 text-xs font-medium flex items-center gap-1"><XCircle className="w-3.5 h-3.5" /> {t('himInterventions.rechazado')}</span>
  if (status === 'con_Observaciones') return <span className="text-orange-600 text-xs font-medium flex items-center gap-1"><AlertTriangle className="w-3.5 h-3.5" /> {t('himInterventions.conObservaciones')}</span>
  return <span className="text-gray-500 dark:text-gray-400 text-xs flex items-center gap-1"><Clock className="w-3.5 h-3.5" /> {t('himInterventions.pendiente')}</span>
}


// ══════════════════════════════════════════════════════════════════════════════
// LIST VIEW
// ══════════════════════════════════════════════════════════════════════════════

function HimListView() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [page, setPage] = useState(1)
  const [searchTerm, setSearchTerm] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [typeFilter, setTypeFilter] = useState('')

  const params = useMemo(() => ({
    page,
    page_size: 20,
    ...(statusFilter && { status: statusFilter }),
    ...(typeFilter && { incident_type: typeFilter }),
    ...(searchTerm && { search: searchTerm }),
  }), [page, statusFilter, typeFilter, searchTerm])

  const { data, isLoading } = useHimList(params)
  const items: HimIntervention[] = data?.items || []
  const total = data?.total || 0
  const totalPages = data?.total_pages || 0

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-900 flex items-center gap-2">
            <Wrench className="w-7 h-7 text-paver-blue" />
            {t('himInterventions.pageTitle')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">{t('himInterventions.subtitle')} — {total} registros</p>
        </div>
        <button
          onClick={() => navigate('/him/new')}
          className="flex items-center gap-2 bg-paver-blue text-white px-4 py-2 rounded-lg hover:bg-blue-700 transition"
        >
          <Plus className="w-4 h-4" /> {t('himInterventions.newHim')}
        </button>
      </div>

      {/* Filters */}
      <div className="bg-white rounded-xl border p-4 flex flex-wrap gap-3 items-center">
        <div className="relative flex-1 min-w-[200px]">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-500 dark:text-gray-400" />
          <input
            type="text"
            placeholder={t('himInterventions.searchPlaceholder')}
            value={searchTerm}
            onChange={e => { setSearchTerm(e.target.value); setPage(1) }}
            className="w-full pl-10 pr-4 py-2 border rounded-lg text-sm focus:ring-2 focus:ring-paver-blue focus:outline-none"
          />
        </div>
        <select
          value={statusFilter}
          onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
          className="border rounded-lg px-3 py-2 text-sm"
        >
          <option value="">{t('himInterventions.allStates')}</option>
          {Object.keys(statusConfig).map(k => (
            <option key={k} value={k}>{t(`himInterventions.status_${k}`)}</option>
          ))}
        </select>
        <select
          value={typeFilter}
          onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
          className="border rounded-lg px-3 py-2 text-sm"
        >
          <option value="">{t('himInterventions.allTypes')}</option>
          <option value="desgaste">{t('himInterventions.typeWear')}</option>
          <option value="rotura">{t('himInterventions.typeBroken')}</option>
          <option value="ajuste">{t('himInterventions.typeAdjustment')}</option>
          <option value="defecto_pieza">{t('himInterventions.typeDefectPart')}</option>
          <option value="cambio_modelo">{t('himInterventions.typeModelChange')}</option>
          <option value="fallo_expulsor">{t('himInterventions.typeEjectorFailure')}</option>
          <option value="fuga_aceite">{t('himInterventions.typeOilLeak')}</option>
          <option value="fallo_sensor">{t('himInterventions.typeSensorFailure')}</option>
        </select>
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl border overflow-hidden">
        {isLoading ? (
          <div className="flex items-center justify-center p-12">
            <div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" />
          </div>
        ) : items.length === 0 ? (
          <div className="text-center py-12 text-gray-500 dark:text-gray-400">
            <FileText className="w-12 h-12 mx-auto mb-3 opacity-50" />
            <p>{t('himInterventions.noInterventions')}</p>
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-50 border-b">
              <tr>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.himNumber')}</th>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.date')}</th>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.die')}</th>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.type')}</th>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.ot')}</th>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.machine')}</th>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.status')}</th>
                <th className="text-left px-4 py-3 font-medium text-gray-600">{t('himInterventions.operator')}</th>
              </tr>
            </thead>
            <tbody className="divide-y">
              {items.map((him) => (
                <tr
                  key={him.id}
                  onClick={() => navigate(`/him/${him.id}`)}
                  className="hover:bg-blue-50/50 cursor-pointer transition"
                >
                  <td className="px-4 py-3 font-mono font-medium text-paver-blue">{him.him_number}</td>
                  <td className="px-4 py-3 text-gray-600">{him.incident_date}</td>
                  <td className="px-4 py-3">
                    <div className="font-medium"><EntityLink type="die" id={him.die_id} label={him.die_number} /></div>
                    {him.die_description && <div className="text-xs text-gray-500 dark:text-gray-400 truncate max-w-[200px]">{him.die_description}</div>}
                  </td>
                  <td className="px-4 py-3 capitalize">{him.incident_type?.replace(/_/g, ' ')}</td>
                  <td className="px-4 py-3 text-gray-600 dark:text-gray-300">{him.ot_type ? t(`himInterventions.otType_${him.ot_type}`, { defaultValue: him.ot_type }) : '-'}</td>
                  <td className="px-4 py-3 text-gray-600 dark:text-gray-300">{him.machine_id ? <EntityLink type="machine" id={him.machine_id} label={him.machine_code || him.machine_id} /> : '-'}</td>
                  <td className="px-4 py-3"><StatusBadge status={him.status} /></td>
                  <td className="px-4 py-3 text-gray-600 dark:text-gray-300">{him.reported_by_name || '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}

        {/* Págination */}
        {totalPages > 1 && (
          <div className="flex items-center justify-between px-4 py-3 border-t bg-gray-50">
            <span className="text-xs text-gray-600 dark:text-gray-300">{t('himInterventions.pageInfo', { page, totalPages, total })}</span>
            <div className="flex gap-1">
              <button onClick={() => setPage(p => Math.max(1, p - 1))} disabled={page <= 1} className="px-3 py-1 text-xs border rounded disabled:opacity-40">{t('himInterventions.previous')}</button>
              <button onClick={() => setPage(p => Math.min(totalPages, p + 1))} disabled={page >= totalPages} className="px-3 py-1 text-xs border rounded disabled:opacity-40">{t('himInterventions.next')}</button>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}


// ══════════════════════════════════════════════════════════════════════════════
// DETAIL / CREATE VIEW
// ══════════════════════════════════════════════════════════════════════════════

function HimDetailView() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const isNew = !id || id === 'new'

  const { data: him, isLoading: loadingHim } = useHimDetail(id || '')
  const { data: dropdowns } = useHimDropdowns()
  const createMutation = useCreateHim()
  const updateMutation = useUpdateHim()
  const addTaskMutation = useAddHimTask()
  const approveMutation = useApproveHim()
  const verifyMutation = useVerifyHim()

  const dd: DropdownData = dropdowns || {
    dies: [], staff: [], machines: [],
    incident_types: [], affected_modules: [], root_cause_categories: [],
    ot_types: [], priorities: [], task_types: [], action_taken_options: [],
    frequencies: [], verification_results: [],
  }

  // Form state
  const [form, setForm] = useState({
    die_id: '',
    incident_date: new Date().toISOString().split('T')[0],
    incident_type: 'desgaste',
    incident_description: '',
    affected_module: '',
    frequency: '',
    times_occurred: '',
    production_stopped: false,
    component_def_id: '',
    component_position: '',
    component_smart_code: '',
    root_cause_category: '',
    root_cause_detail: '',
    ot_type: 3,
    action_taken: '',
    action_detail: '',
    priority: 'normal',
  })

  // Task form
  const [showTaskForm, setShowTaskForm] = useState(false)
  const [taskForm, setTaskForm] = useState({
    task_type: 'afilado',
    task_description: '',
    operator_id: '',
    machine_id: '',
    component_def_id: '',
    duration_minutes: '',
    notes: '',
  })

  // Approval modal
  const [approvalStep, setApprovalStep] = useState<string | null>(null)
  const [approvalStatus, setApprovalStatus] = useState('aprobado')
  const [approvalObs, setApprovalObs] = useState('')

  // Verification form
  const [showVerifyForm, setShowVerifyForm] = useState(false)
  const [verifyForm, setVerifyForm] = useState({
    result: 'ok',
    verification_of_number: '',
    pieces_checked: '',
    observations: '',
  })

  // Collapsible sections
  const [sections, setSections] = useState({
    header: true, production: true, matriceria: true, approvals: true, verification: true,
  })
  const toggleSection = (s: keyof typeof sections) => setSections(prev => ({ ...prev, [s]: !prev[s] }))

  // Auto-fill header (read-only info from the detail)
  const headerInfo = useMemo(() => {
    if (!him) return null
    return {
      him_number: him.him_number,
      him_version: him.him_version,
      die_number: him.die_number,
      die_description: him.die_description,
      product_reference: him.product_reference,
      machine_code: him.machine_code,
      production_order_number: him.production_order_number,
      location: him.location,
      strokes_at_intervention: him.strokes_at_intervention,
      status: him.status,
      incident_date: him.incident_date,
      reported_by_name: him.reported_by_name,
    }
  }, [him])

  // On load existing him, populate form
  useEffect(() => {
    if (him && !isNew) {
      setForm({
        die_id: him.die_id || '',
        incident_date: him.incident_date || '',
        incident_type: him.incident_type || 'desgaste',
        incident_description: him.incident_description || '',
        affected_module: him.affected_module || '',
        frequency: him.frequency || '',
        times_occurred: him.times_occurred?.toString() || '',
        production_stopped: him.production_stopped || false,
        component_def_id: him.component_def_id || '',
        component_position: him.component_position || '',
        component_smart_code: him.component_smart_code || '',
        root_cause_category: him.root_cause_category || '',
        root_cause_detail: him.root_cause_detail || '',
        ot_type: him.ot_type || 3,
        action_taken: him.action_taken || '',
        action_detail: him.action_detail || '',
        priority: 'normal',
      })
    }
  }, [him, isNew])

  const handleCreate = useCallback(async () => {
    if (!form.die_id) return
    try {
      const result = await createMutation.mutateAsync({
        die_id: form.die_id,
        incident_date: form.incident_date,
        incident_type: form.incident_type,
        incident_description: form.incident_description || undefined,
        affected_module: form.affected_module || undefined,
        frequency: form.frequency || undefined,
        times_occurred: form.times_occurred ? parseInt(form.times_occurred) : undefined,
        production_stopped: form.production_stopped,
        component_def_id: form.component_def_id || undefined,
        component_position: form.component_position || undefined,
        component_smart_code: form.component_smart_code || undefined,
        root_cause_category: form.root_cause_category || undefined,
        root_cause_detail: form.root_cause_detail || undefined,
        ot_type: form.ot_type,
        action_taken: form.action_taken || undefined,
        action_detail: form.action_detail || undefined,
      })
      navigate(`/him/${result.id}`)
    } catch { /* error shown by interceptor */ }
  }, [form, createMutation, navigate])

  const handleUpdate = useCallback(async () => {
    if (!id) return
    try {
      await updateMutation.mutateAsync({ id, data: {
        incident_type: form.incident_type,
        incident_description: form.incident_description || undefined,
        affected_module: form.affected_module || undefined,
        frequency: form.frequency || undefined,
        times_occurred: form.times_occurred ? parseInt(form.times_occurred) : undefined,
        production_stopped: form.production_stopped,
        component_def_id: form.component_def_id || undefined,
        component_position: form.component_position || undefined,
        component_smart_code: form.component_smart_code || undefined,
        root_cause_category: form.root_cause_category || undefined,
        root_cause_detail: form.root_cause_detail || undefined,
        ot_type: form.ot_type,
        action_taken: form.action_taken || undefined,
        action_detail: form.action_detail || undefined,
      }})
    } catch { /* error shown by interceptor */ }
  }, [id, form, updateMutation])

  const handleAddTask = useCallback(async () => {
    if (!id || !taskForm.operator_id) return
    try {
      await addTaskMutation.mutateAsync({ id, data: {
        task_type: taskForm.task_type,
        task_description: taskForm.task_description || undefined,
        operator_id: taskForm.operator_id,
        machine_id: taskForm.machine_id || undefined,
        component_def_id: taskForm.component_def_id || undefined,
        duration_minutes: taskForm.duration_minutes ? parseFloat(taskForm.duration_minutes) : undefined,
        notes: taskForm.notes || undefined,
      }})
      setShowTaskForm(false)
      setTaskForm({ task_type: 'afilado', task_description: '', operator_id: '', machine_id: '', component_def_id: '', duration_minutes: '', notes: '' })
    } catch { /* error shown by interceptor */ }
  }, [id, taskForm, addTaskMutation])

  const handleApprove = useCallback(async () => {
    if (!id || !approvalStep) return
    try {
      await approveMutation.mutateAsync({ id, data: {
        step_name: approvalStep,
        status: approvalStatus,
        observations: approvalObs || undefined,
      }})
      setApprovalStep(null)
      setApprovalObs('')
    } catch { /* error shown by interceptor */ }
  }, [id, approvalStep, approvalStatus, approvalObs, approveMutation])

  const handleVerify = useCallback(async () => {
    if (!id) return
    try {
      await verifyMutation.mutateAsync({ id, data: {
        result: verifyForm.result,
        verification_of_number: verifyForm.verification_of_number || undefined,
        pieces_checked: verifyForm.pieces_checked ? parseInt(verifyForm.pieces_checked) : undefined,
        observations: verifyForm.observations || undefined,
      }})
      setShowVerifyForm(false)
      setVerifyForm({ result: 'ok', verification_of_number: '', pieces_checked: '', observations: '' })
    } catch { /* error shown by interceptor */ }
  }, [id, verifyForm, verifyMutation])

  if (!isNew && loadingHim) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" />
      </div>
    )
  }

  const tasks: HimTask[] = him?.tasks || []
  const approvals: HimApproval[] = him?.approvals || []
  const verifications: HimVerification[] = him?.verifications || []
  const dieComponents: DieComponent[] = him?.die_components || []

  return (
    <div className="space-y-4 max-w-5xl mx-auto">
      {/* Top bar */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/him')} className="p-2 hover:bg-gray-100 rounded-lg transition">
          <ArrowLeft className="w-5 h-5" />
        </button>
        <div className="flex-1">
          <h1 className="text-xl font-bold text-gray-900">
            {isNew ? t('himInterventions.newHim') : `${headerInfo?.him_number || ''}`}
          </h1>
          {!isNew && headerInfo && (
            <div className="flex items-center gap-3 text-sm text-gray-600 dark:text-gray-300 mt-0.5">
              <StatusBadge status={headerInfo.status} />
              <span>{headerInfo.him_version}</span>
              <span>{headerInfo.incident_date}</span>
              {headerInfo.reported_by_name && <span>por {headerInfo.reported_by_name}</span>}
            </div>
          )}
        </div>
        {isNew ? (
          <button
            onClick={handleCreate}
            disabled={!form.die_id || createMutation.isPending}
            className="flex items-center gap-2 bg-paver-blue text-white px-5 py-2 rounded-lg hover:bg-blue-700 transition disabled:opacity-50"
          >
            <Save className="w-4 h-4" /> {createMutation.isPending ? t('himInterventions.creating') : t('himInterventions.createHim')}
          </button>
        ) : (
          <button
            onClick={handleUpdate}
            disabled={updateMutation.isPending}
            className="flex items-center gap-2 bg-paver-blue text-white px-5 py-2 rounded-lg hover:bg-blue-700 transition disabled:opacity-50"
          >
            <Save className="w-4 h-4" /> {updateMutation.isPending ? t('himInterventions.saving') : t('himInterventions.save')}
          </button>
        )}
      </div>

      {/* ────────────────────────────── HEADER ────────────────────────────── */}
      <SectionCard title={t('himInterventions.header')} icon={FileText} open={sections.header} toggle={() => toggleSection('header')}>
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {/* Die selector — only on create */}
          {isNew ? (
            <div className="col-span-full">
              <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.codigoMatrizRequired')}</label>
              <DropdownWithAddButton<{ id: string; die_number: string; description?: string }>
                items={dd.dies}
                value={form.die_id}
                onChange={v => setForm(prev => ({ ...prev, die_id: v }))}
                getOptionId={d => d.id}
                getOptionLabel={d => d.die_number + (d.description ? ` - ${d.description}` : '')}
                placeholder={t('himInterventions.selectDie')}
                backLabel="Volver al HIM"
                selectClassName="w-full border rounded-lg px-3 py-2 text-sm focus:ring-2 focus:ring-paver-blue focus:outline-none"
              />
            </div>
          ) : (
            <>
              <ReadOnlyField label={t('himInterventions.himNumero')} value={headerInfo?.him_number} />
              <ReadOnlyField label={t('himInterventions.codigoMatriz')} value={headerInfo?.die_number} />
              <ReadOnlyField label={t('himInterventions.descripcionMatriz')} value={headerInfo?.die_description} />
              <ReadOnlyField label={t('himInterventions.referenciaPieza')} value={headerInfo?.product_reference} />
              <ReadOnlyField label={t('himInterventions.machine')} value={headerInfo?.machine_code} />
              <ReadOnlyField label={t('himInterventions.activeOt')} value={headerInfo?.production_order_number} />
              <ReadOnlyField label={t('himInterventions.ubicacion')} value={headerInfo?.location} />
              <ReadOnlyField label={t('himInterventions.accumulatedStrokes')} value={headerInfo?.strokes_at_intervention?.toLocaleString()} />
            </>
          )}

          <div>
            <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.incidentDate')}</label>
            <input
              type="date"
              value={form.incident_date}
              onChange={e => setForm(prev => ({ ...prev, incident_date: e.target.value }))}
              className="w-full border rounded-lg px-3 py-2 text-sm"
            />
          </div>
        </div>
      </SectionCard>

      {/* ────────────────────────── Producción ─────────────────────────── */}
      <SectionCard title={t('himInterventions.produccion')} icon={Settings} open={sections.production} toggle={() => toggleSection('production')}>
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <SelectField label={t('himInterventions.tipoIncidencia')} value={form.incident_type} options={dd.incident_types} onChange={v => setForm(p => ({ ...p, incident_type: v }))} />
          <SelectField label={t('himInterventions.moduloAfectado')} value={form.affected_module} options={dd.affected_modules} onChange={v => setForm(p => ({ ...p, affected_module: v }))} placeholder={t('himInterventions.seleccionar')} />
          <SelectField label={t('himInterventions.causaProbable')} value={form.root_cause_category} options={dd.root_cause_categories} onChange={v => setForm(p => ({ ...p, root_cause_category: v }))} placeholder={t('himInterventions.seleccionar')} />
          <SelectField label={t('himInterventions.tipoOt')} value={form.ot_type.toString()} options={dd.ot_types.map(o => ({ value: o.value.toString(), label: o.label }))} onChange={v => setForm(p => ({ ...p, ot_type: parseInt(v) || 3 }))} />
          <SelectField label={t('himInterventions.prioridad')} value={form.priority} options={dd.priorities} onChange={v => setForm(p => ({ ...p, priority: v }))} />
          <SelectField label={t('himInterventions.frecuencia')} value={form.frequency} options={dd.frequencies} onChange={v => setForm(p => ({ ...p, frequency: v }))} placeholder={t('himInterventions.seleccionar')} />

          <div>
            <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.timesOccurred')}</label>
            <input type="number" value={form.times_occurred} onChange={e => setForm(p => ({ ...p, times_occurred: e.target.value }))} className="w-full border rounded-lg px-3 py-2 text-sm" min="0" />
          </div>
          <div>
            <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.affectedComponent')}</label>
            {dieComponents.length === 0 ? (
              <EmptyDropdownNotice
                entity="componentes"
                masterPath="/components/new"
                hint="El troquel seleccionado no tiene componentes — crea uno antes de registrar la intervención"
              />
            ) : (
              <select
                value={form.component_def_id || ''}
                onChange={e => {
                  const comp = dieComponents.find((c: DieComponent) => c.id === e.target.value);
                  setForm(p => ({
                    ...p,
                    component_def_id: e.target.value,
                    component_position: comp?.position || '',
                    component_smart_code: comp?.component_code || '',
                  }));
                }}
                className="w-full border rounded-lg px-3 py-2 text-sm"
              >
                <option value="">{t('himInterventions.selectComponent')}</option>
                {dieComponents.map((c: DieComponent) => (
                  <option key={c.id} value={c.id}>
                    {c.position} - {c.component_name} ({c.total_strokes?.toLocaleString() || 0} {t('himInterventions.strokes')})
                  </option>
                ))}
              </select>
            )}
          </div>
          <div className="flex items-center gap-2 pt-5">
            <input type="checkbox" checked={form.production_stopped} onChange={e => setForm(p => ({ ...p, production_stopped: e.target.checked }))} className="w-4 h-4 rounded border-gray-300" id="prod_stopped" />
            <label htmlFor="prod_stopped" className="text-sm text-gray-700">{t('himInterventions.productionStopped')}</label>
          </div>

          <SelectField label={t('himInterventions.accionRealizada')} value={form.action_taken} options={dd.action_taken_options} onChange={v => setForm(p => ({ ...p, action_taken: v }))} placeholder={t('himInterventions.seleccionar')} />

          <div className="col-span-full">
            <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.incidentDescription')}</label>
            {/* Pilar 2 Zero-Typing: matricero dicta descripcion incidencia (mantenedor con guantes/grasa). STT V710. */}
            <VoiceInputField
              value={form.incident_description}
              onChange={(v: string) => setForm(p => ({ ...p, incident_description: v }))}
              language="es"
              rows={2}
              placeholder={t('him.intervention.description_placeholder')}
              data-testid="intervention-description"
            />
          </div>
          <div className="col-span-full">
            <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.rootCauseDetail')}</label>
            {/* Pilar 2 Zero-Typing: causa raiz dictada via STT + edit HITL (RCA 5-why en texto largo). */}
            <VoiceInputField
              value={form.root_cause_detail}
              onChange={(v: string) => setForm(p => ({ ...p, root_cause_detail: v }))}
              language="es"
              rows={2}
              placeholder={t('him.intervention.root_cause_placeholder')}
              data-testid="intervention-root-cause"
            />
          </div>
        </div>
      </SectionCard>

      {/* ────────────────────── MATRICERIA (Tasks) ─────────────────────── */}
      {!isNew && (
        <SectionCard title={t('himInterventions.matriceriaTasks')} icon={Wrench} open={sections.matriceria} toggle={() => toggleSection('matriceria')}>
          {/* Existing tasks */}
          {tasks.length > 0 ? (
            <div className="space-y-2 mb-4">
              {tasks.map((tk, idx) => (
                <div key={tk.id} className="border rounded-lg p-3 bg-gray-50">
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-3">
                      <span className="w-6 h-6 bg-paver-blue text-white rounded-full flex items-center justify-center text-xs font-bold">{idx + 1}</span>
                      <span className="font-medium text-sm capitalize">{tk.task_type?.replace(/_/g, ' ')}</span>
                      {tk.component_def_id && dieComponents.find(c => c.id === tk.component_def_id) && (
                        <span className="text-xs bg-blue-50 text-blue-700 px-2 py-0.5 rounded">
                          {dieComponents.find(c => c.id === tk.component_def_id)?.component_code}
                        </span>
                      )}
                    </div>
                    <div className="text-xs text-gray-500 dark:text-gray-400">{tk.task_date}</div>
                  </div>
                  <div className="mt-2 grid grid-cols-2 md:grid-cols-4 gap-2 text-xs text-gray-600">
                    <div><span className="text-gray-500 dark:text-gray-400">{t('himInterventions.operator')}:</span> {tk.operator_name_full || tk.operator_name || '-'}</div>
                    <div><span className="text-gray-500 dark:text-gray-400">{t('himInterventions.machine')}:</span> {tk.machine_code || '-'}</div>
                    <div><span className="text-gray-500 dark:text-gray-400">{t('himInterventions.duration')}:</span> {tk.duration_minutes ? `${tk.duration_minutes} min` : '-'}</div>
                    <div><span className="text-gray-500 dark:text-gray-400">{t('himInterventions.cost')}:</span> {tk.labor_cost_eur != null ? `${tk.labor_cost_eur.toFixed(2)} EUR` : '-'}</div>
                  </div>
                  {tk.task_description && <p className="mt-1 text-xs text-gray-600 dark:text-gray-300">{tk.task_description}</p>}
                  {tk.notes && <p className="mt-1 text-xs text-gray-500 dark:text-gray-400 italic">{tk.notes}</p>}
                </div>
              ))}
            </div>
          ) : (
            <p className="text-sm text-gray-500 dark:text-gray-400 mb-4">{t('himInterventions.noTasks')}</p>
          )}

          {/* Add task button / form */}
          {!showTaskForm ? (
            <button onClick={() => setShowTaskForm(true)} className="flex items-center gap-2 text-sm text-paver-blue hover:underline">
              <Plus className="w-4 h-4" /> {t('himInterventions.addTask')}
            </button>
          ) : (
            <div className="border rounded-lg p-4 bg-blue-50/30 space-y-3">
              <h4 className="text-sm font-semibold text-gray-700">{t('himInterventions.newTask')}</h4>
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
                <SelectField label={t('himInterventions.tipoTarea')} value={taskForm.task_type} options={dd.task_types} onChange={v => setTaskForm(p => ({ ...p, task_type: v }))} />
                <div>
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.operarioRequired')}</label>
                  {dd.staff.length === 0 ? (
                    <EmptyDropdownNotice
                      entity="operarios"
                      masterPath="/staff"
                      hint="Da de alta al menos un operario antes de asignar tareas"
                    />
                  ) : (
                    <select value={taskForm.operator_id} onChange={e => setTaskForm(p => ({ ...p, operator_id: e.target.value }))} className="w-full border rounded-lg px-3 py-2 text-sm">
                      <option value="">{t('himInterventions.selectOperator')}</option>
                      {dd.staff.map(s => <option key={s.id} value={s.id}>{s.full_name}</option>)}
                    </select>
                  )}
                </div>
                <div>
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.usedMachine')}</label>
                  {dd.machines.length === 0 ? (
                    <EmptyDropdownNotice
                      entity="máquinas"
                      masterPath="/machines"
                      hint="Registra máquinas en el módulo GMAO antes de asignarlas"
                    />
                  ) : (
                    <select value={taskForm.machine_id} onChange={e => setTaskForm(p => ({ ...p, machine_id: e.target.value }))} className="w-full border rounded-lg px-3 py-2 text-sm">
                      <option value="">{t('himInterventions.selectOption')}</option>
                      {dd.machines.map(m => <option key={m.id} value={m.id}>{m.machine_code} {m.machine_name ? `- ${m.machine_name}` : ''}</option>)}
                    </select>
                  )}
                </div>
                {dieComponents.length > 0 && (
                  <div>
                    <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.affectedComponent')}</label>
                    <select value={taskForm.component_def_id} onChange={e => setTaskForm(p => ({ ...p, component_def_id: e.target.value }))} className="w-full border rounded-lg px-3 py-2 text-sm">
                      <option value="">{t('himInterventions.selectOption')}</option>
                      {dieComponents.map(c => (
                        <option key={c.id} value={c.id}>
                          {c.component_code} - {c.component_name} {c.total_strokes != null ? `(${c.total_strokes.toLocaleString()} ${t('himInterventions.strokes')})` : ''}
                        </option>
                      ))}
                    </select>
                  </div>
                )}
                <div>
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.duration')} (min)</label>
                  <input type="number" value={taskForm.duration_minutes} onChange={e => setTaskForm(p => ({ ...p, duration_minutes: e.target.value }))} className="w-full border rounded-lg px-3 py-2 text-sm" min="0" step="5" />
                </div>
                <div className="col-span-full">
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.taskDescription')}</label>
                  {/* Pilar 2 Zero-Typing: descripcion tarea matriceria dictada via STT. */}
                  <VoiceInputField
                    value={taskForm.task_description}
                    onChange={(v: string) => setTaskForm(p => ({ ...p, task_description: v }))}
                    language="es"
                    rows={2}
                    placeholder={t('him.task.description_placeholder')}
                    data-testid="him-task-description"
                  />
                </div>
                <div className="col-span-full">
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.notes')}</label>
                  {/* Pilar 2 Zero-Typing: notas adicionales tarea via STT. */}
                  <VoiceInputField
                    value={taskForm.notes}
                    onChange={(v: string) => setTaskForm(p => ({ ...p, notes: v }))}
                    language="es"
                    rows={1}
                    placeholder={t('him.task.notes_placeholder')}
                    data-testid="him-task-notes"
                  />
                </div>
              </div>
              <div className="flex gap-2 pt-1">
                <button
                  onClick={handleAddTask}
                  disabled={!taskForm.operator_id || addTaskMutation.isPending}
                  className="px-4 py-2 bg-paver-blue text-white text-sm rounded-lg hover:bg-blue-700 transition disabled:opacity-50"
                >
                  {addTaskMutation.isPending ? t('himInterventions.adding') : t('himInterventions.addTask')}
                </button>
                <button onClick={() => setShowTaskForm(false)} className="px-4 py-2 text-sm border rounded-lg hover:bg-gray-50 transition">{t('himInterventions.cancel')}</button>
              </div>
            </div>
          )}
        </SectionCard>
      )}

      {/* ────────────────────── APROBACION ─────────────────────────────── */}
      {!isNew && (
        <SectionCard title={t('himInterventions.approval')} icon={CheckCircle} open={sections.approvals} toggle={() => toggleSection('approvals')}>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            {(['matriceria', 'Producción', 'eficacia', 'calidad'] as const).map(stepName => {
              const approval = approvals.find(a => a.step_name === stepName)
              const cfg = approvalStepConfig[stepName]
              const Icon = cfg.icon
              const stepLabelKey = `himInterventions.step_${stepName}`
              const stepLabel = t(stepLabelKey)
              return (
                <div key={stepName} className="border rounded-lg p-3 text-center space-y-2">
                  <div className="flex items-center justify-center gap-2 text-sm font-medium text-gray-700">
                    <Icon className="w-4 h-4" /> {stepLabel}
                  </div>
                  {approval ? (
                    <div>
                      <ApprovalBadge status={approval.status} />
                      {approval.approved_by_name && <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{approval.approved_by_name}</p>}
                      {approval.approved_at && <p className="text-xs text-gray-300">{new Date(approval.approved_at).toLocaleString('es-ES')}</p>}
                      {approval.observations && <p className="text-xs text-gray-600 dark:text-gray-300 mt-1 italic">{approval.observations}</p>}
                    </div>
                  ) : (
                    <ApprovalBadge status="pendiente" />
                  )}
                  {approval?.status === 'pendiente' && (
                    <button
                      onClick={() => { setApprovalStep(stepName); setApprovalStatus('aprobado'); setApprovalObs('') }}
                      className="text-xs text-paver-blue hover:underline mt-1"
                    >
                      {t('himInterventions.approveReject')}
                    </button>
                  )}
                </div>
              )
            })}
          </div>

          {/* Approval modal */}
          {approvalStep && (
            <div className="fixed inset-0 bg-black/30 z-50 flex items-center justify-center">
              <div className="bg-white rounded-xl p-6 w-full max-w-md shadow-xl">
                <h3 className="text-lg font-bold mb-4">{t('himInterventions.approvePrefix')} {t(`himInterventions.step_${approvalStep}`)}</h3>
                <div className="space-y-3">
                  <div>
                    <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.decision')}</label>
                    <select value={approvalStatus} onChange={e => setApprovalStatus(e.target.value)} className="w-full border rounded-lg px-3 py-2 text-sm">
                      <option value="aprobado">{t('himInterventions.aprobado')}</option>
                      <option value="con_Observaciones">{t('himInterventions.conObservaciones')}</option>
                      <option value="rechazado">{t('himInterventions.rechazado')}</option>
                    </select>
                  </div>
                  <div>
                    <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.observations')}</label>
                    {/* Pilar 2 Zero-Typing: aprobador (jefe matriceria/produccion/calidad) dicta observaciones via STT. */}
                    <VoiceInputField
                      value={approvalObs}
                      onChange={setApprovalObs}
                      language="es"
                      rows={3}
                      placeholder={t('him.approval.observations_placeholder')}
                      data-testid="him-approval-observations"
                    />
                  </div>
                </div>
                <div className="flex gap-2 mt-4">
                  <button onClick={handleApprove} disabled={approveMutation.isPending} className="flex-1 bg-paver-blue text-white py-2 rounded-lg text-sm hover:bg-blue-700 transition disabled:opacity-50">
                    {approveMutation.isPending ? t('himInterventions.processing') : t('himInterventions.confirm')}
                  </button>
                  <button onClick={() => setApprovalStep(null)} className="flex-1 border py-2 rounded-lg text-sm hover:bg-gray-50 transition">{t('himInterventions.cancel')}</button>
                </div>
              </div>
            </div>
          )}
        </SectionCard>
      )}

      {/* ─────────────────── VERIFICACION ──────────────────────────────── */}
      {!isNew && (
        <SectionCard title={t('himInterventions.verification')} icon={ClipboardList} open={sections.verification} toggle={() => toggleSection('verification')}>
          {verifications.length > 0 && (
            <div className="space-y-2 mb-4">
              {verifications.map(v => (
                <div key={v.id} className="border rounded-lg p-3 bg-gray-50 flex items-center justify-between">
                  <div>
                    <span className={clsx(
                      'px-2 py-0.5 rounded-full text-xs font-medium',
                      v.result === 'ok' ? 'bg-green-100 text-green-700' : v.result === 'nok' ? 'bg-red-100 text-red-700' : 'bg-yellow-100 text-yellow-700',
                    )}>
                      {v.result?.toUpperCase()}
                    </span>
                    {v.verification_of_number && <span className="ml-2 text-xs text-gray-600 dark:text-gray-300">OF: {v.verification_of_number}</span>}
                    {v.pieces_checked != null && <span className="ml-2 text-xs text-gray-600 dark:text-gray-300">{v.pieces_checked} {t('himInterventions.pieces')}</span>}
                    {v.observations && <span className="ml-2 text-xs text-gray-500 dark:text-gray-400 italic">{v.observations}</span>}
                  </div>
                  <div className="text-xs text-gray-500 dark:text-gray-400">
                    {v.verified_by_name} — {v.verification_date}
                  </div>
                </div>
              ))}
            </div>
          )}

          {!showVerifyForm ? (
            <button onClick={() => setShowVerifyForm(true)} className="flex items-center gap-2 text-sm text-paver-blue hover:underline">
              <Plus className="w-4 h-4" /> {t('himInterventions.addVerification')}
            </button>
          ) : (
            <div className="border rounded-lg p-4 bg-green-50/30 space-y-3">
              <h4 className="text-sm font-semibold text-gray-700">{t('himInterventions.newVerification')}</h4>
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
                <SelectField label={t('himInterventions.resultado')} value={verifyForm.result} options={dd.verification_results} onChange={v => setVerifyForm(p => ({ ...p, result: v }))} />
                <div>
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.verificationOt')}</label>
                  {/* Pilar 2 Zero-Typing: OT verificacion debe venir de tabla maestra manufacturing_orders, NO text libre. */}
                  <MasterDataSelect
                    endpoint="manufacturing_orders"
                    value={verifyForm.verification_of_number}
                    onChange={(v) => setVerifyForm(p => ({ ...p, verification_of_number: String(v ?? '') }))}
                    placeholder={t('him.verification.select_of_placeholder')}
                    data-testid="him-verification-of-select"
                    className="w-full"
                  />
                </div>
                <div>
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.checkedPieces')}</label>
                  <input type="number" value={verifyForm.pieces_checked} onChange={e => setVerifyForm(p => ({ ...p, pieces_checked: e.target.value }))} className="w-full border rounded-lg px-3 py-2 text-sm" min="0" />
                </div>
                <div className="col-span-full">
                  <label className="block text-xs font-medium text-gray-600 mb-1">{t('himInterventions.observations')}</label>
                  {/* Pilar 2 Zero-Typing: verificador (calidad) dicta observaciones via STT. */}
                  <VoiceInputField
                    value={verifyForm.observations}
                    onChange={(v: string) => setVerifyForm(p => ({ ...p, observations: v }))}
                    language="es"
                    rows={2}
                    placeholder={t('him.verification.observations_placeholder')}
                    data-testid="him-verification-observations"
                  />
                </div>
              </div>
              <div className="flex gap-2 pt-1">
                <button onClick={handleVerify} disabled={verifyMutation.isPending} className="px-4 py-2 bg-green-600 text-white text-sm rounded-lg hover:bg-green-700 transition disabled:opacity-50">
                  {verifyMutation.isPending ? t('himInterventions.registering') : t('himInterventions.registerVerification')}
                </button>
                <button onClick={() => setShowVerifyForm(false)} className="px-4 py-2 text-sm border rounded-lg hover:bg-gray-50 transition">{t('himInterventions.cancel')}</button>
              </div>
            </div>
          )}
        </SectionCard>
      )}
    </div>
  )
}


// ── Reusable Components ──────────────────────────────────────────────────────

function SectionCard({ title, icon: Icon, open, toggle, children }: {
  title: string; icon: typeof Wrench; open: boolean; toggle: () => void; children: React.ReactNode
}) {
  return (
    <div className="bg-white rounded-xl border">
      <button onClick={toggle} className="w-full flex items-center justify-between px-4 py-3 hover:bg-gray-50 transition">
        <div className="flex items-center gap-2 font-semibold text-sm text-gray-700">
          <Icon className="w-4 h-4 text-paver-blue" /> {title}
        </div>
        {open ? <ChevronUp className="w-4 h-4 text-gray-500 dark:text-gray-400" /> : <ChevronDown className="w-4 h-4 text-gray-500 dark:text-gray-400" />}
      </button>
      {open && <div className="px-4 pb-4">{children}</div>}
    </div>
  )
}

function ReadOnlyField({ label, value }: { label: string; value?: string | number | null }) {
  return (
    <div>
      <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1">{label}</label>
      <div className="px-3 py-2 bg-gray-50 border border-gray-200 rounded-lg text-sm text-gray-700 min-h-[38px]">
        {value ?? <span className="text-gray-300">-</span>}
      </div>
    </div>
  )
}

function SelectField({ label, value, options, onChange, placeholder }: {
  label: string; value: string; options: DropdownItem[]; onChange: (v: string) => void; placeholder?: string
}) {
  return (
    <div>
      <label className="block text-xs font-medium text-gray-600 mb-1">{label}</label>
      <select
        value={value}
        onChange={e => onChange(e.target.value)}
        className="w-full border rounded-lg px-3 py-2 text-sm focus:ring-2 focus:ring-paver-blue focus:outline-none"
      >
        {placeholder && <option value="">{placeholder}</option>}
        {options.map(o => (
          <option key={String(o.value)} value={String(o.value)}>{o.label}</option>
        ))}
      </select>
    </div>
  )
}


// ══════════════════════════════════════════════════════════════════════════════
// MAIN EXPORT — route decides list vs detail
// ══════════════════════════════════════════════════════════════════════════════

export default function HimInterventions() {
  const { id } = useParams<{ id: string }>()
  if (id) return <HimDetailView />
  return <HimListView />
}
