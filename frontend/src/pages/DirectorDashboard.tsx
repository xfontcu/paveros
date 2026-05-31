/**
 * DirectorDashboard — pantalla única ejecutiva Director
 *
 * 4 widgets críticos:
 *   - Enjambre Health (cajas + completitud)
 *   - System Health Executive verdict
 *   - Prometheus Metrics top 6
 *   - Action items P0/P1 abiertas
 *
 * Acceso: Director ROL47 (L7) exclusivo.
 */
import { useState, useEffect } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  Activity, Box, Heart, AlertTriangle, ArrowRight,
  CheckCircle, Loader2, RefreshCw, Boxes, Shield,
} from 'lucide-react'
import api from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

interface EnjambreHealth {
  status: string
  total_cajas: number
  cajas_complete_pct: number
  issues_count: number
}

interface ExecutiveHealth {
  verdict: string
  checks: Record<string, { status?: string }>
}

const VERDICT_COLOR: Record<string, string> = {
  healthy: 'text-emerald-600 dark:text-emerald-400',
  degraded: 'text-amber-600 dark:text-amber-400',
  critical: 'text-red-600 dark:text-red-400',
  partial: 'text-blue-600 dark:text-blue-400',
  initial: 'text-gray-600 dark:text-gray-400',
}

export default function DirectorDashboard() {
  const navigate = useNavigate()
  const [enjambreHealth, setEnjambreHealth] = useState<EnjambreHealth | null>(null)
  const [executiveHealth, setExecutiveHealth] = useState<ExecutiveHealth | null>(null)
  const [metricsCount, setMetricsCount] = useState<number>(0)
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)

  const fetchAll = async () => {
    setRefreshing(true)
    try {
      const [enjR, execR, metricsR] = await Promise.all([
        api.get('/enjambre/health').catch(() => ({ data: null })),
        api.get('/system/health/executive').catch(() => ({ data: null })),
        api.get('/metrics', {
          responseType: 'text',
          transformResponse: [(d) => d],
        }).catch(() => ({ data: '' })),
      ])
      setEnjambreHealth(enjR.data)
      setExecutiveHealth(execR.data)
      // Count lines de métricas que no son # HELP/# TYPE
      const metrics = (metricsR.data as string).split('\n').filter(l => l && !l.startsWith('#')).length
      setMetricsCount(metrics)
    } finally {
      setLoading(false)
      setRefreshing(false)
    }
  }

  useEffect(() => {
    fetchAll()
    const interval = setInterval(fetchAll, 30_000)
    return () => clearInterval(interval)
  }, [])

  if (loading) {
    return (
      <div className="container mx-auto p-6 text-center">
        <Loader2 className="w-8 h-8 animate-spin mx-auto mb-2 text-paver-blue" />
        Cargando dashboard Director…
      </div>
    )
  }

  return (
    <div className="container mx-auto p-6 max-w-7xl space-y-4">
      <PageHeader
        backTo="/dashboard"
        title={<><Shield className="inline w-6 h-6 mr-2 text-paver-gold" />Dashboard Director</>}
        subtitle="Vista ejecutiva consolidada — actualización 30s · ADR-008 BD perfecta + ADR-025 enjambre"
        actions={
          <button
            onClick={fetchAll}
            disabled={refreshing}
            className="inline-flex items-center gap-2 px-3 py-2 bg-paver-blue dark:bg-paver-gold text-white rounded-md text-sm font-medium hover:opacity-90 disabled:opacity-50"
          >
            <RefreshCw className={`w-4 h-4 ${refreshing ? "animate-spin" : ""}`} />
            Refresh
          </button>
        }
      />

      {/* 4 widgets grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">

        {/* Widget 1: Enjambre Health */}
        <button
          onClick={() => navigate('/enjambre')}
          className="text-left bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4 hover:border-paver-blue dark:hover:border-paver-gold transition-colors"
        >
          <div className="flex items-center justify-between mb-2">
            <Boxes className="w-6 h-6 text-paver-blue dark:text-paver-gold" />
            <ArrowRight className="w-4 h-4 text-gray-400" />
          </div>
          <div className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Enjambre</div>
          {enjambreHealth ? (
            <>
              <div className={`text-2xl font-bold ${VERDICT_COLOR[enjambreHealth.status] || ''}`}>
                {enjambreHealth.status}
              </div>
              <div className="text-xs text-gray-500 dark:text-gray-400 mt-1">
                {enjambreHealth.total_cajas} cajas · {enjambreHealth.cajas_complete_pct}% complete
              </div>
              {enjambreHealth.issues_count > 0 && (
                <div className="text-xs text-amber-600 dark:text-amber-400 mt-1">
                  ⚠ {enjambreHealth.issues_count} issues
                </div>
              )}
            </>
          ) : (
            <div className="text-sm text-gray-500 dark:text-gray-400">No data</div>
          )}
        </button>

        {/* Widget 2: Executive Health */}
        <button
          onClick={() => navigate('/system/metrics')}
          className="text-left bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4 hover:border-paver-blue dark:hover:border-paver-gold transition-colors"
        >
          <div className="flex items-center justify-between mb-2">
            <Heart className="w-6 h-6 text-red-500" />
            <ArrowRight className="w-4 h-4 text-gray-400" />
          </div>
          <div className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Health Executive</div>
          {executiveHealth ? (
            <>
              <div className={`text-2xl font-bold ${VERDICT_COLOR[executiveHealth.verdict] || ''}`}>
                {executiveHealth.verdict}
              </div>
              <div className="text-xs text-gray-500 dark:text-gray-400 mt-1">
                {Object.entries(executiveHealth.checks || {}).filter(([_, v]) =>
                  v.status === 'healthy').length} / {Object.keys(executiveHealth.checks || {}).length} healthy
              </div>
            </>
          ) : (
            <div className="text-sm text-gray-500 dark:text-gray-400">No data</div>
          )}
        </button>

        {/* Widget 3: Metrics count */}
        <button
          onClick={() => navigate('/system/metrics')}
          className="text-left bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4 hover:border-paver-blue dark:hover:border-paver-gold transition-colors"
        >
          <div className="flex items-center justify-between mb-2">
            <Activity className="w-6 h-6 text-paver-blue" />
            <ArrowRight className="w-4 h-4 text-gray-400" />
          </div>
          <div className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Métricas Prometheus</div>
          <div className="text-2xl font-bold text-gray-800 dark:text-gray-100">
            {metricsCount}
          </div>
          <div className="text-xs text-gray-500 dark:text-gray-400 mt-1">
            Scrape /api/v1/metrics
          </div>
        </button>

        {/* Widget 4: Constitución link */}
        <button
          onClick={async () => {
            try {
              const r = await api.get('/constitucion/check')
              if (r.data?.found) {
                window.open('/api/v1/constitucion', '_blank')
              }
            } catch {/* silent */}
          }}
          className="text-left bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4 hover:border-paver-blue dark:hover:border-paver-gold transition-colors"
        >
          <div className="flex items-center justify-between mb-2">
            <Shield className="w-6 h-6 text-paver-gold" />
            <ArrowRight className="w-4 h-4 text-gray-400" />
          </div>
          <div className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Constitución</div>
          <div className="text-lg font-bold text-gray-800 dark:text-gray-100">
            Vigente
          </div>
          <div className="text-xs text-gray-500 dark:text-gray-400 mt-1">
            Lectura obligatoria
          </div>
        </button>

      </div>

      {/* Executive Health details */}
      {executiveHealth && (
        <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
          <h3 className="font-semibold text-gray-800 dark:text-gray-100 mb-3">
            <Heart className="inline w-4 h-4 mr-1 text-red-500" />
            Health Executive — Detalle por componente
          </h3>
          <div className="grid grid-cols-2 md:grid-cols-5 gap-3">
            {Object.entries(executiveHealth.checks || {}).map(([key, val]) => {
              const status = val.status || 'unknown'
              return (
                <div key={key}
                  className="text-center p-3 bg-gray-50 dark:bg-gray-900 rounded-lg"
                >
                  {status === 'healthy' ? (
                    <CheckCircle className="w-5 h-5 mx-auto mb-1 text-emerald-500" />
                  ) : status === 'degraded' ? (
                    <AlertTriangle className="w-5 h-5 mx-auto mb-1 text-amber-500" />
                  ) : (
                    <Box className="w-5 h-5 mx-auto mb-1 text-gray-400" />
                  )}
                  <div className="text-xs font-medium text-gray-700 dark:text-gray-200 capitalize">{key}</div>
                  <div className={`text-xs ${VERDICT_COLOR[status] || ''}`}>{status}</div>
                </div>
              )
            })}
          </div>
        </div>
      )}

      <div className="text-xs text-gray-500 dark:text-gray-400 text-center pt-2">
        Auto-refresh 30s · ADR-008 BD perfecta · ADR-025 enjambre · ADR-036 mesh
      </div>
    </div>
  )
}
