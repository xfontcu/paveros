/**
 * EnjambreDashboard — visualización 88 cajas enjambre ADR-025
 *
 * Consume endpoints:
 *   GET /enjambre/inventory  → resumen empresas × cajas
 *   GET /enjambre/health     → status global
 *   GET /enjambre/caja/{e}/{slug}/status → detalle al click
 *
 * Acceso: Director ROL47 (L7) + jefes departamento (L5+)
 */
import { useState, useEffect } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  Box, Loader2, AlertCircle, CheckCircle, Building2, Boxes,
  ChevronRight, AlertTriangle, Activity,
} from 'lucide-react'
import api from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

interface CajaSummary {
  name: string
  tier: string
  subdirs: number
  files: number
  has_manifest: boolean
  responsable_assigned: boolean
}

interface EmpresaSummary {
  name: string
  cajas_count: number
  cajas: CajaSummary[]
}

interface InventoryResponse {
  empresas: EmpresaSummary[]
  total_cajas: number
  total_files: number
}

interface HealthIssue {
  caja: string
  issue: string
  severity: string
}

interface HealthResponse {
  status: 'healthy' | 'degraded' | 'initial' | 'not_initialized'
  total_cajas: number
  cajas_complete_pct: number
  issues_count: number
  issues_top_10: HealthIssue[]
}

const TIER_COLORS: Record<string, string> = {
  full: 'bg-emerald-500/10 text-emerald-700 dark:text-emerald-300 border-emerald-300 dark:border-emerald-700',
  standard: 'bg-blue-500/10 text-blue-700 dark:text-blue-300 border-blue-300 dark:border-blue-700',
  minimal: 'bg-gray-500/10 text-gray-700 dark:text-gray-300 border-gray-300 dark:border-gray-700',
  unknown: 'bg-amber-500/10 text-amber-700 dark:text-amber-300 border-amber-300 dark:border-amber-700',
}

const EMPRESA_ICONS: Record<string, string> = {
  paver: 'P',
  relem: 'R',
  fontime: 'F',
  grupo: 'G',
  hub: 'H',
}

export default function EnjambreDashboard() {
  const navigate = useNavigate()
  const [inventory, setInventory] = useState<InventoryResponse | null>(null)
  const [health, setHealth] = useState<HealthResponse | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    Promise.all([
      api.get('/enjambre/inventory'),
      api.get('/enjambre/health'),
    ])
      .then(([invR, hlR]) => {
        setInventory(invR.data)
        setHealth(hlR.data)
      })
      .catch(e => setError(e?.response?.data?.detail || 'Error cargando enjambre'))
      .finally(() => setLoading(false))
  }, [])

  if (loading) {
    return (
      <div className="container mx-auto p-6 text-center">
        <Loader2 className="w-8 h-8 animate-spin mx-auto mb-2 text-paver-blue" />
        Cargando estado enjambre…
      </div>
    )
  }

  if (error) {
    return (
      <div className="container mx-auto p-6">
        <div className="bg-red-50 dark:bg-red-900/20 border-l-4 border-red-500 p-4 rounded">
          <div className="flex items-start gap-2 text-red-700 dark:text-red-300">
            <AlertCircle size={18} />
            <div>
              <div className="font-semibold">No se pudo cargar el enjambre</div>
              <div className="text-sm mt-1">{error}</div>
            </div>
          </div>
        </div>
      </div>
    )
  }

  const statusColor = {
    healthy: 'text-emerald-600 dark:text-emerald-400',
    degraded: 'text-amber-600 dark:text-amber-400',
    initial: 'text-blue-600 dark:text-blue-400',
    not_initialized: 'text-gray-500 dark:text-gray-400',
  }[health?.status || 'initial']

  return (
    <div className="container mx-auto p-6 max-w-7xl space-y-6">
      <PageHeader
        backTo="/dashboard"
        title={<><Boxes className="inline w-6 h-6 mr-2" />Enjambre PaverOS</>}
        subtitle={`Arquitectura objetivo Hub-Cajas air-gapped (ADR-025) · ${inventory?.total_cajas || 0} cajas · ${inventory?.total_files || 0} archivos`}
      />

      {/* Health Summary */}
      {health && (
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
            <div className="flex items-center gap-2 mb-1">
              <Activity className={`w-5 h-5 ${statusColor}`} />
              <span className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Estado global</span>
            </div>
            <div className={`text-2xl font-bold ${statusColor}`}>{health.status}</div>
          </div>
          <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
            <div className="flex items-center gap-2 mb-1">
              <Box className="w-5 h-5 text-paver-blue" />
              <span className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Cajas total</span>
            </div>
            <div className="text-2xl font-bold text-gray-800 dark:text-gray-100">{health.total_cajas}</div>
          </div>
          <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
            <div className="flex items-center gap-2 mb-1">
              <CheckCircle className="w-5 h-5 text-emerald-500" />
              <span className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">% completas</span>
            </div>
            <div className="text-2xl font-bold text-gray-800 dark:text-gray-100">{health.cajas_complete_pct}%</div>
          </div>
          <div className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700 p-4">
            <div className="flex items-center gap-2 mb-1">
              <AlertTriangle className={`w-5 h-5 ${health.issues_count > 0 ? 'text-amber-500' : 'text-gray-400'}`} />
              <span className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Issues</span>
            </div>
            <div className="text-2xl font-bold text-gray-800 dark:text-gray-100">{health.issues_count}</div>
          </div>
        </div>
      )}

      {/* Issues panel (si hay) */}
      {health && health.issues_count > 0 && (
        <div className="bg-amber-50 dark:bg-amber-900/20 border border-amber-200 dark:border-amber-700 rounded-lg p-4">
          <div className="flex items-center gap-2 text-amber-700 dark:text-amber-300 font-semibold mb-2">
            <AlertTriangle size={16} /> Issues detectados (top 10)
          </div>
          <ul className="space-y-1 text-sm">
            {health.issues_top_10.map((issue, i) => (
              <li key={i} className="flex items-center gap-2 text-gray-700 dark:text-gray-200">
                <span className="font-mono text-xs">{issue.caja}</span>
                <span className="text-gray-500 dark:text-gray-400">→</span>
                <span className="text-amber-600 dark:text-amber-300">{issue.issue}</span>
                <span className={`text-xs px-1.5 py-0.5 rounded ${
                  issue.severity === 'HIGH' ? 'bg-red-100 text-red-700' :
                  issue.severity === 'MEDIUM' ? 'bg-amber-100 text-amber-700' :
                  'bg-gray-100 text-gray-700'
                }`}>{issue.severity}</span>
              </li>
            ))}
          </ul>
        </div>
      )}

      {/* Empresas + Cajas grid */}
      {inventory && inventory.empresas.map(emp => (
        <div key={emp.name} className="bg-white dark:bg-gray-800 rounded-lg shadow border border-gray-200 dark:border-gray-700">
          <div className="flex items-center gap-3 p-4 border-b border-gray-200 dark:border-gray-700">
            <div className="w-10 h-10 rounded-lg bg-paver-blue/10 dark:bg-paver-gold/10 flex items-center justify-center font-bold text-paver-blue dark:text-paver-gold">
              {EMPRESA_ICONS[emp.name] || '?'}
            </div>
            <div className="flex-1">
              <h2 className="text-lg font-bold text-gray-800 dark:text-gray-100 capitalize">
                <Building2 className="inline w-4 h-4 mr-1" />
                {emp.name}
              </h2>
              <p className="text-xs text-gray-500 dark:text-gray-400">
                {emp.cajas_count} cajas · {emp.cajas.reduce((s, c) => s + c.files, 0)} archivos
              </p>
            </div>
          </div>

          <div className="p-4 grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
            {emp.cajas.map(caja => {
              const tier = caja.tier || 'unknown'
              const tierColor = TIER_COLORS[tier]
              return (
                <button
                  key={caja.name}
                  onClick={() => navigate(`/enjambre/${emp.name}/${caja.name}`)}
                  className="text-left bg-gray-50 dark:bg-gray-900/50 hover:bg-gray-100 dark:hover:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg p-3 transition-colors"
                >
                  <div className="flex items-start justify-between gap-2 mb-2">
                    <div className="flex-1 min-w-0">
                      <div className="font-medium text-sm text-gray-800 dark:text-gray-100 truncate">
                        {caja.name}
                      </div>
                    </div>
                    <ChevronRight size={14} className="text-gray-400 flex-shrink-0" />
                  </div>

                  <div className="flex items-center gap-2 flex-wrap">
                    <span className={`text-xs px-2 py-0.5 rounded border ${tierColor}`}>
                      {tier}
                    </span>
                    <span className="text-xs text-gray-500 dark:text-gray-400">
                      {caja.subdirs} dirs · {caja.files} files
                    </span>
                  </div>

                  <div className="mt-2 flex items-center gap-3 text-xs">
                    <span className={`flex items-center gap-1 ${caja.has_manifest ? 'text-emerald-600 dark:text-emerald-400' : 'text-amber-600 dark:text-amber-400'}`}>
                      {caja.has_manifest ? <CheckCircle size={12} /> : <AlertCircle size={12} />}
                      MANIFEST
                    </span>
                    <span className={`flex items-center gap-1 ${caja.responsable_assigned ? 'text-emerald-600 dark:text-emerald-400' : 'text-gray-500 dark:text-gray-400'}`}>
                      {caja.responsable_assigned ? <CheckCircle size={12} /> : <AlertCircle size={12} />}
                      Responsable
                    </span>
                  </div>
                </button>
              )
            })}
          </div>
        </div>
      ))}

      <div className="text-xs text-gray-500 dark:text-gray-400 text-center pt-4">
        Click una caja para ver detalle · Estructura alineada ADR-025 + ADR-036
      </div>
    </div>
  )
}
