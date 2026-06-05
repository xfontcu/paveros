/**
 * OEE Dashboard — PaverBD
 * Monitoring de OEE con gauges, tendencias y snapshots.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Activity, BarChart3, TrendingDown } from 'lucide-react'
import {
  AreaChart, Area, XAxis, YAxis, CartesianGrid, Tooltip, Legend,
  ResponsiveContainer,
} from 'recharts'
import {
  useOeeSnapshots, useOeeTrends, usePressLines,
} from '../hooks/useApi'
// TODO ZeroTyping: EmptyDropdownNotice pendiente si pressLines vacío — filtro de dashboard no bloqueante
import AiContextButton from '../components/AiContextButton'

type OeeSnapshot = {
  id: string
  calculated_at: string
  shift: string
  press_line_name: string
  oee_pct: number
  availability_pct: number
  performance_pct: number
  quality_pct: number
  good_pieces: number
  total_pieces: number
}

type OeeTrendPoint = {
  date: string
  oee: number
  availability: number
  performance: number
  quality: number
}

type PressLine = {
  id: number
  name: string
}

const TIME_RANGES = [
  { label: '7d', value: 7 },
  { label: '30d', value: 30 },
  { label: '90d', value: 90 },
]

function getGaugeColor(value: number): string {
  if (value >= 85) return 'text-green-600'
  if (value >= 65) return 'text-yellow-500'
  return 'text-red-500'
}

function getGaugeBg(value: number): string {
  if (value >= 85) return 'bg-green-100'
  if (value >= 65) return 'bg-yellow-100'
  return 'bg-red-100'
}

function getGaugeRing(value: number): string {
  if (value >= 85) return 'border-green-400'
  if (value >= 65) return 'border-yellow-400'
  return 'border-red-400'
}

function GaugeCard({ label, value }: { label: string; value: number | undefined }) {
  const v = value ?? 0
  return (
    <div className="bg-white rounded-xl shadow-sm p-5 flex flex-col items-center">
      <p className="text-xs font-medium text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-3">{label}</p>
      <div className={`w-24 h-24 rounded-full border-4 ${getGaugeRing(v)} ${getGaugeBg(v)} flex items-center justify-center`}>
        <span className={`text-2xl font-bold ${getGaugeColor(v)}`}>{v.toFixed(1)}%</span>
      </div>
    </div>
  )
}

export default function OeeDashboard() {
  const { t } = useTranslation()
  const [pressLineId, setPressLineId] = useState<string>('')
  const [days, setDays] = useState(30)

  const { data: pressLinesData, isLoading: loadingLines } = usePressLines()
  const pressLines = (pressLinesData as PressLine[]) || []

  const snapshotFilters: Record<string, unknown> = { days }
  if (pressLineId) snapshotFilters.press_line_id = pressLineId

  const trendFilters: Record<string, unknown> = { days }
  if (pressLineId) trendFilters.press_line_id = pressLineId

  const { data: snapshotsData, isLoading: loadingSnapshots } = useOeeSnapshots(snapshotFilters)
  const { data: trendsData, isLoading: loadingTrends } = useOeeTrends(trendFilters)

  const snapshots = (snapshotsData as OeeSnapshot[]) || []
  const trends = (trendsData as OeeTrendPoint[]) || []

  // Último snapshot para los gauges
  const latest = snapshots.length > 0 ? snapshots[0] : null

  const isLoading = loadingLines || loadingSnapshots || loadingTrends

  if (isLoading) {
    return (
      <div className="space-y-6">
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
          {[...Array(4)].map((_, i) => <div key={i} className="h-36 bg-white rounded-xl animate-pulse" />)}
        </div>
        <div className="h-72 bg-white rounded-xl animate-pulse" />
        <div className="h-64 bg-white rounded-xl animate-pulse" />
      </div>
    )
  }

  const hasData = snapshots.length > 0

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
          <Activity size={24} className="text-paver-blue" /> {t('oee.title')}
        </h1>
        <AiContextButton module="oee" action="summary" label={t('oeeDashboard.analisisIa')} />
        <div className="flex items-center gap-2">
          <select
            className="border rounded-lg px-3 py-1.5 text-sm bg-white"
            value={pressLineId}
            onChange={e => setPressLineId(e.target.value)}
          >
            <option value="">{t('oee.allLines')}</option>
            {pressLines.map(pl => (
              <option key={pl.id} value={pl.id}>{pl.name}</option>
            ))}
          </select>
          <div className="flex border rounded-lg overflow-hidden">
            {TIME_RANGES.map(r => (
              <button
                key={r.value}
                onClick={() => setDays(r.value)}
                className={`px-3 py-1.5 text-sm font-medium transition-colors ${
                  days === r.value
                    ? 'bg-paver-blue text-white'
                    : 'bg-white text-gray-600 hover:bg-gray-50'
                }`}
              >
                {r.label}
              </button>
            ))}
          </div>
        </div>
      </div>

      {!hasData ? (
        /* Empty state */
        <div className="bg-white rounded-xl shadow-sm p-12 text-center">
          <TrendingDown size={48} className="mx-auto text-gray-300 mb-4" />
          <p className="text-gray-600 dark:text-gray-300 text-lg font-medium">{t('oee.noData')}</p>
          <p className="text-gray-500 dark:text-gray-400 text-sm mt-1">{t('oee.createSnapshot')}</p>
        </div>
      ) : (
        <>
          {/* Gauge KPI Cards */}
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
            <GaugeCard label="OEE" value={latest?.oee_pct} />
            <GaugeCard label={t('oee.availability')} value={latest?.availability_pct} />
            <GaugeCard label={t('oee.performance')} value={latest?.performance_pct} />
            <GaugeCard label={t('oee.quality')} value={latest?.quality_pct} />
          </div>

          {/* Trend Chart */}
          {trends.length > 0 && (
            <div className="bg-white rounded-xl shadow-sm p-5">
              <h2 className="text-sm font-semibold text-gray-700 mb-4 flex items-center gap-2">
                <BarChart3 size={16} /> {t('oee.trend')}
              </h2>
              <ResponsiveContainer width="100%" height={300}>
                <AreaChart data={trends} margin={{ top: 5, right: 20, bottom: 5, left: 0 }}>
                  <defs>
                    <linearGradient id="gradOee" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="5%" stopColor="#3b82f6" stopOpacity={0.3} />
                      <stop offset="95%" stopColor="#3b82f6" stopOpacity={0} />
                    </linearGradient>
                    <linearGradient id="gradAvail" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="5%" stopColor="#22c55e" stopOpacity={0.3} />
                      <stop offset="95%" stopColor="#22c55e" stopOpacity={0} />
                    </linearGradient>
                    <linearGradient id="gradPerf" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="5%" stopColor="#eab308" stopOpacity={0.3} />
                      <stop offset="95%" stopColor="#eab308" stopOpacity={0} />
                    </linearGradient>
                    <linearGradient id="gradQual" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="5%" stopColor="#8b5cf6" stopOpacity={0.3} />
                      <stop offset="95%" stopColor="#8b5cf6" stopOpacity={0} />
                    </linearGradient>
                  </defs>
                  <CartesianGrid strokeDasharray="3 3" stroke="#f0f0f0" />
                  <XAxis dataKey="date" tick={{ fontSize: 11 }} />
                  <YAxis tick={{ fontSize: 11 }} domain={[0, 100]} tickFormatter={v => `${v}%`} />
                  <Tooltip formatter={(value) => [`${Number(value).toFixed(1)}%`]} />
                  <Legend wrapperStyle={{ fontSize: 12 }} />
                  <Area type="monotone" dataKey="oee" name="OEE" stroke="#3b82f6" fill="url(#gradOee)" strokeWidth={2} />
                  <Area type="monotone" dataKey="availability" name={t('oee.availability')} stroke="#22c55e" fill="url(#gradAvail)" strokeWidth={2} />
                  <Area type="monotone" dataKey="performance" name={t('oee.performance')} stroke="#eab308" fill="url(#gradPerf)" strokeWidth={2} />
                  <Area type="monotone" dataKey="quality" name={t('oee.quality')} stroke="#8b5cf6" fill="url(#gradQual)" strokeWidth={2} />
                </AreaChart>
              </ResponsiveContainer>
            </div>
          )}

          {/* Snapshots Table */}
          <div className="bg-white rounded-xl shadow-sm p-5">
            <h2 className="text-sm font-semibold text-gray-700 mb-4">{t('oee.recentSnapshots')}</h2>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                    <th className="py-2 pr-3">{t('common.date')}</th>
                    <th className="py-2 pr-3">{t('oee.shift')}</th>
                    <th className="py-2 pr-3">{t('oee.pressLine')}</th>
                    <th className="py-2 pr-3 text-right">OEE%</th>
                    <th className="py-2 pr-3 text-right">{t('oee.availShort')}</th>
                    <th className="py-2 pr-3 text-right">{t('oee.perfShort')}</th>
                    <th className="py-2 pr-3 text-right">{t('oee.qualShort')}</th>
                    <th className="py-2 text-right">{t('oee.goodPieces')}</th>
                  </tr>
                </thead>
                <tbody>
                  {snapshots.map((s) => (
                    <tr key={s.id} className="border-b last:border-0 hover:bg-gray-50">
                      <td className="py-2 pr-3 text-xs">{new Date(s.calculated_at).toLocaleDateString('es-ES')}</td>
                      <td className="py-2 pr-3">{s.shift || '-'}</td>
                      <td className="py-2 pr-3">{s.press_line_name}</td>
                      <td className="py-2 pr-3 text-right">
                        <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                          s.oee_pct >= 85 ? 'bg-green-100 text-green-700' :
                          s.oee_pct >= 65 ? 'bg-yellow-100 text-yellow-700' :
                          'bg-red-100 text-red-700'
                        }`}>
                          {s.oee_pct.toFixed(1)}%
                        </span>
                      </td>
                      <td className="py-2 pr-3 text-right">{s.availability_pct.toFixed(1)}%</td>
                      <td className="py-2 pr-3 text-right">{s.performance_pct.toFixed(1)}%</td>
                      <td className="py-2 pr-3 text-right">{s.quality_pct.toFixed(1)}%</td>
                      <td className="py-2 text-right font-mono text-xs">{s.good_pieces}/{s.total_pieces}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </>
      )}
    </div>
  )
}
