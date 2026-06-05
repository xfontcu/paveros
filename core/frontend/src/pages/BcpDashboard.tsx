/**
 * BcpDashboard — NM4-2 Concilio Recambios + BCP/ISO 22301.
 * Componentes con riesgo de continuidad de negocio (wear A/B × lead_time > 30d).
 * Director Compras evidencia plan de continuidad ante auditor.
 */
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { AlertTriangle, AlertCircle, ShieldAlert, ShieldCheck, ChevronRight, Package } from 'lucide-react'
import api from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

type RiskLevel = 'CRITICAL' | 'HIGH' | 'MEDIUM' | 'LOW'

interface BcpRow {
  component_id: string
  die_id: string
  die_number: string | null
  position_code: string
  component_category: string
  wear_class: string
  min_stock_level: number
  supplier_name: string | null
  lead_time_days: number | null
  avg_lead_deviation_days: number | null
  bcp_risk_level: RiskLevel
  bcp_continuity_status: string
}
interface BcpResponse {
  items: BcpRow[]
  total: number
  summary: Record<RiskLevel, number>
}

const meta: Record<RiskLevel, { color: string; bg: string; icon: typeof ShieldAlert; label: string }> = {
  CRITICAL: { color: 'text-red-300', bg: 'bg-red-900/30 border-red-700', icon: ShieldAlert, label: 'Crítico — sin proveedor o lead-time > 30d' },
  HIGH:     { color: 'text-orange-300', bg: 'bg-orange-900/30 border-orange-700', icon: AlertTriangle, label: 'Alto — lead-time > 14d' },
  MEDIUM:   { color: 'text-yellow-300', bg: 'bg-yellow-900/30 border-yellow-700', icon: AlertCircle, label: 'Medio' },
  LOW:      { color: 'text-green-300', bg: 'bg-green-900/30 border-green-700', icon: ShieldCheck, label: 'Bajo' },
}

export default function BcpDashboard() {
  const { data, isLoading } = useQuery<BcpResponse>({
    queryKey: ['bcp-critical'],
    queryFn: () => api.get('/spare-parts/bcp/critical-components').then(r => r.data),
    refetchInterval: 60000,
  })
  if (isLoading) return <div className="p-6 text-gray-500 dark:text-gray-400">Cargando…</div>
  if (!data) return null
  return (
    <div className="p-6 space-y-6 min-h-screen bg-gray-950 text-gray-100">
      <PageHeader
        backTo="/spare-parts"
        title={
          <span className="flex items-center gap-2 text-2xl font-bold text-gray-100">
            <ShieldAlert className="w-7 h-7 text-paver-gold" />
            BCP — Componentes críticos de continuidad
          </span>
        }
        subtitle={<span className="text-gray-500 dark:text-gray-400">ISO 22301 §8.3 · V590 · wear A/B × lead-time × supplier · refresca 60s</span>}
      />

      <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
        {(['CRITICAL', 'HIGH', 'MEDIUM', 'LOW'] as RiskLevel[]).map(lv => {
          const m = meta[lv]
          const Icon = m.icon
          return (
            <div key={lv} className={`border rounded-lg p-4 ${m.bg}`}>
              <div className="flex items-center justify-between">
                <Icon className={`w-6 h-6 ${m.color}`} />
                <span className={`text-2xl font-bold ${m.color}`}>{data.summary[lv] ?? 0}</span>
              </div>
              <div className={`text-xs mt-2 ${m.color} font-medium`}>{m.label}</div>
            </div>
          )
        })}
      </div>

      <div className="bg-gray-900 rounded-lg border border-gray-800 overflow-hidden">
        <div className="px-4 py-3 border-b border-gray-800 flex items-center justify-between">
          <h2 className="font-semibold flex items-center gap-2"><Package size={16} />Detalle ({data.total})</h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-xs">
            <thead className="bg-gray-800/40">
              <tr className="text-left">
                <th className="px-3 py-2">Troquel</th>
                <th className="px-3 py-2">Posición</th>
                <th className="px-3 py-2">Categoría</th>
                <th className="px-3 py-2">Wear</th>
                <th className="px-3 py-2">Proveedor</th>
                <th className="px-3 py-2 text-right">Lead (d)</th>
                <th className="px-3 py-2 text-right">Min stock</th>
                <th className="px-3 py-2">BCP</th>
                <th className="px-3 py-2 text-right"></th>
              </tr>
            </thead>
            <tbody>
              {data.items.length === 0 ? (
                <tr><td colSpan={9} className="px-3 py-6 text-center text-gray-600 dark:text-gray-300">Sin componentes en riesgo BCP — situación óptima</td></tr>
              ) : data.items.map(r => {
                const m = meta[r.bcp_risk_level]
                return (
                  <tr key={r.component_id} className="border-t border-gray-800 hover:bg-gray-800/40">
                    <td className="px-3 py-2 font-mono">{r.die_number ?? '—'}</td>
                    <td className="px-3 py-2 font-mono">{r.position_code}</td>
                    <td className="px-3 py-2">{r.component_category}</td>
                    <td className="px-3 py-2 text-center font-bold">{r.wear_class}</td>
                    <td className="px-3 py-2">{r.supplier_name ?? <span className="text-red-400">— sin proveedor</span>}</td>
                    <td className="px-3 py-2 text-right">{r.lead_time_days ?? '—'}</td>
                    <td className="px-3 py-2 text-right">{r.min_stock_level}</td>
                    <td className="px-3 py-2">
                      <span className={`px-2 py-0.5 rounded text-xs font-semibold ${m.bg} ${m.color}`}>{r.bcp_risk_level}</span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      <Link to={`/components/${r.component_id}`} className="text-paver-gold hover:underline inline-flex items-center">
                        <ChevronRight size={14} />
                      </Link>
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}
