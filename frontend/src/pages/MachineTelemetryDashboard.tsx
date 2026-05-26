/**
 * MachineTelemetryDashboard — Dashboard completo de una máquina.
 * Header + OEE Gauge + Sensores + Señales MES + Quality Flags.
 * Ruta: /machines/:id/telemetry
 */
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  ArrowLeft, Loader2, Wifi, WifiOff, AlertCircle, Settings2,
  Activity, Clock,
} from 'lucide-react'
import { useMachineLatest, useMachineOEE, useMachineSignals, useQualityFlags, useAcknowledgeFlag } from '../hooks/useApi'
import OEEGaugeCard from '../components/OEEGaugeCard'
import SensorGaugePanel from '../components/SensorGaugePanel'
import MachineSignalTimeline from '../components/MachineSignalTimeline'
import QualityFlagBadge from '../components/QualityFlagBadge'

interface MachineLatestData {
  machine_name: string
  asset_code: string
  machine_category: string
  effective_status: string
  is_iot_connected: boolean
  last_heartbeat_at: string | null
  total_hours_operated: number | null
  mtbf_hours: number | null
  mttr_hours: number | null
  target_oee_pct: number | null
  last_spindle_power_kw: number | null
  last_vibration_mm_s: number | null
  last_temperature_c: number | null
  last_coolant_pressure_bar: number | null
  last_humidity_pct: number | null
  last_is_anomaly: boolean | undefined
}

interface MachineSignalItem {
  id: string
  signal_type: string
  signal_value: number
  recorded_at: string
  is_processed: boolean
  [key: string]: unknown
}

interface QualityFlagItem {
  flag_id: string
  flag_type: string
  severity: 'info' | 'warning' | 'critical'
  title: string
  detail?: string
  metric_value?: number
  metric_threshold?: number
  is_acknowledged: boolean
  flag_created_at: string
  [key: string]: unknown
}

export default function MachineTelemetryDashboard() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const machineId = id || ''

  const { data: latest, isLoading } = useMachineLatest(machineId)
  const { data: oeeData } = useMachineOEE(machineId)
  const { data: signals } = useMachineSignals(machineId, { hours: 24 })
  const { data: flags } = useQualityFlags({ machine_id: machineId, acknowledged: false })
  const ackMutation = useAcknowledgeFlag()

  if (isLoading || !latest) {
    return (
      <div className="flex items-center justify-center py-20">
        <Loader2 className="w-8 h-8 animate-spin text-gray-500" />
      </div>
    )
  }

  const m = latest as unknown as MachineLatestData
  const oeeSnapshots = oeeData?.snapshots || []
  const lastOEE = oeeSnapshots[0] // Most recent
  const targets = oeeData?.targets
  const signalList = normalizeApiList<MachineSignalItem>(signals)
  const flagList = normalizeApiList<QualityFlagItem>(flags)

  const isConnected = m.is_iot_connected
  const statusColors: Record<string, string> = {
    online: 'text-green-400',
    warning: 'text-yellow-400',
    offline: 'text-gray-400',
    error: 'text-red-400',
    stale: 'text-orange-400',
    no_data: 'text-gray-500',
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-4">
          <button
            onClick={() => navigate('/telemetry')}
            className="p-2 rounded-lg bg-gray-800 border border-gray-700 hover:bg-gray-700 transition-colors"
          >
            <ArrowLeft className="w-5 h-5 text-gray-400" />
          </button>
          <div>
            <div className="flex items-center gap-3">
              <h1 className="text-2xl font-black text-white">{m.machine_name}</h1>
              <span className="text-xs font-mono text-gray-500 bg-gray-800 px-2 py-1 rounded">
                {m.asset_code}
              </span>
              {isConnected ? (
                <Wifi className="w-5 h-5 text-green-400" />
              ) : (
                <WifiOff className="w-5 h-5 text-gray-500" />
              )}
            </div>
            <div className="flex items-center gap-4 mt-1">
              <span className="text-xs text-gray-500">
                {m.machine_category}
              </span>
              <span className={`text-xs font-bold ${statusColors[m.effective_status] || 'text-gray-500'}`}>
                {m.effective_status}
              </span>
              {m.last_heartbeat_at && (
                <span className="text-xs text-gray-600 flex items-center gap-1">
                  <Clock className="w-3 h-3" />
                  {t('machineTelemetry.lastHeartbeat')}: {new Date(m.last_heartbeat_at).toLocaleString('es-ES')}
                </span>
              )}
            </div>
          </div>
        </div>

        <div className="flex items-center gap-3">
          {/* Quality Flags Badge */}
          <QualityFlagBadge
            flags={flagList}
            onAcknowledge={(flagId) => ackMutation.mutate(flagId)}
          />
          <button
            onClick={() => navigate(`/machines`)}
            className="flex items-center gap-2 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-400 hover:text-white transition-colors"
          >
            <Settings2 className="w-4 h-4" />
            {t('telemetry.configure')}
          </button>
        </div>
      </div>

      {/* Machine stats bar */}
      <div className="grid grid-cols-4 gap-4">
        <div className="bg-gray-800 border border-gray-700 rounded-xl p-4 text-center">
          <span className="text-[10px] text-gray-500 uppercase font-bold block">{t('machineTelemetry.operatedHours')}</span>
          <span className="text-xl font-mono font-black text-white">
            {m.total_hours_operated?.toLocaleString() || '—'}
          </span>
        </div>
        <div className="bg-gray-800 border border-gray-700 rounded-xl p-4 text-center">
          <span className="text-[10px] text-gray-500 uppercase font-bold block">MTBF</span>
          <span className="text-xl font-mono font-black text-white">
            {m.mtbf_hours ? `${m.mtbf_hours}h` : '—'}
          </span>
        </div>
        <div className="bg-gray-800 border border-gray-700 rounded-xl p-4 text-center">
          <span className="text-[10px] text-gray-500 uppercase font-bold block">MTTR</span>
          <span className="text-xl font-mono font-black text-white">
            {m.mttr_hours ? `${m.mttr_hours}h` : '—'}
          </span>
        </div>
        <div className="bg-gray-800 border border-gray-700 rounded-xl p-4 text-center">
          <span className="text-[10px] text-gray-500 uppercase font-bold block">Target OEE</span>
          <span className="text-xl font-mono font-black text-blue-400">
            {m.target_oee_pct ? `${m.target_oee_pct}%` : '—'}
          </span>
        </div>
      </div>

      {/* Row 1: OEE + Sensores */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <OEEGaugeCard
          availability={lastOEE?.availability_pct ?? null}
          performance={lastOEE?.performance_pct ?? null}
          quality={lastOEE?.quality_pct ?? null}
          oee={lastOEE?.oee_pct ?? null}
          targetOEE={targets?.target_oee_pct}
          targetAvailability={targets?.target_availability_pct}
          targetPerformance={targets?.target_performance_pct}
          targetQuality={targets?.target_quality_pct}
        />

        <SensorGaugePanel
          data={m.last_heartbeat_at ? {
            spindle_power_kw: m.last_spindle_power_kw,
            vibration_mm_s: m.last_vibration_mm_s,
            temperature_c: m.last_temperature_c,
            coolant_pressure_bar: m.last_coolant_pressure_bar,
            humidity_pct: m.last_humidity_pct,
            is_anomaly: m.last_is_anomaly ?? undefined,
          } : null}
          lastHeartbeat={m.last_heartbeat_at}
          effectiveStatus={m.effective_status}
        />
      </div>

      {/* Row 2: Señales MES */}
      <MachineSignalTimeline signals={signalList} />

      {/* Row 3: Quality Flags detallados */}
      {flagList.length > 0 && (
        <div className="bg-gray-800 border border-gray-700 rounded-2xl p-5">
          <h3 className="text-sm font-bold text-gray-400 uppercase tracking-wider mb-4">
            Quality Flags ({flagList.length})
          </h3>
          <div className="space-y-2">
            {flagList.map((flag) => {
              const severityColors: Record<string, string> = {
                critical: 'border-red-700 bg-red-900/20',
                warning: 'border-yellow-700 bg-yellow-900/20',
                info: 'border-blue-700 bg-blue-900/20',
              }
              const severityTextColors: Record<string, string> = {
                critical: 'text-red-400',
                warning: 'text-yellow-400',
                info: 'text-blue-400',
              }
              return (
                <div
                  key={flag.flag_id}
                  className={`flex items-center gap-3 px-4 py-3 rounded-xl border ${severityColors[flag.severity] || ''}`}
                >
                  <AlertCircle className={`w-4 h-4 ${severityTextColors[flag.severity]} flex-shrink-0`} />
                  <div className="flex-1 min-w-0">
                    <p className={`text-sm font-bold ${severityTextColors[flag.severity]}`}>{flag.title}</p>
                    {flag.detail && <p className="text-xs text-gray-500 mt-0.5">{flag.detail}</p>}
                  </div>
                  <span className="text-[10px] text-gray-600 font-mono">
                    {new Date(flag.flag_created_at).toLocaleString('es-ES')}
                  </span>
                  <button
                    onClick={() => ackMutation.mutate(flag.flag_id)}
                    disabled={ackMutation.isPending}
                    className="px-2.5 py-1 rounded-lg bg-gray-700 hover:bg-gray-600 text-xs text-gray-400 hover:text-green-400 font-bold transition-colors"
                  >
                    ACK
                  </button>
                </div>
              )
            })}
          </div>
        </div>
      )}

      {/* No IoT message */}
      {!isConnected && !m.last_heartbeat_at && (
        <div className="bg-gray-800 border border-gray-700 rounded-2xl p-8 text-center">
          <Activity className="w-12 h-12 text-gray-600 mx-auto mb-3" />
          <h3 className="text-lg font-bold text-gray-400">{t('telemetry.noIot')}</h3>
          <p className="text-sm text-gray-500 mt-2 max-w-md mx-auto">
            {t('machineTelemetry.iotNotConfigured')} <code className="mx-1 px-1.5 py-0.5 bg-gray-700 rounded text-xs">{t('machineTelemetry.iotDeviceId')}</code> {t('machineTelemetry.iotConfigMessage')}
          </p>
        </div>
      )}
    </div>
  )
}
