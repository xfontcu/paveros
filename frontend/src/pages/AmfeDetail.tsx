/**
 * AmfeDetail — NM1-2 Concilio Calidad/IATF 2026-05-29.
 * Detalle de AMFE/FMEA con líneas mostrando Severidad/Ocurrencia/Detectabilidad + RPN.
 * IATF §10.2 FMEA. Base de priorización por modo de fallo.
 */
import { useParams } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { ShieldAlert, User, Calendar, Wrench, FileText } from 'lucide-react'
import { qualityModule } from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

interface AmfeLine {
  id: string
  line_number: number
  process_step: string | null
  potential_failure_mode: string | null
  potential_effect: string | null
  potential_cause: string | null
  severity: number
  occurrence: number
  detection: number
  rpn: number
  current_prevention: string | null
  current_detection: string | null
  recommended_action: string | null
  accion_responsable: string | null
  action_deadline: string | null
  action_status: string | null
  new_severity: number | null
  new_occurrence: number | null
  new_detection: number | null
  new_rpn: number | null
}

interface AmfeData {
  id: string
  amfe_code: string
  amfe_type: string
  title: string
  revision: string
  die_number: string | null
  product_code: string | null
  status: string
  responsable: string | null
  aprobado_por_nombre: string | null
  approved_at: string | null
  start_date: string | null
  target_completion_date: string | null
  empresa: string | null
  notes: string | null
  lines: AmfeLine[]
}

function rpnColor(rpn: number): string {
  if (rpn >= 100) return 'bg-red-900/40 text-red-200 border-red-700'
  if (rpn >= 60) return 'bg-orange-900/40 text-orange-200 border-orange-700'
  if (rpn >= 30) return 'bg-yellow-900/40 text-yellow-200 border-yellow-700'
  return 'bg-green-900/40 text-green-200 border-green-700'
}

export default function AmfeDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const { data, isLoading, error } = useQuery<AmfeData>({
    queryKey: ['amfe-detail', id],
    queryFn: () => qualityModule.getAmfe(id!),
    enabled: Boolean(id),
  })

  if (isLoading) return <div className="p-6 text-gray-500 dark:text-gray-400">{t('common.loading')}</div>
  if (error || !data) return <div className="p-6 text-red-400">Error o AMFE no encontrado</div>

  const lines = (data.lines ?? []).slice().sort((a, b) => b.rpn - a.rpn)
  const maxRpn = lines.reduce((m, l) => Math.max(m, l.rpn), 0)

  return (
    <div className="p-6 space-y-4 bg-gray-900 min-h-screen text-gray-100">
      <PageHeader
        backTo="/quality/amfe"
        title={<span className="text-2xl font-bold font-mono text-paver-gold">{data.amfe_code} · Rev {data.revision}</span>}
        subtitle={data.title}
        badges={<span className="text-xs px-3 py-1 rounded bg-paver-gold/20 text-paver-gold">{data.amfe_type} · {data.status}</span>}
      />

      <div className="bg-gray-800 rounded-lg p-5 border border-gray-700">
        <div className="flex items-center gap-3 mb-2">
          <ShieldAlert className="w-5 h-5 text-paver-gold" />
          <h2 className="text-sm font-semibold uppercase tracking-wide text-gray-300">Datos clave</h2>
        </div>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-3 text-xs text-gray-500 dark:text-gray-400">
          {data.die_number && <span><Wrench size={12} className="inline mr-1" />Troquel {data.die_number}</span>}
          {data.product_code && <span><FileText size={12} className="inline mr-1" />Producto {data.product_code}</span>}
          {data.responsable && <span><User size={12} className="inline mr-1" />{data.responsable}</span>}
          {data.aprobado_por_nombre && <span><User size={12} className="inline mr-1" />Aprobó: {data.aprobado_por_nombre}</span>}
          {data.target_completion_date && <span><Calendar size={12} className="inline mr-1" />Objetivo {String(data.target_completion_date).slice(0, 10)}</span>}
        </div>
      </div>

      <div className="bg-gray-800 rounded-lg border border-gray-700 overflow-hidden">
        <div className="px-4 py-3 border-b border-gray-700 flex items-center justify-between">
          <h2 className="font-semibold">Líneas FMEA ({lines.length}) — IATF §10.2</h2>
          <span className="text-xs text-gray-500 dark:text-gray-400">Max RPN actual: <b className="text-paver-gold">{maxRpn}</b></span>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-xs">
            <thead className="bg-gray-700/50">
              <tr className="text-left">
                <th className="px-3 py-2">#</th>
                <th className="px-3 py-2">Proceso/Paso</th>
                <th className="px-3 py-2">Modo fallo</th>
                <th className="px-3 py-2">Efecto</th>
                <th className="px-3 py-2 text-center">S</th>
                <th className="px-3 py-2 text-center">O</th>
                <th className="px-3 py-2 text-center">D</th>
                <th className="px-3 py-2 text-center">RPN</th>
                <th className="px-3 py-2">Acción recomendada</th>
                <th className="px-3 py-2">Responsable</th>
                <th className="px-3 py-2 text-center">Nuevo RPN</th>
              </tr>
            </thead>
            <tbody>
              {lines.length === 0 ? (
                <tr><td colSpan={11} className="px-3 py-6 text-center text-gray-600 dark:text-gray-300">Sin líneas FMEA</td></tr>
              ) : lines.map(l => (
                <tr key={l.id} className="border-t border-gray-700 hover:bg-gray-700/30">
                  <td className="px-3 py-2 font-mono">{l.line_number}</td>
                  <td className="px-3 py-2">{l.process_step || '—'}</td>
                  <td className="px-3 py-2">{l.potential_failure_mode || '—'}</td>
                  <td className="px-3 py-2">{l.potential_effect || '—'}</td>
                  <td className="px-3 py-2 text-center font-bold">{l.severity}</td>
                  <td className="px-3 py-2 text-center font-bold">{l.occurrence}</td>
                  <td className="px-3 py-2 text-center font-bold">{l.detection}</td>
                  <td className={`px-3 py-2 text-center font-bold border ${rpnColor(l.rpn)}`}>{l.rpn}</td>
                  <td className="px-3 py-2">{l.recommended_action || '—'}</td>
                  <td className="px-3 py-2">{l.accion_responsable || '—'}</td>
                  <td className="px-3 py-2 text-center">
                    {l.new_rpn !== null ? (
                      <span className={`inline-block px-2 py-0.5 rounded ${rpnColor(l.new_rpn)} text-xs font-bold`}>{l.new_rpn}</span>
                    ) : <span className="text-gray-600 dark:text-gray-300">—</span>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <div className="px-4 py-2 bg-gray-700/30 text-xs text-gray-500 dark:text-gray-400">
          Severidad/Ocurrencia/Detectabilidad escala 1-10. RPN = S × O × D.
          Verde &lt;30 · Amarillo 30-59 · Naranja 60-99 · Rojo ≥100.
          Norma IATF 16949 §10.2 + AIAG-VDA FMEA Handbook 1ª ed.
        </div>
      </div>

      {data.notes && (
        <div className="bg-gray-800 rounded-lg border border-gray-700 p-4">
          <h3 className="font-semibold mb-2">Notas</h3>
          <p className="text-sm text-gray-300 whitespace-pre-wrap">{data.notes}</p>
        </div>
      )}
    </div>
  )
}
