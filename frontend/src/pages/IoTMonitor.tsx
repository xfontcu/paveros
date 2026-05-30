/**
 * IoT Monitor — PaverBD
 * Monitor en tiempo real de dispositivos IoT con auto-refresh cada 10s.
 * Ley del Latido: alerta si heartbeat_missing = true.
 */
import { Radio, Wifi, WifiOff, AlertTriangle, Clock } from 'lucide-react'
import {
  useIoTStatus, useIoTAnomalies, useHeartbeatGaps,
} from '../hooks/useApi'
import { useTranslation } from 'react-i18next'

type DeviceStatus = {
  device_id: string
  press_line_name: string
  status: 'online' | 'warning' | 'offline' | 'error'
  last_heartbeat: string
  heartbeat_missing: boolean
  spindle_power?: number
  vibration?: number
  temperature?: number
}

type Anomaly = {
  id: string
  detected_at: string
  device_id: string
  anomaly_type: string
  detail: string
  vibration?: number
  temperature?: number
  severity: 'critical' | 'high' | 'medium' | 'low'
}

type HeartbeatGap = {
  id: string
  device_id: string
  press_line_name: string
  gap_start: string
  gap_end: string
  duration_seconds: number
}

function relativeTime(isoDate: string): string {
  const now = Date.now()
  const then = new Date(isoDate).getTime()
  const diffSec = Math.floor((now - then) / 1000)
  if (diffSec < 0) return 'ahora'
  if (diffSec < 60) return `hace ${diffSec}s`
  const diffMin = Math.floor(diffSec / 60)
  if (diffMin < 60) return `hace ${diffMin}min`
  const diffH = Math.floor(diffMin / 60)
  if (diffH < 24) return `hace ${diffH}h`
  const diffD = Math.floor(diffH / 24)
  return `hace ${diffD}d`
}

function statusIndicator(status: string) {
  switch (status) {
    case 'online':
      return <span className="w-3 h-3 rounded-full bg-green-500 inline-block" />
    case 'warning':
      return <span className="w-3 h-3 rounded-full bg-yellow-500 inline-block" />
    case 'offline':
    case 'error':
      return <span className="w-3 h-3 rounded-full bg-red-500 inline-block" />
    default:
      return <span className="w-3 h-3 rounded-full bg-gray-400 inline-block" />
  }
}

function anomalySeverityRow(severity: string): string {
  switch (severity) {
    case 'critical': return 'bg-red-50 border-l-4 border-l-red-500'
    case 'high': return 'bg-orange-50 border-l-4 border-l-orange-500'
    case 'medium': return 'bg-yellow-50 border-l-4 border-l-yellow-400'
    default: return ''
  }
}

function formatDuration(seconds: number): string {
  if (seconds < 60) return `${seconds}s`
  const min = Math.floor(seconds / 60)
  const sec = seconds % 60
  if (min < 60) return `${min}m ${sec}s`
  const h = Math.floor(min / 60)
  return `${h}h ${min % 60}m`
}

export default function IoTMonitor() {
  const { t } = useTranslation()
  const { data: statusData, isLoading: loadingStatus } = useIoTStatus()
  const { data: anomaliesData, isLoading: loadingAnomalies } = useIoTAnomalies()
  const { data: gapsData, isLoading: loadingGaps } = useHeartbeatGaps()

  const devices = (statusData as DeviceStatus[]) || []
  const anomalies = (anomaliesData as Anomaly[]) || []
  const rawGaps = Array.isArray(gapsData) ? gapsData : ((gapsData as Record<string, unknown>)?.gaps as HeartbeatGap[] ?? [])
  const gaps = rawGaps.filter(g => g.duration_seconds > 30)

  const isLoading = loadingStatus || loadingAnomalies || loadingGaps

  if (isLoading) {
    return (
      <div className="space-y-6">
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
          {[...Array(8)].map((_, i) => <div key={i} className="h-40 bg-white rounded-xl animate-pulse" />)}
        </div>
        <div className="h-64 bg-white rounded-xl animate-pulse" />
      </div>
    )
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
          <Radio size={24} className="text-paver-blue" /> {t('iotMonitor.title')}
        </h1>
        <span className="relative flex h-3 w-3">
          <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-green-400 opacity-75" />
          <span className="relative inline-flex rounded-full h-3 w-3 bg-green-500" />
        </span>
        <span className="text-xs text-gray-500 dark:text-gray-400">Auto-refresh 10s</span>
      </div>

      {/* Device Cards Grid */}
      {devices.length === 0 ? (
        <div className="bg-white rounded-xl shadow-sm p-12 text-center">
          <WifiOff size={48} className="mx-auto text-gray-300 mb-4" />
          <p className="text-gray-600 dark:text-gray-300 text-lg font-medium">{t('iotMonitor.noDevices')}</p>
          <p className="text-gray-500 dark:text-gray-400 text-sm mt-1">{t('iotMonitor.noDevicesDesc')}</p>
        </div>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
          {devices.map(d => (
            <div key={d.device_id} className="bg-white rounded-xl shadow-sm p-4 relative">
              {/* Heartbeat missing banner */}
              {d.heartbeat_missing && (
                <div className="absolute top-0 left-0 right-0 bg-red-600 text-white text-[10px] font-bold text-center py-1 rounded-t-xl flex items-center justify-center gap-1">
                  <AlertTriangle size={12} /> {t('iotMonitor.heartbeatMissing')}
                </div>
              )}

              <div className={d.heartbeat_missing ? 'pt-5' : ''}>
                {/* Device header */}
                <div className="flex items-center justify-between mb-3">
                  <div className="flex items-center gap-2">
                    {statusIndicator(d.status)}
                    <span className="text-sm font-semibold text-gray-800">{d.press_line_name}</span>
                  </div>
                  <span className="text-[10px] font-mono text-gray-500 dark:text-gray-400">{d.device_id}</span>
                </div>

                {/* Last heartbeat */}
                <div className="flex items-center gap-1 text-xs text-gray-600 dark:text-gray-300 mb-3">
                  <Clock size={12} />
                  <span>{relativeTime(d.last_heartbeat)}</span>
                </div>

                {/* Sensor readings */}
                {(d.spindle_power !== undefined || d.vibration !== undefined || d.temperature !== undefined) && (
                  <div className="grid grid-cols-3 gap-2 text-center">
                    {d.spindle_power !== undefined && (
                      <div className="bg-gray-50 rounded-lg p-2">
                        <p className="text-[10px] text-gray-500 dark:text-gray-400">{t('iotMonitor.spindle')}</p>
                        <p className="text-sm font-semibold text-gray-700">{d.spindle_power.toFixed(1)}%</p>
                      </div>
                    )}
                    {d.vibration !== undefined && (
                      <div className="bg-gray-50 rounded-lg p-2">
                        <p className="text-[10px] text-gray-500 dark:text-gray-400">{t('iotMonitor.vibration')}</p>
                        <p className="text-sm font-semibold text-gray-700">{d.vibration.toFixed(2)}</p>
                      </div>
                    )}
                    {d.temperature !== undefined && (
                      <div className="bg-gray-50 rounded-lg p-2">
                        <p className="text-[10px] text-gray-500 dark:text-gray-400">{t('iotMonitor.temperature')}</p>
                        <p className="text-sm font-semibold text-gray-700">{d.temperature.toFixed(1)}C</p>
                      </div>
                    )}
                  </div>
                )}
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Anomalies Table */}
      <div className="bg-white rounded-xl shadow-sm p-5">
        <h2 className="text-sm font-semibold text-gray-700 mb-4 flex items-center gap-2">
          <AlertTriangle size={16} className="text-orange-500" /> {t('iotMonitor.anomaliesDetected')}
        </h2>
        {anomalies.length === 0 ? (
          <div className="text-center py-8">
            <Wifi size={32} className="mx-auto text-green-400 mb-2" />
            <p className="text-gray-500 dark:text-gray-400 text-sm">{t('iotMonitor.noAnomalies')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto max-h-80">
            <table className="w-full text-sm">
              <thead className="sticky top-0 bg-white">
                <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                  <th className="py-2 pr-3">{t('iotMonitor.date')}</th>
                  <th className="py-2 pr-3">{t('iotMonitor.device')}</th>
                  <th className="py-2 pr-3">{t('iotMonitor.type')}</th>
                  <th className="py-2 pr-3">{t('iotMonitor.detail')}</th>
                  <th className="py-2 pr-3 text-right">{t('iotMonitor.vibration')}</th>
                  <th className="py-2 text-right">{t('iotMonitor.temperature')}</th>
                </tr>
              </thead>
              <tbody>
                {anomalies.map(a => (
                  <tr key={a.id} className={`border-b last:border-0 hover:bg-gray-50 ${anomalySeverityRow(a.severity)}`}>
                    <td className="py-2 pr-3 text-xs">{new Date(a.detected_at).toLocaleDateString('es-ES')}</td>
                    <td className="py-2 pr-3 font-mono text-xs">{a.device_id}</td>
                    <td className="py-2 pr-3">
                      <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                        a.severity === 'critical' ? 'bg-red-100 text-red-700' :
                        a.severity === 'high' ? 'bg-orange-100 text-orange-700' :
                        a.severity === 'medium' ? 'bg-yellow-100 text-yellow-700' :
                        'bg-green-100 text-green-700'
                      }`}>
                        {a.anomaly_type}
                      </span>
                    </td>
                    <td className="py-2 pr-3 text-xs text-gray-600 max-w-xs truncate">{a.detail}</td>
                    <td className="py-2 pr-3 text-right text-xs">{a.vibration?.toFixed(3) ?? '-'}</td>
                    <td className="py-2 text-right text-xs">{a.temperature?.toFixed(1) ?? '-'}C</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Heartbeat Gaps */}
      {gaps.length > 0 && (
        <div className="bg-white rounded-xl shadow-sm p-5 border border-red-200">
          <h2 className="text-sm font-semibold text-red-700 mb-4 flex items-center gap-2">
            <AlertTriangle size={16} /> {t('iotMonitor.heartbeatGaps')}
          </h2>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                  <th className="py-2 pr-3">{t('iotMonitor.device')}</th>
                  <th className="py-2 pr-3">{t('iotMonitor.pressLine')}</th>
                  <th className="py-2 pr-3">{t('iotMonitor.start')}</th>
                  <th className="py-2 pr-3">{t('iotMonitor.end')}</th>
                  <th className="py-2 text-right">{t('iotMonitor.duration')}</th>
                </tr>
              </thead>
              <tbody>
                {gaps.map(g => (
                  <tr key={g.id} className="border-b last:border-0 bg-red-50 hover:bg-red-100">
                    <td className="py-2 pr-3 font-mono text-xs">{g.device_id}</td>
                    <td className="py-2 pr-3">{g.press_line_name}</td>
                    <td className="py-2 pr-3 text-xs">{new Date(g.gap_start).toLocaleString('es-ES')}</td>
                    <td className="py-2 pr-3 text-xs">{new Date(g.gap_end).toLocaleString('es-ES')}</td>
                    <td className="py-2 text-right">
                      <span className="px-2 py-0.5 rounded bg-red-100 text-red-700 text-xs font-semibold">
                        {formatDuration(g.duration_seconds)}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}
