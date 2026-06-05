/**
 * GmaoDashboard.tsx — PaverBD
 * Dashboard GMAO físico: mantenimiento de activos industriales (máquinas/troqueles).
 * 4 Tabs: Vista General · Activos ISO 55001 · MTBF/MTTR · Programaciones
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Settings, RefreshCw, AlertTriangle, Clock,
  BarChart3, Wrench, Activity, Star,
  Plus, Edit2, X, Save, Gauge,
} from 'lucide-react'
import { clsx } from 'clsx'
import api, { getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'
// Pilar 2 Zero-Typing — §1.1 Constitucion staff↔caja↔cupula
// Sonnet Z01 (paralelo) crea StaffSelect; si no existe aun, tsc fallara temporalmente.
import StaffSelect from '../components/ui/StaffSelect'

// ── Types ──────────────────────────────────────────────────────────────────

 
type R = Record<string, any>

interface KpiData {
  openWorkOrders: number | null
  mtbf: number | null
  mttr: number | null
  criticalAssets: number | null
  overdueSchedules: number | null
  oee: string | null
}

interface Schedule {
  id: number
  schedule_code: string
  description: string
  maintenance_section: string
  frequency_type: string
  frequency_value: number
  next_due_date: string | null
  priority: string
  estimated_minutes: number | null
  assigned_to: string | null
  target_type: string
}

interface Asset {
  id: number
  asset_code: string
  asset_name: string
  location: string
  criticality: string
  condition_score: number | null
  last_assessment_date: string | null
  next_assessment_date: string | null
}

interface MtbfRow {
  die_number: string | null
  die_id: number | null
  machine_name: string | null
  machine_id: number | null
  mtbf_golpes: number | null
  mttr_minutes: number | null
  failure_count: number
  last_failure: string | null
}

interface WoByState {
  draft: number
  assigned: number
  in_progress: number
  completed: number
}

// ── Helpers ────────────────────────────────────────────────────────────────

const PRIORITY_COLORS: Record<string, string> = {
  critical: 'bg-red-500/20 text-red-300 border border-red-500/30',
  high: 'bg-orange-500/20 text-orange-300 border border-orange-500/30',
  medium: 'bg-yellow-500/20 text-yellow-300 border border-yellow-500/30',
  low: 'bg-green-500/20 text-green-300 border border-green-500/30',
}

const CRITICALITY_COLORS: Record<string, string> = {
  critical: 'bg-red-500/20 text-red-300 border border-red-500/30',
  high: 'bg-orange-500/20 text-orange-300 border border-orange-500/30',
  medium: 'bg-yellow-500/20 text-yellow-300 border border-yellow-500/30',
  low: 'bg-green-500/20 text-green-300 border border-green-500/30',
}

function StarRating({ score }: { score: number | null }) {
  const val = score ?? 0
  return (
    <span className="flex gap-0.5">
      {[1, 2, 3, 4, 5].map(i => (
        <Star
          key={i}
          className={clsx('w-3.5 h-3.5', i <= val ? 'text-yellow-400 fill-yellow-400' : 'text-gray-600')}
        />
      ))}
    </span>
  )
}

function MtbfBar({ value, max }: { value: number | null; max: number }) {
  const v = value ?? 0
  const pct = max > 0 ? Math.min((v / max) * 100, 100) : 0
  const color =
    v >= 1000 ? 'bg-green-500' : v >= 500 ? 'bg-yellow-500' : 'bg-red-500'
  return (
    <div className="flex items-center gap-2">
      <div className="flex-1 h-2 bg-gray-700 rounded-full overflow-hidden">
        <div className={clsx('h-2 rounded-full transition-all', color)} style={{ width: `${pct}%` }} />
      </div>
      <span className="text-xs text-gray-500 dark:text-gray-400 w-16 text-right">{v.toLocaleString()}</span>
    </div>
  )
}

// ── KPI Card ───────────────────────────────────────────────────────────────

function KpiCard({
  label,
  value,
  unit,
  icon: Icon,
  color,
  loading,
}: {
  label: string
  value: string | number | null
  unit?: string
  icon: React.ElementType
  color: string
  loading?: boolean
}) {
  return (
    <div className="bg-gray-800 border border-gray-700 rounded-xl p-4 flex flex-col gap-2">
      <div className="flex items-center gap-2">
        <div className={clsx('w-8 h-8 rounded-lg flex items-center justify-center', color)}>
          <Icon className="w-4 h-4 text-white" />
        </div>
        <span className="text-xs text-gray-500 dark:text-gray-400 leading-tight">{label}</span>
      </div>
      {loading ? (
        <div className="h-7 w-16 bg-gray-700 rounded animate-pulse" />
      ) : (
        <div className="flex items-baseline gap-1">
          <span className="text-2xl font-bold text-white">
            {value ?? 'N/A'}
          </span>
          {unit && <span className="text-xs text-gray-500 dark:text-gray-400">{unit}</span>}
        </div>
      )}
    </div>
  )
}

// ── Tab selector ───────────────────────────────────────────────────────────

const TABS = [
  { key: 'overview', labelKey: 'gmaoDashboard.tabs.overview' },
  { key: 'assets', labelKey: 'gmaoDashboard.tabs.assets' },
  { key: 'mtbf', labelKey: 'gmaoDashboard.tabs.mtbf' },
  { key: 'schedules', labelKey: 'gmaoDashboard.tabs.schedules' },
] as const

// ── Assessment Modal ───────────────────────────────────────────────────────

interface AssessmentForm {
  condition_score: number
  findings: string
  recommendations: string
}

function AssessmentModal({
  asset,
  onClose,
  onSaved,
  t,
}: {
  asset: Asset
  onClose: () => void
  onSaved: () => void
  t: (key: string) => string
}) {
  const [form, setForm] = useState<AssessmentForm>({
    condition_score: asset.condition_score ?? 3,
    findings: '',
    recommendations: '',
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function handleSave() {
    setSaving(true)
    setError(null)
    try {
      await api.post('/api/v2/assets/assessments', {
        asset_id: asset.id,
        ...form,
      })
      onSaved()
      onClose()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
      <div className="bg-gray-800 border border-gray-700 rounded-xl p-6 w-full max-w-md shadow-2xl">
        <div className="flex items-center justify-between mb-4">
          <h3 className="font-semibold text-white">
            {t('gmaoDashboard.newAssessment')} — {asset.asset_name}
          </h3>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white">
            <X className="w-5 h-5" />
          </button>
        </div>

        <div className="space-y-4">
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.conditionLabel')}</label>
            <div className="flex gap-2">
              {[1, 2, 3, 4, 5].map(n => (
                <button
                  key={n}
                  onClick={() => setForm(f => ({ ...f, condition_score: n }))}
                  className={clsx(
                    'w-10 h-10 rounded-lg font-bold text-sm border transition-colors',
                    form.condition_score === n
                      ? 'bg-blue-600 border-blue-500 text-white'
                      : 'bg-gray-700 border-gray-600 text-gray-300 hover:border-gray-500',
                  )}
                >
                  {n}
                </button>
              ))}
            </div>
          </div>

          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.findings')}</label>
            <textarea
              className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white resize-none focus:outline-none focus:border-blue-500"
              rows={3}
              value={form.findings}
              onChange={e => setForm(f => ({ ...f, findings: e.target.value }))}
              placeholder={t('gmaoDashboard.describeFindings')}
            />
          </div>

          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.recommendations')}</label>
            <textarea
              className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white resize-none focus:outline-none focus:border-blue-500"
              rows={3}
              value={form.recommendations}
              onChange={e => setForm(f => ({ ...f, recommendations: e.target.value }))}
              placeholder={t('gmaoDashboard.recommendations')}
            />
          </div>

          {error && (
            <p className="text-xs text-red-400 bg-red-900/20 px-3 py-2 rounded-lg">{error}</p>
          )}

          <div className="flex gap-2 justify-end pt-2">
            <button
              onClick={onClose}
              className="px-4 py-2 rounded-lg border border-gray-600 text-gray-300 text-sm hover:border-gray-500 transition-colors"
            >
              {t('gmaoDashboard.cancelButton')}
            </button>
            <button
              onClick={handleSave}
              disabled={saving}
              className="px-4 py-2 rounded-lg bg-blue-600 text-white text-sm font-medium hover:bg-blue-700 disabled:opacity-50 transition-colors flex items-center gap-2"
            >
              {saving ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <Save className="w-3.5 h-3.5" />}
              {t('gmaoDashboard.saveButton')}
            </button>
          </div>
        </div>
      </div>
    </div>
  )
}

// ── Schedule Form Modal ────────────────────────────────────────────────────

const EMPTY_SCHED: Omit<Schedule, 'id'> = {
  schedule_code: '',
  description: '',
  maintenance_section: 'preventivo',
  frequency_type: 'days',
  frequency_value: 30,
  next_due_date: null,
  priority: 'medium',
  estimated_minutes: null,
  assigned_to: null,
  target_type: 'machine',
}

function ScheduleFormModal({
  initial,
  onClose,
  onSaved,
}: {
  initial: Partial<Schedule> | null
  onClose: () => void
  onSaved: () => void
}) {
  const { t } = useTranslation()
  const isEdit = Boolean(initial?.id)
  const [form, setForm] = useState<Omit<Schedule, 'id'>>({
    ...EMPTY_SCHED,
    ...(initial ?? {}),
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)

  function field(key: keyof Omit<Schedule, 'id'>, value: string | number | null) {
    setForm(f => ({ ...f, [key]: value }))
  }

  async function handleSave() {
    setSaving(true)
    setError(null)
    try {
      if (isEdit && initial?.id) {
        await api.put(`/api/v2/gmao/schedules/${initial.id}`, form)
      } else {
        await api.post('/api/v2/gmao/schedules', form)
      }
      onSaved()
      onClose()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
      <div className="bg-gray-800 border border-gray-700 rounded-xl p-6 w-full max-w-lg shadow-2xl max-h-[90vh] overflow-y-auto">
        <div className="flex items-center justify-between mb-4">
          <h3 className="font-semibold text-white">
            {isEdit ? 'Editar Programación' : 'Nueva Programación'}
          </h3>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white">
            <X className="w-5 h-5" />
          </button>
        </div>

        <div className="space-y-3">
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.codeLabel')} *</label>
              <input
                className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
                value={form.schedule_code}
                onChange={e => field('schedule_code', e.target.value)}
                placeholder="PM-001"
              />
            </div>
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.sectionLabel')}</label>
              <select
                className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
                value={form.maintenance_section}
                onChange={e => field('maintenance_section', e.target.value)}
              >
                <option value="preventivo">{t('gmaoDashboard.preventive')}</option>
                <option value="correctivo">{t('gmaoDashboard.corrective')}</option>
                <option value="predictivo">{t('gmaoDashboard.predictive')}</option>
                <option value="lubricacion">{t('gmaoDashboard.lubrication')}</option>
                <option value="inspeccion">{t('gmaoDashboard.inspection')}</option>
              </select>
            </div>
          </div>

          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.descriptionLabel')} *</label>
            <input
              className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
              value={form.description}
              onChange={e => field('description', e.target.value)}
              placeholder={t('gmaoDashboard.descriptionPlaceholder')}
            />
          </div>

          <div className="grid grid-cols-3 gap-3">
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.targetType')}</label>
              <select
                className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
                value={form.target_type}
                onChange={e => field('target_type', e.target.value)}
              >
                <option value="machine">{t('gmaoDashboard.machine')}</option>
                <option value="die">{t('gmaoDashboard.die')}</option>
                <option value="instrument">{t('gmaoDashboard.instrument')}</option>
              </select>
            </div>
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.frequencyTypeLabel')}</label>
              <select
                className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
                value={form.frequency_type}
                onChange={e => field('frequency_type', e.target.value)}
              >
                <option value="days">{t('gmaoDashboard.days')}</option>
                <option value="strokes">{t('gmaoDashboard.strokes')}</option>
                <option value="hours">{t('gmaoDashboard.hours')}</option>
              </select>
            </div>
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.valueLabel')}</label>
              <input
                type="number"
                className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
                value={form.frequency_value}
                onChange={e => field('frequency_value', Number(e.target.value))}
                min={1}
              />
            </div>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.priorityLabel')}</label>
              <select
                className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
                value={form.priority}
                onChange={e => field('priority', e.target.value)}
              >
                <option value="critical">{t('gmaoDashboard.criticalPriority')}</option>
                <option value="high">{t('gmaoDashboard.highPriority')}</option>
                <option value="medium">{t('gmaoDashboard.mediumPriority')}</option>
                <option value="low">{t('gmaoDashboard.lowPriority')}</option>
              </select>
            </div>
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.estimatedTimeMin')}</label>
              <input
                type="number"
                className="w-full bg-gray-700 border border-gray-600 rounded-lg p-2 text-sm text-white focus:outline-none focus:border-blue-500"
                value={form.estimated_minutes ?? ''}
                onChange={e => field('estimated_minutes', e.target.value ? Number(e.target.value) : null)}
                min={0}
                placeholder="60"
              />
            </div>
          </div>

          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('gmaoDashboard.assignedTo')}</label>
            {/* Pilar 2 Zero-Typing + §1.1 staff↔caja↔cupula:
                ANTES era <input text libre> con nombre tecnico → VIOLABA §1.1.
                AHORA <StaffSelect> filtra staff activo del dept mantenimiento. */}
            <StaffSelect
              value={form.assigned_to ?? ''}
              onChange={(id) => field('assigned_to', id ?? null)}
              filter="maintenance"
              required
              showAvatar
              showRole
              data-testid="gmao-assigned-to"
            />
          </div>

          {error && (
            <p className="text-xs text-red-400 bg-red-900/20 px-3 py-2 rounded-lg">{error}</p>
          )}

          <div className="flex gap-2 justify-end pt-2">
            <button
              onClick={onClose}
              className="px-4 py-2 rounded-lg border border-gray-600 text-gray-300 text-sm hover:border-gray-500 transition-colors"
            >
              Cancelar
            </button>
            <button
              onClick={handleSave}
              disabled={saving || !form.schedule_code || !form.description}
              className="px-4 py-2 rounded-lg bg-blue-600 text-white text-sm font-medium hover:bg-blue-700 disabled:opacity-50 transition-colors flex items-center gap-2"
            >
              {saving ? <RefreshCw className="w-3.5 h-3.5 animate-spin" /> : <Save className="w-3.5 h-3.5" />}
              {isEdit ? 'Actualizar' : 'Crear'}
            </button>
          </div>
        </div>
      </div>
    </div>
  )
}

// ── Tab: Vista General ─────────────────────────────────────────────────────

function TabOverview({ t }: { t: (key: string) => string }) {
  const [woStates, setWoStates] = useState<WoByState | null>(null)
  const [schedules, setSchedules] = useState<Schedule[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const [boardRes, schedRes] = await Promise.allSettled([
        api.get('/api/v2/maintenance-kanban/board'),
        api.get('/api/v2/maintenance-kanban/schedules'),
      ])

      // Compute WO by state
      if (boardRes.status === 'fulfilled') {
        const board = boardRes.value.data
        const counts: WoByState = { draft: 0, assigned: 0, in_progress: 0, completed: 0 }
        const items: R[] = Array.isArray(board)
          ? board
          : (board?.items ?? board?.work_orders ?? [])
        items.forEach((wo: R) => {
          const s = (wo.status ?? wo.state ?? '').toLowerCase()
          if (s in counts) counts[s as keyof WoByState]++
        })
        setWoStates(counts)
      }

      if (schedRes.status === 'fulfilled') {
        const data = schedRes.value.data
        const list: Schedule[] = Array.isArray(data)
          ? data
          : (data?.schedules ?? data?.items ?? [])
        setSchedules(list.slice(0, 10))
      }
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  // Chart data
  const maxWo = woStates
    ? Math.max(woStates.draft, woStates.assigned, woStates.in_progress, woStates.completed, 1)
    : 1

  const woChartItems = woStates
    ? [
        { label: t('gmaoDashboard.draft'), value: woStates.draft, color: 'bg-gray-500' },
        { label: t('gmaoDashboard.assigned'), value: woStates.assigned, color: 'bg-blue-500' },
        { label: t('gmaoDashboard.inProgress'), value: woStates.in_progress, color: 'bg-yellow-500' },
        { label: t('gmaoDashboard.completed'), value: woStates.completed, color: 'bg-green-500' },
      ]
    : []

  return (
    <div className="space-y-6">
      {/* Bar chart OTs por estado */}
      <div className="bg-gray-800 border border-gray-700 rounded-xl p-5">
        <h3 className="text-sm font-semibold text-white mb-4 flex items-center gap-2">
          <BarChart3 className="w-4 h-4 text-blue-400" />
          {t('gmaoDashboard.woByStatus')}
        </h3>
        {loading ? (
          <div className="space-y-3">
            {[0, 1, 2, 3].map(i => (
              <div key={i} className="h-8 bg-gray-700 rounded animate-pulse" />
            ))}
          </div>
        ) : error ? (
          <p className="text-sm text-red-400">{error}</p>
        ) : (
          <div className="space-y-3">
            {woChartItems.map(item => (
              <div key={item.label} className="flex items-center gap-3">
                <span className="text-xs text-gray-500 dark:text-gray-400 w-20 text-right shrink-0">{item.label}</span>
                <div className="flex-1 h-6 bg-gray-700 rounded-lg overflow-hidden">
                  <div
                    className={clsx('h-6 rounded-lg transition-all', item.color)}
                    style={{ width: `${maxWo > 0 ? (item.value / maxWo) * 100 : 0}%` }}
                  />
                </div>
                <span className="text-xs text-white font-medium w-6 text-right">{item.value}</span>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Tabla próximas programaciones */}
      <div className="bg-gray-800 border border-gray-700 rounded-xl overflow-hidden">
        <div className="px-5 py-4 border-b border-gray-700 flex items-center justify-between">
          <h3 className="text-sm font-semibold text-white flex items-center gap-2">
            <Clock className="w-4 h-4 text-yellow-400" />
            {t('gmaoDashboard.schedulesTab')}
          </h3>
          <button
            onClick={load}
            className="text-gray-500 dark:text-gray-400 hover:text-white transition-colors"
            title={t('gmaoDashboard.refreshTitle')}
          >
            <RefreshCw className="w-4 h-4" />
          </button>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-gray-900/50">
              <tr>
                {[t('gmaoDashboard.scheduleCode'), t('gmaoDashboard.description'), t('gmaoDashboard.section'), t('gmaoDashboard.frequency'), t('gmaoDashboard.nextDueDate'), t('gmaoDashboard.priority'), ''].map(h => (
                  <th key={h} className="px-4 py-3 text-left text-xs text-gray-500 dark:text-gray-400 font-medium">
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                Array.from({ length: 5 }).map((_, i) => (
                  <tr key={i} className="border-t border-gray-700">
                    {Array.from({ length: 7 }).map((__, j) => (
                      <td key={j} className="px-4 py-3">
                        <div className="h-4 bg-gray-700 rounded animate-pulse" />
                      </td>
                    ))}
                  </tr>
                ))
              ) : schedules.length === 0 ? (
                <tr>
                  <td colSpan={7} className="px-4 py-8 text-center text-gray-600 dark:text-gray-300 text-sm">
                    {t('gmaoDashboard.noSchedules')}
                  </td>
                </tr>
              ) : (
                schedules.map(s => (
                  <tr key={s.id} className="border-t border-gray-700 hover:bg-gray-700/30 transition-colors">
                    <td className="px-4 py-3 text-blue-400 font-mono text-xs">{s.schedule_code}</td>
                    <td className="px-4 py-3 text-gray-200">{s.description}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 capitalize">{s.maintenance_section}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400">
                      {s.frequency_value} {s.frequency_type}
                    </td>
                    <td className="px-4 py-3 text-gray-300">
                      {s.next_due_date
                        ? new Date(s.next_due_date).toLocaleDateString('es-ES')
                        : '—'}
                    </td>
                    <td className="px-4 py-3">
                      <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', PRIORITY_COLORS[s.priority] ?? 'bg-gray-600 text-gray-300')}>
                        {s.priority}
                      </span>
                    </td>
                    <td className="px-4 py-3">
                      <button
                        onClick={() => window.location.href = '/work-orders/new'}
                        className="px-2 py-1 bg-blue-600/20 text-blue-400 border border-blue-500/30 rounded text-xs hover:bg-blue-600/40 transition-colors"
                      >
                        {t('gmaoDashboard.saveScheduleCreate')}
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}

// ── Tab: Activos ISO 55001 ─────────────────────────────────────────────────

function TabAssets({ t }: { t: (key: string) => string }) {
  const [assets, setAssets] = useState<Asset[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [selectedAsset, setSelectedAsset] = useState<Asset | null>(null)
  const [assessmentRefresh, setAssessmentRefresh] = useState(0)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const res = await api.get('/api/v2/assets/register')
      const data = res.data
      const list: Asset[] = Array.isArray(data) ? data : (data?.assets ?? data?.items ?? [])
      setAssets(list)
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load, assessmentRefresh])

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-semibold text-white flex items-center gap-2">
          <Settings className="w-4 h-4 text-blue-400" />
          {t('gmaoDashboard.assetRegistryTitle')}
        </h3>
        <button
          onClick={load}
          className="text-gray-500 dark:text-gray-400 hover:text-white transition-colors"
          title={t('gmaoDashboard.refreshTitle')}
        >
          <RefreshCw className="w-4 h-4" />
        </button>
      </div>

      {error && (
        <div className="bg-red-900/20 border border-red-500/30 rounded-lg px-4 py-3 text-sm text-red-400">
          {error}
        </div>
      )}

      <div className="bg-gray-800 border border-gray-700 rounded-xl overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-gray-900/50">
              <tr>
                {['Código', 'Nombre', 'Ubicación', 'Criticidad', 'Condición', 'Últ. evaluación', 'Próx. evaluación', ''].map(h => (
                  <th key={h} className="px-4 py-3 text-left text-xs text-gray-500 dark:text-gray-400 font-medium">
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                Array.from({ length: 6 }).map((_, i) => (
                  <tr key={i} className="border-t border-gray-700">
                    {Array.from({ length: 8 }).map((__, j) => (
                      <td key={j} className="px-4 py-3">
                        <div className="h-4 bg-gray-700 rounded animate-pulse" />
                      </td>
                    ))}
                  </tr>
                ))
              ) : assets.length === 0 ? (
                <tr>
                  <td colSpan={8} className="px-4 py-8 text-center text-gray-600 dark:text-gray-300 text-sm">
                    No hay activos registrados
                  </td>
                </tr>
              ) : (
                assets.map(a => (
                  <tr key={a.id} className="border-t border-gray-700 hover:bg-gray-700/30 transition-colors">
                    <td className="px-4 py-3 text-blue-400 font-mono text-xs">{a.asset_code}</td>
                    <td className="px-4 py-3 text-gray-200 font-medium">{a.asset_name}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400">{a.location}</td>
                    <td className="px-4 py-3">
                      <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', CRITICALITY_COLORS[a.criticality] ?? 'bg-gray-600 text-gray-300')}>
                        {a.criticality}
                      </span>
                    </td>
                    <td className="px-4 py-3">
                      <StarRating score={a.condition_score} />
                    </td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                      {a.last_assessment_date
                        ? new Date(a.last_assessment_date).toLocaleDateString('es-ES')
                        : '—'}
                    </td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                      {a.next_assessment_date
                        ? new Date(a.next_assessment_date).toLocaleDateString('es-ES')
                        : '—'}
                    </td>
                    <td className="px-4 py-3">
                      <button
                        onClick={() => setSelectedAsset(a)}
                        className="px-2 py-1 bg-green-600/20 text-green-400 border border-green-500/30 rounded text-xs hover:bg-green-600/40 transition-colors flex items-center gap-1"
                      >
                        <Plus className="w-3 h-3" />
                        Evaluación
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {selectedAsset && (
        <AssessmentModal
          asset={selectedAsset}
          onClose={() => setSelectedAsset(null)}
          onSaved={() => setAssessmentRefresh(r => r + 1)}
          t={t}
        />
      )}
    </div>
  )
}

// ── Tab: MTBF / MTTR ──────────────────────────────────────────────────────

 
function TabMtbf({ t }: { t: any }) {
  const [rows, setRows] = useState<MtbfRow[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const res = await api.get('/api/v2/gmao/mtbf-mttr')
      const data = res.data
      const list: MtbfRow[] = Array.isArray(data) ? data : (data?.items ?? data?.results ?? [])
      setRows(list)
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  const maxMtbf = rows.reduce((m, r) => Math.max(m, r.mtbf_golpes ?? 0), 1)

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-semibold text-white flex items-center gap-2">
          <Activity className="w-4 h-4 text-green-400" />
          {t('gmaoDashboard.mtbfMttrTitle', 'MTBF / MTTR por activo')}
        </h3>
        <button
          onClick={load}
          className="text-gray-500 dark:text-gray-400 hover:text-white transition-colors"
          title={t('gmaoDashboard.refresh', 'Actualizar')}
        >
          <RefreshCw className="w-4 h-4" />
        </button>
      </div>

      {/* Legend */}
      <div className="flex gap-4 text-xs text-gray-500 dark:text-gray-400">
        <span className="flex items-center gap-1.5">
          <span className="w-3 h-2 rounded bg-green-500 inline-block" /> MTBF &gt;1000 golpes
        </span>
        <span className="flex items-center gap-1.5">
          <span className="w-3 h-2 rounded bg-yellow-500 inline-block" /> 500–1000 golpes
        </span>
        <span className="flex items-center gap-1.5">
          <span className="w-3 h-2 rounded bg-red-500 inline-block" /> &lt;500 golpes
        </span>
      </div>

      {error && (
        <div className="bg-red-900/20 border border-red-500/30 rounded-lg px-4 py-3 text-sm text-red-400">
          {error}
        </div>
      )}

      <div className="bg-gray-800 border border-gray-700 rounded-xl overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-gray-900/50">
              <tr>
                {['Troquel', 'Máquina', 'MTBF (golpes)', 'MTTR (min)', 'Fallos', 'Último fallo'].map(h => (
                  <th key={h} className="px-4 py-3 text-left text-xs text-gray-500 dark:text-gray-400 font-medium">
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                Array.from({ length: 6 }).map((_, i) => (
                  <tr key={i} className="border-t border-gray-700">
                    {Array.from({ length: 6 }).map((__, j) => (
                      <td key={j} className="px-4 py-3">
                        <div className="h-4 bg-gray-700 rounded animate-pulse" />
                      </td>
                    ))}
                  </tr>
                ))
              ) : rows.length === 0 ? (
                <tr>
                  <td colSpan={6} className="px-4 py-8 text-center text-gray-600 dark:text-gray-300 text-sm">
                    No hay datos de MTBF/MTTR disponibles
                  </td>
                </tr>
              ) : (
                rows.map((r, idx) => (
                  <tr key={idx} className="border-t border-gray-700 hover:bg-gray-700/30 transition-colors">
                    <td className="px-4 py-3">
                      {r.die_id ? (
                        <EntityLink type="die" id={String(r.die_id)} label={r.die_number ?? String(r.die_id)} />
                      ) : (
                        <span className="text-gray-600 dark:text-gray-300">—</span>
                      )}
                    </td>
                    <td className="px-4 py-3">
                      {r.machine_id ? (
                        <EntityLink type="machine" id={String(r.machine_id)} label={r.machine_name ?? String(r.machine_id)} />
                      ) : (
                        <span className="text-gray-600 dark:text-gray-300">—</span>
                      )}
                    </td>
                    <td className="px-4 py-3 w-48">
                      <MtbfBar value={r.mtbf_golpes} max={maxMtbf} />
                    </td>
                    <td className="px-4 py-3 text-gray-300">
                      {r.mttr_minutes != null ? r.mttr_minutes.toFixed(1) : '—'}
                    </td>
                    <td className="px-4 py-3 text-gray-300">{r.failure_count}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                      {r.last_failure
                        ? new Date(r.last_failure).toLocaleDateString('es-ES')
                        : '—'}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}

// ── Tab: Programaciones CRUD ───────────────────────────────────────────────

 
function TabSchedules({ t }: { t: any }) {
  const [schedules, setSchedules] = useState<Schedule[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [formTarget, setFormTarget] = useState<Partial<Schedule> | null | false>(false)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const res = await api.get('/api/v2/gmao/schedules')
      const data = res.data
      const list: Schedule[] = Array.isArray(data) ? data : (data?.schedules ?? data?.items ?? [])
      setSchedules(list)
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-semibold text-white flex items-center gap-2">
          <Wrench className="w-4 h-4 text-orange-400" />
          {t('gmaoDashboard.preventiveSchedules', 'Programaciones preventivas')}
        </h3>
        <div className="flex gap-2">
          <button
            onClick={load}
            className="text-gray-500 dark:text-gray-400 hover:text-white transition-colors"
            title={t('gmaoDashboard.refresh', 'Actualizar')}
          >
            <RefreshCw className="w-4 h-4" />
          </button>
          <button
            onClick={() => setFormTarget(null)}
            className="px-3 py-1.5 bg-blue-600 text-white text-xs font-medium rounded-lg hover:bg-blue-700 transition-colors flex items-center gap-1.5"
          >
            <Plus className="w-3.5 h-3.5" />
            {t('gmaoDashboard.newSchedule', 'Nueva')}
          </button>
        </div>
      </div>

      {error && (
        <div className="bg-red-900/20 border border-red-500/30 rounded-lg px-4 py-3 text-sm text-red-400">
          {error}
        </div>
      )}

      <div className="bg-gray-800 border border-gray-700 rounded-xl overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-gray-900/50">
              <tr>
                {['Código', 'Descripción', 'Sección', 'Objetivo', 'Frecuencia', 'Prioridad', 'Asignado', 'Est. (min)', ''].map(h => (
                  <th key={h} className="px-4 py-3 text-left text-xs text-gray-500 dark:text-gray-400 font-medium">
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {loading ? (
                Array.from({ length: 5 }).map((_, i) => (
                  <tr key={i} className="border-t border-gray-700">
                    {Array.from({ length: 9 }).map((__, j) => (
                      <td key={j} className="px-4 py-3">
                        <div className="h-4 bg-gray-700 rounded animate-pulse" />
                      </td>
                    ))}
                  </tr>
                ))
              ) : schedules.length === 0 ? (
                <tr>
                  <td colSpan={9} className="px-4 py-8 text-center text-gray-600 dark:text-gray-300 text-sm">
                    No hay programaciones. Crea la primera con el botón Nueva.
                  </td>
                </tr>
              ) : (
                schedules.map(s => (
                  <tr key={s.id} className="border-t border-gray-700 hover:bg-gray-700/30 transition-colors">
                    <td className="px-4 py-3 text-blue-400 font-mono text-xs">{s.schedule_code}</td>
                    <td className="px-4 py-3 text-gray-200">{s.description}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 capitalize">{s.maintenance_section}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 capitalize">{s.target_type}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400">
                      {s.frequency_value} {s.frequency_type}
                    </td>
                    <td className="px-4 py-3">
                      <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', PRIORITY_COLORS[s.priority] ?? 'bg-gray-600 text-gray-300')}>
                        {s.priority}
                      </span>
                    </td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{s.assigned_to ?? '—'}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400">{s.estimated_minutes ?? '—'}</td>
                    <td className="px-4 py-3">
                      <button
                        onClick={() => setFormTarget(s)}
                        className="p-1.5 text-gray-500 dark:text-gray-400 hover:text-white hover:bg-gray-700 rounded transition-colors"
                        title={t('gmaoDashboard.editTitle')}
                      >
                        <Edit2 className="w-3.5 h-3.5" />
                      </button>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {formTarget !== false && (
        <ScheduleFormModal
          initial={formTarget}
          onClose={() => setFormTarget(false)}
          onSaved={load}
        />
      )}
    </div>
  )
}

// ── Main Component ─────────────────────────────────────────────────────────

export default function GmaoDashboard() {
  const { t } = useTranslation()
  const [activeTab, setActiveTab] = useState('overview')
  const [kpi, setKpi] = useState<KpiData>({
    openWorkOrders: null,
    mtbf: null,
    mttr: null,
    criticalAssets: null,
    overdueSchedules: null,
    oee: null,
  })
  const [kpiLoading, setKpiLoading] = useState(true)

  const loadKpis = useCallback(async () => {
    setKpiLoading(true)
    const results = await Promise.allSettled([
      api.get('/api/v2/maintenance-kanban/board'),
      api.get('/api/v2/gmao/mtbf-mttr'),
      api.get('/api/v2/assets/register?criticality=critical'),
      api.get('/api/v2/maintenance-kanban/alerts'),
      api.get('/api/v2/telemetry/oee-summary'),
    ])

    const newKpi: KpiData = { ...kpi }

    // Open work orders
    if (results[0].status === 'fulfilled') {
      const data = results[0].value.data
      const items: R[] = Array.isArray(data) ? data : (data?.items ?? data?.work_orders ?? [])
      newKpi.openWorkOrders = items.filter(
        (wo: R) => !['completed', 'closed'].includes((wo.status ?? wo.state ?? '').toLowerCase()),
      ).length
    }

    // MTBF/MTTR
    if (results[1].status === 'fulfilled') {
      const data = results[1].value.data
      const rows: R[] = Array.isArray(data) ? data : (data?.items ?? [])
      if (rows.length > 0) {
        const mtbfVals = rows.map((r: R) => r.mtbf_golpes ?? 0).filter(Boolean)
        const mttrVals = rows.map((r: R) => r.mttr_minutes ?? 0).filter(Boolean)
        newKpi.mtbf = mtbfVals.length > 0
          ? Math.round(mtbfVals.reduce((a: number, b: number) => a + b, 0) / mtbfVals.length)
          : null
        newKpi.mttr = mttrVals.length > 0
          ? Math.round(mttrVals.reduce((a: number, b: number) => a + b, 0) / mttrVals.length * 10) / 10
          : null
      }
    }

    // Critical assets
    if (results[2].status === 'fulfilled') {
      const data = results[2].value.data
      const list: R[] = Array.isArray(data) ? data : (data?.assets ?? data?.items ?? [])
      newKpi.criticalAssets = list.length
    }

    // Overdue
    if (results[3].status === 'fulfilled') {
      const data = results[3].value.data
      const list: R[] = Array.isArray(data) ? data : (data?.alerts ?? data?.items ?? [])
      newKpi.overdueSchedules = list.filter((a: R) => a.overdue || a.is_overdue).length
    }

    // OEE
    if (results[4].status === 'fulfilled') {
      const data = results[4].value.data
      const oeeVal = data?.oee_pct ?? data?.oee ?? data?.overall_oee ?? null
      newKpi.oee = oeeVal != null ? `${Number(oeeVal).toFixed(1)}%` : 'N/A'
    } else {
      newKpi.oee = 'N/A'
    }

    setKpi(newKpi)
    setKpiLoading(false)
  }, []) // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => { loadKpis() }, [loadKpis])

  return (
    <div className="min-h-screen bg-gray-900 text-white">
      {/* Header */}
      <div className="border-b border-gray-800 bg-gray-900 px-6 py-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 bg-orange-600/20 rounded-xl flex items-center justify-center border border-orange-500/30">
              <Settings className="w-5 h-5 text-orange-400" />
            </div>
            <div>
              <h1 className="text-lg font-bold text-white">
                {t('nav.gmao', 'GMAO — Gestión de Activos')}
              </h1>
              <p className="text-xs text-gray-500 dark:text-gray-400">
                Mantenimiento físico de máquinas, troqueles e instrumentos
              </p>
            </div>
          </div>
          <button
            onClick={loadKpis}
            disabled={kpiLoading}
            className="flex items-center gap-2 px-3 py-1.5 bg-gray-800 border border-gray-700 rounded-lg text-xs text-gray-300 hover:border-gray-600 transition-colors disabled:opacity-50"
          >
            <RefreshCw className={clsx('w-3.5 h-3.5', kpiLoading && 'animate-spin')} />
            Actualizar KPIs
          </button>
        </div>
      </div>

      <div className="px-6 py-6 space-y-6 max-w-7xl mx-auto">
        {/* KPI Cards */}
        <div className="grid grid-cols-2 md:grid-cols-3 xl:grid-cols-6 gap-4">
          <KpiCard
            label="OTs abiertas"
            value={kpi.openWorkOrders}
            icon={ClipboardListIcon}
            color="bg-blue-600"
            loading={kpiLoading}
          />
          <KpiCard
            label="MTBF promedio"
            value={kpi.mtbf}
            unit="golpes"
            icon={Activity}
            color="bg-green-600"
            loading={kpiLoading}
          />
          <KpiCard
            label={t('gmaoDashboard.mttrAvg')}
            value={kpi.mttr}
            unit="min"
            icon={Clock}
            color="bg-yellow-600"
            loading={kpiLoading}
          />
          <KpiCard
            label={t('gmaoDashboard.criticalAssetsLabel')}
            value={kpi.criticalAssets}
            icon={AlertTriangle}
            color="bg-red-600"
            loading={kpiLoading}
          />
          <KpiCard
            label={t('gmaoDashboard.overdueSchedulesLabel')}
            value={kpi.overdueSchedules}
            icon={AlertTriangle}
            color="bg-orange-600"
            loading={kpiLoading}
          />
          <KpiCard
            label={t('gmaoDashboard.oeeLastMonthLabel')}
            value={kpi.oee}
            icon={Gauge}
            color="bg-purple-600"
            loading={kpiLoading}
          />
        </div>

        {/* Tabs */}
        <div className="border-b border-gray-700">
          <nav className="flex gap-1" aria-label="Tabs GMAO">
            {TABS.map(tab => (
              <button
                key={tab.key}
                onClick={() => setActiveTab(tab.key)}
                className={clsx(
                  'px-4 py-2.5 text-sm font-medium rounded-t-lg border-b-2 transition-colors',
                  activeTab === tab.key
                    ? 'border-orange-500 text-orange-400 bg-orange-500/5'
                    : 'border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-200 hover:border-gray-600',
                )}
              >
                {t(tab.labelKey)}
              </button>
            ))}
          </nav>
        </div>

        {/* Tab Content */}
        <SectionErrorBoundary fallbackTitle="GMAO Tab">
          {activeTab === 'overview' && <TabOverview t={t} />}
          {activeTab === 'assets' && <TabAssets t={t} />}
          {activeTab === 'mtbf' && <TabMtbf t={t} />}
          {activeTab === 'schedules' && <TabSchedules t={t} />}
        </SectionErrorBoundary>
      </div>
    </div>
  )
}

// Inline icon component to avoid import name clash with Lucide ClipboardList
function ClipboardListIcon(props: React.SVGProps<SVGSVGElement>) {
  return (
    <svg
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={2}
      strokeLinecap="round"
      strokeLinejoin="round"
      {...props}
    >
      <path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2" />
      <rect x="8" y="2" width="8" height="4" rx="1" ry="1" />
      <line x1="9" y1="12" x2="15" y2="12" />
      <line x1="9" y1="16" x2="15" y2="16" />
    </svg>
  )
}
