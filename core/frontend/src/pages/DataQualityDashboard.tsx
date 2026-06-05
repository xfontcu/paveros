/**
 * DataQualityDashboard.tsx — PaverBD Migration 119
 * Displays data quality metrics: overall score, checks by type/severity,
 * expandable detail cards, and auto-refresh every 5 minutes.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import api, { getErrorMessage } from '../services/api'
import {
  AlertTriangle, AlertOctagon, Info, RefreshCw, Database,
  ChevronDown, ChevronRight, CheckCircle, XCircle, Clock,
} from 'lucide-react'

// ── Types ──────────────────────────────────────────────────────────────────

interface QualityCheck {
  check_type: string
  severity: string
  entity: string
  message: string
  value: number
  checked_at: string
}

interface QualityScore {
  score: number
  critical_count: number
  warning_count: number
  info_count: number
  total_checks: number
  computed_at: string
}

interface QualitySummary {
  check_type: string
  total: number
  critical: number
  warning: number
  info: number
  total_value: number
}

// ── Helpers ────────────────────────────────────────────────────────────────

const CHECK_TYPE_LABELS: Record<string, string> = {
  empty_table: 'dataQualityDashboard.emptyTables',
  missing_fk: 'dataQualityDashboard.missingFKs',
  missing_data: 'dataQualityDashboard.incompleteData',
  wear_alert: 'dataQualityDashboard.wearAlerts',
  duplicate: 'dataQualityDashboard.duplicates',
  data_integrity: 'dataQualityDashboard.dataIntegrity',
  stock_alert: 'dataQualityDashboard.stockAlerts',
  row_count: 'dataQualityDashboard.rowCount',
}

const SEVERITY_CONFIG: Record<string, { color: string; bg: string; icon: typeof AlertOctagon }> = {
  critical: { color: 'text-red-700', bg: 'bg-red-50 border-red-200', icon: XCircle },
  warning: { color: 'text-amber-700', bg: 'bg-amber-50 border-amber-200', icon: AlertTriangle },
  info: { color: 'text-blue-700', bg: 'bg-blue-50 border-blue-200', icon: Info },
}

function scoreColor(score: number): string {
  if (score >= 80) return 'text-green-600'
  if (score >= 60) return 'text-amber-600'
  return 'text-red-600'
}

// ── Component ──────────────────────────────────────────────────────────────

export default function DataQualityDashboard() {
  const { t } = useTranslation()
  const [score, setScore] = useState<QualityScore | null>(null)
  const [report, setReport] = useState<QualityCheck[]>([])
  const [summary, setSummary] = useState<QualitySummary[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [expandedTypes, setExpandedTypes] = useState<Set<string>>(new Set())
  const [lastRefresh, setLastRefresh] = useState<Date>(new Date())

  const fetchData = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const [scoreRes, reportRes, summaryRes] = await Promise.all([
        api.get('/data-quality/score'),
        api.get('/data-quality/report'),
        api.get('/data-quality/summary'),
      ])
      setScore(scoreRes.data)
      setReport(reportRes.data.items || [])
      setSummary(summaryRes.data.items || [])
      setLastRefresh(new Date())
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    fetchData()
    // Auto-refresh every 5 minutes
    const interval = setInterval(fetchData, 5 * 60 * 1000)
    return () => clearInterval(interval)
  }, [fetchData])

  const toggleType = (checkType: string) => {
    setExpandedTypes(prev => {
      const next = new Set(prev)
      if (next.has(checkType)) next.delete(checkType)
      else next.add(checkType)
      return next
    })
  }

  const checksForType = (checkType: string) =>
    report.filter(r => r.check_type === checkType)

  if (error) {
    return (
      <div className="p-6">
        <div className="bg-red-50 border border-red-200 rounded-xl p-6 text-center">
          <XCircle className="w-8 h-8 text-red-500 mx-auto mb-2" />
          <p className="text-red-700 font-medium">{error}</p>
          <button onClick={fetchData} className="mt-3 px-4 py-2 bg-red-600 text-white rounded-lg text-sm hover:bg-red-700">
            {t('dataQualityDashboard.retry')}
          </button>
        </div>
      </div>
    )
  }

  return (
    <div className="p-4 md:p-6 space-y-6 max-w-7xl mx-auto">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Database className="w-7 h-7 text-paver-blue" />
          <div>
            <h1 className="text-2xl font-bold text-gray-900">{t('dataQualityDashboard.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">{t('dataQualityDashboard.subtitle')}</p>
          </div>
        </div>
        <div className="flex items-center gap-3">
          <span className="text-xs text-gray-500 dark:text-gray-400 flex items-center gap-1">
            <Clock className="w-3.5 h-3.5" />
            {lastRefresh.toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}
          </span>
          <button
            onClick={fetchData}
            disabled={loading}
            className="flex items-center gap-1.5 px-3 py-1.5 bg-paver-blue text-white rounded-lg text-sm hover:bg-paver-blue/90 disabled:opacity-50"
          >
            <RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin' : ''}`} />
            {t('dataQualityDashboard.refresh')}
          </button>
        </div>
      </div>

      {loading && !score ? (
        <div className="flex items-center justify-center py-20">
          <RefreshCw className="w-8 h-8 text-paver-blue animate-spin" />
        </div>
      ) : (
        <>
          {/* Score + severity summary cards */}
          <div className="grid grid-cols-1 md:grid-cols-5 gap-4">
            {/* Score gauge */}
            <div className="md:col-span-2 bg-white rounded-xl border p-6 flex flex-col items-center justify-center">
              <div className="relative w-32 h-32">
                <svg viewBox="0 0 100 100" className="w-full h-full -rotate-90">
                  <circle cx="50" cy="50" r="42" fill="none" stroke="#e5e7eb" strokeWidth="8" />
                  <circle
                    cx="50" cy="50" r="42" fill="none"
                    stroke={score && score.score >= 80 ? '#22c55e' : score && score.score >= 60 ? '#f59e0b' : '#ef4444'}
                    strokeWidth="8"
                    strokeDasharray={`${((score?.score ?? 0) / 100) * 264} 264`}
                    strokeLinecap="round"
                  />
                </svg>
                <div className="absolute inset-0 flex flex-col items-center justify-center">
                  <span className={`text-3xl font-bold ${scoreColor(score?.score ?? 0)}`}>
                    {score?.score ?? 0}
                  </span>
                  <span className="text-xs text-gray-500 dark:text-gray-400">/ 100</span>
                </div>
              </div>
              <p className="mt-3 text-sm font-medium text-gray-700">{t('dataQualityDashboard.globalScore')}</p>
              <p className="text-xs text-gray-500 dark:text-gray-400">{score?.total_checks ?? 0} {t('dataQualityDashboard.verifications')}</p>
            </div>

            {/* Severity cards */}
            <div className="bg-red-50 border border-red-200 rounded-xl p-5 flex flex-col items-center justify-center">
              <XCircle className="w-8 h-8 text-red-500 mb-2" />
              <span className="text-3xl font-bold text-red-700">{score?.critical_count ?? 0}</span>
              <span className="text-sm text-red-600 mt-1">{t('dataQualityDashboard.critical')}</span>
            </div>
            <div className="bg-amber-50 border border-amber-200 rounded-xl p-5 flex flex-col items-center justify-center">
              <AlertTriangle className="w-8 h-8 text-amber-500 mb-2" />
              <span className="text-3xl font-bold text-amber-700">{score?.warning_count ?? 0}</span>
              <span className="text-sm text-amber-600 mt-1">{t('dataQualityDashboard.warnings')}</span>
            </div>
            <div className="bg-blue-50 border border-blue-200 rounded-xl p-5 flex flex-col items-center justify-center">
              <Info className="w-8 h-8 text-blue-500 mb-2" />
              <span className="text-3xl font-bold text-blue-700">{score?.info_count ?? 0}</span>
              <span className="text-sm text-blue-600 mt-1">{t('dataQualityDashboard.informational')}</span>
            </div>
          </div>

          {/* Summary cards by check_type */}
          <div className="space-y-3">
            <h2 className="text-lg font-semibold text-gray-800">{t('dataQualityDashboard.detailByCategory')}</h2>
            {summary.length === 0 && (
              <div className="bg-green-50 border border-green-200 rounded-xl p-6 text-center">
                <CheckCircle className="w-8 h-8 text-green-500 mx-auto mb-2" />
                <p className="text-green-700 font-medium">{t('dataQualityDashboard.noIssuesDetected')}</p>
              </div>
            )}
            {summary.map(s => {
              const isExpanded = expandedTypes.has(s.check_type)
              const items = checksForType(s.check_type)
              const worstSeverity = s.critical > 0 ? 'critical' : s.warning > 0 ? 'warning' : 'info'
              const cfg = SEVERITY_CONFIG[worstSeverity]
              const Icon = cfg.icon

              return (
                <div key={s.check_type} className={`border rounded-xl overflow-hidden ${cfg.bg}`}>
                  <button
                    onClick={() => toggleType(s.check_type)}
                    className="w-full flex items-center gap-3 p-4 text-left hover:bg-white/30 transition-colors"
                  >
                    <Icon className={`w-5 h-5 ${cfg.color} flex-shrink-0`} />
                    <div className="flex-1 min-w-0">
                      <span className={`font-semibold ${cfg.color}`}>
                        {t(CHECK_TYPE_LABELS[s.check_type] || `dataQualityDashboard.${s.check_type}`)}
                      </span>
                      <span className="ml-2 text-sm text-gray-600 dark:text-gray-300">
                        ({s.total} {s.total === 1 ? t('dataQualityDashboard.finding') : t('dataQualityDashboard.findings')})
                      </span>
                    </div>
                    <div className="flex items-center gap-2 flex-shrink-0">
                      {s.critical > 0 && (
                        <span className="px-2 py-0.5 bg-red-200 text-red-800 rounded-full text-xs font-medium">
                          {s.critical} {t('dataQualityDashboard.critical')}
                        </span>
                      )}
                      {s.warning > 0 && (
                        <span className="px-2 py-0.5 bg-amber-200 text-amber-800 rounded-full text-xs font-medium">
                          {s.warning} {t('dataQualityDashboard.warnings')}
                        </span>
                      )}
                      {isExpanded ? <ChevronDown className="w-4 h-4 text-gray-500 dark:text-gray-400" /> : <ChevronRight className="w-4 h-4 text-gray-500 dark:text-gray-400" />}
                    </div>
                  </button>

                  {isExpanded && items.length > 0 && (
                    <div className="border-t bg-white/60">
                      <table className="w-full text-sm">
                        <thead>
                          <tr className="text-left text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wider">
                            <th className="px-4 py-2">{t('dataQualityDashboard.severity')}</th>
                            <th className="px-4 py-2">{t('dataQualityDashboard.entity')}</th>
                            <th className="px-4 py-2">{t('dataQualityDashboard.message')}</th>
                            <th className="px-4 py-2 text-right">{t('dataQualityDashboard.value')}</th>
                          </tr>
                        </thead>
                        <tbody>
                          {items.map((item, idx) => {
                            const ic = SEVERITY_CONFIG[item.severity] || SEVERITY_CONFIG.info
                            const IIcon = ic.icon
                            return (
                              <tr key={idx} className="border-t border-gray-100 hover:bg-gray-50/50">
                                <td className="px-4 py-2">
                                  <span className={`inline-flex items-center gap-1 text-xs font-medium ${ic.color}`}>
                                    <IIcon className="w-3.5 h-3.5" />
                                    {t(`dataQualityDashboard.severity_${item.severity}`)}
                                  </span>
                                </td>
                                <td className="px-4 py-2 font-mono text-xs text-gray-700">{item.entity}</td>
                                <td className="px-4 py-2 text-gray-600">{item.message}</td>
                                <td className="px-4 py-2 text-right font-medium">{item.value}</td>
                              </tr>
                            )
                          })}
                        </tbody>
                      </table>
                    </div>
                  )}
                </div>
              )
            })}
          </div>

          {/* Row counts (separate section for reference data) */}
          {report.filter(r => r.check_type === 'row_count').length > 0 && (
            <div className="space-y-3">
              <h2 className="text-lg font-semibold text-gray-800">{t('dataQualityDashboard.rowCountTitle')}</h2>
              <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-5 gap-3">
                {report
                  .filter(r => r.check_type === 'row_count')
                  .sort((a, b) => b.value - a.value)
                  .map((r, idx) => (
                    <div key={idx} className="bg-white border rounded-lg p-3 text-center">
                      <p className="text-xs text-gray-500 dark:text-gray-400 font-mono truncate" title={r.entity}>
                        {r.entity.split('.').pop()}
                      </p>
                      <p className="text-xl font-bold text-gray-800 mt-1">
                        {r.value.toLocaleString('es-ES')}
                      </p>
                    </div>
                  ))}
              </div>
            </div>
          )}
        </>
      )}
    </div>
  )
}
