/**
 * WorkOrderList - PaverBD
 * Lista de Ordenes de Trabajo (OT) con filtros por tipo, estado, prioridad.
 * Páginacion, badges de color, responsive (PC/tablet/movil).
 */
import { useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { logger } from '../utils/logger'
import {
  Plus, Filter, Wrench, Search, ChevronLeft, ChevronRight,
  ClipboardList, Cog, Scissors, ShoppingCart, Users, Boxes,
  ShieldCheck, AlertTriangle, Eye as EyeIcon, BarChart3,
} from 'lucide-react'
import { useWorkOrders } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import AiContextButton from '../components/AiContextButton'
import TutorialTooltip from '../components/TutorialTooltip'
import { extractItems } from '../services/api'
import clsx from 'clsx'

// ---- Types ----
interface WOItem {
  id: string
  wo_number: string
  maintenance_type: string
  die_id: string
  die_number?: string
  status: string
  priority: number
  assigned_to_name?: string
  scheduled_date?: string
  description?: string
  created_at: string
  [key: string]: unknown
}

const PAGE_SIZE = 20

export default function WorkOrderList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  // ---- Status config (needs t() inside component) ----
  const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
    draft:       { label: t('workOrderList.statusDraft'),    bg: 'bg-gray-100',    text: 'text-gray-600' },
    pending:     { label: t('workOrderList.statusPending'),   bg: 'bg-gray-100',    text: 'text-gray-600' },
    assigned:    { label: t('workOrderList.statusAssigned'),    bg: 'bg-blue-100',    text: 'text-blue-700' },
    in_progress: { label: t('workOrderList.statusInProgress'), bg: 'bg-orange-100',  text: 'text-orange-700' },
    on_hold:     { label: t('workOrderList.statusOnHold'),  bg: 'bg-purple-100',  text: 'text-purple-700' },
    completed:   { label: t('workOrderList.statusCompleted'), bg: 'bg-green-100',   text: 'text-green-700' },
    cancelled:   { label: t('workOrderList.statusCancelled'),  bg: 'bg-red-100',     text: 'text-red-700' },
  }

  const priorityConfig: Record<number, { label: string; color: string }> = {
    1: { label: t('workOrderList.priorityCritical'),  color: 'bg-red-500' },
    2: { label: t('workOrderList.priorityHigh'),     color: 'bg-orange-500' },
    3: { label: t('workOrderList.priorityMedium'),    color: 'bg-yellow-500' },
    4: { label: t('workOrderList.priorityLow'),     color: 'bg-green-500' },
    5: { label: t('workOrderList.priorityMinimal'),   color: 'bg-blue-500' },
  }

  const typeConfig: Record<string, { label: string; color: string; icon: typeof Wrench }> = {
    mecanizado:       { label: t('workOrderList.typeMachining'),      color: 'bg-blue-100 text-blue-700',    icon: Cog },
    afilado:          { label: t('workOrderList.typeSharpening'),          color: 'bg-amber-100 text-amber-700',  icon: Scissors },
    reparacion:       { label: t('workOrderList.typeRepair'),       color: 'bg-red-100 text-red-700',      icon: Wrench },
    compra:           { label: t('workOrderList.typePurchase'),           color: 'bg-emerald-100 text-emerald-700', icon: ShoppingCart },
    subcontratacion:  { label: t('workOrderList.typeSubcontracting'),  color: 'bg-violet-100 text-violet-700', icon: Users },
    montaje:          { label: t('workOrderList.typeAssembly'),          color: 'bg-cyan-100 text-cyan-700',    icon: Boxes },
    preventive:       { label: t('workOrderList.typePrevention'),       color: 'bg-green-100 text-green-700',  icon: ShieldCheck },
    corrective:       { label: t('workOrderList.typeCorrective'),       color: 'bg-orange-100 text-orange-700', icon: AlertTriangle },
    predictive:       { label: t('workOrderList.typePredictive'),       color: 'bg-indigo-100 text-indigo-700', icon: BarChart3 },
    inspection:       { label: t('workOrderList.typeInspection'),       color: 'bg-teal-100 text-teal-700',    icon: EyeIcon },
  }

  const allTypes = Object.keys(typeConfig)
  const allStatuses = Object.keys(statusConfig)

  // ---- Filters (URL state) ----
  const [searchParams, setSearchParams] = useSearchParams()
  const typeFilter = searchParams.get('type') || ''
  const statusFilter = searchParams.get('status') || ''
  const priorityFilter = searchParams.get('priority') || ''
  const searchQuery = searchParams.get('q') || ''
  const page = Number(searchParams.get('page')) || 1

  const updateParam = (key: string, value: string | null) => {
    const next = new URLSearchParams(searchParams)
    if (value === null || value === '') {
      next.delete(key)
    } else {
      next.set(key, value)
    }
    setSearchParams(next, { replace: true })
  }

  // ---- API ----
  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (typeFilter) filters.maintenance_type = typeFilter
  if (statusFilter) filters.status = statusFilter
  if (priorityFilter) filters.priority = Number(priorityFilter)

  const { data: rawData, isLoading, error } = useWorkOrders(filters)

  const items = useMemo(() => {
    let list = extractItems<WOItem>(rawData)
    // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    list = list.filter(wo => !wo.deleted_at && (!wo.company_id || wo.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted o cross-company en WorkOrderList`)
    }
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(wo =>
      wo.wo_number?.toLowerCase().includes(q) ||
      wo.die_number?.toLowerCase().includes(q) ||
      wo.assigned_to_name?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery, user?.company_id])

  // ---- Stats ----
  const stats = useMemo(() => {
    const all = extractItems<WOItem>(rawData)
    return {
      total: all.length,
      pending: all.filter(o => o.status === 'pending' || o.status === 'draft').length,
      in_progress: all.filter(o => o.status === 'in_progress' || o.status === 'assigned').length,
      completed: all.filter(o => o.status === 'completed').length,
    }
  }, [rawData])

  const handleResetFilters = () => {
    setSearchParams(new URLSearchParams(), { replace: true })
  }

  const hasFilters = typeFilter || statusFilter || priorityFilter || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <ClipboardList className="text-paver-blue" size={28} />
          <h1 className="text-2xl font-bold text-gray-800">{t('workOrderList.title')}</h1>
          <span className="px-2.5 py-0.5 rounded-full bg-paver-blue/10 text-paver-blue text-sm font-semibold">
            {stats.total}
          </span>
          <AiContextButton module="work-orders" action="analyze" />
        </div>
        {canWrite('maintenance') && (
          <button
            data-tutorial="new-work-order"
            data-tour="btn-new-wo"
            onClick={() => navigate('/work-orders/new')}
            className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
          >
            <Plus size={16} />
            {t('workOrderList.newOt')}
          </button>
        )}
      </div>

      {/* Stats cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard icon={ClipboardList} label={t('workOrderList.totalOts')} value={stats.total} color="blue" />
        <StatCard icon={Wrench} label={t('workOrderList.pending')} value={stats.pending} color="yellow" />
        <StatCard icon={Cog} label={t('workOrderList.inProgress')} value={stats.in_progress} color="orange" />
        <StatCard icon={ShieldCheck} label={t('workOrderList.completed')} value={stats.completed} color="green" />
      </div>

      {/* Error banner */}
      {error && (
        <div className="bg-red-50 text-red-700 border border-red-200 p-3 rounded-lg text-sm">
          {t('workOrderList.errorLoadingWorkOrders')}
        </div>
      )}

      {/* Filter bar */}
      <div className="flex flex-col gap-3 bg-white p-4 rounded-xl shadow-sm border border-gray-100">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('workOrderList.filters')}</span>
          </div>
          {hasFilters && (
            <button
              onClick={handleResetFilters}
              className="text-xs text-paver-blue hover:underline"
            >
              {t('workOrderList.clearFilters')}
            </button>
          )}
        </div>

        <div className="flex flex-col sm:flex-row gap-3">
          <select
            value={typeFilter}
            onChange={e => { updateParam('type', e.target.value); updateParam('page', null) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('workOrderList.allTypes')}</option>
            {allTypes.map(type => (
              <option key={type} value={type}>{typeConfig[type].label}</option>
            ))}
          </select>

          <select
            value={statusFilter}
            onChange={e => { updateParam('status', e.target.value); updateParam('page', null) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('workOrderList.allStatuses')}</option>
            {allStatuses.map(s => (
              <option key={s} value={s}>{statusConfig[s].label}</option>
            ))}
          </select>

          <select
            value={priorityFilter}
            onChange={e => { updateParam('priority', e.target.value); updateParam('page', null) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('workOrderList.allPriorities')}</option>
            <option value="1">1 - {priorityConfig[1].label}</option>
            <option value="2">2 - {priorityConfig[2].label}</option>
            <option value="3">3 - {priorityConfig[3].label}</option>
            <option value="4">4 - {priorityConfig[4].label}</option>
            <option value="5">5 - {priorityConfig[5].label}</option>
          </select>

          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
            <input
              type="text"
              value={searchQuery}
              onChange={e => updateParam('q', e.target.value)}
              placeholder={t('workOrderList.buscarPorNumeroTroquelOAsignado')}
              className="w-full pl-9 pr-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>
        </div>
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
        {isLoading ? (
          <div className="flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
            <ClipboardList size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('workOrderList.noWorkOrders')}</p>
          </div>
        ) : (
          <>
            {/* Desktop table */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-100 bg-gray-50/50">
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('workOrderList.columnNumberOt')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('workOrderList.columnType')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('workOrderList.columnDie')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('workOrderList.columnStatus')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('workOrderList.columnPriority')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('workOrderList.columnAssignedTo')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('workOrderList.columnScheduledDate')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(wo => (
                    <tr
                      key={wo.id}
                      onClick={() => navigate(`/work-orders/${wo.id}`)}
                      className="border-b border-gray-50 hover:bg-blue-50/30 transition-colors cursor-pointer"
                    >
                      <td className="px-4 py-3 font-mono font-semibold text-gray-800">{wo.wo_number}</td>
                      <td className="px-4 py-3">
                        <TypeBadge type={wo.maintenance_type} config={typeConfig} />
                      </td>
                      <td className="px-4 py-3 font-mono text-gray-600">{wo.die_number || '-'}</td>
                      <td className="px-4 py-3">
                        <StatusBadge status={wo.status} config={statusConfig} />
                      </td>
                      <td className="px-4 py-3">
                        <PriorityDot priority={wo.priority} config={priorityConfig} />
                      </td>
                      <td className="px-4 py-3 text-gray-600">{wo.assigned_to_name || t('workOrderList.notAssigned')}</td>
                      <td className="px-4 py-3 text-gray-600">
                        {wo.scheduled_date ? new Date(wo.scheduled_date).toLocaleDateString('es-ES') : '-'}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {/* Mobile cards */}
            <div className="md:hidden divide-y divide-gray-100">
              {items.map(wo => (
                <div
                  key={wo.id}
                  onClick={() => navigate(`/work-orders/${wo.id}`)}
                  className="p-4 cursor-pointer active:bg-gray-50"
                >
                  <div className="flex items-center justify-between mb-2">
                    <span className="font-mono font-semibold text-gray-800">{wo.wo_number}</span>
                    <StatusBadge status={wo.status} config={statusConfig} />
                  </div>
                  <div className="flex items-center gap-2 mb-2">
                    <TypeBadge type={wo.maintenance_type} config={typeConfig} />
                    <PriorityDot priority={wo.priority} config={priorityConfig} />
                  </div>
                  <div className="grid grid-cols-2 gap-1 text-xs text-gray-600 dark:text-gray-300">
                    <span>{t('workOrderList.dieLabel')} <span className="font-mono text-gray-700">{wo.die_number || '-'}</span></span>
                    <span>{t('workOrderList.assignedLabel')} <span className="text-gray-700">{wo.assigned_to_name || '-'}</span></span>
                    <span>{t('workOrderList.dateLabel')} <span className="text-gray-700">{wo.scheduled_date ? new Date(wo.scheduled_date).toLocaleDateString('es-ES') : '-'}</span></span>
                  </div>
                </div>
              ))}
            </div>
          </>
        )}
      </div>

      {/* Págination */}
      <div className="flex items-center justify-center gap-3">
        <button
          onClick={() => updateParam('page', page > 2 ? String(page - 1) : null)}
          disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <ChevronLeft size={16} />
          {t('workOrderList.previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-600 font-medium">
          {t('workOrderList.page')} {page}
        </span>
        <button
          onClick={() => updateParam('page', String(page + 1))}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('workOrderList.next')}
          <ChevronRight size={16} />
        </button>
      </div>

      <TutorialTooltip
        page="work-orders"
        message={t('workOrderList.tutorialMessage')}
        position="top-right"
      />
    </div>
  )
}

// ---- Sub-components ----

function StatCard({ icon: Icon, label, value, color }: { icon: React.ComponentType<Record<string, unknown>>; label: string; value: number; color: string }) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-50 text-blue-600',
    green: 'bg-green-50 text-green-600',
    yellow: 'bg-yellow-50 text-yellow-600',
    orange: 'bg-orange-50 text-orange-600',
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
  const cfg = config[status] || config.pending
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

function TypeBadge({ type, config }: { type: string; config: Record<string, { label: string; color: string; icon: typeof Wrench }> }) {
  const cfg = config[type]
  if (!cfg) return <span className="text-xs text-gray-600 dark:text-gray-300">{type}</span>
  const Icon = cfg.icon
  return (
    <span className={clsx('inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-medium', cfg.color)}>
      <Icon size={12} />
      {cfg.label}
    </span>
  )
}
