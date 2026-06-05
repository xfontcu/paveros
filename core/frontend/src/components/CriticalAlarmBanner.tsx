/**
 * CriticalAlarmBanner — Full-width pulsing red banner for critical unacknowledged alarms.
 * Designed for plant floor visibility at 5 meters distance (Expert #11 vision).
 * Cannot be dismissed — only acknowledged via explicit action.
 *
 * Renders fixed at top of viewport (z-50) only when there are active critical alarms.
 */
import { AlertTriangle, Loader2 } from 'lucide-react'
import { useState } from 'react'

export interface CriticalAlarm {
  id: string
  flag_type: string
  severity: string
  title?: string
  description?: string
  is_acknowledged: boolean | number
}

interface Props {
  alarms: CriticalAlarm[]
  onAcknowledge: (flagId: string) => void
  isAcknowledging?: boolean
}

export default function CriticalAlarmBanner({ alarms, onAcknowledge, isAcknowledging }: Props) {
  const [acknowledging, setAcknowledging] = useState<string | null>(null)

  // Filter to only critical + unacknowledged
  const active = alarms.filter(
    (a) => a.severity === 'critical' && (a.is_acknowledged === false || a.is_acknowledged === 0)
  )

  if (active.length === 0) return null

  const mostRecent = active[0]
  const busy = isAcknowledging || acknowledging !== null

  const handleAcknowledge = () => {
    if (busy) return
    setAcknowledging(mostRecent.id)
    onAcknowledge(mostRecent.id)
    // Reset local state after a delay (parent will re-render with updated list)
    setTimeout(() => setAcknowledging(null), 2000)
  }

  return (
    <div
      className="fixed top-0 left-0 right-0 z-50 flex items-center justify-between px-6 py-4
                 animate-critical-pulse select-none"
      style={{ minHeight: 80 }}
      role="alert"
      aria-live="assertive"
    >
      {/* Left: icon + alarm info */}
      <div className="flex items-center gap-4 min-w-0 flex-1">
        <AlertTriangle
          className="w-14 h-14 text-white flex-shrink-0 drop-shadow-lg animate-bounce"
          strokeWidth={2.5}
        />
        <div className="min-w-0">
          <p className="text-white font-black text-2xl md:text-3xl uppercase tracking-wide leading-tight truncate">
            {active.length === 1
              ? 'ALARMA CRITICA'
              : `${active.length} ALARMAS CRITICAS`}
          </p>
          <p className="text-red-100 text-lg md:text-xl font-semibold truncate mt-0.5">
            {mostRecent.title || mostRecent.flag_type || mostRecent.description || 'Quality flag crítico sin reconocer'}
          </p>
        </div>
      </div>

      {/* Right: acknowledge button */}
      <button
        onClick={handleAcknowledge}
        disabled={busy}
        className="flex-shrink-0 bg-white text-red-700 font-black text-xl md:text-2xl uppercase
                   px-8 py-4 rounded-2xl shadow-2xl
                   hover:bg-red-100 active:scale-95
                   disabled:opacity-60 disabled:cursor-not-allowed
                   transition-all duration-150
                   border-4 border-red-300"
        style={{ minWidth: 220, minHeight: 64 }}
      >
        {busy ? (
          <span className="flex items-center justify-center gap-3">
            <Loader2 className="w-7 h-7 animate-spin" />
            PROCESANDO
          </span>
        ) : (
          'RECONOCER'
        )}
      </button>

      {/* CSS animation for pulsing red background */}
      <style>{`
        @keyframes critical-pulse {
          0%, 100% { background-color: #dc2626; }
          50% { background-color: #7f1d1d; }
        }
        .animate-critical-pulse {
          animation: critical-pulse 1.2s ease-in-out infinite;
        }
      `}</style>
    </div>
  )
}
