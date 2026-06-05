import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { AlertTriangle, AlertCircle, CheckCircle2, Clock, Gauge, ChevronRight } from 'lucide-react'
import api from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

type Verdict =
  | 'GREEN'
  | 'YELLOW'
  | 'RED'
  | 'CRITICAL_OVERLOAD'
  | 'PENDING_STRIP_STUDY'
  | 'NO_PRESS_ASSIGNED'

interface TonnageGateRow {
  die_id: string
  die_number: string
  press_code: string | null
  press_name: string | null
  press_capacity_tn: number | null
  required_tonnage_tn: number | null
  cutting_perimeter_mm: number | null
  total_force_kn: number | null
  recommended_press_tn: number | null
  margin_pct: number | null
  verdict: Verdict
  strip_study_date: string | null
}

interface TonnageGateResponse {
  items: TonnageGateRow[]
  total: number
  summary: Record<Verdict, number>
}

const verdictMeta: Record<Verdict, { color: string; bg: string; icon: typeof Gauge; label: string }> = {
  CRITICAL_OVERLOAD: { color: 'text-red-700', bg: 'bg-red-100 border-red-400', icon: AlertTriangle, label: 'Sobrecarga CRÍTICA' },
  RED:               { color: 'text-orange-700', bg: 'bg-orange-100 border-orange-400', icon: AlertCircle, label: 'Margen <10%' },
  YELLOW:            { color: 'text-yellow-700', bg: 'bg-yellow-100 border-yellow-400', icon: AlertCircle, label: 'Margen 10-30%' },
  GREEN:             { color: 'text-green-700', bg: 'bg-green-100 border-green-400', icon: CheckCircle2, label: 'Margen ≥30%' },
  PENDING_STRIP_STUDY: { color: 'text-gray-700', bg: 'bg-gray-100 border-gray-300', icon: Clock, label: 'Sin estudio strip' },
  NO_PRESS_ASSIGNED:   { color: 'text-blue-700', bg: 'bg-blue-100 border-blue-300', icon: Gauge, label: 'Sin prensa asignada' },
}

const verdictOrder: Verdict[] = ['CRITICAL_OVERLOAD', 'RED', 'YELLOW', 'GREEN', 'PENDING_STRIP_STUDY', 'NO_PRESS_ASSIGNED']

export default function TonnageGateDashboard() {
  const { t } = useTranslation()
  const { data, isLoading, error } = useQuery<TonnageGateResponse>({
    queryKey: ['tonnage-gate'],
    queryFn: () => api.get('/engineering/tonnage-gate').then(r => r.data),
    refetchInterval: 30000,
  })

  if (isLoading) return <div className="p-6 text-gray-600 dark:text-gray-300">{t('common.loading')}</div>
  if (error) return <div className="p-6 text-red-600">Error: {String(error)}</div>
  if (!data) return null

  return (
    <div className="p-6 space-y-6">
      <PageHeader
        backTo="/dies"
        title={
          <span className="flex items-center gap-2 text-2xl font-bold">
            <Gauge className="w-7 h-7 text-blue-600" />
            Tonnage Gate Dashboard
          </span>
        }
        subtitle="Validación carga de prensas — Concilio Experto 17 Jefe Taller Prensas · refresca 30s"
      />

      {/* Semáforo resumen */}
      <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-3">
        {verdictOrder.map(v => {
          const meta = verdictMeta[v]
          const Icon = meta.icon
          const count = data.summary[v] ?? 0
          return (
            <div key={v} className={`border-2 rounded-lg p-4 ${meta.bg}`}>
              <div className="flex items-center justify-between">
                <Icon className={`w-6 h-6 ${meta.color}`} />
                <span className={`text-2xl font-bold ${meta.color}`}>{count}</span>
              </div>
              <div className={`text-xs mt-2 ${meta.color} font-medium`}>{meta.label}</div>
            </div>
          )
        })}
      </div>

      {/* Tabla detalle */}
      <div className="bg-white rounded-lg border border-gray-200 overflow-hidden">
        <div className="px-4 py-3 border-b bg-gray-50">
          <h2 className="font-semibold">Detalle por troquel ({data.total})</h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 border-b">
              <tr className="text-left text-xs uppercase text-gray-600 dark:text-gray-300">
                <th className="px-4 py-2">Troquel</th>
                <th className="px-4 py-2">Prensa</th>
                <th className="px-4 py-2 text-right">Capacidad (tn)</th>
                <th className="px-4 py-2 text-right">Requerido (tn)</th>
                <th className="px-4 py-2 text-right">Margen %</th>
                <th className="px-4 py-2">Estado</th>
                <th className="px-4 py-2 text-right">Recomendado</th>
                <th className="px-4 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {data.items.length === 0 ? (
                <tr><td colSpan={8} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">Sin troqueles a mostrar</td></tr>
              ) : data.items.map(row => {
                const meta = verdictMeta[row.verdict]
                return (
                  <tr key={row.die_id} className="border-b hover:bg-gray-50">
                    <td className="px-4 py-2 font-mono font-semibold">{row.die_number}</td>
                    <td className="px-4 py-2">{row.press_code || <span className="text-gray-500 dark:text-gray-400">—</span>}</td>
                    <td className="px-4 py-2 text-right">{row.press_capacity_tn ?? '—'}</td>
                    <td className="px-4 py-2 text-right font-semibold">{row.required_tonnage_tn ?? '—'}</td>
                    <td className={`px-4 py-2 text-right font-bold ${row.margin_pct !== null && row.margin_pct < 0 ? 'text-red-700' : ''}`}>
                      {row.margin_pct !== null ? `${row.margin_pct}%` : '—'}
                    </td>
                    <td className="px-4 py-2">
                      <span className={`inline-flex items-center gap-1 px-2 py-1 rounded text-xs font-semibold ${meta.bg} ${meta.color}`}>
                        {meta.label}
                      </span>
                    </td>
                    <td className="px-4 py-2 text-right text-gray-600">{row.recommended_press_tn ?? '—'}</td>
                    <td className="px-4 py-2">
                      <Link to={`/dies/${row.die_id}`} className="text-blue-600 hover:underline inline-flex items-center">
                        Ver <ChevronRight className="w-4 h-4" />
                      </Link>
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      </div>

      <p className="text-xs text-gray-500 dark:text-gray-400 italic">
        Cálculos: required_tonnage = total_force_kn / 9.80665 (strip_study_results VISI/CAD).
        Trigger BD <code>trg_block_die_press_overload</code> (V587) impide reasignar prensas con CRITICAL_OVERLOAD.
        Norma firmada Concilio Jefe Taller Prensas 2026-05-29.
      </p>
    </div>
  )
}
