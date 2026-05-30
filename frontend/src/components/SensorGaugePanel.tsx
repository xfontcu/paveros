/**
 * SensorGaugePanel — Panel de lecturas de sensores IoT de una máquina.
 * 5 gauges: potencia husillo, vibración, temperatura, presión refrigerante, humedad.
 * Estado: normal/warning/anomaly basado en umbrales.
 */
import { Activity, Thermometer, Droplets, Wind, Gauge } from 'lucide-react'

interface SensorData {
  spindle_power_kw: number | null
  vibration_mm_s: number | null
  temperature_c: number | null
  coolant_pressure_bar: number | null
  humidity_pct: number | null
  is_anomaly?: boolean
}

interface Props {
  data: SensorData | null
  lastHeartbeat?: string | null
  effectiveStatus?: string
}

interface SensorConfig {
  key: keyof SensorData
  label: string
  unit: string
  icon: typeof Activity
  warningThreshold: number
  criticalThreshold: number
  max: number
}

const SENSORS: SensorConfig[] = [
  { key: 'spindle_power_kw', label: 'Potencia', unit: 'kW', icon: Gauge,
    warningThreshold: 15, criticalThreshold: 25, max: 35 },
  { key: 'vibration_mm_s', label: 'Vibración', unit: 'mm/s', icon: Activity,
    warningThreshold: 4.5, criticalThreshold: 7.0, max: 12 },
  { key: 'temperature_c', label: 'Temperatura', unit: '°C', icon: Thermometer,
    warningThreshold: 45, criticalThreshold: 65, max: 80 },
  { key: 'coolant_pressure_bar', label: 'Refrigerante', unit: 'bar', icon: Droplets,
    warningThreshold: 8, criticalThreshold: 12, max: 15 },
  { key: 'humidity_pct', label: 'Humedad', unit: '%', icon: Wind,
    warningThreshold: 70, criticalThreshold: 85, max: 100 },
]

function SensorGauge({ config, value }: { config: SensorConfig; value: number | null }) {
  const Icon = config.icon
  const hasData = value !== null && value !== undefined
  const pct = hasData ? Math.min((value / config.max) * 100, 100) : 0

  let color = 'text-green-400'
  let barColor = 'bg-green-500'
  let status = 'normal'

  if (hasData) {
    if (value >= config.criticalThreshold) {
      color = 'text-red-400'
      barColor = 'bg-red-500'
      status = 'critical'
    } else if (value >= config.warningThreshold) {
      color = 'text-yellow-400'
      barColor = 'bg-yellow-500'
      status = 'warning'
    }
  }

  return (
    <div className="flex items-center gap-3 py-2">
      <Icon className={`w-4 h-4 ${hasData ? color : 'text-gray-600'} flex-shrink-0`} />
      <div className="flex-1 min-w-0">
        <div className="flex items-center justify-between mb-1">
          <span className="text-[11px] text-gray-500 dark:text-gray-400 font-medium">{config.label}</span>
          <span className={`text-xs font-mono font-bold ${hasData ? color : 'text-gray-600'}`}>
            {hasData ? `${value.toFixed(1)} ${config.unit}` : '—'}
          </span>
        </div>
        <div className="h-1.5 bg-gray-700 rounded-full overflow-hidden">
          <div
            className={`h-full ${barColor} rounded-full transition-all duration-500`}
            style={{ width: `${pct}%` }}
          />
        </div>
      </div>
      {hasData && status !== 'normal' && (
        <div className={`w-2 h-2 rounded-full ${status === 'critical' ? 'bg-red-500 animate-pulse' : 'bg-yellow-500'}`} />
      )}
    </div>
  )
}

export default function SensorGaugePanel({ data, lastHeartbeat, effectiveStatus }: Props) {
  const statusColors: Record<string, string> = {
    online: 'bg-green-500',
    warning: 'bg-yellow-500',
    offline: 'bg-gray-500',
    error: 'bg-red-500',
    stale: 'bg-orange-500',
    no_data: 'bg-gray-600',
  }

  return (
    <div className="bg-gray-800 border border-gray-700 rounded-2xl p-5">
      <div className="flex items-center justify-between mb-3">
        <h3 className="text-sm font-bold text-gray-500 dark:text-gray-400 uppercase tracking-wider">Sensores</h3>
        <div className="flex items-center gap-2">
          <div className={`w-2.5 h-2.5 rounded-full ${statusColors[effectiveStatus || 'no_data'] || 'bg-gray-600'}`} />
          <span className="text-[10px] text-gray-600 dark:text-gray-300 font-mono">
            {effectiveStatus || 'sin datos'}
          </span>
        </div>
      </div>

      {!data ? (
        <div className="py-8 text-center">
          <Activity className="w-8 h-8 text-gray-600 mx-auto mb-2" />
          <p className="text-xs text-gray-600 dark:text-gray-300">Sin datos de telemetría</p>
          <p className="text-[10px] text-gray-600 mt-1">
            Conecte un dispositivo IoT para ver lecturas en tiempo real
          </p>
        </div>
      ) : (
        <>
          {SENSORS.map(sensor => (
            <SensorGauge
              key={sensor.key}
              config={sensor}
              value={data[sensor.key] as number | null}
            />
          ))}

          {data.is_anomaly && (
            <div className="mt-2 px-3 py-2 bg-red-900/30 border border-red-700 rounded-lg">
              <span className="text-xs text-red-400 font-bold">Anomalía detectada</span>
            </div>
          )}

          {lastHeartbeat && (
            <div className="mt-2 text-[10px] text-gray-600 text-right">
              Último dato: {new Date(lastHeartbeat).toLocaleString('es-ES')}
            </div>
          )}
        </>
      )}
    </div>
  )
}
