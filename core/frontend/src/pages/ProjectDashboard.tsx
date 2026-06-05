/**
 * ProjectDashboard - PaverBD
 * Commercial projects lifecycle: milestones, investment, SOP tracking.
 * Dark theme, responsive grid.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import {
  FolderKanban, ChevronDown, ChevronUp, Eye,
  Calendar, DollarSign, Target, Clock,
  CheckCircle2, Circle, Loader2,
  type LucideIcon,
} from 'lucide-react'
import { lifecycleAPI } from '../services/api'

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
interface Milestone {
  id: string
  name: string
  status: 'completed' | 'in_progress' | 'pending'
  planned_date: string | null
  actual_date: string | null
  responsible: string | null
}

interface Project {
  id: string
  name: string
  customer_name: string
  status: string
  priority: string
  sop_date: string | null
  next_milestone_date: string | null
  next_milestone_name: string | null
  investment_eur: number | null
  expected_revenue_eur: number | null
  milestones_total: number
  milestones_completed: number
}

interface Stats {
  total: number
  tooling: number
  tryout: number
  series: number
}

// ---------------------------------------------------------------------------
// Status config
// ---------------------------------------------------------------------------
const STATUS_COLORS: Record<string, string> = {
  rfq_received: 'bg-gray-500/20 text-gray-300 border-gray-500/40',
  feasibility: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/40',
  quoting: 'bg-blue-500/20 text-blue-300 border-blue-500/40',
  quoted: 'bg-blue-500/20 text-blue-300 border-blue-500/40',
  won: 'bg-indigo-500/20 text-indigo-300 border-indigo-500/40',
  negotiation: 'bg-indigo-500/20 text-indigo-300 border-indigo-500/40',
  design: 'bg-orange-500/20 text-orange-300 border-orange-500/40',
  tooling: 'bg-orange-500/20 text-orange-300 border-orange-500/40',
  tryout: 'bg-purple-500/20 text-purple-300 border-purple-500/40',
  ppap: 'bg-pink-500/20 text-pink-300 border-pink-500/40',
  series: 'bg-green-500/20 text-green-300 border-green-500/40',
  eol: 'bg-red-500/20 text-red-300 border-red-500/40',
}

// Status labels will be localized in component

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------
function fmtDate(d: string | null): string {
  if (!d) return '-'
  return new Date(d).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' })
}

function fmtCurrency(v: number | null): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 }).format(v)
}

// ---------------------------------------------------------------------------
// Component
// ---------------------------------------------------------------------------
export default function ProjectDashboard() {
  const { t } = useTranslation('projectDashboard')
  const [projects, setProjects] = useState<Project[]>([])
  const [loading, setLoading] = useState(true)
  const [statusFilter, setStatusFilter] = useState('')
  const [expandedId, setExpandedId] = useState<string | null>(null)
  const [milestones, setMilestones] = useState<Milestone[]>([])
  const [loadingMilestones, setLoadingMilestones] = useState(false)
  const [loading360, setLoading360] = useState(false)

  // Localized status labels
  const STATUS_LABELS: Record<string, string> = {
    rfq_received: t('statuses.rfq'),
    feasibility: t('statuses.feasibility'),
    quoting: t('statuses.quoting'),
    quoted: t('statuses.quoted'),
    won: t('statuses.won'),
    negotiation: t('statuses.negotiation'),
    design: t('statuses.design'),
    tooling: t('statuses.tooling'),
    tryout: t('statuses.tryout'),
    ppap: t('statuses.ppap'),
    series: t('statuses.series'),
    eol: t('statuses.eol'),
  }

  const statusFilterOptions = [
    { value: '', label: t('filterOptions.allStatuses') },
    { value: 'rfq_received', label: t('statuses.rfq') },
    { value: 'feasibility', label: t('statuses.feasibility') },
    { value: 'quoting', label: t('statuses.quoting') },
    { value: 'quoted', label: t('statuses.quoted') },
    { value: 'won', label: t('statuses.won') },
    { value: 'negotiation', label: t('statuses.negotiation') },
    { value: 'design', label: t('statuses.design') },
    { value: 'tooling', label: t('statuses.tooling') },
    { value: 'tryout', label: t('statuses.tryout') },
    { value: 'ppap', label: t('statuses.ppap') },
    { value: 'series', label: t('statuses.series') },
    { value: 'eol', label: t('statuses.eol') },
  ]

  // Fetch projects
  useEffect(() => {
    let cancelled = false
    setLoading(true)
    const params: Record<string, unknown> = {}
    if (statusFilter) params.status = statusFilter
    lifecycleAPI.projects(params)
      .then((data: unknown) => {
        if (cancelled) return
        const list = Array.isArray(data) ? data : (data as { items?: Project[] })?.items ?? []
        setProjects(list as Project[])
      })
      .catch(() => { if (!cancelled) setProjects([]) })
      .finally(() => { if (!cancelled) setLoading(false) })
    return () => { cancelled = true }
  }, [statusFilter])

  // Fetch milestones when expanding
  useEffect(() => {
    if (!expandedId) { setMilestones([]); return }
    let cancelled = false
    setLoadingMilestones(true)
    lifecycleAPI.milestones(expandedId)
      .then((data: unknown) => {
        if (cancelled) return
        const list = Array.isArray(data) ? data : (data as { items?: Milestone[] })?.items ?? []
        setMilestones(list as Milestone[])
      })
      .catch(() => { if (!cancelled) setMilestones([]) })
      .finally(() => { if (!cancelled) setLoadingMilestones(false) })
    return () => { cancelled = true }
  }, [expandedId])

  // Stats
  const stats: Stats = {
    total: projects.length,
    tooling: projects.filter(p => p.status === 'tooling' || p.status === 'design').length,
    tryout: projects.filter(p => p.status === 'tryout').length,
    series: projects.filter(p => p.status === 'series').length,
  }

  // Vista 360
  const handle360 = () => {
    setLoading360(true)
    lifecycleAPI.projects360()
      .then((data: unknown) => {
        // 360 data could open a modal or log; for now alert summary
        const summary = data && typeof data === 'object' && 'summary' in data
          ? String((data as { summary: string }).summary)
          : JSON.stringify(data).slice(0, 300)
        alert(`Vista 360:\n${summary}`)
      })
      .catch(() => alert('Error al cargar Vista 360'))
      .finally(() => setLoading360(false))
  }

  const toggleExpand = (id: string) => {
    setExpandedId(prev => (prev === id ? null : id))
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div className="flex items-center gap-3">
          <FolderKanban className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">{t('title')}</h1>
        </div>
        <button
          onClick={handle360}
          disabled={loading360}
          className="flex items-center gap-2 px-4 py-2 bg-[#c8a96e] hover:bg-[#b89a5e] text-gray-900 font-semibold rounded-lg transition-colors disabled:opacity-50"
        >
          {loading360 ? <Loader2 size={16} className="animate-spin" /> : <Eye size={16} />}
          {t('view360')}
        </button>
      </div>

      {/* Stats bar */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard label={t('stats.totalProjects')} value={stats.total} icon={FolderKanban} color="text-[#c8a96e]" loading={loading} />
        <StatCard label={t('stats.inTooling')} value={stats.tooling} icon={Target} color="text-orange-400" loading={loading} />
        <StatCard label={t('stats.inTryout')} value={stats.tryout} icon={Clock} color="text-purple-400" loading={loading} />
        <StatCard label={t('stats.inSeries')} value={stats.series} icon={CheckCircle2} color="text-green-400" loading={loading} />
      </div>

      {/* Filter */}
      <div className="flex items-center gap-3">
        <select
          className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200 focus:ring-[#c8a96e] focus:border-[#c8a96e]"
          value={statusFilter}
          onChange={e => setStatusFilter(e.target.value)}
        >
          {statusFilterOptions.map(o => (
            <option key={o.value} value={o.value}>{o.label}</option>
          ))}
        </select>
        <span className="text-sm text-gray-600 dark:text-gray-300">
          {t('projectCount', { count: projects.length })}
        </span>
      </div>

      {/* Loading */}
      {loading && (
        <div className="flex items-center justify-center py-16">
          <Loader2 size={32} className="animate-spin text-[#c8a96e]" />
        </div>
      )}

      {/* Project cards grid */}
      {!loading && projects.length === 0 && (
        <div className="text-center py-16 text-gray-600 dark:text-gray-300">{t('noProjects')}</div>
      )}

      {!loading && projects.length > 0 && (
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
          {projects.map(project => (
            <div key={project.id} className="flex flex-col">
              {/* Card */}
              <div
                className={`bg-gray-800/60 border rounded-lg p-5 cursor-pointer transition-colors hover:border-[#c8a96e]/50 ${
                  expandedId === project.id ? 'border-[#c8a96e]/60' : 'border-gray-700'
                }`}
                onClick={() => toggleExpand(project.id)}
              >
                {/* Top row: name + badges */}
                <div className="flex items-start justify-between gap-2 mb-2">
                  <div className="min-w-0">
                    <h3 className="text-sm font-semibold text-gray-100 truncate">{project.name}</h3>
                    <p className="text-xs text-gray-500 dark:text-gray-400 truncate">{project.customer_name}</p>
                  </div>
                  <div className="flex items-center gap-1.5 shrink-0">
                    <span className={`text-[10px] px-2 py-0.5 rounded-full border font-medium ${STATUS_COLORS[project.status] || STATUS_COLORS.rfq_received}`}>
                      {STATUS_LABELS[project.status] || project.status}
                    </span>
                    {project.priority && (
                      <span className={`text-[10px] px-2 py-0.5 rounded-full border font-medium ${STATUS_COLORS[project.priority] || STATUS_COLORS.rfq_received}`}>
                        {project.priority.toUpperCase()}
                      </span>
                    )}
                  </div>
                </div>

                {/* Progress bar */}
                <div className="mb-3">
                  <div className="flex items-center justify-between text-[10px] text-gray-600 dark:text-gray-300 mb-1">
                    <span>{t('milestones')}</span>
                    <span>
                      {project.milestones_completed}/{project.milestones_total}
                      {project.milestones_total > 0 && (
                        <> ({Math.round((project.milestones_completed / project.milestones_total) * 100)}%)</>
                      )}
                    </span>
                  </div>
                  <div className="w-full bg-gray-700 rounded-full h-1.5">
                    <div
                      className="bg-[#c8a96e] h-1.5 rounded-full transition-all"
                      style={{
                        width: project.milestones_total > 0
                          ? `${(project.milestones_completed / project.milestones_total) * 100}%`
                          : '0%',
                      }}
                    />
                  </div>
                </div>

                {/* Key dates */}
                <div className="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mb-3">
                  <div className="flex items-center gap-1.5 text-gray-500 dark:text-gray-400">
                    <Calendar size={12} className="shrink-0" />
                    <span>{t('dates.sop')}: <span className="text-gray-200">{fmtDate(project.sop_date)}</span></span>
                  </div>
                  <div className="flex items-center gap-1.5 text-gray-500 dark:text-gray-400">
                    <Target size={12} className="shrink-0" />
                    <span className="truncate">
                      {project.next_milestone_name
                        ? `${project.next_milestone_name}: ${fmtDate(project.next_milestone_date)}`
                        : '-'}
                    </span>
                  </div>
                </div>

                {/* Investment & Revenue */}
                <div className="flex items-center justify-between text-xs border-t border-gray-700/50 pt-2">
                  <div className="flex items-center gap-1.5 text-gray-500 dark:text-gray-400">
                    <DollarSign size={12} />
                    <span>{t('financial.inv')}: <span className="text-gray-200">{fmtCurrency(project.investment_eur)}</span></span>
                  </div>
                  <div className="flex items-center gap-1.5 text-gray-500 dark:text-gray-400">
                    <DollarSign size={12} />
                    <span>{t('financial.rev')}: <span className="text-green-400">{fmtCurrency(project.expected_revenue_eur)}</span></span>
                  </div>
                  {expandedId === project.id ? <ChevronUp size={14} className="text-gray-600 dark:text-gray-300" /> : <ChevronDown size={14} className="text-gray-600 dark:text-gray-300" />}
                </div>
              </div>

              {/* Expanded milestones timeline */}
              {expandedId === project.id && (
                <div className="bg-gray-800/40 border border-t-0 border-gray-700 rounded-b-lg px-5 py-4">
                  {loadingMilestones ? (
                    <div className="flex items-center justify-center py-6">
                      <Loader2 size={20} className="animate-spin text-[#c8a96e]" />
                    </div>
                  ) : milestones.length === 0 ? (
                    <p className="text-xs text-gray-600 dark:text-gray-300 text-center py-4">{t('noMilestones')}</p>
                  ) : (
                    <div className="space-y-0">
                      {milestones.map((ms, idx) => (
                        <div key={ms.id} className="flex gap-3">
                          {/* Timeline dot + line */}
                          <div className="flex flex-col items-center">
                            {ms.status === 'completed' ? (
                              <CheckCircle2 size={16} className="text-green-400 shrink-0" />
                            ) : ms.status === 'in_progress' ? (
                              <Loader2 size={16} className="text-blue-400 shrink-0 animate-spin" />
                            ) : (
                              <Circle size={16} className="text-gray-600 shrink-0" />
                            )}
                            {idx < milestones.length - 1 && (
                              <div className={`w-px flex-1 min-h-[24px] ${
                                ms.status === 'completed' ? 'bg-green-500/40' : 'bg-gray-700'
                              }`} />
                            )}
                          </div>
                          {/* Content */}
                          <div className="pb-4 min-w-0">
                            <p className="text-sm font-medium text-gray-200 leading-tight">{ms.name}</p>
                            <div className="flex flex-wrap gap-x-4 gap-y-0.5 mt-1 text-[11px] text-gray-600 dark:text-gray-300">
                              <span>{t('dates.planned')}: {fmtDate(ms.planned_date)}</span>
                              {ms.actual_date && (
                                <span className="text-green-400">{t('dates.actual')}: {fmtDate(ms.actual_date)}</span>
                              )}
                              {ms.responsible && (
                                <span className="text-gray-500 dark:text-gray-400">{ms.responsible}</span>
                              )}
                            </div>
                          </div>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              )}
            </div>
          ))}
        </div>
      )}
    </div>
  )
}

// ---------------------------------------------------------------------------
// StatCard
// ---------------------------------------------------------------------------
interface StatCardProps {
  label: string
  value: number
  icon: LucideIcon
  color: string
  loading: boolean
}

function StatCard({ label, value, icon: Icon, color, loading }: StatCardProps) {
  return (
    <div className="bg-gray-800/60 border border-gray-700 rounded-lg p-4">
      <div className="flex items-center gap-3">
        <Icon size={22} className={color} />
        <div>
          <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
          {loading ? (
            <div className="h-6 w-10 bg-gray-700 rounded animate-pulse mt-0.5" />
          ) : (
            <p className="text-xl font-bold text-gray-100">{value}</p>
          )}
        </div>
      </div>
    </div>
  )
}
