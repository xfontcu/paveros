/**
 * VdaEvidence — Migration 147 (45 Experts)
 * Generacion automatica de evidencia VDA 6.3 para Auditorías.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { ClipboardCheck, CheckCircle2, XCircle, AlertTriangle } from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const STATUS_ICONS: Record<string, React.ReactNode> = {
  compliant: <CheckCircle2 className="w-5 h-5 text-green-400" />,
  missing: <XCircle className="w-5 h-5 text-red-400" />,
  error: <AlertTriangle className="w-5 h-5 text-amber-400" />,
}

export default function VdaEvidence() {
  const { t } = useTranslation()
  const [data, setData] = useState<R>({})
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    try {
      setLoading(true)
      const res = await api.get('/api/v1/quality/vda-evidence')
      setData(res.data || {})
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [])

  useEffect(() => { load() }, [load])

  const elements = data.elements || []
  const summary = data.summary || {}

  return (
    <div className="p-6 space-y-6">
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <ClipboardCheck className="w-6 h-6 text-blue-400" />
          <h1 className="text-2xl font-bold text-white">{t('vdaEvidence.title')}</h1>
        </div>
        <div className="flex items-center gap-3">
          {summary.compliance_pct !== undefined && (
            <span className={`text-lg font-bold ${summary.compliance_pct >= 100 ? 'text-green-400' : summary.compliance_pct >= 80 ? 'text-amber-400' : 'text-red-400'}`}>
              {summary.compliance_pct}% {t('vdaEvidence.compliant')}
            </span>
          )}
        </div>
      </div>

      {error && <div className="bg-red-500/20 text-red-300 p-3 rounded text-sm">{error}</div>}

      {/* Summary cards */}
      <div className="grid grid-cols-4 gap-4">
        <div className="bg-slate-800 rounded-lg p-4">
          <div className="text-sm text-slate-400">{t('vdaEvidence.elements')}</div>
          <div className="text-2xl font-bold text-white">{summary.total_elements || 0}</div>
        </div>
        <div className="bg-slate-800 rounded-lg p-4">
          <div className="text-sm text-slate-400">{t('vdaEvidence.compliant')}</div>
          <div className="text-2xl font-bold text-green-400">{summary.compliant || 0}</div>
        </div>
        <div className="bg-slate-800 rounded-lg p-4">
          <div className="text-sm text-slate-400">{t('vdaEvidence.missing')}</div>
          <div className="text-2xl font-bold text-red-400">{summary.missing || 0}</div>
        </div>
        <div className="bg-slate-800 rounded-lg p-4">
          <div className="text-sm text-slate-400">{t('vdaEvidence.totalEvidence')}</div>
          <div className="text-2xl font-bold text-white">{(summary.total_evidence || 0).toLocaleString()}</div>
        </div>
      </div>

      {/* Elements table */}
      <div className="bg-slate-800 rounded-lg overflow-hidden">
        <table className="w-full text-sm">
          <thead className="bg-slate-700 text-slate-300">
            <tr>
              <th className="px-4 py-3 text-left">{t('vdaEvidence.element')}</th>
              <th className="px-4 py-3 text-left">{t('vdaEvidence.description')}</th>
              <th className="px-4 py-3 text-center">{t('vdaEvidence.evidence')}</th>
              <th className="px-4 py-3 text-left">{t('vdaEvidence.sourceTable')}</th>
              <th className="px-4 py-3 text-center">{t('vdaEvidence.status')}</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={5} className="text-center py-8 text-slate-400">{t('common.loading')}</td></tr>
            ) : elements.map((e: R, i: number) => (
              <tr key={i} className="border-t border-slate-700 hover:bg-slate-700/50">
                <td className="px-4 py-3 text-white font-mono font-bold">{e.vda_element}</td>
                <td className="px-4 py-3 text-slate-300">{e.description}</td>
                <td className="px-4 py-3 text-center text-white font-mono">{e.evidence_count}</td>
                <td className="px-4 py-3 text-slate-400 text-xs font-mono">{e.source_table}</td>
                <td className="px-4 py-3 text-center">{STATUS_ICONS[e.status]}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}
