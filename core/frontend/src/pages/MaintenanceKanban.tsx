/**
 * MaintenanceKanban - PaverBD
 * Tablero Kanban de mantenimiento por secciones: Troqueles, Prensas, Desengrase, CMM.
 * 5 columnas: Pendiente, Programado, En Ejecución, Verificación, Completado.
 * Tarjetas coloreadas por tipo: verde=preventivo, rojo=correctivo, amarillo=predictivo.
 */
import { useState, useMemo, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'
import {
  Wrench, Settings, Droplets, Crosshair, Filter,
  AlertTriangle, Clock, Users, RefreshCw,
  GripVertical, ArrowRight,
} from 'lucide-react'
import {
  useMaintenanceKanbanBoard,
  useMaintenanceKanbanAlerts,
  useMaintenanceKanbanTechWorkload,
  useMaintenanceKanbanReorder,
} from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'

// ---- Types ----
interface WOCard {
  wo_id: string
  wo_number: string
  company_id?: number
  maintenance_section: string
  maintenance_type: string
  task_type: string
  status: string
  priority: number
  die_name: string | null
  machine_name: string | null
  technician_name: string | null
  technician_id: string | null
  scheduled_date: string | null
  estimated_minutes: number | null
  actual_minutes: number | null
  description: string
}

interface AlertItem {
  schedule_id: string
  schedule_code: string
  description: string
  section: string
  target_name: string
  urgency_level: string
  pct_used: number
}

interface TechWorkload {
  technician_id: string
  technician_name: string
  total_tasks: number
  total_estimated_minutes: number
  tasks_today: number
  minutes_today: number
}

// ---- Section tabs config ----
const SECTIONS = [
  { key: 'troqueles', icon: Wrench, color: 'blue' },
  { key: 'prensas', icon: Settings, color: 'purple' },
  { key: 'desengrase', icon: Droplets, color: 'teal' },
  { key: 'cmm', icon: Crosshair, color: 'orange' },
] as const

// ---- Kanban columns ----
const COLUMNS = [
  { key: 'pending', labelKey: 'maintKanban.pending', color: 'bg-gray-100', dotColor: 'bg-gray-400' },
  { key: 'assigned', labelKey: 'maintKanban.scheduled', color: 'bg-blue-50', dotColor: 'bg-blue-400' },
  { key: 'in_progress', labelKey: 'maintKanban.inProgress', color: 'bg-yellow-50', dotColor: 'bg-yellow-500' },
  { key: 'on_hold', labelKey: 'maintKanban.verification', color: 'bg-purple-50', dotColor: 'bg-purple-400' },
  { key: 'completed', labelKey: 'maintKanban.completed', color: 'bg-green-50', dotColor: 'bg-green-400' },
] as const

const TASK_TYPE_COLORS: Record<string, string> = {
  preventivo: 'border-l-green-500 bg-green-50/50',
  correctivo: 'border-l-red-500 bg-red-50/50',
  predictivo: 'border-l-yellow-500 bg-yellow-50/50',
}

const PRIORITY_BADGES: Record<number, { label: string; cls: string }> = {
  1: { label: 'P1', cls: 'bg-red-600 text-white' },
  2: { label: 'P2', cls: 'bg-orange-500 text-white' },
  3: { label: 'P3', cls: 'bg-blue-500 text-white' },
  4: { label: 'P4', cls: 'bg-gray-400 text-white' },
  5: { label: 'P5', cls: 'bg-gray-300 text-gray-700' },
}

export default function MaintenanceKanban() {
  const { t } = useTranslation()
  const [activeSection, setActiveSection] = useState<string>('troqueles')
  const [techFilter, setTechFilter] = useState('')
  const [priorityFilter, setPriorityFilter] = useState('')
  const [dateFrom, setDateFrom] = useState('')
  const [dateTo, setDateTo] = useState('')
  const [showFilters, setShowFilters] = useState(false)
  const [showWorkload, setShowWorkload] = useState(true)

  const boardParams = useMemo(() => {
    const p: Record<string, unknown> = { section: activeSection }
    if (techFilter) p.technician_id = techFilter
    if (priorityFilter) p.priority = Number(priorityFilter)
    if (dateFrom) p.date_from = dateFrom
    if (dateTo) p.date_to = dateTo
    return p
  }, [activeSection, techFilter, priorityFilter, dateFrom, dateTo])

  const { user } = useAuth()
  const currentCompanyId = (user as { company_id?: number } | null)?.company_id
  const { data: boardData, isLoading: boardLoading, refetch: refetchBoard } = useMaintenanceKanbanBoard(boardParams)
  const { data: alertsData } = useMaintenanceKanbanAlerts()
  const { data: workloadData } = useMaintenanceKanbanTechWorkload()
  const reorderMutation = useMaintenanceKanbanReorder()

  const columns = boardData?.columns || {}
  const alerts: AlertItem[] = alertsData?.alerts || []
  const technicians: TechWorkload[] = workloadData?.technicians || []
  const overdueCount = alertsData?.overdue || 0
  const criticalCount = alertsData?.critical || 0

  const handleMoveCard = useCallback((woId: string, newStatus: string) => {
    reorderMutation.mutate({ wo_id: woId, new_status: newStatus }, {
      onSuccess: () => refetchBoard(),
    })
  }, [reorderMutation, refetchBoard])

  return (
    <div className="h-full flex flex-col">
      {/* Alert banner */}
      {(overdueCount > 0 || criticalCount > 0) && (
        <div className="bg-red-50 border-b border-red-200 px-4 py-2 flex items-center gap-2 text-sm">
          <AlertTriangle className="w-4 h-4 text-red-600 flex-shrink-0" />
          <span className="text-red-800 font-medium">
            {overdueCount > 0 && `${overdueCount} ${t('maintKanban.overdue', 'vencidas')}`}
            {overdueCount > 0 && criticalCount > 0 && ' / '}
            {criticalCount > 0 && `${criticalCount} ${t('maintKanban.critical', 'críticas')}`}
          </span>
          <span className="text-red-600">
            {t('maintKanban.schedulesNeedAttention', '- programaciones requieren atención inmediata')}
          </span>
        </div>
      )}

      {/* Section tabs */}
      <div className="bg-white border-b px-4 pt-3 flex items-center gap-1">
        {SECTIONS.map(sec => {
          const Icon = sec.icon
          const isActive = activeSection === sec.key
          return (
            <button
              key={sec.key}
              onClick={() => setActiveSection(sec.key)}
              className={clsx(
                'flex items-center gap-2 px-4 py-2 rounded-t-lg text-sm font-medium transition-colors',
                isActive
                  ? 'bg-paver-blue text-white'
                  : 'bg-gray-100 text-gray-600 hover:bg-gray-200',
              )}
            >
              <Icon className="w-4 h-4" />
              {t(`maintKanban.section.${sec.key}`, sec.key.charAt(0).toUpperCase() + sec.key.slice(1))}
            </button>
          )
        })}

        <div className="flex-1" />

        {/* Toolbar */}
        <button
          onClick={() => setShowFilters(!showFilters)}
          className={clsx(
            'p-2 rounded-lg text-sm',
            showFilters ? 'bg-paver-blue text-white' : 'text-gray-600 dark:text-gray-300 hover:bg-gray-100',
          )}
          title={t('maintKanban.filters', 'Filtros')}
        >
          <Filter className="w-4 h-4" />
        </button>
        <button
          onClick={() => setShowWorkload(!showWorkload)}
          className={clsx(
            'p-2 rounded-lg text-sm',
            showWorkload ? 'bg-paver-blue text-white' : 'text-gray-600 dark:text-gray-300 hover:bg-gray-100',
          )}
          title={t('maintKanban.workload', 'Carga Tecnicos')}
        >
          <Users className="w-4 h-4" />
        </button>
        <button
          onClick={() => refetchBoard()}
          className="p-2 rounded-lg text-gray-600 dark:text-gray-300 hover:bg-gray-100"
          title={t('common.refresh', 'Refrescar')}
        >
          <RefreshCw className="w-4 h-4" />
        </button>
      </div>

      {/* Filters bar */}
      {showFilters && (
        <div className="bg-gray-50 border-b px-4 py-2 flex items-center gap-3 text-sm">
          <select
            value={techFilter}
            onChange={e => setTechFilter(e.target.value)}
            className="border rounded px-2 py-1 text-sm bg-white"
          >
            <option value="">{t('maintKanban.allTechnicians', 'Todos los técnicos')}</option>
            {technicians.map(tech => (
              <option key={tech.technician_id} value={tech.technician_id}>
                {tech.technician_name}
              </option>
            ))}
          </select>
          <select
            value={priorityFilter}
            onChange={e => setPriorityFilter(e.target.value)}
            className="border rounded px-2 py-1 text-sm bg-white"
          >
            <option value="">{t('maintKanban.allPriorities', 'Todas prioridades')}</option>
            <option value="1">P1 - {t('maintKanban.critical', 'Crítica')}</option>
            <option value="2">P2 - {t('maintKanban.high', 'Alta')}</option>
            <option value="3">P3 - {t('maintKanban.medium', 'Media')}</option>
            <option value="4">P4 - {t('maintKanban.low', 'Baja')}</option>
          </select>
          <input
            type="date"
            value={dateFrom}
            onChange={e => setDateFrom(e.target.value)}
            className="border rounded px-2 py-1 text-sm bg-white"
            placeholder={t('maintKanban.from', 'Desde')}
          />
          <input
            type="date"
            value={dateTo}
            onChange={e => setDateTo(e.target.value)}
            className="border rounded px-2 py-1 text-sm bg-white"
            placeholder={t('maintKanban.to', 'Hasta')}
          />
          {(techFilter || priorityFilter || dateFrom || dateTo) && (
            <button
              onClick={() => { setTechFilter(''); setPriorityFilter(''); setDateFrom(''); setDateTo('') }}
              className="text-xs text-gray-600 dark:text-gray-300 underline hover:text-gray-700"
            >
              {t('maintKanban.clearFilters', 'Limpiar filtros')}
            </button>
          )}
        </div>
      )}

      {/* Main content area */}
      <div className="flex-1 flex overflow-hidden">
        {/* Kanban columns */}
        <div className="flex-1 flex gap-3 p-4 overflow-x-auto">
          {boardLoading ? (
            <div className="flex-1 flex items-center justify-center">
              <div className="animate-spin h-8 w-8 border-4 border-paver-blue border-t-transparent rounded-full" />
            </div>
          ) : (
            COLUMNS.map(col => {
              const cards: WOCard[] = (columns[col.key] || []).filter((c: WOCard) => !c.company_id || c.company_id === currentCompanyId)
              return (
                <div
                  key={col.key}
                  className={clsx('flex flex-col w-64 min-w-[16rem] rounded-lg', col.color)}
                >
                  {/* Column header */}
                  <div className="px-3 py-2 flex items-center gap-2 border-b border-gray-200/50">
                    <div className={clsx('w-2.5 h-2.5 rounded-full', col.dotColor)} />
                    <span className="text-sm font-semibold text-gray-700">
                      {t(col.labelKey)}
                    </span>
                    <span className="ml-auto text-xs font-medium text-gray-500 dark:text-gray-400 bg-white/80 rounded-full px-2 py-0.5">
                      {cards.length}
                    </span>
                  </div>

                  {/* Cards */}
                  <div className="flex-1 overflow-y-auto p-2 space-y-2">
                    {cards.map(card => (
                      <KanbanCard key={card.wo_id} card={card} onMove={handleMoveCard} currentCol={col.key} />
                    ))}
                    {cards.length === 0 && (
                      <div className="text-center text-xs text-gray-500 dark:text-gray-400 py-8">
                        {t('maintKanban.empty', 'Sin tareas')}
                      </div>
                    )}
                  </div>
                </div>
              )
            })
          )}
        </div>

        {/* Right sidebar: technician workload */}
        {showWorkload && (
          <div className="w-64 border-l bg-white p-3 overflow-y-auto flex-shrink-0">
            <h3 className="text-sm font-semibold text-gray-700 mb-3 flex items-center gap-2">
              <Users className="w-4 h-4" />
              {t('maintKanban.technicianWorkload', 'Carga Tecnicos')}
            </h3>
            {technicians.length === 0 ? (
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('maintKanban.noTechnicians', 'Sin técnicos asignados')}</p>
            ) : (
              <div className="space-y-3">
                {technicians.map(tech => {
                  const loadPct = tech.total_estimated_minutes > 0
                    ? Math.min(100, Math.round(tech.total_estimated_minutes / 480 * 100))
                    : 0
                  return (
                    <div key={tech.technician_id} className="bg-gray-50 rounded-lg p-2">
                      <div className="flex items-center justify-between mb-1">
                        <span className="text-xs font-medium text-gray-700 truncate">
                          {tech.technician_name}
                        </span>
                        <span className="text-xs text-gray-600 dark:text-gray-300">{tech.total_tasks} {t('maintKanban.tasks')}</span>
                      </div>
                      <div className="w-full bg-gray-200 rounded-full h-1.5 mb-1">
                        <div
                          className={clsx(
                            'h-1.5 rounded-full transition-all',
                            loadPct > 90 ? 'bg-red-500' : loadPct > 70 ? 'bg-yellow-500' : 'bg-green-500',
                          )}
                          style={{ width: `${loadPct}%` }}
                        />
                      </div>
                      <div className="flex justify-between text-[10px] text-gray-500 dark:text-gray-400">
                        <span>{Math.round(tech.total_estimated_minutes / 60)}h {t('maintKanban.total')}</span>
                        <span>{tech.tasks_today} {t('maintKanban.today')} ({Math.round(tech.minutes_today / 60)}h)</span>
                      </div>
                    </div>
                  )
                })}
              </div>
            )}

            {/* Alerts summary in sidebar */}
            {alerts.length > 0 && (
              <div className="mt-4">
                <h3 className="text-sm font-semibold text-gray-700 mb-2 flex items-center gap-2">
                  <AlertTriangle className="w-4 h-4 text-amber-500" />
                  {t('maintKanban.alertsSummary', 'Alertas')}
                </h3>
                <div className="space-y-1.5">
                  {alerts.slice(0, 5).map(alert => (
                    <div
                      key={alert.schedule_id}
                      className={clsx(
                        'text-xs p-1.5 rounded border-l-2',
                        alert.urgency_level === 'overdue' && 'border-l-red-500 bg-red-50',
                        alert.urgency_level === 'critical' && 'border-l-orange-500 bg-orange-50',
                        alert.urgency_level === 'warning' && 'border-l-yellow-500 bg-yellow-50',
                      )}
                    >
                      <div className="font-medium text-gray-700 truncate">{alert.target_name}</div>
                      <div className="text-gray-600 dark:text-gray-300 truncate">{alert.description}</div>
                      <div className="text-gray-500 dark:text-gray-400">{Math.round(alert.pct_used)}%</div>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  )
}

// ---- Card Component ----
function KanbanCard({
  card,
  onMove,
  currentCol,
}: {
  card: WOCard
  onMove: (woId: string, newStatus: string) => void
  currentCol: string
}) {
  const { t } = useTranslation()
  const [showActions, setShowActions] = useState(false)
  const typeColor = TASK_TYPE_COLORS[card.task_type] || 'border-l-gray-400 bg-gray-50/50'
  const priorityBadge = PRIORITY_BADGES[card.priority] || PRIORITY_BADGES[3]

  const nextStatuses: Record<string, string[]> = {
    draft: ['pending'],
    pending: ['assigned'],
    assigned: ['in_progress'],
    in_progress: ['on_hold', 'completed'],
    on_hold: ['in_progress', 'completed'],
  }
  const possibleMoves = nextStatuses[currentCol] || []

  const statusLabel: Record<string, string> = {
    pending: t('maintKanban.pending', 'Pendiente'),
    assigned: t('maintKanban.scheduled', 'Programado'),
    in_progress: t('maintKanban.inProgress', 'En Ejecución'),
    on_hold: t('maintKanban.verification', 'Verificación'),
    completed: t('maintKanban.completed', 'Completado'),
  }

  return (
    <div
      className={clsx(
        'border-l-4 rounded-lg shadow-sm bg-white p-2.5 cursor-pointer hover:shadow-md transition-shadow',
        typeColor,
      )}
      onClick={() => setShowActions(!showActions)}
    >
      {/* Header */}
      <div className="flex items-center gap-1.5 mb-1">
        <GripVertical className="w-3 h-3 text-gray-300 flex-shrink-0" />
        <span className="text-xs font-mono font-bold text-gray-700">{card.wo_number}</span>
        <span className={clsx('text-[9px] px-1.5 py-0.5 rounded-full font-bold ml-auto', priorityBadge.cls)}>
          {priorityBadge.label}
        </span>
      </div>

      {/* Description */}
      <p className="text-xs text-gray-600 line-clamp-2 mb-1.5">{card.description}</p>

      {/* Machine / Die */}
      {(card.machine_name || card.die_name) && (
        <div className="flex items-center gap-1 text-[10px] text-gray-600 dark:text-gray-300 mb-1">
          {card.machine_name && <span className="bg-gray-100 px-1.5 py-0.5 rounded">{card.machine_name}</span>}
          {card.die_name && <span className="bg-gray-100 px-1.5 py-0.5 rounded">{card.die_name}</span>}
        </div>
      )}

      {/* Footer */}
      <div className="flex items-center justify-between text-[10px] text-gray-500 dark:text-gray-400">
        <span>{card.technician_name || t('maintKanban.unassigned', 'Sin asignar')}</span>
        {card.estimated_minutes && (
          <span className="flex items-center gap-0.5">
            <Clock className="w-3 h-3" />
            {card.estimated_minutes}min
          </span>
        )}
      </div>

      {/* Task type badge */}
      <div className="mt-1">
        <span className={clsx(
          'text-[9px] px-1.5 py-0.5 rounded-full font-medium',
          card.task_type === 'preventivo' && 'bg-green-100 text-green-700',
          card.task_type === 'correctivo' && 'bg-red-100 text-red-700',
          card.task_type === 'predictivo' && 'bg-yellow-100 text-yellow-700',
        )}>
          {card.task_type}
        </span>
      </div>

      {/* Quick actions */}
      {showActions && possibleMoves.length > 0 && (
        <div className="mt-2 pt-2 border-t border-gray-100 flex flex-wrap gap-1">
          {possibleMoves.map(st => (
            <button
              key={st}
              onClick={e => { e.stopPropagation(); onMove(card.wo_id, st) }}
              className="flex items-center gap-0.5 text-[10px] px-2 py-1 rounded bg-paver-blue/10 text-paver-blue hover:bg-paver-blue/20 transition-colors"
            >
              <ArrowRight className="w-3 h-3" />
              {statusLabel[st] || st}
            </button>
          ))}
        </div>
      )}
    </div>
  )
}
