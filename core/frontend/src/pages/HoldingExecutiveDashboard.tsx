/**
 * HoldingExecutiveDashboard — Dashboard ejecutivo multi-empresa para directores
 * KPIs por empresa: máquinas, OFs completadas 30d, scrap, cola holding.
 * Incluye gráfica de evolución Recharts.
 * Sprint 3 ERS Fractal 4.0
 */
// React 18 implicit
import { Factory, CheckCircle, AlertTriangle, Layers, TrendingUp } from 'lucide-react'
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  Legend,
} from 'recharts'
import { useDashboardDirector } from '../hooks/useFractalCompliance'

interface CompanyKpi {
  company_id: string
  company_name: string
  machine_count?: number
  ofs_completed_30d?: number
  scrap_pct?: number
  holding_queue_count?: number
  oee_avg?: number
  [key: string]: unknown
}

function KpiCard({
  label,
  value,
  icon: Icon,
  sub,
  color,
}: {
  label: string
  value: unknown
  icon: typeof Factory
  sub?: string
  color: string
}) {
  return (
    <div className={`bg-white border rounded-xl p-4 ${color}`}>
      <div className="flex items-center gap-2 mb-1">
        <Icon size={16} className={color.replace('border-', 'text-').replace('-200', '-600')} />
        <span className="text-xs text-gray-600 dark:text-gray-300">{label}</span>
      </div>
      <div className="text-2xl font-bold text-gray-900">{String(value ?? '-')}</div>
      {sub && <div className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{sub}</div>}
    </div>
  )
}

function fmt(n: unknown, dec = 1): string {
  if (n == null || n === '') return '-'
  const v = Number(n)
  return isNaN(v) ? '-' : v.toFixed(dec)
}

export default function HoldingExecutiveDashboard() {
  const { data: rows = [], isLoading } = useDashboardDirector()
  const companies = rows as CompanyKpi[]

  // Totales holding
  const totalMachines = companies.reduce((s, c) => s + (c.machine_count ?? 0), 0)
  const totalOfs = companies.reduce((s, c) => s + (c.ofs_completed_30d ?? 0), 0)
  const totalQueue = companies.reduce((s, c) => s + (c.holding_queue_count ?? 0), 0)
  const avgScrap =
    companies.length > 0
      ? companies.reduce((s, c) => s + (c.scrap_pct ?? 0), 0) / companies.length
      : 0

  // Datos para gráfica
  const chartData = companies.map(c => ({
    name: (c.company_name ?? '').slice(0, 12),
    'OFs 30d': c.ofs_completed_30d ?? 0,
    'Scrap %': Number(fmt(c.scrap_pct, 1)),
    'Cola': c.holding_queue_count ?? 0,
    'OEE %': Number(fmt(c.oee_avg, 1)),
  }))

  return (
    <div className="p-6 space-y-6">
      {/* Título */}
      <div className="flex items-center gap-3">
        <Factory size={24} className="text-purple-600" />
        <h1 className="text-2xl font-bold text-gray-900">Dashboard Ejecutivo Holding</h1>
      </div>

      {/* KPIs globales */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <KpiCard label="Maquinaria total" value={totalMachines} icon={Factory} color="border-blue-200" />
        <KpiCard label="OFs completadas 30d" value={totalOfs} icon={CheckCircle} color="border-green-200" />
        <KpiCard label="Scrap medio" value={`${fmt(avgScrap)}%`} icon={AlertTriangle} color="border-red-200" sub="Todas las empresas" />
        <KpiCard label="Cola Holding" value={totalQueue} icon={Layers} color="border-purple-200" />
      </div>

      {/* Gráfica por empresa */}
      <div className="bg-white border border-gray-200 rounded-xl p-5">
        <div className="flex items-center gap-2 mb-4">
          <TrendingUp size={18} className="text-purple-600" />
          <h2 className="font-semibold text-gray-800">Comparativa por empresa</h2>
        </div>
        {isLoading ? (
          <div className="h-48 bg-gray-100 animate-pulse rounded-xl" />
        ) : companies.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-12">Sin datos</p>
        ) : (
          <ResponsiveContainer width="100%" height={260}>
            <BarChart data={chartData} margin={{ top: 5, right: 20, left: 0, bottom: 5 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="#f0f0f0" />
              <XAxis dataKey="name" tick={{ fontSize: 11 }} />
              <YAxis tick={{ fontSize: 11 }} />
              <Tooltip />
              <Legend />
              <Bar dataKey="OFs 30d" fill="#6366f1" radius={[3, 3, 0, 0]} />
              <Bar dataKey="OEE %" fill="#10b981" radius={[3, 3, 0, 0]} />
              <Bar dataKey="Scrap %" fill="#f59e0b" radius={[3, 3, 0, 0]} />
              <Bar dataKey="Cola" fill="#8b5cf6" radius={[3, 3, 0, 0]} />
            </BarChart>
          </ResponsiveContainer>
        )}
      </div>

      {/* Tabla de detalle por empresa */}
      <div className="bg-white border border-gray-200 rounded-xl overflow-hidden">
        <table className="w-full text-sm">
          <thead className="bg-gray-50 border-b border-gray-200">
            <tr>
              <th className="px-4 py-3 text-left text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide">Empresa</th>
              <th className="px-4 py-3 text-right text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide">Máquinas</th>
              <th className="px-4 py-3 text-right text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide">OFs 30d</th>
              <th className="px-4 py-3 text-right text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide">OEE %</th>
              <th className="px-4 py-3 text-right text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide">Scrap %</th>
              <th className="px-4 py-3 text-right text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide">Cola Holding</th>
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr>
                <td colSpan={6} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400 text-sm">Cargando...</td>
              </tr>
            ) : companies.length === 0 ? (
              <tr>
                <td colSpan={6} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400 text-sm">Sin datos</td>
              </tr>
            ) : (
              companies.map((c, i) => (
                <tr key={c.company_id ?? i} className="border-b border-gray-100 hover:bg-gray-50">
                  <td className="px-4 py-3 font-medium text-gray-800">{c.company_name}</td>
                  <td className="px-4 py-3 text-right text-gray-600">{c.machine_count ?? '-'}</td>
                  <td className="px-4 py-3 text-right text-gray-600">{c.ofs_completed_30d ?? '-'}</td>
                  <td className="px-4 py-3 text-right font-semibold text-green-700">{fmt(c.oee_avg)}%</td>
                  <td className={`px-4 py-3 text-right font-semibold ${Number(c.scrap_pct ?? 0) > 5 ? 'text-red-600' : 'text-gray-600'}`}>
                    {fmt(c.scrap_pct)}%
                  </td>
                  <td className="px-4 py-3 text-right text-purple-700 font-semibold">
                    {c.holding_queue_count ?? '-'}
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </div>
  )
}
