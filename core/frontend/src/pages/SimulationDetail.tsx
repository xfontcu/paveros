/**
 * SimulationDetail — Detalle de escenario: shadow data editable, comparación,
 * panel IA 32B (ask-ai), templates con preguntas sugeridas, clone.
 * PaverBD — Cúpula Cuántica
 */
import { useState, useRef, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, FlaskConical, BarChart3, CheckCircle2, ClipboardList,
  Warehouse, Package, TrendingUp, TrendingDown, Minus, AlertTriangle,
  Brain, Send, Loader2, Copy, Pencil, Save, X, Sparkles, Target,
} from 'lucide-react'
import EntityLink from '../components/ui/EntityLink'
import {
  useSimulation, useCompareSimulation, useCloseSimulation,
  useAskSimulationAI, useUpdateSimulationWO, useUpdateSimulationStock,
  useCloneSimulation, useSimulationTemplates,
} from '../hooks/useApi'

/* ── Types ── */

interface Metric {
  metric_name: string
  metric_unit: string
  metric_value: number
  baseline_value: number
  delta_value: number
  delta_percentage: number
}

interface Template {
  id: string
  name: string
  description: string
  category: string
  suggested_questions: string[]
}

// Note: metricLabels, unitLabels, and CONTEXT_TYPES are localized dynamically in the component

const categoryColors: Record<string, string> = {
  capacity: 'bg-blue-100 text-blue-700',
  investment: 'bg-purple-100 text-purple-700',
  cost: 'bg-amber-100 text-amber-700',
  risk: 'bg-red-100 text-red-700',
  quality: 'bg-green-100 text-green-700',
  commercial: 'bg-cyan-100 text-cyan-700',
}

/* ── Editable WO Row ── */

function EditableWORow({ wo, scenarioId, isActive }: {
  wo: Record<string, unknown>; scenarioId: string; isActive: boolean
}) {
  const { t } = useTranslation()
  const [editing, setEditing] = useState(false)
  const [form, setForm] = useState({
    estimated_hours: wo.estimated_hours as number | null,
    actual_cost: wo.actual_cost as number | null,
    sim_notes: (wo.sim_notes as string) || '',
  })
  const updateMut = useUpdateSimulationWO()

  const handleSave = async () => {
    await updateMut.mutateAsync({
      scenarioId,
      data: { shadow_wo_id: wo.id as string, ...form },
    })
    setEditing(false)
  }

  return (
    <tr className="hover:bg-gray-50">
      <td className="px-4 py-2 font-mono text-xs">
        <EntityLink type="work-order" id={wo.id as string} label={wo.wo_number as string} className="text-indigo-600 hover:text-indigo-800" />
      </td>
      <td className="px-4 py-2">{wo.wo_type as string}</td>
      <td className="px-4 py-2 text-center">{wo.priority as string}</td>
      <td className="px-4 py-2">
        <span className={`px-2 py-0.5 rounded text-xs font-medium ${
          wo.status === 'COMPLETADA' ? 'bg-green-100 text-green-700' :
          wo.status === 'EN_CURSO' ? 'bg-blue-100 text-blue-700' :
          'bg-gray-100 text-gray-600'
        }`}>{wo.status as string}</span>
      </td>
      {editing ? (
        <>
          <td className="px-4 py-2">
            <input type="number" step="0.1" className="w-20 px-1 py-0.5 border rounded text-sm text-right"
              value={form.estimated_hours ?? ''} onChange={e => setForm({ ...form, estimated_hours: e.target.value ? parseFloat(e.target.value) : null })} />
          </td>
          <td className="px-4 py-2">
            <input type="number" step="1" className="w-24 px-1 py-0.5 border rounded text-sm text-right"
              value={form.actual_cost ?? ''} onChange={e => setForm({ ...form, actual_cost: e.target.value ? parseFloat(e.target.value) : null })} />
          </td>
          <td className="px-4 py-2">
            <input type="text" className="w-40 px-1 py-0.5 border rounded text-sm"
              value={form.sim_notes} onChange={e => setForm({ ...form, sim_notes: e.target.value })} />
          </td>
          <td className="px-2 py-2 flex gap-1">
            <button onClick={handleSave} disabled={updateMut.isPending} className="p-1 text-green-600 hover:bg-green-50 rounded" aria-label={t('simulationDetail.guardar')}>
              <Save size={14} />
            </button>
            <button onClick={() => setEditing(false)} className="p-1 text-gray-500 dark:text-gray-400 hover:bg-gray-100 rounded" aria-label={t('simulationDetail.cancelar')}>
              <X size={14} />
            </button>
          </td>
        </>
      ) : (
        <>
          <td className="px-4 py-2 text-right font-mono">
            {wo.estimated_hours != null ? Number(wo.estimated_hours).toFixed(1) : '-'}
          </td>
          <td className="px-4 py-2 text-right font-mono">
            {wo.actual_cost != null ? `${Number(wo.actual_cost).toFixed(0)} EUR` : '-'}
          </td>
          <td className="px-4 py-2 text-xs text-gray-600 dark:text-gray-300 max-w-[200px] truncate">
            {(wo.sim_notes as string) || ''}
          </td>
          <td className="px-2 py-2">
            {isActive && (
              <button onClick={() => setEditing(true)} className="p-1 text-gray-500 dark:text-gray-400 hover:text-blue-600 hover:bg-blue-50 rounded">
                <Pencil size={14} />
              </button>
            )}
          </td>
        </>
      )}
    </tr>
  )
}

/* ── Editable Stock Row ── */

function EditableStockRow({ s, scenarioId, isActive }: {
  s: Record<string, unknown>; scenarioId: string; isActive: boolean
}) {
  const { t } = useTranslation()
  const [editing, setEditing] = useState(false)
  const [form, setForm] = useState({
    current_quantity: s.current_quantity as number,
    minimum_quantity: s.minimum_quantity as number,
    sim_notes: (s.sim_notes as string) || '',
  })
  const updateMut = useUpdateSimulationStock()

  const handleSave = async () => {
    await updateMut.mutateAsync({
      scenarioId,
      data: { shadow_stock_id: s.id as string, ...form },
    })
    setEditing(false)
  }

  return (
    <tr className="hover:bg-gray-50">
      <td className="px-4 py-2">{(s.component_name as string) || 'N/A'}</td>
      {editing ? (
        <>
          <td className="px-4 py-2">
            <input type="number" className="w-20 px-1 py-0.5 border rounded text-sm text-right"
              value={form.current_quantity} onChange={e => setForm({ ...form, current_quantity: parseInt(e.target.value) || 0 })} />
          </td>
          <td className="px-4 py-2">
            <input type="number" className="w-20 px-1 py-0.5 border rounded text-sm text-right"
              value={form.minimum_quantity} onChange={e => setForm({ ...form, minimum_quantity: parseInt(e.target.value) || 0 })} />
          </td>
          <td className="px-4 py-2 font-mono text-right">{s.reorder_point as number}</td>
          <td className="px-4 py-2">
            <input type="text" className="w-40 px-1 py-0.5 border rounded text-sm"
              value={form.sim_notes} onChange={e => setForm({ ...form, sim_notes: e.target.value })} />
          </td>
          <td className="px-2 py-2 flex gap-1">
            <button onClick={handleSave} disabled={updateMut.isPending} className="p-1 text-green-600 hover:bg-green-50 rounded" aria-label={t('simulationDetail.guardar')}>
              <Save size={14} />
            </button>
            <button onClick={() => setEditing(false)} className="p-1 text-gray-500 dark:text-gray-400 hover:bg-gray-100 rounded" aria-label={t('simulationDetail.cancelar')}>
              <X size={14} />
            </button>
          </td>
        </>
      ) : (
        <>
          <td className="px-4 py-2 text-right font-mono font-bold">{s.current_quantity as number}</td>
          <td className="px-4 py-2 text-right font-mono">{s.minimum_quantity as number}</td>
          <td className="px-4 py-2 text-right font-mono">{s.reorder_point as number}</td>
          <td className="px-4 py-2 text-xs text-gray-600 dark:text-gray-300 max-w-[200px] truncate">
            {(s.sim_notes as string) || ''}
          </td>
          <td className="px-2 py-2">
            {isActive && (
              <button onClick={() => setEditing(true)} className="p-1 text-gray-500 dark:text-gray-400 hover:text-blue-600 hover:bg-blue-50 rounded">
                <Pencil size={14} />
              </button>
            )}
          </td>
        </>
      )}
    </tr>
  )
}

/* ── AI Chat Message ── */

interface ChatMessage {
  role: 'user' | 'ai'
  content: string
  timestamp: Date
  context_type?: string
}

/* ── Main Component ── */

export default function SimulationDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { data, isLoading, error } = useSimulation(id ?? '')
  const compareMut = useCompareSimulation()
  const closeMut = useCloseSimulation()
  const askAiMut = useAskSimulationAI()
  const cloneMut = useCloneSimulation()
  const { data: templatesData } = useSimulationTemplates()

  const metricLabels: Record<string, string> = {
    TOTAL_COST_WO: t('simulationDetail.totalCostWo'),
    TOTAL_HOURS_WO: t('simulationDetail.totalHoursWo'),
    STOCK_TOTAL_QTY: t('simulationDetail.stockTotal'),
    TOTAL_STROKES: t('simulationDetail.totalStrokes'),
  }

  const unitLabels: Record<string, string> = {
    EUR: 'EUR',
    hours: t('simulationDetail.hours'),
    units: t('simulationDetail.units'),
    strokes: t('simulationDetail.strokes'),
  }

  const CONTEXT_TYPES = [
    { value: 'general', label: t('simulationDetail.general') },
    { value: 'capacity', label: t('simulationDetail.capacity') },
    { value: 'cost', label: t('simulationDetail.costs') },
    { value: 'risk', label: t('simulationDetail.risk') },
  ]

  const [comparison, setComparison] = useState<Metric[] | null>(null)
  const [activeTab, setActiveTab] = useState<'data' | 'ai' | 'templates'>('data')

  // AI Chat state
  const [chatMessages, setChatMessages] = useState<ChatMessage[]>([])
  const [question, setQuestion] = useState('')
  const [contextType, setContextType] = useState('general')
  const chatEndRef = useRef<HTMLDivElement>(null)

  // Clone state
  const [showClone, setShowClone] = useState(false)
  const [cloneName, setCloneName] = useState('')

  const templates: Template[] = templatesData?.templates ?? []

  useEffect(() => {
    chatEndRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [chatMessages])

  if (isLoading) {
    return (
      <div className="flex justify-center py-12">
        <div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full" />
      </div>
    )
  }

  if (error || !data) {
    return (
      <div className="text-center py-12 text-red-500">
        <AlertTriangle size={32} className="mx-auto mb-2" />
        <p>{t('simulationDetail.errorLoading')}</p>
        <button onClick={() => navigate('/simulations')} className="mt-4 text-blue-600 text-sm hover:underline">
          {t('simulationDetail.backToList')}
        </button>
      </div>
    )
  }

  const scenario = data.scenario
  const isActive = scenario.status === 'active'
  const wos = data.work_orders ?? []
  const stocks = data.stock_levels ?? []
  const components = data.component_instances ?? []

  const handleCompare = async () => {
    try {
      const result = await compareMut.mutateAsync(id!)
      setComparison(result.comparison)
    } catch {
      // error handled
    }
  }

  const handleClose = async () => {
    if (!confirm(t('simulationDetail.closeConfirm'))) return
    try {
      await closeMut.mutateAsync(id!)
      navigate('/simulations')
    } catch {
      // error handled
    }
  }

  const handleAskAI = async () => {
    if (!question.trim() || askAiMut.isPending) return
    const q = question.trim()
    setChatMessages(prev => [...prev, { role: 'user', content: q, timestamp: new Date(), context_type: contextType }])
    setQuestion('')

    try {
      const result = await askAiMut.mutateAsync({ id: id!, data: { question: q, context_type: contextType } })
      setChatMessages(prev => [...prev, {
        role: 'ai',
        content: result.response || result.answer || JSON.stringify(result),
        timestamp: new Date(),
      }])
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Error al consultar IA'
      setChatMessages(prev => [...prev, { role: 'ai', content: `Error: ${msg}`, timestamp: new Date() }])
    }
  }

  const handleSuggestedQuestion = (q: string) => {
    setQuestion(q)
    setActiveTab('ai')
  }

  const handleClone = async () => {
    if (!cloneName.trim()) return
    try {
      const result = await cloneMut.mutateAsync({ id: id!, data: { new_name: cloneName.trim() } })
      setShowClone(false)
      setCloneName('')
      navigate(`/simulations/${result.scenario_id || result.id}`)
    } catch {
      // error handled
    }
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-4">
        <button onClick={() => navigate('/simulations')} className="p-2 hover:bg-gray-100 rounded-lg">
          <ArrowLeft size={20} />
        </button>
        <FlaskConical size={28} className="text-blue-500" />
        <div className="flex-1">
          <h1 className="text-2xl font-bold text-gray-900">{scenario.scenario_name}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{scenario.description || t('simulationDetail.noDescription')}</p>
        </div>
        <span className={`px-3 py-1 rounded-full text-xs font-medium ${
          isActive ? 'bg-green-100 text-green-700' : 'bg-blue-100 text-blue-700'
        }`}>
          {isActive ? t('simulationDetail.active') : scenario.status}
        </span>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 border-b border-gray-200">
        {([
          { key: 'data', label: t('simulationDetail.shadowData'), icon: ClipboardList },
          { key: 'ai', label: t('simulationDetail.ia32bPlanificacion'), icon: Brain },
          { key: 'templates', label: t('simulationDetail.scenarioTemplates'), icon: Sparkles },
        ] as const).map(tab => (
          <button key={tab.key} onClick={() => setActiveTab(tab.key)}
            className={`flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 transition-colors ${
              activeTab === tab.key
                ? 'border-blue-500 text-blue-600'
                : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700 hover:border-gray-300'
            }`}>
            <tab.icon size={16} />
            {tab.label}
          </button>
        ))}
      </div>

      {/* Actions bar */}
      {isActive && (
        <div className="flex gap-3 flex-wrap">
          <button onClick={handleCompare} disabled={compareMut.isPending}
            className="flex items-center gap-2 px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 text-sm font-medium disabled:opacity-50">
            <BarChart3 size={16} />
            {compareMut.isPending ? t('simulationDetail.comparing') : t('simulationDetail.compareVsProduction')}
          </button>
          <button onClick={() => setShowClone(true)}
            className="flex items-center gap-2 px-4 py-2 bg-blue-50 text-blue-700 rounded-lg hover:bg-blue-100 text-sm font-medium">
            <Copy size={16} /> {t('simulationDetail.clone')}
          </button>
          <button onClick={handleClose}
            className="flex items-center gap-2 px-4 py-2 bg-gray-100 text-gray-700 rounded-lg hover:bg-gray-200 text-sm font-medium">
            <CheckCircle2 size={16} /> {t('simulationDetail.closeScenario')}
          </button>
        </div>
      )}

      {/* Clone modal */}
      {showClone && (
        <div className="bg-blue-50 border border-blue-200 rounded-lg p-4 flex items-center gap-3">
          <input type="text" placeholder={t('simulationDetail.nombreDelClon')} className="flex-1 px-3 py-2 border rounded-lg text-sm"
            value={cloneName} onChange={e => setCloneName(e.target.value)} onKeyDown={e => e.key === 'Enter' && handleClone()} />
          <button onClick={handleClone} disabled={cloneMut.isPending || !cloneName.trim()}
            className="px-4 py-2 bg-blue-600 text-white rounded-lg text-sm font-medium disabled:opacity-50 hover:bg-blue-700">
            {cloneMut.isPending ? t('simulationDetail.cloning') : t('simulationDetail.clone')}
          </button>
          <button onClick={() => setShowClone(false)} className="p-2 text-gray-500 dark:text-gray-400 hover:text-gray-600">
            <X size={16} />
          </button>
        </div>
      )}

      {/* Comparison results */}
      {comparison && (
        <div className="bg-gradient-to-r from-purple-50 to-blue-50 rounded-xl border border-purple-200 p-6">
          <h2 className="text-lg font-semibold text-purple-900 mb-4 flex items-center gap-2">
            <BarChart3 size={20} /> {t('simulationDetail.comparisonVsProduction')}
          </h2>
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
            {comparison.map(m => {
              const isNeutral = m.delta_value === 0
              const DeltaIcon = isNeutral ? Minus : m.delta_value > 0 ? TrendingUp : TrendingDown
              const isBetter = m.metric_name.includes('COST') || m.metric_name.includes('HOURS')
                ? m.delta_value < 0 : m.delta_value >= 0
              const deltaColor = isNeutral ? 'text-gray-500' : isBetter ? 'text-green-600' : 'text-red-600'

              return (
                <div key={m.metric_name} className="bg-white rounded-lg p-4 shadow-sm">
                  <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{metricLabels[m.metric_name] || m.metric_name}</p>
                  <p className="text-xl font-bold text-gray-900">
                    {m.metric_value.toLocaleString('es-ES', { maximumFractionDigits: 1 })}
                    <span className="text-xs font-normal text-gray-500 dark:text-gray-400 ml-1">{unitLabels[m.metric_unit] || m.metric_unit}</span>
                  </p>
                  <div className={`flex items-center gap-1 mt-1 text-sm ${deltaColor}`}>
                    <DeltaIcon size={14} />
                    <span className="font-medium">{m.delta_value > 0 ? '+' : ''}{m.delta_value.toLocaleString('es-ES', { maximumFractionDigits: 1 })}</span>
                    <span className="text-xs">({m.delta_percentage > 0 ? '+' : ''}{m.delta_percentage.toFixed(1)}%)</span>
                  </div>
                  <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">
                    Base: {m.baseline_value.toLocaleString('es-ES', { maximumFractionDigits: 1 })} {unitLabels[m.metric_unit] || ''}
                  </p>
                </div>
              )
            })}
          </div>
        </div>
      )}

      {/* ════════ TAB: DATA ════════ */}
      {activeTab === 'data' && (
        <>
          {/* Shadow Work Orders */}
          <div className="bg-white rounded-xl border border-gray-200">
            <div className="flex items-center gap-2 px-5 py-4 border-b border-gray-100">
              <ClipboardList size={18} className="text-orange-500" />
              <h2 className="font-semibold text-gray-900">{t('simulationDetail.shadowWorkOrders')}</h2>
              <span className="text-xs bg-orange-100 text-orange-600 px-2 py-0.5 rounded-full">{wos.length}</span>
              {isActive && <span className="text-xs text-gray-500 dark:text-gray-400 ml-auto">{t('simulationDetail.clickPencilToEdit')}</span>}
            </div>
            {wos.length === 0 ? (
              <p className="text-sm text-gray-500 dark:text-gray-400 px-5 py-6 text-center">{t('simulationDetail.noWorkOrders')}</p>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead className="bg-gray-50 text-xs text-gray-600 dark:text-gray-300 uppercase">
                    <tr>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.wo')}</th>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.type')}</th>
                      <th className="px-4 py-2 text-center">{t('simulationDetail.priority')}</th>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.status')}</th>
                      <th className="px-4 py-2 text-right">{t('simulationDetail.estimatedHours')}</th>
                      <th className="px-4 py-2 text-right">{t('simulationDetail.cost')}</th>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.simNotes')}</th>
                      <th className="px-4 py-2 w-16"></th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-100">
                    {wos.map((wo: Record<string, unknown>) => (
                      <EditableWORow key={wo.id as string} wo={wo} scenarioId={id!} isActive={isActive} />
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>

          {/* Shadow Stock */}
          <div className="bg-white rounded-xl border border-gray-200">
            <div className="flex items-center gap-2 px-5 py-4 border-b border-gray-100">
              <Warehouse size={18} className="text-emerald-500" />
              <h2 className="font-semibold text-gray-900">{t('simulationDetail.shadowStock')}</h2>
              <span className="text-xs bg-emerald-100 text-emerald-600 px-2 py-0.5 rounded-full">{stocks.length}</span>
            </div>
            {stocks.length === 0 ? (
              <p className="text-sm text-gray-500 dark:text-gray-400 px-5 py-6 text-center">{t('simulationDetail.noStock')}</p>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead className="bg-gray-50 text-xs text-gray-600 dark:text-gray-300 uppercase">
                    <tr>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.component')}</th>
                      <th className="px-4 py-2 text-right">{t('simulationDetail.quantity')}</th>
                      <th className="px-4 py-2 text-right">{t('simulationDetail.minimum')}</th>
                      <th className="px-4 py-2 text-right">{t('simulationDetail.reorder')}</th>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.simNotes')}</th>
                      <th className="px-4 py-2 w-16"></th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-100">
                    {stocks.map((st: Record<string, unknown>) => (
                      <EditableStockRow key={st.id as string} s={st} scenarioId={id!} isActive={isActive} />
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>

          {/* Shadow Components (read-only) */}
          <div className="bg-white rounded-xl border border-gray-200">
            <div className="flex items-center gap-2 px-5 py-4 border-b border-gray-100">
              <Package size={18} className="text-violet-500" />
              <h2 className="font-semibold text-gray-900">{t('simulationDetail.shadowComponents')}</h2>
              <span className="text-xs bg-violet-100 text-violet-600 px-2 py-0.5 rounded-full">{components.length}</span>
            </div>
            {components.length === 0 ? (
              <p className="text-sm text-gray-500 dark:text-gray-400 px-5 py-6 text-center">{t('simulationDetail.noComponents')}</p>
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead className="bg-gray-50 text-xs text-gray-600 dark:text-gray-300 uppercase">
                    <tr>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.serial')}</th>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.component')}</th>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.status')}</th>
                      <th className="px-4 py-2 text-right">{t('simulationDetail.strokes')}</th>
                      <th className="px-4 py-2 text-left">{t('simulationDetail.simNotes')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-100">
                    {components.map((c: Record<string, unknown>) => (
                      <tr key={c.id as string} className="hover:bg-gray-50">
                        <td className="px-4 py-2 font-mono text-xs">{(c.serial_number as string) || '-'}</td>
                        <td className="px-4 py-2">{(c.component_name as string) || 'N/A'}</td>
                        <td className="px-4 py-2">
                          <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                            c.status === 'ACTIVO' ? 'bg-green-100 text-green-700' :
                            c.status === 'EN_SERVICIO' ? 'bg-blue-100 text-blue-700' :
                            'bg-gray-100 text-gray-600'
                          }`}>{c.status as string}</span>
                        </td>
                        <td className="px-4 py-2 text-right font-mono">
                          {c.current_strokes != null ? Number(c.current_strokes).toLocaleString('es-ES') : '-'}
                        </td>
                        <td className="px-4 py-2 text-xs text-gray-600 dark:text-gray-300 max-w-[200px] truncate">
                          {(c.sim_notes as string) || ''}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        </>
      )}

      {/* ════════ TAB: AI 32B ════════ */}
      {activeTab === 'ai' && (
        <div className="bg-white rounded-xl border border-gray-200 overflow-hidden">
          <div className="bg-gradient-to-r from-indigo-600 to-purple-600 px-5 py-4">
            <div className="flex items-center gap-2 text-white">
              <Brain size={20} />
              <h2 className="font-semibold">{t('simulationDetail.aiSimulator')}</h2>
            </div>
            <p className="text-indigo-200 text-xs mt-1">
              {t('simulationDetail.aiDescription')}
            </p>
          </div>

          {/* Chat messages */}
          <div className="h-[450px] overflow-y-auto p-5 space-y-4 bg-gray-50">
            {chatMessages.length === 0 && (
              <div className="text-center py-12 text-gray-500 dark:text-gray-400">
                <Brain size={48} className="mx-auto mb-4 opacity-30" />
                <p className="text-sm font-medium">{t('simulationDetail.askQuestion')}</p>
                <p className="text-xs mt-2">{t('simulationDetail.exampleQuestions')}</p>
                <div className="flex flex-wrap gap-2 justify-center mt-4">
                  {templates.slice(0, 3).flatMap(t => t.suggested_questions.slice(0, 1)).map((q, i) => (
                    <button key={i} onClick={() => handleSuggestedQuestion(q)}
                      className="px-3 py-1.5 bg-white border border-gray-200 rounded-full text-xs text-gray-600 hover:border-indigo-300 hover:text-indigo-600 transition-colors">
                      {q}
                    </button>
                  ))}
                </div>
              </div>
            )}
            {chatMessages.map((msg, i) => (
              <div key={i} className={`flex ${msg.role === 'user' ? 'justify-end' : 'justify-start'}`}>
                <div className={`max-w-[80%] rounded-xl px-4 py-3 ${
                  msg.role === 'user'
                    ? 'bg-indigo-600 text-white'
                    : 'bg-white border border-gray-200 text-gray-800'
                }`}>
                  {msg.role === 'user' && msg.context_type && msg.context_type !== 'general' && (
                    <span className="inline-block px-1.5 py-0.5 mb-1 rounded text-[10px] bg-indigo-500 text-indigo-100">
                      {CONTEXT_TYPES.find(c => c.value === msg.context_type)?.label}
                    </span>
                  )}
                  <div className={`text-sm whitespace-pre-wrap ${msg.role === 'ai' ? 'leading-relaxed' : ''}`}>
                    {msg.content}
                  </div>
                  <p className={`text-[10px] mt-1 ${msg.role === 'user' ? 'text-indigo-300' : 'text-gray-500 dark:text-gray-400'}`}>
                    {msg.timestamp.toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}
                  </p>
                </div>
              </div>
            ))}
            {askAiMut.isPending && (
              <div className="flex justify-start">
                <div className="bg-white border border-gray-200 rounded-xl px-4 py-3 flex items-center gap-2 text-gray-600 dark:text-gray-300">
                  <Loader2 size={16} className="animate-spin" />
                  <span className="text-sm">{t('simulationDetail.analyzing')}</span>
                </div>
              </div>
            )}
            <div ref={chatEndRef} />
          </div>

          {/* Input area */}
          <div className="border-t border-gray-200 p-4 bg-white">
            <div className="flex gap-2">
              <select value={contextType} onChange={e => setContextType(e.target.value)}
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm bg-white text-gray-600 focus:ring-2 focus:ring-indigo-200 focus:border-indigo-400">
                {CONTEXT_TYPES.map(ct => (
                  <option key={ct.value} value={ct.value}>{ct.label}</option>
                ))}
              </select>
              <input type="text" value={question} onChange={e => setQuestion(e.target.value)}
                onKeyDown={e => e.key === 'Enter' && handleAskAI()}
                placeholder={t('simulationDetail.questionPlaceholder')}
                className="flex-1 px-4 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-indigo-200 focus:border-indigo-400"
                disabled={askAiMut.isPending} />
              <button onClick={handleAskAI} disabled={askAiMut.isPending || !question.trim()}
                className="flex items-center gap-2 px-4 py-2 bg-indigo-600 text-white rounded-lg text-sm font-medium hover:bg-indigo-700 disabled:opacity-50 transition-colors">
                {askAiMut.isPending ? <Loader2 size={16} className="animate-spin" /> : <Send size={16} />}
                {t('simulationDetail.send')}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* ════════ TAB: TEMPLATES ════════ */}
      {activeTab === 'templates' && (
        <div className="space-y-4">
          <div className="flex items-center gap-2 mb-2">
            <Sparkles size={20} className="text-amber-500" />
            <h2 className="text-lg font-semibold text-gray-900">{t('simulationDetail.scenarioTemplates')}</h2>
            <span className="text-sm text-gray-500 dark:text-gray-400">— {t('simulationDetail.suggestedQuestions')}</span>
          </div>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {templates.map(tpl => (
              <div key={tpl.id} className="bg-white rounded-xl border border-gray-200 p-5 hover:shadow-md transition-shadow">
                <div className="flex items-start gap-3 mb-3">
                  <Target size={20} className="text-indigo-500 mt-0.5 flex-shrink-0" />
                  <div className="flex-1">
                    <div className="flex items-center gap-2 mb-1">
                      <h3 className="font-semibold text-gray-900">{tpl.name}</h3>
                      <span className={`px-2 py-0.5 rounded-full text-[10px] font-medium ${categoryColors[tpl.category] || 'bg-gray-100 text-gray-600'}`}>
                        {tpl.category}
                      </span>
                    </div>
                    <p className="text-sm text-gray-600 dark:text-gray-300">{tpl.description}</p>
                  </div>
                </div>
                <div className="space-y-1.5 pl-8">
                  {tpl.suggested_questions.map((q, i) => (
                    <button key={i} onClick={() => handleSuggestedQuestion(q)}
                      className="w-full text-left px-3 py-2 bg-gray-50 rounded-lg text-sm text-gray-700 hover:bg-indigo-50 hover:text-indigo-700 transition-colors flex items-center gap-2 group">
                      <Send size={12} className="text-gray-300 group-hover:text-indigo-400 flex-shrink-0" />
                      {q}
                    </button>
                  ))}
                </div>
              </div>
            ))}
          </div>
          {templates.length === 0 && (
            <div className="text-center py-12 text-gray-500 dark:text-gray-400">
              <Sparkles size={48} className="mx-auto mb-4 opacity-30" />
              <p className="text-sm">{t('simulationDetail.templateLoadError')}</p>
            </div>
          )}
        </div>
      )}
    </div>
  )
}
