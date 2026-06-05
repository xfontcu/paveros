/**
 * ActionsDashboard - PaverBD
 * Dashboard de acciónes pendientes del usuario actual.
 * 3 secciones: Urgentes/Vencidas (rojo), Próximas (naranja), En plazo (verde).
 */
import { useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import {
  AlertTriangle, Clock, CheckCircle, ListChecks,
  User, Calendar,
} from 'lucide-react'
import { useMyPendingActions } from '../hooks/useApi'
import { Card } from '../components/ui'
import { extractItems } from '../services/api'
import clsx from 'clsx'

// ---- Types ----
interface ActionItem {
  id: string
  description: string
  meeting_id?: string
  meeting_title?: string
  responsible_name?: string
  deadline?: string
  status?: string
  created_at: string
  [key: string]: unknown
}

export default function ActionsDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { data: rawData, isLoading } = useMyPendingActions()

  const actions = useMemo(() => {
    return extractItems<ActionItem>(rawData)
  }, [rawData])

  const categorized = useMemo(() => {
    const now = new Date()
    const urgent: Array<ActionItem & { daysRemaining: number }> = []
    const upcoming: Array<ActionItem & { daysRemaining: number }> = []
    const onTime: Array<ActionItem & { daysRemaining: number }> = []

    actions.forEach(action => {
      const status = action.status || 'pendiente'
      if (status === 'completada' || status === 'cancelada') return

      const deadline = action.deadline ? new Date(action.deadline) : null
      const diff = deadline ? Math.ceil((deadline.getTime() - now.getTime()) / (1000 * 60 * 60 * 24)) : 999

      const item = { ...action, daysRemaining: diff }

      if (diff < 0) urgent.push(item)
      else if (diff <= 3) upcoming.push(item)
      else onTime.push(item)
    })

    // Sort by deadline (most urgent first)
    urgent.sort((a, b) => a.daysRemaining - b.daysRemaining)
    upcoming.sort((a, b) => a.daysRemaining - b.daysRemaining)
    onTime.sort((a, b) => a.daysRemaining - b.daysRemaining)

    return { urgent, upcoming, onTime }
  }, [actions])

  if (isLoading) {
    return (
      <div className="flex items-center justify-center py-16">
        <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
          <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
          <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
        </svg>
      </div>
    )
  }

  const total = categorized.urgent.length + categorized.upcoming.length + categorized.onTime.length

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ListChecks className="text-paver-blue" size={28} />
        <h1 className="text-2xl font-bold text-gray-800">{t('actionsDashboard.title')}</h1>
        <span className="px-2.5 py-0.5 rounded-full bg-paver-blue/10 text-paver-blue text-sm font-semibold">
          {total}
        </span>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4 flex items-center gap-4">
          <div className="p-2.5 rounded-lg bg-red-50 text-red-600">
            <AlertTriangle size={20} />
          </div>
          <div>
            <p className="text-2xl font-bold text-gray-800">{categorized.urgent.length}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('actionsDashboard.urgentOverdue')}</p>
          </div>
        </div>
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4 flex items-center gap-4">
          <div className="p-2.5 rounded-lg bg-orange-50 text-orange-600">
            <Clock size={20} />
          </div>
          <div>
            <p className="text-2xl font-bold text-gray-800">{categorized.upcoming.length}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('actionsDashboard.upcoming')}</p>
          </div>
        </div>
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4 flex items-center gap-4">
          <div className="p-2.5 rounded-lg bg-green-50 text-green-600">
            <CheckCircle size={20} />
          </div>
          <div>
            <p className="text-2xl font-bold text-gray-800">{categorized.onTime.length}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('actionsDashboard.onTime')}</p>
          </div>
        </div>
      </div>

      {total === 0 ? (
        <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
          <CheckCircle size={40} className="mb-3 opacity-50" />
          <p className="text-sm">{t('actionsDashboard.empty')}</p>
        </div>
      ) : (
        <div className="space-y-6">
          {/* Urgent / Overdue */}
          {categorized.urgent.length > 0 && (
            <ActionSection
              title={t('actionsDashboard.urgentOverdueTitle')}
              icon={<AlertTriangle size={18} />}
              borderColor="border-l-red-500"
              items={categorized.urgent}
              onClickAction={(action) => action.meeting_id && navigate(`/meetings/${action.meeting_id}`)}
            />
          )}

          {/* Upcoming */}
          {categorized.upcoming.length > 0 && (
            <ActionSection
              title={t('actionsDashboard.upcomingTitle')}
              icon={<Clock size={18} />}
              borderColor="border-l-orange-500"
              items={categorized.upcoming}
              onClickAction={(action) => action.meeting_id && navigate(`/meetings/${action.meeting_id}`)}
            />
          )}

          {/* On time */}
          {categorized.onTime.length > 0 && (
            <ActionSection
              title={t('actionsDashboard.onTimeTitle')}
              icon={<CheckCircle size={18} />}
              borderColor="border-l-green-500"
              items={categorized.onTime}
              onClickAction={(action) => action.meeting_id && navigate(`/meetings/${action.meeting_id}`)}
            />
          )}
        </div>
      )}
    </div>
  )
}

// ---- Sub-component ----
function ActionSection({
  title, icon, borderColor, items, onClickAction,
}: {
  title: string
  icon: React.ReactNode
  borderColor: string
  items: Array<ActionItem & { daysRemaining: number }>
  onClickAction: (action: ActionItem) => void
}) {
  return (
    <Card title={`${title} (${items.length})`} icon={icon}>
      <div className="space-y-2">
        {items.map((action, idx) => (
          <div
            key={idx}
            onClick={() => onClickAction(action)}
            className={clsx(
              'border-l-4 rounded-lg p-4 bg-white border border-gray-100 cursor-pointer hover:shadow-sm transition-all',
              borderColor
            )}
          >
            <p className="text-sm font-medium text-gray-800 mb-2">{action.description}</p>
            <div className="flex flex-wrap items-center gap-3 text-xs text-gray-600 dark:text-gray-300">
              {action.meeting_title && (
                <span className="flex items-center gap-1">
                  <ListChecks size={10} />
                  Reunión: {action.meeting_title}
                </span>
              )}
              {action.deadline && (
                <span className="flex items-center gap-1">
                  <Calendar size={10} />
                  {new Date(action.deadline).toLocaleDateString('es-ES')}
                </span>
              )}
              <span className={clsx(
                'inline-flex px-2 py-0.5 rounded-full text-xs font-medium',
                action.daysRemaining < 0 ? 'bg-red-100 text-red-700' :
                action.daysRemaining <= 3 ? 'bg-orange-100 text-orange-700' :
                'bg-green-100 text-green-700'
              )}>
                {action.daysRemaining < 0
                  ? `Vencida hace ${Math.abs(action.daysRemaining)} días`
                  : action.daysRemaining === 0
                    ? 'Vence hoy'
                    : `${action.daysRemaining} días restantes`
                }
              </span>
              {action.responsible_name && (
                <span className="flex items-center gap-1"><User size={10} /> {action.responsible_name}</span>
              )}
            </div>
          </div>
        ))}
      </div>
    </Card>
  )
}
