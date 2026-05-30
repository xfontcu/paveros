/**
 * TelemetryOverview — Vista global de telemetría de todas las máquinas.
 * Grid de tarjetas con status LED, último heartbeat, mini-gauge OEE.
 * Ruta: /telemetry
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Wifi, WifiOff, AlertCircle, Clock, Settings2,
  Loader2, Search, Filter,
} from 'lucide-react'
import { useTelemetryDashboard } from '../hooks/useApi'

const getStatusConfig = (t: (key: string) => string): Record<string, { color: string; label: string; pulse?: boolean }> => ({
  online:  { color: 'bg-green-500', label: t('telemetryOverview.statusOnline'), pulse: true },
  warning: { color: 'bg-yellow-500', label: t('telemetryOverview.statusWarning'), pulse: true },
  offline: { color: 'bg-gray-500', label: t('telemetryOverview.statusOffline') },
  error:   { color: 'bg-red-500', label: t('telemetryOverview.statusError'), pulse: true },
  stale:   { color: 'bg-orange-500', label: t('telemetryOverview.statusStale') },
  no_data: { color: 'bg-gray-600', label: t('telemetryOverview.statusNoData') },
})

interface TelemetryMachine {
  machine_id: string
  machine_name: string
  asset_code: string
  machine_category: string
  effective_status: string
  is_iot_connected: boolean
  last_heartbeat_at: string | null
  last_spindle_power_kw: number | null
  last_vibration_mm_s: number | null
  last_temperature_c: number | null
  minutes_since_heartbeat: number | null
  [key: string]: unknown
}

const getCategoryLabels = (t: (key: string) => string): Record<string, string> => ({
  cnc_mill: t('telemetryOverview.categoryCncMill'),
  cnc_lathe: t('telemetryOverview.categoryCncLathe'),
  grinder: t('telemetryOverview.categoryGrinder'),
  edm_wire: t('telemetryOverview.categoryEdmWire'),
  edm_sink: t('telemetryOverview.categoryEdmSink'),
  saw: t('telemetryOverview.categorySaw'),
  cmm: t('telemetryOverview.categoryCmm'),
  bench: t('telemetryOverview.categoryBench'),
  other: t('telemetryOverview.categoryOther'),
})

export default function TelemetryOverview() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [categoryFilter, setCategoryFilter] = useState<string>('')
  const [iotOnly, setIotOnly] = useState(false)
  const [search, setSearch] = useState('')

  const STATUS_CONFIG = getStatusConfig(t)
  const CATEGORY_LABELS = getCategoryLabels(t)

  const { data: machines, isLoading } = useTelemetryDashboard({
    category: categoryFilter || undefined,
    iot_only: iotOnly || undefined,
  })

  const list = normalizeApiList<TelemetryMachine>(machines)
  const filtered = list.filter(m =>
    !search || m.machine_name?.toLowerCase().includes(search.toLowerCase())
      || m.asset_code?.toLowerCase().includes(search.toLowerCase())
  )

  // Stats
  const onlineCount = list.filter(m => m.effective_status === 'online').length
  const warningCount = list.filter(m => m.effective_status === 'warning' || m.effective_status === 'error').length
  const iotConnected = list.filter(m => m.is_iot_connected).length

  if (isLoading) {
    return (
      <div className="flex items-center justify-center py-20">
        <Loader2 className="w-8 h-8 animate-spin text-gray-600 dark:text-gray-300" />
      </div>
    )
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-black text-white">{t('telemetry.title')}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">{t('telemetry.subtitle')}</p>
        </div>
        <div className="flex items-center gap-4">
          <div className="flex items-center gap-2 px-3 py-1.5 bg-green-900/30 border border-green-700 rounded-lg">
            <Wifi className="w-4 h-4 text-green-400" />
            <span className="text-sm font-bold text-green-400">{onlineCount} {t('telemetryOverview.online')}</span>
          </div>
          {warningCount > 0 && (
            <div className="flex items-center gap-2 px-3 py-1.5 bg-yellow-900/30 border border-yellow-700 rounded-lg">
              <AlertCircle className="w-4 h-4 text-yellow-400" />
              <span className="text-sm font-bold text-yellow-400">{warningCount} {t('telemetryOverview.alerts')}</span>
            </div>
          )}
          <div className="flex items-center gap-2 px-3 py-1.5 bg-gray-800 border border-gray-700 rounded-lg">
            <Settings2 className="w-4 h-4 text-gray-500 dark:text-gray-400" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{iotConnected}/{list.length} {t('telemetryOverview.iot')}</span>
          </div>
        </div>
      </div>

      {/* Filtros */}
      <div className="flex items-center gap-3 flex-wrap">
        <div className="relative flex-1 max-w-xs">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-600 dark:text-gray-300" />
          <input
            type="text"
            placeholder={t('telemetryOverview.buscarMaquina')}
            value={search}
            onChange={e => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none"
          />
        </div>
        <select
          value={categoryFilter}
          onChange={e => setCategoryFilter(e.target.value)}
          className="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white focus:border-blue-500 focus:outline-none"
        >
          <option value="">{t('telemetryOverview.allCategories')}</option>
          {Object.entries(CATEGORY_LABELS).map(([k, v]) => (
            <option key={k} value={k}>{v}</option>
          ))}
        </select>
        <button
          onClick={() => setIotOnly(!iotOnly)}
          className={`flex items-center gap-2 px-3 py-2 rounded-lg border text-sm font-bold transition-colors ${
            iotOnly
              ? 'bg-blue-900/40 border-blue-600 text-blue-400'
              : 'bg-gray-800 border-gray-700 text-gray-500 dark:text-gray-400 hover:text-white'
          }`}
        >
          <Filter className="w-4 h-4" />
          {t('telemetryOverview.iotOnly')}
        </button>
      </div>

      {/* Grid de máquinas */}
      {filtered.length === 0 ? (
        <div className="text-center py-16">
          <WifiOff className="w-12 h-12 text-gray-600 mx-auto mb-3" />
          <p className="text-lg text-gray-600 dark:text-gray-300">{t('telemetryOverview.noMachinesWithTelemetry')}</p>
          <p className="text-sm text-gray-600 mt-1">
            {t('telemetryOverview.configureIoT')}
          </p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
          {filtered.map((m: TelemetryMachine) => {
            const statusCfg = STATUS_CONFIG[m.effective_status] || STATUS_CONFIG.no_data
            return (
              <button
                key={m.machine_id}
                onClick={() => navigate(`/machines/${m.machine_id}/telemetry`)}
                className="bg-gray-800 border border-gray-700 rounded-xl p-4 text-left hover:border-gray-500 hover:bg-gray-750 transition-all group"
              >
                {/* Header */}
                <div className="flex items-center justify-between mb-3">
                  <div className="flex items-center gap-2">
                    <div className={`w-3 h-3 rounded-full ${statusCfg.color} ${statusCfg.pulse ? 'animate-pulse' : ''}`} />
                    <span className="text-xs font-mono text-gray-600 dark:text-gray-300">{m.asset_code}</span>
                  </div>
                  <span className="text-[10px] text-gray-600 uppercase font-bold">
                    {CATEGORY_LABELS[m.machine_category] || m.machine_category}
                  </span>
                </div>

                {/* Nombre */}
                <h3 className="text-sm font-bold text-white group-hover:text-blue-400 transition-colors truncate">
                  {m.machine_name}
                </h3>

                {/* Sensores mini */}
                {m.last_heartbeat_at ? (
                  <div className="mt-3 grid grid-cols-3 gap-2">
                    {m.last_spindle_power_kw !== null && (
                      <div className="text-center">
                        <span className="text-[10px] text-gray-600 dark:text-gray-300 block">{t('telemetryOverview.power')}</span>
                        <span className="text-xs font-mono font-bold text-gray-300">
                          {m.last_spindle_power_kw?.toFixed(1)} {t('telemetryOverview.kw')}
                        </span>
                      </div>
                    )}
                    {m.last_vibration_mm_s !== null && (
                      <div className="text-center">
                        <span className="text-[10px] text-gray-600 dark:text-gray-300 block">{t('telemetryOverview.vibration')}</span>
                        <span className="text-xs font-mono font-bold text-gray-300">
                          {m.last_vibration_mm_s?.toFixed(1)} {t('telemetryOverview.mms')}
                        </span>
                      </div>
                    )}
                    {m.last_temperature_c !== null && (
                      <div className="text-center">
                        <span className="text-[10px] text-gray-600 dark:text-gray-300 block">{t('telemetryOverview.temp')}</span>
                        <span className="text-xs font-mono font-bold text-gray-300">
                          {m.last_temperature_c?.toFixed(0)}{t('telemetryOverview.celsius')}
                        </span>
                      </div>
                    )}
                  </div>
                ) : (
                  <div className="mt-3 flex items-center gap-1.5">
                    <WifiOff className="w-3 h-3 text-gray-600" />
                    <span className="text-[10px] text-gray-600">{t('telemetryOverview.noTelemetry')}</span>
                  </div>
                )}

                {/* Footer */}
                <div className="mt-3 pt-2 border-t border-gray-700/50 flex items-center justify-between">
                  <span className={`text-[10px] font-bold ${statusCfg.color.replace('bg-', 'text-')}`}>
                    {statusCfg.label}
                  </span>
                  {m.last_heartbeat_at && (
                    <span className="text-[10px] text-gray-600 flex items-center gap-1">
                      <Clock className="w-3 h-3" />
                      {m.minutes_since_heartbeat != null
                        ? m.minutes_since_heartbeat < 1 ? `<1 ${t('telemetryOverview.min')}` : `${m.minutes_since_heartbeat} ${t('telemetryOverview.min')}`
                        : '—'}
                    </span>
                  )}
                </div>
              </button>
            )
          })}
        </div>
      )}
    </div>
  )
}
