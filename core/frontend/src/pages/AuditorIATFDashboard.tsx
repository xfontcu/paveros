/**
 * AuditorIATFDashboard — Dashboard auditor IATF/VDA 6.3
 * Tabla de sesiones con vda_completeness_pct, filtros, drill-down traceability.
 * Sprint 3 ERS Fractal 4.0
 */
import { useState, useMemo } from 'react'
import { Filter, ChevronDown, ChevronRight, AlertTriangle } from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { useDashboardAuditorIatf } from '../hooks/useFractalCompliance'

interface AuditSession {
  session_id?: string
  machine_id?: string
  machine_name?: string
  session_date?: string
  vda_completeness_pct?: number
  iatf_score?: number
  operator_id?: string
  status?: string
  non_conformities?: number
  [key: string]: unknown
}

function scoreBadge(score?: number): string {
  if (score == null) return 'bg-gray-100 text-gray-500'
  if (score >= 90) return 'bg-green-100 text-green-700'
  if (score >= 80) return 'bg-blue-100 text-blue-700'
  if (score >= 60) return 'bg-yellow-100 text-yellow-700'
  return 'bg-red-100 text-red-700'
}

function fmt(n: unknown, dec = 1): string {
  if (n == null) return '-'
  const v = Number(n)
  return isNaN(v) ? '-' : v.toFixed(dec)
}

function fmtDate(d?: string): string {
  if (!d) return '-'
  return new Date(d).toLocaleDateString('es-ES', { dateStyle: 'short' })
}

interface DrillDownRowProps {
  session: AuditSession
}

function DrillDownRow({ session }: DrillDownRowProps) {
  const [open, setOpen] = useState(false)
  const score = session.vda_completeness_pct
  const low = score != null && score < 80

  return (
    <>
      <tr
        className={`border-b border-gray-100 hover:bg-gray-50 cursor-pointer ${low ? 'bg-red-50' : ''}`}
        onClick={() => setOpen(v => !v)}
      >
        <td className="px-4 py-2.5 text-gray-800">{session.machine_name ?? session.machine_id ?? '-'}</td>
        <td className="px-4 py-2.5 text-gray-600 dark:text-gray-300">{fmtDate(session.session_date)}</td>
        <td className="px-4 py-2.5 text-center">
          <span className={`px-2.5 py-0.5 rounded-full text-xs font-bold ${scoreBadge(score)}`}>
            {fmt(score)}%
          </span>
        </td>
        <td className="px-4 py-2.5 text-center">
          <span className={`px-2.5 py-0.5 rounded-full text-xs font-bold ${scoreBadge(session.iatf_score)}`}>
            {fmt(session.iatf_score)}
          </span>
        </td>
        <td className="px-4 py-2.5 text-center">
          {(session.non_conformities ?? 0) > 0 ? (
            <span className="text-red-600 font-semibold">{session.non_conformities}</span>
          ) : (
            <span className="text-gray-500 dark:text-gray-400">0</span>
          )}
        </td>
        <td className="px-4 py-2.5 text-gray-600 dark:text-gray-300 capitalize">{session.status ?? '-'}</td>
        <td className="px-4 py-2.5 text-gray-500 dark:text-gray-400 text-center">
          {open ? <ChevronDown size={14} /> : <ChevronRight size={14} />}
        </td>
      </tr>
      {open && (
        <tr className="bg-gray-50">
          <td colSpan={7} className="px-6 py-3">
            <div className="text-xs text-gray-600 space-y-1">
              <div className="grid grid-cols-2 sm:grid-cols-3 gap-x-8 gap-y-1">
                {Object.entries(session)
                  .filter(([k]) => !['machine_name', 'session_date', 'vda_completeness_pct', 'iatf_score', 'non_conformities', 'status'].includes(k))
                  .map(([k, v]) => (
                    <div key={k}>
                      <span className="text-gray-500 dark:text-gray-400">{k}: </span>
                      <span className="font-medium">{String(v ?? '-')}</span>
                    </div>
                  ))}
              </div>
              <div className="mt-2 text-indigo-600 text-xs font-medium">
                Ver v_session_traceability: session_id = {session.session_id ?? '-'}
              </div>
            </div>
          </td>
        </tr>
      )}
    </>
  )
}

export default function AuditorIATFDashboard() {
  const { data: rows = [], isLoading } = useDashboardAuditorIatf()
  const sessions = rows as AuditSession[]

  const [filterMachine, setFilterMachine] = useState('')
  const [filterDateFrom, setFilterDateFrom] = useState('')
  const [filterLowScore, setFilterLowScore] = useState(false)

  const filtered = useMemo(() => {
    return sessions.filter(s => {
      if (filterMachine && !(s.machine_name ?? s.machine_id ?? '').toLowerCase().includes(filterMachine.toLowerCase())) return false
      if (filterDateFrom && s.session_date && s.session_date < filterDateFrom) return false
      if (filterLowScore && (s.vda_completeness_pct ?? 100) >= 80) return false
      return true
    })
  }, [sessions, filterMachine, filterDateFrom, filterLowScore])

  const lowCount = sessions.filter(s => (s.vda_completeness_pct ?? 100) < 80).length
  const avgScore =
    sessions.length > 0
      ? sessions.reduce((s, r) => s + (r.vda_completeness_pct ?? 0), 0) / sessions.length
      : 0

  return (
    <div className="p-6 space-y-6">
      {/* Título */}
      <PageHeader
        backTo={null}
        title="Auditor IATF / VDA 6.3"
      />

      {/* KPIs rápidos */}
      <div className="grid grid-cols-3 gap-4">
        <div className="bg-white border border-gray-200 rounded-xl p-4 text-center">
          <div className="text-3xl font-bold text-gray-900">{sessions.length}</div>
          <div className="text-xs text-gray-600 dark:text-gray-300 mt-1">Sesiones totales</div>
        </div>
        <div className="bg-white border border-green-200 rounded-xl p-4 text-center">
          <div className="text-3xl font-bold text-green-700">{fmt(avgScore)}%</div>
          <div className="text-xs text-gray-600 dark:text-gray-300 mt-1">Score VDA medio</div>
        </div>
        <div className="bg-white border border-red-200 rounded-xl p-4 text-center">
          <div className="text-3xl font-bold text-red-600">{lowCount}</div>
          <div className="text-xs text-gray-600 dark:text-gray-300 mt-1">Sesiones score &lt; 80%</div>
        </div>
      </div>

      {/* Filtros */}
      <div className="flex flex-wrap gap-3 items-end bg-gray-50 border border-gray-200 rounded-xl p-4">
        <Filter size={16} className="text-gray-500 dark:text-gray-400 mt-1" />
        <div>
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">Máquina</label>
          <input
            type="text"
            value={filterMachine}
            onChange={e => setFilterMachine(e.target.value)}
            placeholder="Nombre o código…"
            className="border border-gray-300 rounded-lg px-3 py-1.5 text-sm w-44 focus:outline-none focus:ring-2 focus:ring-indigo-300"
          />
        </div>
        <div>
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">Desde fecha</label>
          <input
            type="date"
            value={filterDateFrom}
            onChange={e => setFilterDateFrom(e.target.value)}
            className="border border-gray-300 rounded-lg px-3 py-1.5 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-300"
          />
        </div>
        <label className="flex items-center gap-2 text-sm text-gray-600 cursor-pointer">
          <input
            type="checkbox"
            checked={filterLowScore}
            onChange={e => setFilterLowScore(e.target.checked)}
            className="rounded border-gray-300 text-indigo-600"
          />
          <AlertTriangle size={14} className="text-yellow-500" />
          Solo score &lt; 80%
        </label>
      </div>

      {/* Tabla */}
      <div className="bg-white border border-gray-200 rounded-xl overflow-hidden">
        <table className="w-full text-sm">
          <thead className="bg-gray-50 border-b border-gray-200">
            <tr>
              <th className="px-4 py-3 text-left text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Máquina</th>
              <th className="px-4 py-3 text-left text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Fecha</th>
              <th className="px-4 py-3 text-center text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">VDA %</th>
              <th className="px-4 py-3 text-center text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">IATF Score</th>
              <th className="px-4 py-3 text-center text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">NC</th>
              <th className="px-4 py-3 text-left text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase">Estado</th>
              <th className="px-4 py-3" />
            </tr>
          </thead>
          <tbody>
            {isLoading ? (
              <tr>
                <td colSpan={7} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">Cargando…</td>
              </tr>
            ) : filtered.length === 0 ? (
              <tr>
                <td colSpan={7} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">Sin sesiones</td>
              </tr>
            ) : (
              filtered.map((s, i) => <DrillDownRow key={(s.session_id ?? i)} session={s} />)
            )}
          </tbody>
        </table>
      </div>
    </div>
  )
}
