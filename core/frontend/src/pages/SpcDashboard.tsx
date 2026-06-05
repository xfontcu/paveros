/**
 * SpcDashboard — Migration 105
 * SPC real-time: control charts grid, capability, OOC alerts.
 * Dark theme.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { BarChart3, AlertTriangle, CheckCircle, TrendingUp } from 'lucide-react'
import api from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

 
type R = Record<string, any>

function CapBadge({ value, label }: { value: number | null | undefined; label: string }) {
  const v = value ?? 0
  const color = v >= 1.67 ? 'text-green-400' : v >= 1.33 ? 'text-blue-400' : v >= 1.0 ? 'text-yellow-400' : 'text-red-400'
  return (
    <div className="text-center">
      <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      <p className={`text-sm font-bold ${color}`}>{v ? v.toFixed(2) : '-'}</p>
    </div>
  )
}

function MiniChart({ readings, ucl, lcl, centerLine }: {
  readings: R[]; ucl: number | null; lcl: number | null; centerLine: number | null
}) {
  const { t } = useTranslation()

  if (!readings || readings.length === 0) {
    return <div className="h-24 flex items-center justify-center text-xs text-gray-600 dark:text-gray-300">{t('spcDashboard.noData')}</div>
  }

  const values = readings.map((r: R) => r.subgroup_mean as number).filter(v => v != null)
  if (values.length === 0) return <div className="h-24 flex items-center justify-center text-xs text-gray-600 dark:text-gray-300">{t('spcDashboard.noData')}</div>

  const allVals = [...values]
  if (ucl != null) allVals.push(ucl)
  if (lcl != null) allVals.push(lcl)
  const min = Math.min(...allVals)
  const max = Math.max(...allVals)
  const range = max - min || 1

  const w = 280
  const h = 80
  const stepX = w / Math.max(values.length - 1, 1)

  const toY = (v: number) => h - ((v - min) / range) * h

  const points = values.map((v, i) => `${i * stepX},${toY(v)}`).join(' ')

  return (
    <svg viewBox={`-10 -5 ${w + 20} ${h + 10}`} className="w-full h-24" preserveAspectRatio="none">
      {/* UCL */}
      {ucl != null && (
        <line x1={0} y1={toY(ucl)} x2={w} y2={toY(ucl)} stroke="#ef4444" strokeWidth={1} strokeDasharray="4,2" opacity={0.6} />
      )}
      {/* LCL */}
      {lcl != null && (
        <line x1={0} y1={toY(lcl)} x2={w} y2={toY(lcl)} stroke="#ef4444" strokeWidth={1} strokeDasharray="4,2" opacity={0.6} />
      )}
      {/* Center */}
      {centerLine != null && (
        <line x1={0} y1={toY(centerLine)} x2={w} y2={toY(centerLine)} stroke="#c8a96e" strokeWidth={1} opacity={0.4} />
      )}
      {/* Data line */}
      <polyline points={points} fill="none" stroke="#60a5fa" strokeWidth={1.5} />
      {/* OOC dots */}
      {readings.map((r: R, i: number) => {
        const v = r.subgroup_mean as number
        if (v == null) return null
        const isOOC = r.is_out_of_control
        return (
          <circle
            key={i}
            cx={i * stepX}
            cy={toY(v)}
            r={isOOC ? 3 : 2}
            fill={isOOC ? '#ef4444' : '#60a5fa'}
          />
        )
      })}
    </svg>
  )
}

function ChartCard({ chart, onClick }: { chart: R; onClick: () => void }) {
  const { t } = useTranslation()
  const ooc = chart.ooc_7d || 0
  const cpk = chart.cpk
  const statusColor = ooc > 0 ? 'border-red-500/40' : cpk != null && cpk < 1.33 ? 'border-yellow-500/40' : 'border-green-500/40'
  const statusIcon = ooc > 0 ? <AlertTriangle size={14} className="text-red-400" /> :
    cpk != null && cpk < 1.33 ? <TrendingUp size={14} className="text-yellow-400" /> :
    <CheckCircle size={14} className="text-green-400" />

  return (
    <div
      onClick={onClick}
      className={`bg-gray-800/50 rounded-xl border ${statusColor} p-4 cursor-pointer hover:bg-gray-700/30 transition-colors`}
    >
      <div className="flex items-center justify-between mb-2">
        <div className="flex items-center gap-2">
          {statusIcon}
          <span className="text-sm font-semibold text-gray-200">{chart.chart_code}</span>
        </div>
        {ooc > 0 && (
          <span className="text-xs bg-red-500/20 text-red-300 px-2 py-0.5 rounded-full">{ooc} OOC</span>
        )}
      </div>
      <p className="text-xs text-gray-500 dark:text-gray-400 mb-2 truncate">{chart.characteristic_name}</p>

      <div className="flex gap-3 mb-2">
        <CapBadge value={chart.cp} label="Cp" />
        <CapBadge value={chart.cpk} label="Cpk" />
        <CapBadge value={chart.pp} label="Pp" />
        <CapBadge value={chart.ppk} label="Ppk" />
      </div>

      {chart.last_mean != null && (
        <p className="text-xs text-gray-600 dark:text-gray-300">
          {t('spcDashboard.lastMean')}: <span className="text-gray-300">{Number(chart.last_mean).toFixed(3)}</span>
        </p>
      )}
    </div>
  )
}

function ChartDetail({ chartId, onClose }: { chartId: string; onClose: () => void }) {
  const { t } = useTranslation()
  const [data, setData] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    api.get(`/quality-reactive/spc/chart/${chartId}`)
      .then(r => setData(r.data))
      .catch(() => setData(null))
      .finally(() => setLoading(false))
  }, [chartId])

  if (loading) {
    return (
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-6">
        <p className="text-sm text-gray-600 dark:text-gray-300">{t('spc.loading')}</p>
      </div>
    )
  }

  if (!data) return null

  const chart = data.chart || {}
  const readings = data.readings || []

  return (
    <div className="bg-gray-800/50 rounded-xl border border-[#c8a96e]/30 p-6 space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h3 className="text-lg font-semibold text-gray-200">{chart.chart_code} - {chart.characteristic_name}</h3>
          <p className="text-xs text-gray-500 dark:text-gray-400">
            {t('spcDashboard.usl')}: {chart.usl ?? '-'} | {t('spcDashboard.lsl')}: {chart.lsl ?? '-'} | {t('spcDashboard.target')}: {chart.target_value ?? '-'}
          </p>
        </div>
        <button onClick={onClose} className="text-sm text-gray-500 dark:text-gray-400 hover:text-gray-200">{t('spc.close')}</button>
      </div>

      <div>
        <p className="text-xs text-gray-500 dark:text-gray-400 mb-1">{t('spcDashboard.xChart')}</p>
        <MiniChart
          readings={readings}
          ucl={chart.ucl}
          lcl={chart.lcl}
          centerLine={chart.center_line}
        />
      </div>

      {/* R chart */}
      <div>
        <p className="text-xs text-gray-500 dark:text-gray-400 mb-1">{t('spcDashboard.rChart')}</p>
        <div className="h-16">
          {readings.length > 0 ? (
            <svg viewBox={`-10 -5 300 70`} className="w-full h-16" preserveAspectRatio="none">
              {(() => {
                const rValues = readings.map((r: R) => r.subgroup_range as number).filter((v: number) => v != null)
                if (rValues.length === 0) return null
                const maxR = Math.max(...rValues, 0.001)
                const stepX = 280 / Math.max(rValues.length - 1, 1)
                const pts = rValues.map((v: number, i: number) => `${i * stepX},${60 - (v / maxR) * 60}`).join(' ')
                return <polyline points={pts} fill="none" stroke="#f59e0b" strokeWidth={1.5} />
              })()}
            </svg>
          ) : <p className="text-xs text-gray-600 dark:text-gray-300 text-center">{t('spcDashboard.noRangeData')}</p>}
        </div>
      </div>

      {/* Readings table */}
      <div className="overflow-x-auto max-h-48">
        <table className="min-w-full text-xs">
          <thead>
            <tr className="border-b border-gray-700">
              <th className="px-2 py-1 text-left text-gray-500 dark:text-gray-400">{t('spcDashboard.subgroup')}</th>
              <th className="px-2 py-1 text-left text-gray-500 dark:text-gray-400">X&#772;</th>
              <th className="px-2 py-1 text-left text-gray-500 dark:text-gray-400">R</th>
              <th className="px-2 py-1 text-left text-gray-500 dark:text-gray-400">OOC</th>
              <th className="px-2 py-1 text-left text-gray-500 dark:text-gray-400">{t('spcDashboard.date')}</th>
            </tr>
          </thead>
          <tbody>
            {readings.map((r: R, i: number) => (
              <tr key={i} className={`border-b border-gray-700/50 ${r.is_out_of_control ? 'bg-red-500/10' : ''}`}>
                <td className="px-2 py-1 text-gray-300">{r.subgroup_number}</td>
                <td className="px-2 py-1 text-gray-200 font-mono">{r.subgroup_mean != null ? Number(r.subgroup_mean).toFixed(3) : '-'}</td>
                <td className="px-2 py-1 text-gray-200 font-mono">{r.subgroup_range != null ? Number(r.subgroup_range).toFixed(3) : '-'}</td>
                <td className="px-2 py-1">{r.is_out_of_control ? <AlertTriangle size={12} className="text-red-400" /> : <CheckCircle size={12} className="text-green-400" />}</td>
                <td className="px-2 py-1 text-gray-500 dark:text-gray-400">{r.measured_at ? new Date(r.measured_at).toLocaleDateString() : '-'}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}

export default function SpcDashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)
  const [selectedChart, setSelectedChart] = useState<string | null>(null)

  useEffect(() => {
    api.get('/quality-reactive/spc/dashboard')
      .then(r => setData(r.data))
      .catch(() => setData(null))
      .finally(() => setLoading(false))
  }, [])

  const charts = data?.charts || []
  const summary = data?.summary || {}

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('spc.title')}
      />

      {/* Summary */}
      <div className="grid grid-cols-3 gap-4">
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('spc.activeCharts')}</p>
          <p className="text-2xl font-bold text-gray-100 mt-1">{loading ? '...' : summary.total_charts || 0}</p>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-red-500/30 p-4">
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('spc.withOOC')}</p>
          <p className="text-2xl font-bold text-red-400 mt-1">{loading ? '...' : summary.ooc_charts_7d || 0}</p>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-yellow-500/30 p-4">
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('spc.lowCpk')}</p>
          <p className="text-2xl font-bold text-yellow-400 mt-1">{loading ? '...' : summary.low_cpk_count || 0}</p>
        </div>
      </div>

      {/* Detail panel */}
      {selectedChart && (
        <ChartDetail chartId={selectedChart} onClose={() => setSelectedChart(null)} />
      )}

      {/* Charts Grid */}
      {loading ? (
        <div className="flex items-center justify-center h-32">
          <div className="animate-spin h-8 w-8 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
        </div>
      ) : charts.length === 0 ? (
        <div className="text-center py-16 bg-gray-800/50 rounded-xl border border-gray-700/50">
          <BarChart3 size={48} className="mx-auto text-gray-600 mb-4" />
          <p className="text-gray-500 dark:text-gray-400">{t('spc.noCharts')}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('spc.noChartsHelp')}</p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {charts.map((c: R) => (
            <ChartCard
              key={c.chart_id}
              chart={c}
              onClick={() => setSelectedChart(c.chart_id)}
            />
          ))}
        </div>
      )}
    </div>
  )
}
