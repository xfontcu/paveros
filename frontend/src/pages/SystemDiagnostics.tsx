/**
 * SystemDiagnostics - PaverBD
 * AutoDiagnóstico del sistema: BD, tablas, vistas, triggers, FKs,
 * System Versioning, IA local, indices, datos seed.
 * Con capacidad de auto-reparacion via IA local (nivel 5).
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useSystemHealth, useAutoFix } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'
import {
  Activity, CheckCircle, XCircle, AlertTriangle, Play,
  Database, Table2, Eye, Zap, Link2, Clock, Brain, BarChart3,
  Layers, Wrench, RefreshCw, Shield,
} from 'lucide-react'
import { clsx } from 'clsx'

// ---- Types ----
interface HealthCheck {
  category: string
  name: string
  status: 'pass' | 'fail' | 'warn'
  detail: string
}

interface HealthResult {
  overall_status: 'healthy' | 'degraded' | 'unhealthy'
  checks: HealthCheck[]
  summary: {
    total: number
    passed: number
    failed: number
    warnings: number
  }
}

interface AutoFixResult {
  fixes_applied: string[]
  fixes_failed: string[]
  total_applied: number
  total_failed: number
}

// ---- Config ----
const getOverallStatusConfig = (t: ReturnType<typeof useTranslation>['t']): Record<string, { label: string; bg: string; text: string; icon: typeof CheckCircle }> => ({
  healthy:   { label: t('systemDiagnostics.statusHealthy'),  bg: 'bg-green-50 border-green-200',  text: 'text-green-700', icon: CheckCircle },
  degraded:  { label: t('systemDiagnostics.statusDegraded'),          bg: 'bg-amber-50 border-amber-200',  text: 'text-amber-700', icon: AlertTriangle },
  unhealthy: { label: t('systemDiagnostics.statusUnhealthy'),        bg: 'bg-red-50 border-red-200',      text: 'text-red-700',   icon: XCircle },
})

const categoryIcons: Record<string, typeof Database> = {
  database:     Database,
  schemas:      Layers,
  tables:       Table2,
  views:        Eye,
  triggers:     Zap,
  fk_integrity: Link2,
  versioning:   Clock,
  seed_data:    BarChart3,
  ai_local:     Brain,
  performance:  Activity,
}

const getCategoryLabels = (t: ReturnType<typeof useTranslation>['t']): Record<string, string> => ({
  database:     t('systemDiagnostics.categoryDatabase'),
  schemas:      t('systemDiagnostics.categorySchemas'),
  tables:       t('systemDiagnostics.categoryTables'),
  views:        t('systemDiagnostics.categoryViews'),
  triggers:     t('systemDiagnostics.categoryTriggers'),
  fk_integrity: t('systemDiagnostics.categoryFkIntegrity'),
  versioning:   t('systemDiagnostics.categoryVersioning'),
  seed_data:    t('systemDiagnostics.categorySeedData'),
  ai_local:     t('systemDiagnostics.categoryAiLocal'),
  performance:  t('systemDiagnostics.categoryPerformance'),
})

export default function SystemDiagnostics() {
  const { t } = useTranslation()
  const [runDiagnostic, setRunDiagnostic] = useState(false)
  const { data: healthRaw, isLoading, isFetching, refetch } = useSystemHealth(runDiagnostic)
  const autoFix = useAutoFix()
  const { user } = useAuth()
  const [fixResult, setFixResult] = useState<AutoFixResult | null>(null)

  const health = healthRaw as HealthResult | undefined

  const isAdmin = (user as Record<string, unknown> | null)?.security_level === 5

  const handleRun = () => {
    setRunDiagnostic(true)
    setFixResult(null)
    refetch()
  }

  const handleAutoFix = () => {
    autoFix.mutate(undefined, {
      onSuccess: (data) => {
        setFixResult(data as AutoFixResult)
        // Re-run diagnostics after fix
        setTimeout(() => refetch(), 1000)
      },
    })
  }

  // Group checks by category
  const grouped = health?.checks?.reduce((acc, check) => {
    if (!acc[check.category]) acc[check.category] = []
    acc[check.category].push(check)
    return acc
  }, {} as Record<string, HealthCheck[]>) ?? {}

  const categories = Object.keys(grouped)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Activity className="text-paver-blue" size={28} />
          <div>
            <h1 className="text-2xl font-bold text-gray-800">{t('systemDiagnostics.title')}</h1>
            <p className="text-sm text-gray-500">{t('systemDiagnostics.subtitle')}</p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          {health && isAdmin && health.overall_status !== 'healthy' && (
            <button
              onClick={handleAutoFix}
              disabled={autoFix.isPending}
              className="flex items-center gap-2 px-4 py-2.5 bg-amber-500 text-white rounded-lg hover:bg-amber-600 transition-colors text-sm font-medium disabled:opacity-50"
            >
              {autoFix.isPending ? (
                <RefreshCw size={16} className="animate-spin" />
              ) : (
                <Wrench size={16} />
              )}
              {t('systemDiagnostics.autoRepair')}
            </button>
          )}
          <button
            onClick={handleRun}
            disabled={isLoading || isFetching}
            className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium disabled:opacity-50"
          >
            {(isLoading || isFetching) ? (
              <RefreshCw size={16} className="animate-spin" />
            ) : (
              <Play size={16} />
            )}
            {health ? t('systemDiagnostics.reRun') : t('systemDiagnostics.runDiagnostic')}
          </button>
        </div>
      </div>

      {/* Not yet run */}
      {!runDiagnostic && !health && (
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-12 text-center">
          <Activity size={48} className="mx-auto mb-4 text-gray-300" />
          <h2 className="text-lg font-semibold text-gray-600 mb-2">{t('systemDiagnostics.notExecuted')}</h2>
          <p className="text-sm text-gray-400 mb-6 max-w-md mx-auto">
            {t('systemDiagnostics.notExecutedDescription')}
          </p>
          <button
            onClick={handleRun}
            className="inline-flex items-center gap-2 px-6 py-3 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors font-medium"
          >
            <Play size={18} />
            {t('systemDiagnostics.runFullDiagnostic')}
          </button>
        </div>
      )}

      {/* Loading */}
      {(isLoading || isFetching) && (
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-12 text-center">
          <RefreshCw size={40} className="mx-auto mb-4 text-paver-blue animate-spin" />
          <h2 className="text-lg font-semibold text-gray-600 mb-1">{t('systemDiagnostics.running')}</h2>
          <p className="text-sm text-gray-400">{t('systemDiagnostics.runningDescription')}</p>
        </div>
      )}

      {/* Results */}
      {health && !isFetching && (
        <>
          {/* Overall status banner */}
          {(() => {
            const statusConfig = getOverallStatusConfig(t)
            const cfg = statusConfig[health.overall_status] || statusConfig.unhealthy
            const StatusIcon = cfg.icon
            return (
              <div className={clsx('rounded-xl border-2 p-6 flex items-center justify-between', cfg.bg)}>
                <div className="flex items-center gap-4">
                  <StatusIcon size={36} className={cfg.text} />
                  <div>
                    <h2 className={clsx('text-xl font-bold', cfg.text)}>{cfg.label}</h2>
                    <p className="text-sm text-gray-600 mt-0.5">
                      {health.summary.passed} {t('systemDiagnostics.verificationsOk')}
                      {health.summary.failed > 0 && ` · ${health.summary.failed} ${t('systemDiagnostics.errors')}`}
                      {health.summary.warnings > 0 && ` · ${health.summary.warnings} ${t('systemDiagnostics.warnings')}`}
                    </p>
                  </div>
                </div>
                <div className="flex items-center gap-6 text-center">
                  <div>
                    <p className="text-2xl font-bold text-green-600">{health.summary.passed}</p>
                    <p className="text-[10px] text-gray-500 uppercase font-medium">{t('systemDiagnostics.ok')}</p>
                  </div>
                  <div>
                    <p className="text-2xl font-bold text-red-600">{health.summary.failed}</p>
                    <p className="text-[10px] text-gray-500 uppercase font-medium">{t('systemDiagnostics.error')}</p>
                  </div>
                  <div>
                    <p className="text-2xl font-bold text-amber-600">{health.summary.warnings}</p>
                    <p className="text-[10px] text-gray-500 uppercase font-medium">{t('systemDiagnostics.warning')}</p>
                  </div>
                  <div>
                    <p className="text-2xl font-bold text-gray-700">{health.summary.total}</p>
                    <p className="text-[10px] text-gray-500 uppercase font-medium">{t('systemDiagnostics.total')}</p>
                  </div>
                </div>
              </div>
            )
          })()}

          {/* Auto-fix result */}
          {fixResult && (
            <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4">
              <div className="flex items-center gap-2 mb-3">
                <Wrench size={18} className="text-amber-600" />
                <h3 className="text-sm font-bold text-gray-800">{t('systemDiagnostics.autoRepairResult')}</h3>
              </div>
              {fixResult.fixes_applied.length > 0 && (
                <div className="mb-3">
                  <p className="text-xs font-semibold text-green-700 mb-1">{t('systemDiagnostics.fixesApplied')} ({fixResult.total_applied}):</p>
                  <ul className="space-y-1">
                    {fixResult.fixes_applied.map((fix, i) => (
                      <li key={i} className="flex items-center gap-1.5 text-xs text-green-700">
                        <CheckCircle size={12} /> {fix}
                      </li>
                    ))}
                  </ul>
                </div>
              )}
              {fixResult.fixes_failed.length > 0 && (
                <div>
                  <p className="text-xs font-semibold text-red-700 mb-1">{t('systemDiagnostics.fixesFailed')} ({fixResult.total_failed}):</p>
                  <ul className="space-y-1">
                    {fixResult.fixes_failed.map((fix, i) => (
                      <li key={i} className="flex items-center gap-1.5 text-xs text-red-600">
                        <XCircle size={12} /> {fix}
                      </li>
                    ))}
                  </ul>
                </div>
              )}
              {fixResult.total_applied === 0 && fixResult.total_failed === 0 && (
                <p className="text-xs text-gray-500">{t('systemDiagnostics.noRepairableIssues')}</p>
              )}
            </div>
          )}

          {/* Category cards */}
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {categories.map(category => {
              const checks = grouped[category]
              const CategoryIcon = categoryIcons[category] || Activity
              const categoryLabels = getCategoryLabels(t)
              const label = categoryLabels[category] || category
              const hasErrors = checks.some(c => c.status === 'fail')
              const hasWarnings = checks.some(c => c.status === 'warn')
              const allPass = checks.every(c => c.status === 'pass')

              return (
                <div
                  key={category}
                  className={clsx(
                    'bg-white rounded-xl shadow-sm border overflow-hidden',
                    hasErrors ? 'border-red-200' : hasWarnings ? 'border-amber-200' : 'border-gray-100'
                  )}
                >
                  {/* Card header */}
                  <div className={clsx(
                    'flex items-center gap-3 px-4 py-3 border-b',
                    hasErrors ? 'bg-red-50 border-red-100' : hasWarnings ? 'bg-amber-50 border-amber-100' : 'bg-gray-50/50 border-gray-100'
                  )}>
                    <CategoryIcon size={18} className={
                      hasErrors ? 'text-red-600' : hasWarnings ? 'text-amber-600' : 'text-green-600'
                    } />
                    <span className="text-sm font-semibold text-gray-800 flex-1">{label}</span>
                    <div className="flex items-center gap-1.5">
                      {allPass ? (
                        <span className="flex items-center gap-1 text-[10px] font-medium text-green-600 bg-green-100 px-2 py-0.5 rounded-full">
                          <CheckCircle size={10} /> OK
                        </span>
                      ) : hasErrors ? (
                        <span className="flex items-center gap-1 text-[10px] font-medium text-red-600 bg-red-100 px-2 py-0.5 rounded-full">
                          <XCircle size={10} /> ERROR
                        </span>
                      ) : (
                        <span className="flex items-center gap-1 text-[10px] font-medium text-amber-600 bg-amber-100 px-2 py-0.5 rounded-full">
                          <AlertTriangle size={10} /> AVISO
                        </span>
                      )}
                    </div>
                  </div>

                  {/* Check items */}
                  <div className="divide-y divide-gray-50">
                    {checks.map((check, i) => (
                      <div key={i} className="flex items-start gap-2.5 px-4 py-2.5">
                        {check.status === 'pass' ? (
                          <CheckCircle size={14} className="text-green-500 mt-0.5 flex-shrink-0" />
                        ) : check.status === 'fail' ? (
                          <XCircle size={14} className="text-red-500 mt-0.5 flex-shrink-0" />
                        ) : (
                          <AlertTriangle size={14} className="text-amber-500 mt-0.5 flex-shrink-0" />
                        )}
                        <div className="flex-1 min-w-0">
                          <p className={clsx(
                            'text-xs font-medium',
                            check.status === 'fail' ? 'text-red-800' : check.status === 'warn' ? 'text-amber-800' : 'text-gray-700'
                          )}>
                            {check.name}
                          </p>
                          {check.detail && (
                            <p className="text-[11px] text-gray-500 mt-0.5 break-words">{check.detail}</p>
                          )}
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              )
            })}
          </div>

          {/* Security note */}
          {!isAdmin && health.overall_status !== 'healthy' && (
            <div className="flex items-center gap-2 bg-gray-50 rounded-lg border border-gray-200 px-4 py-3 text-sm text-gray-600">
              <Shield size={16} className="text-gray-400" />
              {t('systemDiagnostics.adminRequired')}
            </div>
          )}
        </>
      )}
    </div>
  )
}
