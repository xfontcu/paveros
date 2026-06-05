/**
 * SystemMetrics — visualización metrics Prometheus sin Grafana externo
 *
 * Consume /api/v1/metrics (formato Prometheus text) + parsea + renderiza
 * cards con valores actuales + sparkline si hay historial cached.
 *
 * Acceso: L5+ (Director + jefes departamento).
 */
import { useState, useEffect } from 'react'
import {
  Activity, Database, Box, Server, AlertTriangle, CheckCircle,
  Loader2, RefreshCw,
} from 'lucide-react'
import api from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

interface MetricValue {
  name: string
  value: number
  help?: string
  labels?: Record<string, string>
}

function parsePrometheus(text: string): MetricValue[] {
  const metrics: MetricValue[] = []
  const lines = text.split("\n")
  let lastHelp: string | undefined

  for (const line of lines) {
    const trimmed = line.trim()
    if (!trimmed) continue
    if (trimmed.startsWith("# HELP ")) {
      lastHelp = trimmed.substring(7).split(" ").slice(1).join(" ")
      continue
    }
    if (trimmed.startsWith("#")) continue

    // Format: metric_name{label="x"} value
    const match = trimmed.match(/^(\w+)(?:\{([^}]*)\})?\s+([\d.eE+-]+)$/)
    if (!match) continue
    const [, name, labelsStr, valueStr] = match

    const labels: Record<string, string> = {}
    if (labelsStr) {
      labelsStr.split(",").forEach(lp => {
        const m = lp.match(/(\w+)="([^"]*)"/)
        if (m) labels[m[1]] = m[2]
      })
    }

    metrics.push({
      name,
      value: parseFloat(valueStr),
      help: lastHelp,
      labels: Object.keys(labels).length > 0 ? labels : undefined,
    })
    lastHelp = undefined
  }

  return metrics
}

const CRITICAL_METRICS: { name: string; label: string; icon: typeof Activity; expectedZero?: boolean; threshold?: number }[] = [
  { name: "paveros_workers_active_total", label: "Workers Activos", icon: Server, threshold: 20 },
  { name: "paveros_workers_failed_total", label: "Workers Fallidos", icon: AlertTriangle, expectedZero: true },
  { name: "paveros_db_tables_total", label: "Tablas BD", icon: Database },
  { name: "paveros_db_fk_disabled_total", label: "FKs Disabled", icon: AlertTriangle, expectedZero: true },
  { name: "paveros_db_fk_untrusted_total", label: "FKs Untrusted", icon: AlertTriangle, threshold: 5 },
  { name: "paveros_invariants_active_total", label: "Invariantes Activas", icon: CheckCircle },
  { name: "paveros_invariants_critical_total", label: "Invariantes CRITICAL", icon: AlertTriangle },
  { name: "paveros_invariants_violations_24h", label: "Violaciones 24h", icon: AlertTriangle, expectedZero: true },
  { name: "paveros_enjambre_cajas_total", label: "Cajas Enjambre", icon: Box },
  { name: "paveros_enjambre_cajas_complete_pct", label: "% Cajas Completas", icon: CheckCircle, threshold: 70 },
  { name: "paveros_audit_ledger_rows_total", label: "Audit Ledger Rows", icon: Database },
]

export default function SystemMetrics() {
  const [metrics, setMetrics] = useState<MetricValue[]>([])
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)
  const [lastUpdate, setLastUpdate] = useState<Date | null>(null)

  const fetchMetrics = async (silent = false) => {
    if (!silent) setLoading(true)
    setRefreshing(true)
    try {
      const r = await api.get('/metrics', {
        responseType: 'text',
        transformResponse: [(d) => d],
      })
      const parsed = parsePrometheus(r.data as string)
      setMetrics(parsed)
      setLastUpdate(new Date())
    } catch (e) {
      console.error('Metrics fetch failed', e)
    } finally {
      setLoading(false)
      setRefreshing(false)
    }
  }

  useEffect(() => {
    fetchMetrics()
    const interval = setInterval(() => fetchMetrics(true), 30_000)
    return () => clearInterval(interval)
  }, [])

  if (loading) {
    return (
      <div className="container mx-auto p-6 text-center">
        <Loader2 className="w-8 h-8 animate-spin mx-auto mb-2 text-paver-blue" />
        Cargando métricas…
      </div>
    )
  }

  const metricByName = new Map(metrics.map(m => [m.name, m]))

  return (
    <div className="container mx-auto p-6 max-w-7xl space-y-4">
      <PageHeader
        backTo="/dashboard"
        title={<><Activity className="inline w-6 h-6 mr-2" />System Metrics</>}
        subtitle={`${metrics.length} métricas Prometheus · ADR-032 observabilidad`}
        actions={
          <button
            onClick={() => fetchMetrics()}
            disabled={refreshing}
            className="inline-flex items-center gap-2 px-3 py-2 bg-paver-blue dark:bg-paver-gold text-white rounded-md text-sm font-medium hover:opacity-90 disabled:opacity-50"
          >
            <RefreshCw className={`w-4 h-4 ${refreshing ? "animate-spin" : ""}`} />
            Refresh
          </button>
        }
      />

      {lastUpdate && (
        <div className="text-xs text-gray-500 dark:text-gray-400">
          Última actualización: {lastUpdate.toLocaleTimeString('es-ES')} · Auto-refresh 30s
        </div>
      )}

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
        {CRITICAL_METRICS.map(cfg => {
          const m = metricByName.get(cfg.name)
          if (!m) return null

          let status: 'ok' | 'warn' | 'critical' = 'ok'
          if (cfg.expectedZero && m.value > 0) status = 'critical'
          else if (cfg.threshold) {
            if (cfg.name.includes("complete_pct") || cfg.name.includes("active")) {
              status = m.value >= cfg.threshold ? 'ok' : 'critical'
            } else {
              status = m.value > cfg.threshold ? 'warn' : 'ok'
            }
          }

          const statusColor =
            status === 'critical' ? 'border-red-300 dark:border-red-700 bg-red-50/50 dark:bg-red-900/20'
            : status === 'warn' ? 'border-amber-300 dark:border-amber-700 bg-amber-50/50 dark:bg-amber-900/20'
            : 'border-gray-200 dark:border-gray-700'

          const valueColor =
            status === 'critical' ? 'text-red-600 dark:text-red-400'
            : status === 'warn' ? 'text-amber-600 dark:text-amber-400'
            : 'text-gray-800 dark:text-gray-100'

          return (
            <div key={cfg.name}
              className={`bg-white dark:bg-gray-800 rounded-lg shadow border ${statusColor} p-4`}
            >
              <div className="flex items-start justify-between mb-2">
                <cfg.icon className={`w-5 h-5 ${valueColor}`} />
                <span className="text-xs text-gray-500 dark:text-gray-400 font-mono">
                  {cfg.name.split("_").slice(1).join(".")}
                </span>
              </div>
              <div className={`text-3xl font-bold ${valueColor}`}>
                {m.value.toLocaleString('es-ES', { maximumFractionDigits: 2 })}
                {cfg.name.includes("pct") && "%"}
              </div>
              <div className="text-xs font-semibold text-gray-600 dark:text-gray-300 mt-1">
                {cfg.label}
              </div>
              {m.help && (
                <div className="text-xs text-gray-500 dark:text-gray-400 mt-1 truncate">
                  {m.help}
                </div>
              )}
            </div>
          )
        })}
      </div>

      <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
        <h3 className="font-semibold text-gray-800 dark:text-gray-100 mb-3">
          Todas las métricas ({metrics.length})
        </h3>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-2 text-xs font-mono">
          {metrics.map((m, i) => (
            <div key={i} className="border-b border-gray-100 dark:border-gray-700 pb-1">
              <span className="text-gray-700 dark:text-gray-300">{m.name}</span>
              <span className="ml-2 text-paver-blue dark:text-paver-gold font-bold">{m.value}</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}
