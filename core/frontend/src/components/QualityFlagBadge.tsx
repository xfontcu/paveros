/**
 * QualityFlagBadge — Badge compacto de quality flags con panel expandible.
 * Muestra contador por severidad + lista detallada al click.
 */
import { useState } from 'react'
import { AlertTriangle, AlertCircle, Info, CheckCircle2, X } from 'lucide-react'

interface QualityFlag {
  flag_id: string
  flag_type: string
  severity: 'info' | 'warning' | 'critical'
  title: string
  detail?: string
  metric_value?: number
  metric_threshold?: number
  is_acknowledged: boolean
  flag_created_at: string
}

interface Props {
  flags: QualityFlag[]
  onAcknowledge?: (flagId: string) => void
  compact?: boolean
}

const SEVERITY_CONFIG = {
  critical: { icon: AlertCircle, color: 'text-red-400', bg: 'bg-red-900/40 border-red-700', badge: 'bg-red-600' },
  warning:  { icon: AlertTriangle, color: 'text-yellow-400', bg: 'bg-yellow-900/40 border-yellow-700', badge: 'bg-yellow-600' },
  info:     { icon: Info, color: 'text-blue-400', bg: 'bg-blue-900/40 border-blue-700', badge: 'bg-blue-600' },
}

const FLAG_TYPE_LABELS: Record<string, string> = {
  time_overrun: 'Exceso tiempo',
  time_underrun: 'Tiempo inferior',
  cost_overrun: 'Exceso coste',
  sensor_anomaly: 'Anomalía sensor',
  consecutive_pauses: 'Pausas múltiples',
  mtbf_warning: 'Alerta MTBF',
}

export default function QualityFlagBadge({ flags, onAcknowledge, compact = false }: Props) {
  const [expanded, setExpanded] = useState(false)

  const unacknowledged = flags.filter(f => !f.is_acknowledged)
  if (unacknowledged.length === 0) return null

  const criticalCount = unacknowledged.filter(f => f.severity === 'critical').length
  const warningCount = unacknowledged.filter(f => f.severity === 'warning').length
  const infoCount = unacknowledged.filter(f => f.severity === 'info').length

  // Badge solo (modo compacto para kiosco)
  if (compact) {
    return (
      <div className="flex items-center gap-1.5">
        {criticalCount > 0 && (
          <span className="flex items-center gap-1 bg-red-600 text-white text-[10px] font-bold px-1.5 py-0.5 rounded-full">
            <AlertCircle className="w-3 h-3" /> {criticalCount}
          </span>
        )}
        {warningCount > 0 && (
          <span className="flex items-center gap-1 bg-yellow-600 text-white text-[10px] font-bold px-1.5 py-0.5 rounded-full">
            <AlertTriangle className="w-3 h-3" /> {warningCount}
          </span>
        )}
        {infoCount > 0 && (
          <span className="flex items-center gap-1 bg-blue-600 text-white text-[10px] font-bold px-1.5 py-0.5 rounded-full">
            <Info className="w-3 h-3" /> {infoCount}
          </span>
        )}
      </div>
    )
  }

  return (
    <div className="relative">
      {/* Badge clickable */}
      <button
        onClick={() => setExpanded(!expanded)}
        className="flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-gray-700 hover:bg-gray-600 transition-colors"
      >
        <AlertTriangle className="w-3.5 h-3.5 text-yellow-400" />
        <span className="text-xs font-bold text-gray-300">{unacknowledged.length}</span>
        {criticalCount > 0 && (
          <span className="bg-red-600 text-white text-[10px] font-bold px-1.5 py-0.5 rounded-full">
            {criticalCount}
          </span>
        )}
      </button>

      {/* Panel expandido */}
      {expanded && (
        <div className="absolute right-0 top-full mt-2 z-50 w-96 bg-gray-800 border border-gray-600 rounded-xl shadow-2xl overflow-hidden">
          <div className="flex items-center justify-between px-4 py-2.5 border-b border-gray-700">
            <span className="text-sm font-bold text-white">Quality Flags</span>
            <button onClick={() => setExpanded(false)} className="text-gray-500 dark:text-gray-400 hover:text-white">
              <X className="w-4 h-4" />
            </button>
          </div>
          <div className="max-h-80 overflow-y-auto">
            {unacknowledged.map(flag => {
              const cfg = SEVERITY_CONFIG[flag.severity]
              const Icon = cfg.icon
              return (
                <div key={flag.flag_id} className={`px-4 py-3 border-b border-gray-700/50 ${cfg.bg} border-l-4`}>
                  <div className="flex items-start gap-2">
                    <Icon className={`w-4 h-4 ${cfg.color} flex-shrink-0 mt-0.5`} />
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2">
                        <span className={`text-xs font-bold ${cfg.color}`}>
                          {FLAG_TYPE_LABELS[flag.flag_type] || flag.flag_type}
                        </span>
                        <span className={`text-[10px] font-bold uppercase px-1.5 py-0.5 rounded ${cfg.badge} text-white`}>
                          {flag.severity}
                        </span>
                      </div>
                      <p className="text-xs text-gray-300 mt-0.5">{flag.title}</p>
                      {flag.detail && (
                        <p className="text-[11px] text-gray-600 dark:text-gray-300 mt-1">{flag.detail}</p>
                      )}
                      {flag.metric_value !== null && flag.metric_value !== undefined && (
                        <div className="flex items-center gap-3 mt-1 text-[10px] text-gray-600 dark:text-gray-300">
                          <span>Valor: <strong className="text-gray-500 dark:text-gray-400">{flag.metric_value}</strong></span>
                          {flag.metric_threshold !== null && flag.metric_threshold !== undefined && (
                            <span>Umbral: <strong className="text-gray-500 dark:text-gray-400">{flag.metric_threshold}</strong></span>
                          )}
                        </div>
                      )}
                    </div>
                    {onAcknowledge && (
                      <button
                        onClick={() => onAcknowledge(flag.flag_id)}
                        className="flex-shrink-0 p-1.5 rounded-lg bg-gray-700 hover:bg-gray-600 text-gray-500 dark:text-gray-400 hover:text-green-400 transition-colors"
                        title="Marcar como revisado"
                      >
                        <CheckCircle2 className="w-4 h-4" />
                      </button>
                    )}
                  </div>
                </div>
              )
            })}
          </div>
        </div>
      )}
    </div>
  )
}
