/**
 * NexusHealthPanel — Visualización de salud de las cajas Nexus.
 * Muestra todas las cajas con sus indicadores: eventos 24h, último evento,
 * objetos, canales activos y estado de simulación.
 */
import { Network, Activity, Clock, AlertTriangle, CheckCircle2, Loader2 } from 'lucide-react'
import { useNexusHealth } from '../hooks/useApi'

type BoxHealth = {
  box_id: string
  box_code: string
  box_name: string
  scope_type: string
  company_id: number
  box_status: string
  stats_events_24h: number
  stats_last_event_at: string | null
  parent_box_code: string | null
  simulation_active: boolean
  active_channels: number
  pending_events: number
}

const SCOPE_COLORS: Record<string, string> = {
  group: 'border-purple-400 bg-purple-50',
  company: 'border-blue-400 bg-blue-50',
  department: 'border-green-400 bg-green-50',
}

const SCOPE_LABELS: Record<string, string> = {
  group: 'Grupo',
  company: 'Empresa',
  department: 'Departamento',
}

function StatusDot({ status }: { status: string }) {
  const isActive = status === 'active'
  return (
    <span className={`inline-block w-2.5 h-2.5 rounded-full ${isActive ? 'bg-green-500' : 'bg-gray-400'} ${isActive ? 'animate-pulse' : ''}`} />
  )
}

function timeAgo(dateStr: string | null): string {
  if (!dateStr) return 'nunca'
  const diff = Date.now() - new Date(dateStr).getTime()
  const mins = Math.floor(diff / 60000)
  if (mins < 1) return 'ahora'
  if (mins < 60) return `${mins}m`
  const hrs = Math.floor(mins / 60)
  if (hrs < 24) return `${hrs}h`
  const days = Math.floor(hrs / 24)
  return `${days}d`
}

export default function NexusHealthPanel() {
  const { data, isLoading } = useNexusHealth()
  const boxes = (data as BoxHealth[]) || []

  if (isLoading) {
    return (
      <div className="bg-white rounded-xl shadow-sm p-8 flex items-center justify-center">
        <Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={24} />
        <span className="ml-2 text-sm text-gray-600 dark:text-gray-300">Cargando Nexus...</span>
      </div>
    )
  }

  if (boxes.length === 0) {
    return (
      <div className="bg-white rounded-xl shadow-sm p-8 text-center">
        <Network size={40} className="mx-auto text-gray-300 mb-3" />
        <p className="text-gray-600 dark:text-gray-300">Sin cajas Nexus configuradas</p>
      </div>
    )
  }

  // Group by scope_type
  const grouped: Record<string, BoxHealth[]> = {}
  for (const b of boxes) {
    const key = b.scope_type || 'other'
    if (!grouped[key]) grouped[key] = []
    grouped[key].push(b)
  }

  const order = ['group', 'company', 'department']
  const sortedKeys = Object.keys(grouped).sort((a, b) => order.indexOf(a) - order.indexOf(b))

  return (
    <div className="space-y-4">
      <div className="flex items-center gap-2">
        <Network size={20} className="text-paver-blue" />
        <h2 className="text-lg font-bold text-gray-800">Nexus Health</h2>
        <span className="text-xs text-gray-500 dark:text-gray-400 ml-auto">{boxes.length} cajas</span>
      </div>

      {sortedKeys.map(scope => (
        <div key={scope}>
          <h3 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2">
            {SCOPE_LABELS[scope] || scope}
          </h3>
          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
            {grouped[scope].map(box => (
              <div
                key={box.box_id}
                className={`rounded-lg border-l-4 p-4 bg-white shadow-sm hover:shadow-md transition-shadow ${SCOPE_COLORS[scope] || 'border-gray-300 bg-gray-50'}`}
              >
                <div className="flex items-start justify-between mb-2">
                  <div>
                    <div className="flex items-center gap-2">
                      <StatusDot status={box.box_status} />
                      <span className="font-semibold text-sm text-gray-800">{box.box_name}</span>
                    </div>
                    <span className="text-xs text-gray-500 dark:text-gray-400 font-mono">{box.box_code}</span>
                  </div>
                  {box.simulation_active && (
                    <span className="text-xs bg-amber-100 text-amber-700 px-2 py-0.5 rounded-full font-medium">SIM</span>
                  )}
                </div>

                <div className="grid grid-cols-3 gap-2 mt-3 text-center">
                  <div>
                    <Activity size={14} className="mx-auto text-blue-500 mb-1" />
                    <p className="text-lg font-bold text-gray-800">{box.stats_events_24h}</p>
                    <p className="text-[10px] text-gray-500 dark:text-gray-400">Eventos 24h</p>
                  </div>
                  <div>
                    <Clock size={14} className="mx-auto text-gray-600 dark:text-gray-300 mb-1" />
                    <p className="text-sm font-semibold text-gray-700">{timeAgo(box.stats_last_event_at)}</p>
                    <p className="text-[10px] text-gray-500 dark:text-gray-400">Último evento</p>
                  </div>
                  <div>
                    {box.pending_events > 0 ? (
                      <AlertTriangle size={14} className="mx-auto text-amber-500 mb-1" />
                    ) : (
                      <CheckCircle2 size={14} className="mx-auto text-green-500 mb-1" />
                    )}
                    <p className="text-sm font-semibold text-gray-700">{box.pending_events}</p>
                    <p className="text-[10px] text-gray-500 dark:text-gray-400">Pendientes</p>
                  </div>
                </div>

                {box.active_channels > 0 && (
                  <div className="mt-2 text-right">
                    <span className="text-[10px] text-gray-500 dark:text-gray-400">{box.active_channels} canales</span>
                  </div>
                )}
              </div>
            ))}
          </div>
        </div>
      ))}
    </div>
  )
}
