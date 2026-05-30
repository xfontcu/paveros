/**
 * SpareKpiDashboard — Migration 179
 * Executive KPI Dashboard: Fill Rate, Obsolescence, Semaphore, Costing.
 * 8 top KPIs + 4 expandable analytics tabs
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import {
  Target, DollarSign, AlertTriangle, TrendingDown, Clock, Shield, Wrench,
  RefreshCw, BarChart3, Activity,
} from 'lucide-react'
import { spareParts } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'

 
type R = Record<string, any>

function StatCard({ icon: Icon, label, value, color, subtext }: {
  icon: typeof Target; label: string; value: string | number; color: string; subtext?: string
}) {
  const colors: Record<string, string> = {
    green: 'from-green-500/20 to-green-600/5 border-green-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    red: 'from-red-500/20 to-red-600/5 border-red-500/30',
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    cyan: 'from-cyan-500/20 to-cyan-600/5 border-cyan-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
  }
  const iconColors: Record<string, string> = {
    green: 'text-green-400', yellow: 'text-yellow-400', red: 'text-red-400',
    blue: 'text-blue-400', cyan: 'text-cyan-400', purple: 'text-purple-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color] || colors.blue}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color] || 'text-gray-500 dark:text-gray-400'} />
        <span className="text-xs text-gray-500 dark:text-gray-400 font-medium">{label}</span>
      </div>
      <div className="mt-2 text-2xl font-bold text-white">{value}</div>
      {subtext && <div className="text-xs text-gray-600 dark:text-gray-300 mt-1">{subtext}</div>}
    </div>
  )
}

function SemaphoreTab({ data }: { data: R[] }) {
  const { t } = useTranslation()

  if (!data || data.length === 0) {
    return <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareKpiDashboard.noSemaphoreData')}</div>
  }

  // Sort RED first
  const sorted = [...data].sort((a, b) => {
    const order: Record<string, number> = { RED: 0, YELLOW: 1, GREEN: 2, GREY: 3 }
    return (order[a.semaphore] ?? 99) - (order[b.semaphore] ?? 99)
  })

  const semaphoreColor: Record<string, string> = {
    RED: 'bg-red-500/30 border-red-500/50',
    YELLOW: 'bg-yellow-500/30 border-yellow-500/50',
    GREEN: 'bg-green-500/30 border-green-500/50',
    GREY: 'bg-gray-500/20 border-gray-500/30',
  }

  const semaphoreCircle: Record<string, string> = {
    RED: 'bg-red-500 shadow-lg shadow-red-500/50',
    YELLOW: 'bg-yellow-500 shadow-lg shadow-yellow-500/50',
    GREEN: 'bg-green-500 shadow-lg shadow-green-500/50',
    GREY: 'bg-gray-500',
  }

  return (
    <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
            <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.die')}</th>
            <th className="text-center px-4 py-3 font-medium w-20">{t('spareKpiDashboard.status')}</th>
            <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.message')}</th>
            <th className="text-center px-4 py-3 font-medium w-32">{t('spareKpiDashboard.totalComponents')}</th>
            <th className="text-center px-4 py-3 font-medium w-32">{t('spareKpiDashboard.zeroStock')}</th>
            <th className="text-center px-4 py-3 font-medium w-32">{t('spareKpiDashboard.belowMinimum')}</th>
          </tr>
        </thead>
        <tbody>
          {sorted.map((row: R, i: number) => (
            <tr key={i} className={`border-b border-gray-800/50 hover:bg-gray-800/20 ${semaphoreColor[row.semaphore] || ''}`}>
              <td className="px-4 py-3">
                <EntityLink type="die" id={row.die_id} label={row.die_number} showIcon={false} fallback="-" />
              </td>
              <td className="px-4 py-3 text-center">
                <div className={`inline-block w-4 h-4 rounded-full ${semaphoreCircle[row.semaphore] || semaphoreCircle.GREY}`} />
              </td>
              <td className="px-4 py-3 text-white text-xs">{row.semaphore_message || '-'}</td>
              <td className="px-4 py-3 text-center font-semibold text-white">{row.total_components || 0}</td>
              <td className="px-4 py-3 text-center font-semibold text-red-300">{row.components_zero_stock || 0}</td>
              <td className="px-4 py-3 text-center font-semibold text-yellow-300">{row.components_low_stock || 0}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function FillRateTab({ data }: { data: R[] }) {
  const { t } = useTranslation()

  if (!data || data.length === 0) {
    return <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareKpiDashboard.noFillRateData')}</div>
  }

  const statusColor: Record<string, string> = {
    EXCELLENT: 'bg-green-500/20 text-green-300',
    GOOD: 'bg-blue-500/20 text-blue-300',
    ACCEPTABLE: 'bg-yellow-500/20 text-yellow-300',
    POOR: 'bg-red-500/20 text-red-300',
  }

  return (
    <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
            <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.month')}</th>
            <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.category')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.requests')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.fulfilled')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.notFulfilled')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.fillRatePercent')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.status')}</th>
          </tr>
        </thead>
        <tbody>
          {data.map((row: R, i: number) => (
            <tr key={i} className="border-b border-gray-800/50 hover:bg-gray-800/20">
              <td className="px-4 py-3 text-gray-300 text-xs">
                {row.month_start ? new Date(row.month_start).toLocaleDateString('es-ES', { month: 'long', year: 'numeric' }) : '-'}
              </td>
              <td className="px-4 py-3 text-white">{row.category || '-'}</td>
              <td className="px-4 py-3 text-center font-semibold text-white">{row.total_requests || 0}</td>
              <td className="px-4 py-3 text-center font-semibold text-green-300">{row.fulfilled_from_stock || 0}</td>
              <td className="px-4 py-3 text-center font-semibold text-red-300">{row.not_fulfilled || 0}</td>
              <td className="px-4 py-3 text-center">
                <span className="font-bold text-white">{Number(row.fill_rate_pct).toFixed(1)}%</span>
              </td>
              <td className="px-4 py-3 text-center">
                <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${statusColor[row.fill_rate_status] || statusColor.ACCEPTABLE}`}>
                  {row.fill_rate_status || '-'}
                </span>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function ObsolescenceTab({ data, onDetect }: { data: R[]; onDetect: () => void }) {
  const { t } = useTranslation()
  const [detecting, setDetecting] = useState(false)

  const handleDetect = async () => {
    setDetecting(true)
    try {
      await spareParts.detectObsolescence({ months_threshold: 6, min_value_eur: 100 })
      onDetect()
    } catch { /* silent */ }
    finally { setDetecting(false) }
  }

  if (!data || data.length === 0) {
    return (
      <div className="text-center py-8 text-gray-600 dark:text-gray-300">
        {t('spareKpiDashboard.noObsolescenceData')}
        <div className="mt-4">
          <button
            onClick={handleDetect}
            disabled={detecting}
            className="px-4 py-2 rounded-lg bg-cyan-600 hover:bg-cyan-700 text-white text-sm disabled:opacity-50 flex items-center gap-2 mx-auto"
          >
            <RefreshCw size={16} className={detecting ? 'animate-spin' : ''} />
            {detecting ? t('spareKpiDashboard.detecting') : t('spareKpiDashboard.detectObsolescence')}
          </button>
        </div>
      </div>
    )
  }

  const statusColor: Record<string, string> = {
    SCRAP: 'bg-red-500/20 text-red-300',
    PROVISION_100: 'bg-orange-500/20 text-orange-300',
    PROVISION_50: 'bg-yellow-500/20 text-yellow-300',
    REVIEW: 'bg-blue-500/20 text-blue-300',
  }

  return (
    <div className="space-y-4">
      <div className="flex justify-end">
        <button
          onClick={handleDetect}
          disabled={detecting}
          className="px-4 py-2 rounded-lg bg-cyan-600 hover:bg-cyan-700 text-white text-sm disabled:opacity-50 flex items-center gap-2"
        >
          <RefreshCw size={16} className={detecting ? 'animate-spin' : ''} />
          {detecting ? t('spareKpiDashboard.detecting') : t('spareKpiDashboard.detectObsolescence')}
        </button>
      </div>
      <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
              <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.v64Code')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.component')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.die')}</th>
              <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.status')}</th>
              <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.monthsWithoutMovement')}</th>
              <th className="text-right px-4 py-3 font-medium">{t('spareKpiDashboard.valueEur')}</th>
              <th className="text-right px-4 py-3 font-medium">{t('spareKpiDashboard.suggestedProvisionEur')}</th>
            </tr>
          </thead>
          <tbody>
            {data.map((row: R, i: number) => (
              <tr key={i} className="border-b border-gray-800/50 hover:bg-gray-800/20">
                <td className="px-4 py-3 font-mono text-xs text-blue-300">{row.v64_code || row.spare_code}</td>
                <td className="px-4 py-3 text-white text-xs">{row.component_name || '-'}</td>
                <td className="px-4 py-3 text-xs">
                  <EntityLink type="die" id={row.die_id} label={row.die_number} showIcon={false} fallback="-" />
                </td>
                <td className="px-4 py-3 text-center">
                  <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${statusColor[row.obsolescence_status] || statusColor.REVIEW}`}>
                    {row.obsolescence_status || '-'}
                  </span>
                </td>
                <td className="px-4 py-3 text-center font-semibold text-yellow-300">{row.months_without_movement || 0}</td>
                <td className="px-4 py-3 text-right text-gray-300 font-mono text-xs">
                  {Number(row.cost_total_live_eur).toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })} EUR
                </td>
                <td className="px-4 py-3 text-right text-orange-300 font-mono text-xs font-semibold">
                  {Number(row.suggested_provision_eur).toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })} EUR
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function PreventiveVsCorrativeTab({ data }: { data: R[] }) {
  const { t } = useTranslation()

  if (!data || data.length === 0) {
    return <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareKpiDashboard.noPrevCorrData')}</div>
  }

  const typeColor: Record<string, string> = {
    preventive: 'bg-green-500/20 text-green-300',
    corrective: 'bg-red-500/20 text-red-300',
  }

  return (
    <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
            <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.month')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.type')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.movements')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.uniqueSpares')}</th>
            <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.uniqueDies')}</th>
          </tr>
        </thead>
        <tbody>
          {data.map((row: R, i: number) => (
            <tr key={i} className="border-b border-gray-800/50 hover:bg-gray-800/20">
              <td className="px-4 py-3 text-gray-300 text-xs">
                {row.month_start ? new Date(row.month_start).toLocaleDateString('es-ES', { month: 'long', year: 'numeric' }) : '-'}
              </td>
              <td className="px-4 py-3 text-center">
                <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${typeColor[row.maintenance_type] || typeColor.preventive}`}>
                  {row.maintenance_type === 'preventive' ? t('spareKpiDashboard.preventive') : t('spareKpiDashboard.corrective')}
                </span>
              </td>
              <td className="px-4 py-3 text-center font-semibold text-white">{row.movement_count || 0}</td>
              <td className="px-4 py-3 text-center font-semibold text-blue-300">{row.unique_spares || 0}</td>
              <td className="px-4 py-3 text-center font-semibold text-cyan-300">{row.unique_dies || 0}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function LifecycleTab({ data, summary }: { data: R[]; summary: R }) {
  const { t } = useTranslation()

  const lifecycleColor: Record<string, string> = {
    OK: 'bg-green-500/20 text-green-300',
    STROKES_WARNING: 'bg-orange-500/20 text-orange-300',
    LENGTH_WARNING: 'bg-orange-500/20 text-orange-300',
    LAST_SHARPENING: 'bg-yellow-500/20 text-yellow-300',
    STROKES_EXCEEDED: 'bg-red-500/20 text-red-300',
    END_OF_LIFE: 'bg-red-500/20 text-red-300',
    UNSAFE_LENGTH: 'bg-red-500/20 text-red-300',
    SCRAP: 'bg-gray-500/20 text-gray-300',
  }

  const lifecycleCircle: Record<string, string> = {
    OK: 'bg-green-500',
    STROKES_WARNING: 'bg-orange-500',
    LENGTH_WARNING: 'bg-orange-500',
    LAST_SHARPENING: 'bg-yellow-500',
    STROKES_EXCEEDED: 'bg-red-500',
    END_OF_LIFE: 'bg-red-500',
    UNSAFE_LENGTH: 'bg-red-500',
    SCRAP: 'bg-gray-500',
  }

  const signalLabels: Record<string, string> = {
    OK: 'OK',
    STROKES_WARNING: t('spareKpiDashboard.strokesWarning'),
    LENGTH_WARNING: t('spareKpiDashboard.lengthWarning'),
    LAST_SHARPENING: t('spareKpiDashboard.lastSharpening'),
    STROKES_EXCEEDED: t('spareKpiDashboard.strokesExceeded'),
    END_OF_LIFE: t('spareKpiDashboard.endOfLife'),
    UNSAFE_LENGTH: t('spareKpiDashboard.unsafeLength'),
    SCRAP: t('spareKpiDashboard.scrap'),
  }

  return (
    <div className="space-y-4">
      {/* Summary Bar */}
      {summary && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-4">
          <div className="text-xs text-gray-500 dark:text-gray-400 mb-3 font-medium">{t('spareKpiDashboard.lifecycleStatus')}</div>
          <div className="flex flex-wrap gap-3">
            {Object.entries(summary).filter(([k]) => k !== 'total').map(([signal, count]) => (
              <div key={signal} className="flex items-center gap-2">
                <div className={`w-3 h-3 rounded-full ${lifecycleCircle[signal] || 'bg-gray-500'}`} />
                <span className="text-xs text-gray-300">
                  <span className="font-medium">{signalLabels[signal] || signal}:</span> {Number(count) || 0}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Details Table */}
      {!data || data.length === 0 ? (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareKpiDashboard.noLifecycleData')}</div>
      ) : (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
                <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.v64Code')}</th>
                <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.component')}</th>
                <th className="text-left px-4 py-3 font-medium">{t('spareKpiDashboard.die')}</th>
                <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.signal')}</th>
                <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.strokesPercent')}</th>
                <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.sharpeningPercent')}</th>
                <th className="text-center px-4 py-3 font-medium">{t('spareKpiDashboard.lengthPercent')}</th>
                <th className="text-right px-4 py-3 font-medium">{t('spareKpiDashboard.costPerStrokeEur')}</th>
              </tr>
            </thead>
            <tbody>
              {data.map((row: R, i: number) => (
                <tr key={i} className="border-b border-gray-800/50 hover:bg-gray-800/20">
                  <td className="px-4 py-3 font-mono text-xs text-blue-300">{row.spare_code || '-'}</td>
                  <td className="px-4 py-3 text-white text-xs">{row.component_name || '-'}</td>
                  <td className="px-4 py-3 text-xs">
                    <EntityLink type="die" id={row.die_id} label={row.die_number} showIcon={false} fallback="-" />
                  </td>
                  <td className="px-4 py-3 text-center">
                    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${lifecycleColor[row.lifecycle_signal] || lifecycleColor.OK}`}>
                      {signalLabels[row.lifecycle_signal] || row.lifecycle_signal || '-'}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-center font-semibold text-white">
                    {Number(row.strokes_pct).toFixed(1)}%
                  </td>
                  <td className="px-4 py-3 text-center font-semibold text-white">
                    {Number(row.sharpening_pct).toFixed(1)}%
                  </td>
                  <td className="px-4 py-3 text-center font-semibold text-white">
                    {Number(row.length_life_remaining_pct).toFixed(1)}%
                  </td>
                  <td className="px-4 py-3 text-right text-gray-300 font-mono text-xs">
                    {Number(row.cost_per_stroke_eur).toFixed(4)} EUR
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}

export default function SpareKpiDashboard() {
  const { t } = useTranslation()
  const [kpi, setKpi] = useState<R | null>(null)
  const [fillRate, setFillRate] = useState<R[]>([])
  const [obsolescence, setObsolescence] = useState<R[]>([])
  const [semaphore, setSemaphore] = useState<R[]>([])
  const [preventiveVsCorr, setPreventiveVsCorr] = useState<R[]>([])
  const [lifecycleStatus, setLifecycleStatus] = useState<R[]>([])
  const [lifecycleSummary, setLifecycleSummary] = useState<R>({})
  const [activeTab, setActiveTab] = useState('semaphore')
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const loadData = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const [kpiRes, frRes, obsRes, semRes, pvcRes, lcRes, lcSumRes] = await Promise.all([
        spareParts.kpiDashboard(),
        spareParts.fillRate(),
        spareParts.obsolescence(),
        spareParts.pressSemaphore(),
        spareParts.preventiveVsCorrective(),
        spareParts.lifecycleStatus(),
        spareParts.lifecycleSignalsSummary(),
      ])
      setKpi(kpiRes)
      setFillRate(Array.isArray(frRes) ? frRes : [])
      setObsolescence(Array.isArray(obsRes) ? obsRes : [])
      setSemaphore(Array.isArray(semRes) ? semRes : [])
      setPreventiveVsCorr(Array.isArray(pvcRes) ? pvcRes : [])
      setLifecycleStatus(Array.isArray(lcRes) ? lcRes : [])
      setLifecycleSummary(lcSumRes || {})
    } catch (err) {
      setError(t('spareKpiDashboard.errorLoadingData'))
      logger.error(err)
    } finally {
      setLoading(false)
    }
  }, [t])

  useEffect(() => { loadData() }, [loadData])

  if (loading) {
    return (
      <div className="min-h-screen bg-gray-950 text-gray-100 p-8">
        <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('spareKpiDashboard.loadingDashboard')}</div>
      </div>
    )
  }

  const fillRateColor = kpi && kpi.fill_rate_global_pct >= 95 ? 'green'
    : kpi && kpi.fill_rate_global_pct >= 85 ? 'yellow' : 'red'

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-8 space-y-8">
      {/* Header */}
      <div className="flex items-center justify-between mb-8">
        <div>
          <h1 className="text-3xl font-bold text-white flex items-center gap-3">
            <BarChart3 size={32} className="text-cyan-400" />
            {t('spareKpiDashboard.title')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-2">{t('spareKpiDashboard.subtitle')}</p>
        </div>
        <button
          onClick={loadData}
          className="px-4 py-2 rounded-lg bg-cyan-600 hover:bg-cyan-700 text-white text-sm flex items-center gap-2"
        >
          <RefreshCw size={16} /> {t('spareKpiDashboard.refresh')}
        </button>
      </div>

      {error && (
        <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-4 text-red-300 text-sm">{error}</div>
      )}

      {/* 8 KPI Cards */}
      {kpi && (
        <div className="grid grid-cols-4 gap-4">
          <StatCard
            icon={Target}
            label={t('spareKpiDashboard.fillRateGlobal')}
            value={`${Number(kpi.fill_rate_global_pct).toFixed(1)}%`}
            color={fillRateColor}
            subtext={fillRateColor === 'green' ? t('spareKpiDashboard.excellent') : fillRateColor === 'yellow' ? t('spareKpiDashboard.acceptable') : t('spareKpiDashboard.critical')}
          />
          <StatCard
            icon={DollarSign}
            label={t('spareKpiDashboard.totalStockValue')}
            value={`${Number(kpi.total_stock_value_eur).toLocaleString('es-ES', { maximumFractionDigits: 0 })} EUR`}
            color="blue"
          />
          <StatCard
            icon={AlertTriangle}
            label={t('spareKpiDashboard.obsoleteStock')}
            value={`${Number(kpi.obsolete_stock_value_eur).toLocaleString('es-ES', { maximumFractionDigits: 0 })} EUR`}
            color={kpi.obsolete_stock_value_eur > 0 ? 'red' : 'green'}
            subtext={kpi.obsolete_stock_value_eur > 0 ? t('spareKpiDashboard.requiresAction') : t('spareKpiDashboard.underControl')}
          />
          <StatCard
            icon={TrendingDown}
            label={t('spareKpiDashboard.componentsBelowMinimum')}
            value={kpi.components_below_minimum || 0}
            color={kpi.components_below_minimum > 0 ? 'red' : 'green'}
          />
          <StatCard
            icon={Clock}
            label={t('spareKpiDashboard.spareDowTime30d')}
            value={kpi.spare_downtime_events_30d || 0}
            color={kpi.spare_downtime_events_30d > 0 ? 'red' : 'green'}
          />
          <StatCard
            icon={DollarSign}
            label={t('spareKpiDashboard.downtimeCost30d')}
            value={`${Number(kpi.spare_downtime_cost_30d_eur).toLocaleString('es-ES', { maximumFractionDigits: 0 })} EUR`}
            color={kpi.spare_downtime_cost_30d_eur > 0 ? 'red' : 'green'}
          />
          <StatCard
            icon={Shield}
            label={t('spareKpiDashboard.preventiveMovements30d')}
            value={kpi.preventive_movements_30d || 0}
            color="green"
          />
          <StatCard
            icon={Wrench}
            label={t('spareKpiDashboard.correctiveMovements30d')}
            value={kpi.corrective_movements_30d || 0}
            color={kpi.corrective_movements_30d > 0 ? 'red' : 'green'}
          />
        </div>
      )}

      {/* Tabs Section */}
      <div className="bg-gray-900 border border-gray-800 rounded-xl overflow-hidden">
        <div className="flex border-b border-gray-800">
          <button
            onClick={() => setActiveTab('semaphore')}
            className={`flex-1 px-4 py-3 text-sm font-medium text-center transition-colors ${
              activeTab === 'semaphore'
                ? 'bg-cyan-600 text-white'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:text-gray-300'
            }`}
          >
            {t('spareKpiDashboard.pressySemaphore')}
          </button>
          <button
            onClick={() => setActiveTab('fillRate')}
            className={`flex-1 px-4 py-3 text-sm font-medium text-center transition-colors ${
              activeTab === 'fillRate'
                ? 'bg-cyan-600 text-white'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:text-gray-300'
            }`}
          >
            {t('spareKpiDashboard.monthlyFillRate')}
          </button>
          <button
            onClick={() => setActiveTab('obsolescence')}
            className={`flex-1 px-4 py-3 text-sm font-medium text-center transition-colors ${
              activeTab === 'obsolescence'
                ? 'bg-cyan-600 text-white'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:text-gray-300'
            }`}
          >
            {t('spareKpiDashboard.obsolescence')}
          </button>
          <button
            onClick={() => setActiveTab('preventiveVsCorr')}
            className={`flex-1 px-4 py-3 text-sm font-medium text-center transition-colors ${
              activeTab === 'preventiveVsCorr'
                ? 'bg-cyan-600 text-white'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:text-gray-300'
            }`}
          >
            {t('spareKpiDashboard.preventiveVsCorrective')}
          </button>
          <button
            onClick={() => setActiveTab('lifecycle')}
            className={`flex-1 px-4 py-3 text-sm font-medium text-center transition-colors ${
              activeTab === 'lifecycle'
                ? 'bg-cyan-600 text-white'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:text-gray-300'
            }`}
          >
            <Activity className="inline w-4 h-4 mr-1" /> {t('spareKpiDashboard.lifecycle')}
          </button>
        </div>

        <div className="p-6">
          <SectionErrorBoundary fallbackTitle="Error mostrando contenido">
            {activeTab === 'semaphore' && <SemaphoreTab data={semaphore} />}
            {activeTab === 'fillRate' && <FillRateTab data={fillRate} />}
            {activeTab === 'obsolescence' && <ObsolescenceTab data={obsolescence} onDetect={loadData} />}
            {activeTab === 'preventiveVsCorr' && <PreventiveVsCorrativeTab data={preventiveVsCorr} />}
            {activeTab === 'lifecycle' && <LifecycleTab data={lifecycleStatus} summary={lifecycleSummary} />}
          </SectionErrorBoundary>
        </div>
      </div>
    </div>
  )
}
