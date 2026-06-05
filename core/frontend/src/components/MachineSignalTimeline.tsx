/**
 * MachineSignalTimeline — Timeline de eventos MES signals.
 * Eventos codificados por color: stroke=blue, cycle_start=green, cycle_stop=gray, alarm=red.
 */
import { Zap, Play, Square, AlertTriangle, Activity } from 'lucide-react'

interface Signal {
  id: string
  signal_type: string
  signal_value: number
  recorded_at: string
  is_processed: boolean
}

interface Props {
  signals: Signal[]
  maxVisible?: number
}

const SIGNAL_CONFIG: Record<string, { label: string; icon: typeof Zap; color: string; bg: string }> = {
  stroke:      { label: 'Golpe',        icon: Zap,            color: 'text-blue-400',   bg: 'bg-blue-900/40 border-blue-700' },
  cycle_start: { label: 'Inicio ciclo', icon: Play,           color: 'text-green-400',  bg: 'bg-green-900/40 border-green-700' },
  cycle_stop:  { label: 'Fin ciclo',    icon: Square,         color: 'text-gray-400',   bg: 'bg-gray-700/40 border-gray-600' },
  alarm:       { label: 'Alarma',       icon: AlertTriangle,  color: 'text-red-400',    bg: 'bg-red-900/40 border-red-700' },
}

export default function MachineSignalTimeline({ signals, maxVisible = 50 }: Props) {
  const visible = signals.slice(0, maxVisible)

  if (visible.length === 0) {
    return (
      <div className="bg-gray-800 border border-gray-700 rounded-2xl p-5">
        <h3 className="text-sm font-bold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-4">Señales MES</h3>
        <div className="py-8 text-center">
          <Activity className="w-8 h-8 text-gray-600 mx-auto mb-2" />
          <p className="text-xs text-gray-600 dark:text-gray-300">Sin señales MES registradas</p>
          <p className="text-[10px] text-gray-600 mt-1">
            Las señales aparecerán cuando el PLC/SCADA envíe datos
          </p>
        </div>
      </div>
    )
  }

  // Agrupar por hora para la timeline
  const grouped: Record<string, Signal[]> = {}
  for (const s of visible) {
    const hour = new Date(s.recorded_at).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })
    if (!grouped[hour]) grouped[hour] = []
    grouped[hour].push(s)
  }

  return (
    <div className="bg-gray-800 border border-gray-700 rounded-2xl p-5">
      <div className="flex items-center justify-between mb-4">
        <h3 className="text-sm font-bold text-gray-500 dark:text-gray-400 uppercase tracking-wider">Señales MES</h3>
        <span className="text-[10px] text-gray-600 dark:text-gray-300 font-mono">{signals.length} eventos</span>
      </div>

      {/* Timeline horizontal compacta */}
      <div className="flex gap-1 flex-wrap mb-4">
        {visible.map(s => {
          const cfg = SIGNAL_CONFIG[s.signal_type] || SIGNAL_CONFIG.stroke
          const Icon = cfg.icon
          return (
            <div
              key={s.id}
              className={`p-1 rounded ${cfg.bg} border cursor-default`}
              title={`${cfg.label}: ${s.signal_value} @ ${new Date(s.recorded_at).toLocaleString('es-ES')}`}
            >
              <Icon className={`w-3 h-3 ${cfg.color}`} />
            </div>
          )
        })}
      </div>

      {/* Lista detallada (últimos 10) */}
      <div className="space-y-1 max-h-48 overflow-y-auto">
        {visible.slice(0, 10).map(s => {
          const cfg = SIGNAL_CONFIG[s.signal_type] || SIGNAL_CONFIG.stroke
          const Icon = cfg.icon
          return (
            <div key={s.id} className="flex items-center gap-2 py-1.5 px-2 rounded hover:bg-gray-700/50">
              <Icon className={`w-3.5 h-3.5 ${cfg.color} flex-shrink-0`} />
              <span className={`text-xs font-bold ${cfg.color} w-20`}>{cfg.label}</span>
              <span className="text-xs text-gray-500 dark:text-gray-400 font-mono">{s.signal_value}</span>
              <span className="text-[10px] text-gray-600 dark:text-gray-300 ml-auto font-mono">
                {new Date(s.recorded_at).toLocaleTimeString('es-ES')}
              </span>
            </div>
          )
        })}
      </div>

      {/* Leyenda */}
      <div className="flex items-center gap-4 mt-3 pt-3 border-t border-gray-700">
        {Object.entries(SIGNAL_CONFIG).map(([key, cfg]) => {
          const Icon = cfg.icon
          return (
            <div key={key} className="flex items-center gap-1">
              <Icon className={`w-3 h-3 ${cfg.color}`} />
              <span className="text-[10px] text-gray-600 dark:text-gray-300">{cfg.label}</span>
            </div>
          )
        })}
      </div>
    </div>
  )
}
