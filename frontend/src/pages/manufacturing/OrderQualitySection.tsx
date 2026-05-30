/**
 * OrderQualitySection - Quality Flags display for Manufacturing Order Detail
 */
import { useTranslation } from 'react-i18next'
import { AlertCircle, ShieldCheck } from 'lucide-react'
import { Card } from '../../components/ui'

interface QualityFlag {
  flag_id: string
  severity: string
  title: string
  detail?: string
  metric_value?: number
  metric_threshold?: number
  is_acknowledged: boolean
  flag_created_at: string
  phase_name?: string
}

interface OrderQualitySectionProps {
  qfData: QualityFlag[] | { flags: QualityFlag[] } | undefined
  ackFlagMut: { mutate: (flagId: string) => void; isPending: boolean }
}

const severityBorder: Record<string, string> = {
  critical: 'border-red-200 bg-red-50',
  warning: 'border-yellow-200 bg-yellow-50',
  info: 'border-blue-200 bg-blue-50',
}
const severityText: Record<string, string> = {
  critical: 'text-red-700',
  warning: 'text-yellow-700',
  info: 'text-blue-700',
}
const severityIcon: Record<string, string> = {
  critical: 'text-red-500',
  warning: 'text-yellow-500',
  info: 'text-blue-500',
}

export default function OrderQualitySection({ qfData, ackFlagMut }: OrderQualitySectionProps) {
  const { t } = useTranslation()
  const qfList: QualityFlag[] = Array.isArray(qfData) ? qfData : (qfData?.flags || [])
  if (qfList.length === 0) return null

  const severityOrder: Record<string, number> = { critical: 0, warning: 1, info: 2 }
  const sorted = [...qfList].sort((a, b) =>
    (severityOrder[a.severity] ?? 9) - (severityOrder[b.severity] ?? 9)
  )
  const criticals = sorted.filter(f => f.severity === 'critical').length
  const warnings = sorted.filter(f => f.severity === 'warning').length
  const unacked = sorted.filter(f => !f.is_acknowledged).length

  return (
    <Card className="overflow-hidden">
      <div className="px-5 pt-5 pb-3 flex items-center justify-between">
        <div className="flex items-center gap-2">
          <AlertCircle size={16} className={criticals > 0 ? 'text-red-500' : warnings > 0 ? 'text-yellow-500' : 'text-blue-400'} />
          <h2 className="font-bold text-gray-800 text-sm uppercase tracking-wide">
            Quality Flags
          </h2>
          <span className="text-xs text-gray-500 dark:text-gray-400">({sorted.length} total)</span>
        </div>
        <div className="flex items-center gap-3 text-xs">
          {criticals > 0 && <span className="text-red-600 font-bold">{criticals} {t('manufacturingDetail.criticalCount')}</span>}
          {warnings > 0 && <span className="text-yellow-600 font-bold">{warnings} {t('manufacturingDetail.warningCount')}</span>}
          {unacked > 0 && <span className="text-gray-500 dark:text-gray-400">{unacked} {t('manufacturingDetail.pendingReview')}</span>}
          {unacked === 0 && (
            <span className="flex items-center gap-1 text-green-600">
              <ShieldCheck size={13} /> {t('manufacturingDetail.allReviewed')}
            </span>
          )}
        </div>
      </div>

      <div className="px-5 pb-5 space-y-2">
        {sorted.map((flag) => (
          <div
            key={flag.flag_id}
            className={`flex items-start gap-3 px-4 py-3 rounded-xl border text-sm
              ${flag.is_acknowledged ? 'opacity-50' : ''}
              ${severityBorder[flag.severity] || 'border-gray-200 bg-gray-50'}`}
          >
            <AlertCircle
              size={15}
              className={`flex-shrink-0 mt-0.5 ${severityIcon[flag.severity] || 'text-gray-500 dark:text-gray-400'}`}
            />
            <div className="flex-1 min-w-0">
              <div className="flex flex-wrap items-baseline gap-x-2">
                <span className={`font-bold ${severityText[flag.severity] || 'text-gray-700'}`}>
                  {flag.title}
                </span>
                {flag.phase_name && (
                  <span className="text-xs text-gray-600 dark:text-gray-300">· {flag.phase_name}</span>
                )}
              </div>
              {flag.detail && (
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{flag.detail}</p>
              )}
              {(flag.metric_value != null || flag.metric_threshold != null) && (
                <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5 font-mono">
                  {flag.metric_value != null && `real: ${flag.metric_value}`}
                  {flag.metric_threshold != null && ` / umbral: ${flag.metric_threshold}`}
                </p>
              )}
            </div>
            <div className="flex items-center gap-3 flex-shrink-0">
              <span className="text-xs text-gray-500 dark:text-gray-400">
                {new Date(flag.flag_created_at).toLocaleDateString('es-ES')}
              </span>
              {!flag.is_acknowledged && (
                <button
                  onClick={() => ackFlagMut.mutate(flag.flag_id)}
                  disabled={ackFlagMut.isPending}
                  className="px-2.5 py-1 rounded-lg bg-white border border-gray-200 hover:border-green-400 hover:text-green-600 text-xs text-gray-600 dark:text-gray-300 font-bold transition-colors"
                >
                  ACK
                </button>
              )}
            </div>
          </div>
        ))}
      </div>
    </Card>
  )
}
