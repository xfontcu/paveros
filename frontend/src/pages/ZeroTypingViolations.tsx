/**
 * ZeroTypingViolations — Concilio acción 4 (2026-05-27)
 *
 * Director ve drift texto libre vs catálogos maestros (regla zero-typing
 * constitucional). 70 violaciones detectadas BD via ai.zero_typing_violations.
 *
 * Cada violation propone candidate_master_table — Director decide:
 *  • Crear master table sugerida → INSERT en ui.suggested_master_tables
 *  • Dismiss → status='dismissed' (no aplicable)
 */
import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../contexts/AuthContext'
import api from '../services/api'
import { AlertTriangle, X, Database, ChevronRight } from 'lucide-react'

interface Summary {
  schema_name: string
  severity: string
  status: string
  violation_count: number
  total_rows_affected: number
  total_distinct_values: number
}

interface Violation {
  id: string
  schema_name: string
  table_name: string
  column_name: string
  candidate_master_table: string | null
  violation_reason: string
  sample_violations: string | null
  distinct_values_count: number
  rows_affected: number
  severity: string
  detected_at: string
  status: string
}

function severityBadge(sev: string): string {
  const map: Record<string, string> = {
    critical: 'bg-red-100 text-red-800 border-red-300',
    high: 'bg-orange-100 text-orange-800 border-orange-300',
    medium: 'bg-yellow-100 text-yellow-800 border-yellow-300',
    low: 'bg-gray-100 text-gray-700 border-gray-300',
  }
  return map[sev] || map.low
}

export default function ZeroTypingViolations() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [summary, setSummary] = useState<Summary[]>([])
  const [violations, setViolations] = useState<Violation[]>([])
  const [filterSev, setFilterSev] = useState<string>('')
  const [loading, setLoading] = useState(true)
  const [totalViolations, setTotalViolations] = useState(0)

  const isDirector = (user?.security_level ?? 0) >= 5

  useEffect(() => {
    const load = async () => {
      setLoading(true)
      try {
        const [sumResp, violResp] = await Promise.all([
          api.get('/api/v1/ai/zero-typing/summary'),
          api.get('/api/v1/ai/zero-typing/violations', {
            params: { ...(filterSev && { severity: filterSev }), limit: 50 },
          }),
        ])
        setSummary(sumResp.data.summary || [])
        setTotalViolations(sumResp.data.total_violations || 0)
        setViolations(violResp.data.violations || [])
      } catch (e) {
        // 403 si no permission
      } finally {
        setLoading(false)
      }
    }
    load()
  }, [filterSev])

  const handleDismiss = async (id: string) => {
    if (!isDirector) return
    try {
      await api.post(`/api/v1/ai/zero-typing/${id}/dismiss`)
      setViolations(violations.filter(v => v.id !== id))
    } catch (e) {
      // ignore
    }
  }

  if (!isDirector) {
    return (
      <div className="p-6">
        <p className="text-gray-600">{t('zero_typing.no_permission', 'Requiere nivel ≥ 5 para ver violaciones zero-typing.')}</p>
      </div>
    )
  }

  return (
    <div className="p-6 max-w-7xl">
      <div className="flex items-center gap-3 mb-6">
        <AlertTriangle className="w-8 h-8 text-amber-500" />
        <div>
          <h1 className="text-2xl font-bold">{t('zero_typing.title', 'Violaciones Zero-Typing')}</h1>
          <p className="text-sm text-gray-600">
            {t('zero_typing.subtitle', 'Columnas texto libre sin master table (regla constitucional)')} —
            <span className="ml-2 font-mono font-bold text-red-600">{totalViolations} {t('zero_typing.violations', 'pendientes')}</span>
          </p>
        </div>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        {summary.slice(0, 4).map((s, i) => (
          <button
            key={`${s.schema_name}-${s.severity}-${i}`}
            onClick={() => setFilterSev(s.severity)}
            className={`text-left p-4 rounded border-2 transition ${severityBadge(s.severity)} hover:scale-105`}
          >
            <div className="text-xs font-mono">{s.schema_name}</div>
            <div className="text-2xl font-bold">{s.violation_count}</div>
            <div className="text-xs">{s.severity}</div>
            <div className="text-[10px] mt-1 opacity-70">{s.total_rows_affected} rows · {s.total_distinct_values} valores</div>
          </button>
        ))}
      </div>

      <div className="flex gap-2 mb-4">
        <button
          onClick={() => setFilterSev('')}
          className={`px-3 py-1 rounded text-sm ${!filterSev ? 'bg-paver-gold text-white' : 'bg-gray-200'}`}
        >
          {t('zero_typing.all', 'Todas')}
        </button>
        {['critical', 'high', 'medium', 'low'].map(sev => (
          <button
            key={sev}
            onClick={() => setFilterSev(sev)}
            className={`px-3 py-1 rounded text-sm capitalize ${filterSev === sev ? 'bg-paver-gold text-white' : 'bg-gray-200'}`}
          >
            {sev}
          </button>
        ))}
      </div>

      {loading ? (
        <p className="text-gray-600 dark:text-gray-300">{t('common.loading', 'Cargando...')}</p>
      ) : violations.length === 0 ? (
        <p className="text-gray-600 dark:text-gray-300 italic">{t('zero_typing.empty', 'Sin violaciones para los filtros aplicados.')}</p>
      ) : (
        <div className="overflow-x-auto border rounded">
          <table className="w-full text-sm">
            <thead className="bg-gray-100">
              <tr>
                <th className="text-left p-2">{t('zero_typing.col_schema', 'Schema.Tabla.Columna')}</th>
                <th className="text-left p-2">{t('zero_typing.col_master', 'Master sugerida')}</th>
                <th className="text-left p-2">{t('zero_typing.col_reason', 'Motivo')}</th>
                <th className="text-right p-2">{t('zero_typing.col_distinct', 'Valores')}</th>
                <th className="text-right p-2">{t('zero_typing.col_rows', 'Filas')}</th>
                <th className="text-left p-2">{t('zero_typing.col_severity', 'Severidad')}</th>
                <th className="text-right p-2">{t('zero_typing.col_actions', 'Acciones')}</th>
              </tr>
            </thead>
            <tbody>
              {violations.map(v => (
                <tr key={v.id} className="border-t hover:bg-gray-50">
                  <td className="p-2 font-mono text-xs">
                    {v.schema_name}.{v.table_name}.<span className="text-paver-gold font-bold">{v.column_name}</span>
                  </td>
                  <td className="p-2 font-mono text-xs text-blue-700">
                    {v.candidate_master_table ? (
                      <span className="inline-flex items-center gap-1">
                        <Database className="w-3 h-3" /> {v.candidate_master_table}
                      </span>
                    ) : '—'}
                  </td>
                  <td className="p-2 text-xs">{v.violation_reason}</td>
                  <td className="p-2 text-right font-mono">{v.distinct_values_count}</td>
                  <td className="p-2 text-right font-mono">{v.rows_affected}</td>
                  <td className="p-2">
                    <span className={`inline-block px-2 py-0.5 rounded text-xs ${severityBadge(v.severity)}`}>
                      {v.severity}
                    </span>
                  </td>
                  <td className="p-2 text-right">
                    <button
                      onClick={() => handleDismiss(v.id)}
                      className="text-xs text-gray-600 dark:text-gray-300 hover:text-red-600"
                      title={t('zero_typing.dismiss', 'Dismiss')}
                    >
                      <X className="w-4 h-4" />
                    </button>
                    {v.sample_violations && (
                      <span className="ml-1 text-xs text-gray-500 dark:text-gray-400" title={v.sample_violations}>
                        <ChevronRight className="w-4 h-4 inline" />
                      </span>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
