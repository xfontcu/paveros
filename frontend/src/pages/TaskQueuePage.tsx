/**
 * TaskQueuePage - PaverBD
 * Cola de tareas del operario: pendientes, en curso, completadas.
 * Filosofia "3 botones": las tareas vienen pre-cargadas, el operario solo Inicia / Completa.
 * Mobile-first (tablets en planta).
 */
import { useState, useEffect, useCallback, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { ClipboardList, Play, CheckCircle, Clock, AlertCircle } from 'lucide-react'
import { lifecycleAPI } from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import clsx from 'clsx'

// ---------- Types ----------

type TaskStatus = 'pending' | 'in_progress' | 'completed'
type SourceType = 'manufacturing_order' | 'maintenance' | 'quality_check' | 'tryout'

interface TaskItem {
  id: string
  task_code: string
  title: string
  source_type: SourceType
  priority: number
  status: TaskStatus
  due_date: string | null
  estimated_minutes: number | null
  actual_minutes: number | null
  result: string | null
  started_at: string | null
  completed_at: string | null
  assigned_to: string
  department_id: number | null
  [key: string]: unknown
}

// ---------- Config ----------

// TAB_CONFIG will be populated with t() in component render
const getTabs = (t: any): { key: TaskStatus; label: string }[] => [
  { key: 'pending', label: t('taskQueuePage.pending') },
  { key: 'in_progress', label: t('taskQueuePage.inProgress') },
  { key: 'completed', label: t('taskQueuePage.completed') },
]

const getPriorityConfig = (t: any): Record<number, { label: string; bg: string; text: string; border: string }> => ({
  1: { label: t('taskQueuePage.critica'), bg: 'bg-red-100', text: 'text-red-700', border: 'border-l-red-500' },
  2: { label: t('taskQueuePage.alta'), bg: 'bg-orange-100', text: 'text-orange-700', border: 'border-l-orange-500' },
  3: { label: t('taskQueuePage.normal'), bg: 'bg-blue-100', text: 'text-blue-700', border: 'border-l-blue-500' },
  4: { label: t('taskQueuePage.baja'), bg: 'bg-gray-100', text: 'text-gray-600', border: 'border-l-gray-400' },
})

const getSourceConfig = (t: any): Record<SourceType, { label: string; bg: string; text: string }> => ({
  manufacturing_order: { label: t('taskQueuePage.manufacturing_order'), bg: 'bg-indigo-100', text: 'text-indigo-700' },
  maintenance: { label: t('taskQueuePage.maintenance'), bg: 'bg-amber-100', text: 'text-amber-700' },
  quality_check: { label: t('taskQueuePage.calidad'), bg: 'bg-emerald-100', text: 'text-emerald-700' },
  tryout: { label: t('taskQueuePage.tryout'), bg: 'bg-purple-100', text: 'text-purple-700' },
})

// ---------- Helpers ----------

function dueDateInfo(due: string | null, t: any): { label: string; color: string } {
  if (!due) return { label: t('taskQueuePage.dueDateNoDays'), color: 'text-gray-400' }
  const now = new Date()
  now.setHours(0, 0, 0, 0)
  const d = new Date(due)
  d.setHours(0, 0, 0, 0)
  const diff = d.getTime() - now.getTime()
  const days = Math.round(diff / 86_400_000)
  if (days < 0) return { label: `${t('taskQueuePage.dueDateExpired')} (${Math.abs(days)}d)`, color: 'text-red-600 font-semibold' }
  if (days === 0) return { label: t('taskQueuePage.dueDateToday'), color: 'text-orange-600 font-semibold' }
  return { label: `${days}${t('taskQueuePage.dueDateXDays')}`, color: 'text-green-600' }
}

function formatMinutes(min: number | null): string {
  if (min == null) return '-'
  if (min < 60) return `${min} min`
  const h = Math.floor(min / 60)
  const m = min % 60
  return m > 0 ? `${h}h ${m}m` : `${h}h`
}

function elapsedSince(iso: string | null): string {
  if (!iso) return ''
  const diff = Date.now() - new Date(iso).getTime()
  const totalMin = Math.floor(diff / 60_000)
  if (totalMin < 1) return '< 1 min'
  if (totalMin < 60) return `${totalMin} min`
  const h = Math.floor(totalMin / 60)
  const m = totalMin % 60
  return m > 0 ? `${h}h ${m}m` : `${h}h`
}

// ---------- Component ----------

export default function TaskQueuePage() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [tasks, setTasks] = useState<TaskItem[]>([])
  const [loading, setLoading] = useState(true)
  const [activeTab, setActiveTab] = useState<TaskStatus>('pending')
  const [actionLoading, setActionLoading] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  // auto-refresh elapsed time for in_progress tasks
  const [, setTick] = useState(0)

  const fetchTasks = useCallback(async () => {
    try {
      setError(null)
      const data = await lifecycleAPI.taskQueue({
        assigned_to: user?.staff_id,
      })
      setTasks(Array.isArray(data) ? data : data.items ?? [])
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Error al cargar tareas'
      setError(msg)
    } finally {
      setLoading(false)
    }
  }, [user?.staff_id])

  useEffect(() => {
    fetchTasks()
  }, [fetchTasks])

  // refresh elapsed time every 30s for in_progress tasks
  useEffect(() => {
    const iv = setInterval(() => setTick(t => t + 1), 30_000)
    return () => clearInterval(iv)
  }, [])

  // ---------- Actions ----------

  const handleStart = async (taskId: string) => {
    setActionLoading(taskId)
    try {
      await lifecycleAPI.startTask(taskId)
      await fetchTasks()
      setActiveTab('in_progress')
    } catch {
      setError('No se pudo iniciar la tarea')
    } finally {
      setActionLoading(null)
    }
  }

  const handleComplete = async (taskId: string) => {
    setActionLoading(taskId)
    try {
      await lifecycleAPI.completeTask(taskId, 'ok')
      await fetchTasks()
      setActiveTab('completed')
    } catch {
      setError('No se pudo completar la tarea')
    } finally {
      setActionLoading(null)
    }
  }

  // ---------- Derived ----------

  const filtered = useMemo(
    () => tasks.filter(t => t.status === activeTab),
    [tasks, activeTab],
  )

  const stats = useMemo(() => {
    const today = new Date().toISOString().slice(0, 10)
    const completedToday = tasks.filter(
      t => t.status === 'completed' && t.completed_at?.slice(0, 10) === today,
    )
    const avgMin =
      completedToday.length > 0
        ? Math.round(
            completedToday.reduce((s, t) => s + (t.actual_minutes ?? 0), 0) /
              completedToday.length,
          )
        : 0
    return {
      pending: tasks.filter(t => t.status === 'pending').length,
      in_progress: tasks.filter(t => t.status === 'in_progress').length,
      completedToday: completedToday.length,
      avgMinutes: avgMin,
    }
  }, [tasks])

  // ---------- Render ----------

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="animate-spin rounded-full h-10 w-10 border-b-2 border-blue-600" />
      </div>
    )
  }

  return (
    <div className="max-w-2xl mx-auto px-4 py-6 space-y-5">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ClipboardList className="w-7 h-7 text-blue-600" />
        <h1 className="text-2xl font-bold text-gray-900">{t('taskQueue.title')}</h1>
      </div>

      {/* Summary Stats */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        <StatCard label={t('taskQueuePage.pending')} value={stats.pending} color="text-gray-700" bg="bg-gray-50" />
        <StatCard label={t('taskQueuePage.inProgress')} value={stats.in_progress} color="text-orange-700" bg="bg-orange-50" />
        <StatCard label={t('taskQueuePage.todayCompleted')} value={stats.completedToday} color="text-green-700" bg="bg-green-50" />
        <StatCard
          label={t('taskQueuePage.avgTime')}
          value={stats.avgMinutes > 0 ? formatMinutes(stats.avgMinutes) : '-'}
          color="text-blue-700"
          bg="bg-blue-50"
        />
      </div>

      {/* Error banner */}
      {error && (
        <div className="flex items-center gap-2 bg-red-50 border border-red-200 text-red-700 px-4 py-2 rounded-lg text-sm">
          <AlertCircle className="w-4 h-4 flex-shrink-0" />
          {error}
        </div>
      )}

      {/* Tabs */}
      <div className="flex border-b border-gray-200">
        {getTabs(t).map(tab => {
          const count = tasks.filter(t => t.status === tab.key).length
          return (
            <button
              key={tab.key}
              onClick={() => setActiveTab(tab.key)}
              className={clsx(
                'flex-1 py-3 text-sm font-medium text-center border-b-2 transition-colors',
                activeTab === tab.key
                  ? 'border-blue-600 text-blue-600'
                  : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700',
              )}
            >
              {tab.label}
              {count > 0 && (
                <span
                  className={clsx(
                    'ml-1.5 inline-flex items-center justify-center px-2 py-0.5 rounded-full text-xs font-semibold',
                    activeTab === tab.key ? 'bg-blue-100 text-blue-700' : 'bg-gray-100 text-gray-600',
                  )}
                >
                  {count}
                </span>
              )}
            </button>
          )
        })}
      </div>

      {/* Task List */}
      {filtered.length === 0 ? (
        <div className="text-center text-gray-500 dark:text-gray-400 py-16 text-sm">
          {activeTab === 'pending' ? t('taskQueuePage.noTasksPending') : activeTab === 'in_progress' ? t('taskQueuePage.noTasksInProgress') : t('taskQueuePage.noTasksCompleted')}
        </div>
      ) : (
        <ul className="space-y-3">
          {filtered.map(task => (
            <TaskCard
              key={task.id}
              task={task}
              loading={actionLoading === task.id}
              onStart={handleStart}
              onComplete={handleComplete}
              t={t}
              priorityConfig={getPriorityConfig(t)}
              sourceConfig={getSourceConfig(t)}
            />
          ))}
        </ul>
      )}
    </div>
  )
}

// ---------- Sub-components ----------

function StatCard({
  label,
  value,
  color,
  bg,
}: {
  label: string
  value: number | string
  color: string
  bg: string
}) {
  return (
    <div className={clsx('rounded-lg px-4 py-3', bg)}>
      <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      <p className={clsx('text-xl font-bold', color)}>{value}</p>
    </div>
  )
}

function TaskCard({
  task,
  loading,
  onStart,
  onComplete,
  t,
  priorityConfig,
  sourceConfig,
}: {
  task: TaskItem
  loading: boolean
  onStart: (id: string) => void
  onComplete: (id: string) => void
  t: any
  priorityConfig: Record<number, { label: string; bg: string; text: string; border: string }>
  sourceConfig: Record<SourceType, { label: string; bg: string; text: string }>
}) {
  const prio = priorityConfig[task.priority] ?? priorityConfig[3]
  const source = sourceConfig[task.source_type] ?? sourceConfig.manufacturing_order
  const due = dueDateInfo(task.due_date, t)

  return (
    <li
      className={clsx(
        'bg-white rounded-lg shadow-sm border border-gray-200 border-l-4 p-4',
        prio.border,
      )}
    >
      {/* Top row: code + source badge */}
      <div className="flex items-start justify-between gap-2 mb-2">
        <div className="min-w-0">
          <p className="text-xs text-gray-500 dark:text-gray-400 font-mono">{task.task_code}</p>
          <p className="font-semibold text-gray-900 leading-snug">{task.title}</p>
        </div>
        <span
          className={clsx(
            'flex-shrink-0 text-xs font-medium px-2 py-0.5 rounded-full',
            source.bg,
            source.text,
          )}
        >
          {source.label}
        </span>
      </div>

      {/* Meta row */}
      <div className="flex flex-wrap items-center gap-3 text-xs text-gray-600 dark:text-gray-300 mb-3">
        {/* Priority */}
        <span className={clsx('px-2 py-0.5 rounded-full text-xs font-medium', prio.bg, prio.text)}>
          {prio.label}
        </span>
        {/* Due date */}
        <span className={clsx('flex items-center gap-1', due.color)}>
          <Clock className="w-3.5 h-3.5" />
          {due.label}
        </span>
        {/* Estimated minutes */}
        {task.estimated_minutes != null && (
          <span className="text-gray-500 dark:text-gray-400">
            {t('taskQueuePage.estimated')} {formatMinutes(task.estimated_minutes)}
          </span>
        )}
      </div>

      {/* Actions */}
      {task.status === 'pending' && (
        <button
          onClick={() => onStart(task.id)}
          disabled={loading}
          className={clsx(
            'w-full flex items-center justify-center gap-2 py-2.5 rounded-lg text-sm font-semibold transition-colors',
            loading
              ? 'bg-gray-200 text-gray-500 dark:text-gray-400 cursor-not-allowed'
              : 'bg-green-600 hover:bg-green-700 text-white active:bg-green-800',
          )}
        >
          <Play className="w-4 h-4" />
          {loading ? t('taskQueuePage.starting') : t('taskQueuePage.start')}
        </button>
      )}

      {task.status === 'in_progress' && (
        <div className="flex items-center gap-3">
          <span className="flex items-center gap-1 text-xs text-orange-600 font-medium">
            <Clock className="w-3.5 h-3.5 animate-pulse" />
            {elapsedSince(task.started_at)}
          </span>
          <button
            onClick={() => onComplete(task.id)}
            disabled={loading}
            className={clsx(
              'flex-1 flex items-center justify-center gap-2 py-2.5 rounded-lg text-sm font-semibold transition-colors',
              loading
                ? 'bg-gray-200 text-gray-500 dark:text-gray-400 cursor-not-allowed'
                : 'bg-blue-600 hover:bg-blue-700 text-white active:bg-blue-800',
            )}
          >
            <CheckCircle className="w-4 h-4" />
            {loading ? t('taskQueuePage.completing') : t('taskQueuePage.completingTask')}
          </button>
        </div>
      )}

      {task.status === 'completed' && (
        <div className="flex items-center justify-between text-xs">
          <span className="inline-flex items-center gap-1 px-2 py-1 rounded-full bg-green-100 text-green-700 font-medium">
            <CheckCircle className="w-3.5 h-3.5" />
            {task.result ?? 'ok'}
          </span>
          {task.actual_minutes != null && (
            <span className="text-gray-500 dark:text-gray-400">
              {formatMinutes(task.actual_minutes)}
            </span>
          )}
        </div>
      )}
    </li>
  )
}
