/**
 * IncidentBadges - Small badge/cell components for the incidents table
 */
import { useTranslation } from 'react-i18next'
import { AlertTriangle } from 'lucide-react'
import { clsx } from 'clsx'
import { severityConfig, statusConfig, rootCauseCategoryLabels, Incident } from './shared'

export function SeverityBadge({ severity }: { severity: string }) {
  const cfg = severityConfig[severity] || severityConfig.low
  return (
    <span className={clsx(
      'inline-flex px-2.5 py-1 rounded-full text-xs font-medium',
      cfg.bg, cfg.text,
      cfg.pulse && 'animate-pulse'
    )}>
      {cfg.label}
    </span>
  )
}

export function StatusBadge({ status }: { status: string }) {
  const cfg = statusConfig[status] || statusConfig.open
  return (
    <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', cfg.bg, cfg.text)}>
      {cfg.label}
    </span>
  )
}

export function RootCauseCell({ incident }: { incident: Incident }) {
  const { t } = useTranslation()
  if (incident.root_cause_category) {
    return (
      <span className="inline-flex px-2 py-0.5 rounded text-[10px] font-medium bg-purple-100 text-purple-700 uppercase">
        {rootCauseCategoryLabels[incident.root_cause_category] || incident.root_cause_category}
      </span>
    )
  }
  if (incident.status === 'resolved') {
    return (
      <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded text-[10px] font-medium bg-amber-100 text-amber-700">
        <AlertTriangle size={10} />
        {t('incidents.rcaPending')}
      </span>
    )
  }
  return <span className="text-gray-500 dark:text-gray-400">-</span>
}

export function StatCard({ icon: Icon, label, value, color }: {
  icon: React.ComponentType<{ size?: number }>; label: string; value: number | string; color: string;
}) {
  const colorMap: Record<string, string> = {
    blue:   'bg-blue-50 text-blue-600',
    green:  'bg-green-50 text-green-600',
    yellow: 'bg-yellow-50 text-yellow-600',
    red:    'bg-red-50 text-red-600',
    orange: 'bg-orange-50 text-orange-600',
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
