/**
 * ManufacturingOrders - PaverBD
 * Lista de Órdenes de Fabricación (OF) con filtros, estadísticas y acciónes.
 */
import { useState, useMemo } from 'react'
import { useNavigate } from 'react-router-dom'
import { useManufacturingOrders, useCreateManufacturingOrder, useActivateOF, usePauseOF, useDies } from '../hooks/useApi'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { useCompleteOF } from '../hooks/useApi'
import { Factory, Play, Pause, CheckCircle, Plus, Filter, DollarSign, Clock, Star, AlertTriangle, Eye, X } from 'lucide-react'
import AiContextButton from '../components/AiContextButton'
import { extractItems } from '../services/api'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'
import EntityLink from '../components/ui/EntityLink'
import { useAuth } from '../contexts/AuthContext'

// ---- Types ----
interface ManufacturingOrder {
  id: string
  of_number: string
  die_id: string
  die_number: string
  part_number: string
  status: 'draft' | 'active' | 'paused' | 'completed' | 'cancelled'
  priority: number
  assigned_to_name?: string
  batch_size: number
  estimated_cost?: number
  actual_cost?: number
  estimated_hours?: number
  actual_hours?: number
  quality_score?: number
  start_date?: string
  end_date?: string
  notes?: string
  created_at: string
  company_id?: number
}

interface Die {
  id: string
  die_number: string
  description?: string
}

export default function ManufacturingOrders() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()

  // ---- Status config (needs t() inside component) ----
  const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
    draft:     { label: t('manufacturingOrders.statusDraft'),   bg: 'bg-gray-100',   text: 'text-gray-700' },
    active:    { label: t('manufacturingOrders.statusActive'),     bg: 'bg-green-100',  text: 'text-green-700' },
    paused:    { label: t('manufacturingOrders.statusPaused'),    bg: 'bg-yellow-100', text: 'text-yellow-700' },
    completed: { label: t('manufacturingOrders.statusCompleted'), bg: 'bg-blue-100',   text: 'text-blue-700' },
    cancelled: { label: t('manufacturingOrders.statusCancelled'),  bg: 'bg-red-100',    text: 'text-red-700' },
  }

  const priorityConfig: Record<number, { label: string; color: string }> = {
    1: { label: t('manufacturingOrders.priorityCritical'),  color: 'bg-red-500' },
    2: { label: t('manufacturingOrders.priorityHigh'),     color: 'bg-orange-500' },
    3: { label: t('manufacturingOrders.priorityMedium'),    color: 'bg-yellow-500' },
    4: { label: t('manufacturingOrders.priorityLow'),     color: 'bg-green-500' },
    5: { label: t('manufacturingOrders.priorityMinimal'),   color: 'bg-blue-500' },
  }
  // ---- Filters ----
  const [statusFilter, setStatusFilter] = useState('')
  const [priorityFilter, setPriorityFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [completingId, setCompletingId] = useState<string | null>(null)
  const [qualityInput, setQualityInput] = useState('')

  // ---- API hooks ----
  const filters: Record<string, unknown> = {}
  if (statusFilter) filters.status = statusFilter
  if (priorityFilter) filters.priority = Number(priorityFilter)

  const { data: rawData, isLoading } = useManufacturingOrders(filters)
  const activateOF = useActivateOF()
  const pauseOF = usePauseOF()
  const completeOF = useCompleteOF()

  const items = useMemo(() => {
    let list = extractItems<ManufacturingOrder>(rawData)
    // Defense in depth: filter company_id defensively (V1)
    const currentCompanyId = user?.company_id
    list = list.filter(of => !of.company_id || of.company_id === currentCompanyId)
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(of => of.of_number?.toLowerCase().includes(q))
  }, [rawData, searchQuery, user?.company_id])

  // ---- Stats ----
  const stats = useMemo(() => {
    const all = extractItems<ManufacturingOrder>(rawData)
    // Defense in depth: filter company_id defensively (V1)
    const currentCompanyId = user?.company_id
    const company = all.filter(o => !o.company_id || o.company_id === currentCompanyId)
    return {
      total: company.length,
      active: company.filter(o => o.status === 'active').length,
      paused: company.filter(o => o.status === 'paused').length,
      completed: company.filter(o => o.status === 'completed').length,
    }
  }, [rawData, user?.company_id])

  // ---- Handlers ----
  const handleActivate = (id: string) => activateOF.mutate(id)
  const handlePause = (id: string) => pauseOF.mutate(id)
  const handleCompleteClick = (id: string) => {
    setCompletingId(id)
    setQualityInput('')
  }

  const handleCompleteConfirm = () => {
    if (!completingId) return
    const score = qualityInput ? Number(qualityInput) : undefined
    completeOF.mutate(
      { id: completingId, data: score != null ? { quality_score: score } : {} as { quality_score: number } },
      { onSettled: () => { setCompletingId(null); setQualityInput('') } }
    )
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Factory className="text-paver-blue" size={28} />
          <h1 className="text-2xl font-bold text-gray-800">{t('manufacturingOrders.pageTitle')}</h1>
          <span className="px-2.5 py-0.5 rounded-full bg-paver-blue/10 text-paver-blue text-sm font-semibold">
            {stats.total}
          </span>
          <AiContextButton module="manufacturing-orders" action="analyze" />
        </div>
        <button
          onClick={() => setShowCreateModal(true)}
          className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
        >
          <Plus size={16} />
          {t('manufacturingOrders.newOf')}
        </button>
      </div>

      {/* Stats cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard icon={Factory} label={t('manufacturingOrders.totalOfs')} value={stats.total} color="blue" />
        <StatCard icon={Play} label={t('manufacturingOrders.active')} value={stats.active} color="green" />
        <StatCard icon={Pause} label={t('manufacturingOrders.paused')} value={stats.paused} color="yellow" />
        <StatCard icon={CheckCircle} label={t('manufacturingOrders.completed')} value={stats.completed} color="blue" />
      </div>

      {/* Filter bar */}
      <div className="flex flex-col sm:flex-row gap-3 bg-white p-4 rounded-xl shadow-sm border border-gray-100">
        <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300">
          <Filter size={16} />
          <span className="text-sm font-medium">{t('manufacturingOrders.filters')}</span>
        </div>

        <select
          value={statusFilter}
          onChange={e => setStatusFilter(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
        >
          <option value="">{t('manufacturingOrders.allStates')}</option>
          <option value="draft">{t('manufacturingOrders.draft')}</option>
          <option value="active">{t('manufacturingOrders.active')}</option>
          <option value="paused">{t('manufacturingOrders.paused')}</option>
          <option value="completed">{t('manufacturingOrders.completed')}</option>
          <option value="cancelled">{t('manufacturingOrders.cancelled')}</option>
        </select>

        <select
          value={priorityFilter}
          onChange={e => setPriorityFilter(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
        >
          <option value="">{t('manufacturingOrders.allPriorities')}</option>
          <option value="1">1 - {priorityConfig[1].label}</option>
          <option value="2">2 - {priorityConfig[2].label}</option>
          <option value="3">3 - {priorityConfig[3].label}</option>
          <option value="4">4 - {priorityConfig[4].label}</option>
          <option value="5">5 - {priorityConfig[5].label}</option>
        </select>

        <input
          type="text"
          value={searchQuery}
          onChange={e => setSearchQuery(e.target.value)}
          placeholder={t('manufacturingOrders.searchPlaceholder')}
          className="flex-1 px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
        />
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-x-auto">
        {isLoading ? (
          <div className="flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
            <Factory size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('manufacturingOrders.noOrders')}</p>
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100 bg-gray-50/50">
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.ofNumber')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.die')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.status')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.priority')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.assigned')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.cost')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.quality')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.startDate')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('manufacturingOrders.actions')}</th>
              </tr>
            </thead>
            <tbody>
              {items.map(of => (
                <tr key={of.id} className="border-b border-gray-50 hover:bg-gray-50/50 transition-colors">
                  <td className="px-4 py-3 font-mono font-semibold text-gray-800">
                    <EntityLink type="manufacturing-order" id={of.id} label={of.of_number} />
                  </td>
                  <td className="px-4 py-3 font-mono text-gray-600">
                    <EntityLink type="die" id={of.die_id} label={of.die_number} />
                  </td>
                  <td className="px-4 py-3">
                    <StatusBadge status={of.status} config={statusConfig} />
                  </td>
                  <td className="px-4 py-3">
                    <PriorityDot priority={of.priority} config={priorityConfig} />
                  </td>
                  <td className="px-4 py-3 text-gray-600">{of.assigned_to_name || '-'}</td>
                  <td className="px-4 py-3">
                    <CostComparison planned={of.estimated_cost} actual={of.actual_cost} />
                  </td>
                  <td className="px-4 py-3">
                    <QualityBadge score={of.quality_score} />
                  </td>
                  <td className="px-4 py-3 text-gray-600">
                    {of.start_date ? new Date(of.start_date).toLocaleDateString('es-ES') : '-'}
                  </td>
                  <td className="px-4 py-3">
                    <div className="flex items-center gap-1">
                      <button title={t('manufacturingOrders.viewDetail')} onClick={() => navigate(`/manufacturing-orders/${of.id}`)} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-paver-blue">
                        <Eye size={16} />
                      </button>
                      {of.status === 'draft' && (
                        <button
                          title={t('manufacturingOrders.activate')}
                          onClick={() => handleActivate(of.id)}
                          disabled={activateOF.isPending}
                          className="p-1.5 hover:bg-green-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-green-600"
                        >
                          <Play size={16} />
                        </button>
                      )}
                      {of.status === 'active' && (
                        <>
                          <button
                            title={t('manufacturingOrders.pause')}
                            onClick={() => handlePause(of.id)}
                            disabled={pauseOF.isPending}
                            className="p-1.5 hover:bg-yellow-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-yellow-600"
                          >
                            <Pause size={16} />
                          </button>
                          <button
                            title={t('manufacturingOrders.complete')}
                            onClick={() => handleCompleteClick(of.id)}
                            disabled={completeOF.isPending}
                            className="p-1.5 hover:bg-blue-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-blue-600"
                          >
                            <CheckCircle size={16} />
                          </button>
                        </>
                      )}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {/* Complete OF Modal - Quality Score Input */}
      {completingId && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={() => setCompletingId(null)}>
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-sm mx-4" onClick={e => e.stopPropagation()}>
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
              <div className="flex items-center gap-2">
                <CheckCircle size={20} className="text-blue-600" />
                <h2 className="text-lg font-bold text-gray-800">{t('manufacturingOrders.completeOf')}</h2>
              </div>
              <button onClick={() => setCompletingId(null)} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors">
                <X size={18} className="text-gray-600 dark:text-gray-300" />
              </button>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  <span className="flex items-center gap-1"><Star size={13} /> {t('manufacturingOrders.qualityScore')}</span>
                </label>
                <input
                  type="number"
                  min={0}
                  max={100}
                  value={qualityInput}
                  onChange={e => setQualityInput(e.target.value)}
                  placeholder={t('manufacturingOrders.qualityPlaceholder')}
                  autoFocus
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
                />
                <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{t('manufacturingOrders.qualityHint')}</p>
              </div>
              <div className="flex justify-end gap-3 pt-2">
                <button
                  type="button"
                  onClick={() => setCompletingId(null)}
                  className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
                >
                  {t('manufacturingOrders.cancel')}
                </button>
                <button
                  onClick={handleCompleteConfirm}
                  disabled={completeOF.isPending || (qualityInput !== '' && (Number(qualityInput) < 0 || Number(qualityInput) > 100))}
                  className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors text-sm font-medium disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {completeOF.isPending ? (
                    <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                      <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                      <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                    </svg>
                  ) : (
                    <CheckCircle size={16} />
                  )}
                  {t('manufacturingOrders.confirm')}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Create Modal */}
      {showCreateModal && <CreateOFModal onClose={() => setShowCreateModal(false)} priorityConfig={priorityConfig} />}
    </div>
  )
}

// ---- Sub-components ----

function StatCard({ icon: Icon, label, value, color }: { icon: React.ComponentType<Record<string, unknown>>; label: string; value: number; color: string }) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-50 text-blue-600',
    green: 'bg-green-50 text-green-600',
    yellow: 'bg-yellow-50 text-yellow-600',
    red: 'bg-red-50 text-red-600',
  }
  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4 flex items-center gap-4">
      <div className={clsx('p-2.5 rounded-lg', colorMap[color])}>
        <Icon size={20} />
      </div>
      <div>
        <p className="text-2xl font-bold text-gray-800">{value}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}

function StatusBadge({ status, config }: { status: string; config: Record<string, { label: string; bg: string; text: string }> }) {
  const cfg = config[status] || config.draft
  return (
    <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', cfg.bg, cfg.text)}>
      {cfg.label}
    </span>
  )
}

function PriorityDot({ priority, config }: { priority: number; config: Record<number, { label: string; color: string }> }) {
  const cfg = config[priority] || config[3]
  return (
    <div className="flex items-center gap-2">
      <span className={clsx('w-2.5 h-2.5 rounded-full', cfg.color)} />
      <span className="text-gray-600 text-xs">{cfg.label}</span>
    </div>
  )
}

function CostComparison({ planned, actual }: { planned?: number; actual?: number }) {
  if (planned == null) return <span className="text-gray-500 dark:text-gray-400">-</span>
  const delta = actual != null ? actual - planned : null
  return (
    <div className="flex items-center gap-1.5 text-xs">
      <DollarSign size={13} className="text-gray-500 dark:text-gray-400" />
      <span className="text-gray-600">{planned.toLocaleString('es-ES')}</span>
      {actual != null && (
        <>
          <span className="text-gray-500 dark:text-gray-400">/</span>
          <span className={clsx(delta! > 0 ? 'text-red-600 font-medium' : 'text-green-600 font-medium')}>
            {actual.toLocaleString('es-ES')}
          </span>
          <span className={clsx('text-[10px]', delta! > 0 ? 'text-red-500' : 'text-green-500')}>
            ({delta! > 0 ? '+' : ''}{delta!.toLocaleString('es-ES')})
          </span>
        </>
      )}
    </div>
  )
}

function QualityBadge({ score }: { score?: number }) {
  if (score == null) return <span className="text-gray-500 dark:text-gray-400 text-xs">-</span>
  const color = score >= 90 ? 'bg-green-100 text-green-700' : score >= 70 ? 'bg-yellow-100 text-yellow-700' : 'bg-red-100 text-red-700'
  return (
    <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium', color)}>
      <Star size={11} />
      {score}%
    </span>
  )
}

// ---- Create Modal ----

function CreateOFModal({ onClose, priorityConfig }: { onClose: () => void; priorityConfig: Record<number, { label: string; color: string }> }) {
  const { t } = useTranslation()
  const createOF = useCreateManufacturingOrder()
  const { data: diesData } = useDies()
  const diesList = extractItems<Die>(diesData)

  const [form, setForm] = useState({
    die_id: '',
    part_number: '',
    batch_size: 100,
    priority: 3,
    estimated_cost: '',
    estimated_hours: '',
    notes: '',
  })

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    setForm(prev => ({ ...prev, [e.target.name]: e.target.value }))
  }

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    createOF.mutate(
      {
        die_id: form.die_id,
        part_number: form.part_number,
        batch_size: Number(form.batch_size),
        priority: Number(form.priority),
        estimated_cost: form.estimated_cost ? Number(form.estimated_cost) : undefined,
        estimated_hours: form.estimated_hours ? Number(form.estimated_hours) : undefined,
        notes: form.notes || undefined,
      },
      { onSuccess: () => onClose() }
    )
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={onClose}>
      <div className="bg-white rounded-2xl shadow-xl w-full max-w-lg mx-4 max-h-[90vh] overflow-y-auto" onClick={e => e.stopPropagation()}>
        {/* Header */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
          <div className="flex items-center gap-2">
            <Factory size={20} className="text-paver-blue" />
            <h2 className="text-lg font-bold text-gray-800">{t('manufacturingOrders.newManufacturingOrder')}</h2>
          </div>
          <button onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors" aria-label={t('manufacturingOrders.close')}>
            <X size={18} className="text-gray-600 dark:text-gray-300" />
          </button>
        </div>

        {/* Form */}
        <form onSubmit={handleSubmit} className="p-6 space-y-4">
          {/* Die selector */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingOrders.die')} *</label>
            {diesList.length === 0 ? (
              <EmptyDropdownNotice
                entity="troqueles"
                masterPath="/dies/new"
                hint="Crea al menos un troquel antes de crear una orden de fabricación"
              />
            ) : (
              <select
                name="die_id"
                value={form.die_id}
                onChange={handleChange}
                required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                <option value="">{t('manufacturingOrders.selectDie')}</option>
                {diesList.map(d => (
                  <option key={d.id} value={d.id}>{d.die_number}{d.description ? ` - ${d.description}` : ''}</option>
                ))}
              </select>
            )}
          </div>

          {/* Part number */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingOrders.partNumber')} *</label>
            <input
              name="part_number"
              value={form.part_number}
              onChange={handleChange}
              required
              placeholder={t('manufacturingOrders.partNumberPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>

          {/* Batch size & Priority */}
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingOrders.batchSize')} *</label>
              <input
                name="batch_size"
                type="number"
                min={1}
                value={form.batch_size}
                onChange={handleChange}
                required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingOrders.priority')} *</label>
              <select
                name="priority"
                value={form.priority}
                onChange={handleChange}
                required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                <option value={1}>1 - {priorityConfig[1].label}</option>
                <option value={2}>2 - {priorityConfig[2].label}</option>
                <option value={3}>3 - {priorityConfig[3].label}</option>
                <option value={4}>4 - {priorityConfig[4].label}</option>
                <option value={5}>5 - {priorityConfig[5].label}</option>
              </select>
            </div>
          </div>

          {/* Cost & Hours */}
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">
                <span className="flex items-center gap-1"><DollarSign size={13} /> {t('manufacturingOrders.estimatedCost')}</span>
              </label>
              <input
                name="estimated_cost"
                type="number"
                step="0.01"
                min={0}
                value={form.estimated_cost}
                onChange={handleChange}
                placeholder="0.00"
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">
                <span className="flex items-center gap-1"><Clock size={13} /> {t('manufacturingOrders.estimatedHours')}</span>
              </label>
              <input
                name="estimated_hours"
                type="number"
                step="0.5"
                min={0}
                value={form.estimated_hours}
                onChange={handleChange}
                placeholder="0"
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
          </div>

          {/* Notes */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingOrders.notes')}</label>
            <textarea
              name="notes"
              value={form.notes}
              onChange={handleChange}
              rows={3}
              placeholder={t('manufacturingOrders.observacionesAdicionales')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
            />
          </div>

          {/* Error */}
          {createOF.isError && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('manufacturingOrders.createError')}</span>
            </div>
          )}

          {/* Actions */}
          <div className="flex justify-end gap-3 pt-2">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
            >
              {t('manufacturingOrders.cancel')}
            </button>
            <button
              type="submit"
              disabled={createOF.isPending || !form.die_id || !form.part_number}
              className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {createOF.isPending ? (
                <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                </svg>
              ) : (
                <Plus size={16} />
              )}
              {t('manufacturingOrders.createOf')}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
