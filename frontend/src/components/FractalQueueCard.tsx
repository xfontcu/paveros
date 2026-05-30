/**
 * FractalQueueCard — Card reutilizable para tareas de la cola Nexus
 * Muestra prioridad, status, edad y tipo de tarea.
 * Sprint 3 ERS Fractal 4.0
 */
// React 18 implicit
import { Clock, AlertTriangle, CheckCircle, Loader, User, Cpu } from 'lucide-react'

export interface NexusTask {
  id: string
  task_type: string
  priority: number
  status: string
  assigned_to?: string
  machine_id?: string
  age_minutes?: number
  created_at?: string
  department_name?: string
  company_name?: string
}

interface FractalQueueCardProps {
  task: NexusTask
  onClick?: (task: NexusTask) => void
  compact?: boolean
}

function priorityColor(p: number): string {
  if (p >= 80) return 'border-red-400 bg-red-50'
  if (p >= 60) return 'border-orange-400 bg-orange-50'
  if (p >= 40) return 'border-yellow-400 bg-yellow-50'
  return 'border-gray-200 bg-white'
}

function priorityBadge(p: number): string {
  if (p >= 80) return 'bg-red-100 text-red-700'
  if (p >= 60) return 'bg-orange-100 text-orange-700'
  if (p >= 40) return 'bg-yellow-100 text-yellow-700'
  return 'bg-gray-100 text-gray-600'
}

function StatusIcon({ status }: { status: string }) {
  switch (status) {
    case 'pending':
      return <Clock size={14} className="text-yellow-500" />
    case 'assigned':
      return <Loader size={14} className="text-blue-500 animate-spin" />
    case 'done':
    case 'completed':
      return <CheckCircle size={14} className="text-green-500" />
    case 'overdue':
      return <AlertTriangle size={14} className="text-red-500" />
    default:
      return <Clock size={14} className="text-gray-500 dark:text-gray-400" />
  }
}

function fmtAge(minutes?: number): string {
  if (minutes == null) return '-'
  if (minutes < 60) return `${minutes}m`
  const h = Math.floor(minutes / 60)
  const m = minutes % 60
  return m > 0 ? `${h}h ${m}m` : `${h}h`
}

export default function FractalQueueCard({ task, onClick, compact = false }: FractalQueueCardProps) {
  return (
    <div
      role={onClick ? 'button' : undefined}
      tabIndex={onClick ? 0 : undefined}
      onClick={() => onClick?.(task)}
      onKeyDown={e => e.key === 'Enter' && onClick?.(task)}
      className={`
        border rounded-lg p-3 cursor-pointer transition-all
        hover:shadow-md hover:-translate-y-0.5
        ${priorityColor(task.priority)}
        ${compact ? 'text-xs' : 'text-sm'}
      `}
    >
      {/* Cabecera: tipo + prioridad */}
      <div className="flex items-center justify-between gap-2 mb-1.5">
        <span className="font-semibold text-gray-800 truncate">{task.task_type}</span>
        <span className={`px-1.5 py-0.5 rounded text-xs font-bold ${priorityBadge(task.priority)}`}>
          P{task.priority}
        </span>
      </div>

      {/* Status y edad */}
      <div className="flex items-center gap-3 text-gray-600 dark:text-gray-300">
        <span className="flex items-center gap-1">
          <StatusIcon status={task.status} />
          <span className="capitalize">{task.status}</span>
        </span>
        <span className="flex items-center gap-1">
          <Clock size={12} />
          {fmtAge(task.age_minutes)}
        </span>
      </div>

      {/* Asignado / máquina */}
      {!compact && (task.assigned_to || task.machine_id) && (
        <div className="mt-1.5 flex items-center gap-3 text-xs text-gray-500 dark:text-gray-400">
          {task.assigned_to && (
            <span className="flex items-center gap-1">
              <User size={11} />
              {task.assigned_to.slice(0, 8)}
            </span>
          )}
          {task.machine_id && (
            <span className="flex items-center gap-1">
              <Cpu size={11} />
              {task.machine_id.slice(0, 8)}
            </span>
          )}
        </div>
      )}

      {/* Empresa / departamento (para vistas holding) */}
      {!compact && task.company_name && (
        <div className="mt-1 text-xs text-gray-500 dark:text-gray-400 truncate">{task.company_name}</div>
      )}
    </div>
  )
}
