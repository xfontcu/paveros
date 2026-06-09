/**
 * DpiaAssessments — DPIA (Evaluación de Impacto relativa a la Protección de Datos).
 * RGPD art.35. Ola 2 (2026-06-08): conecta el backend ya existente
 * (/api/v1/compliance/dpia). Lista + alta + aprobar + aprobación DPO.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldCheck, Plus, RefreshCw, X, Save, ClipboardCheck, CheckCircle2, UserCheck } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface Dpia {
  id: string
  dpia_ref?: string
  title?: string
  processing_activity_id?: string | null
  necessity_assessment?: string
  risks_identified?: string
  mitigation_measures?: string
  residual_risk?: string
  prior_consultation?: boolean
  dpo_approved_at?: string | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

const BASE = '/compliance/dpia'

const RESIDUAL: Record<string, string> = { bajo: 'Bajo', medio: 'Medio', alto: 'Alto' }
const STATUS: Record<string, string> = { draft: 'Borrador', approved: 'Aprobada', closed: 'Cerrada' }
function residualClasses(v?: string): string {
  switch (v) {
    case 'bajo': return 'bg-green-900/60 text-green-300'
    case 'medio': return 'bg-yellow-900/60 text-yellow-300'
    case 'alto': return 'bg-red-900/60 text-red-300'
    default: return 'bg-gray-700/60 text-gray-300'
  }
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyForm = {
  title: '', processing_activity_id: '', necessity_assessment: '',
  risks_identified: '', mitigation_measures: '', residual_risk: 'medio',
  prior_consultation: false,
}

export default function DpiaAssessments() {
  const [rows, setRows] = useState<Dpia[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get(BASE)
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: Dpia[] })?.items ?? [])
      setRows(list as Dpia[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Compliance (nivel 4+).' : 'No se pudieron cargar las DPIA.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        processing_activity_id: form.processing_activity_id === '' ? null : form.processing_activity_id,
        prior_consultation: Boolean(form.prior_consultation),
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear la DPIA.')
    } finally { setSaving(false) }
  }

  const action = async (id: string, path: string, errMsg: string) => {
    setError(null)
    try {
      await api.post(`${BASE}/${id}/${path}`, {})
      await load()
    } catch {
      setError(errMsg)
    }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldCheck className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Evaluaciones de Impacto (DPIA)</h1>
          <p className="text-xs text-gray-400">RGPD art.35 · Análisis de riesgos para los derechos y libertades</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva DPIA
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva evaluación de impacto</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <label className="text-xs text-gray-400">Título
              <input className={inputCls} value={String(form.title)} onChange={e => setForm({ ...form, title: e.target.value })} placeholder="Ej. Videovigilancia de planta" />
            </label>
            <label className="text-xs text-gray-400">ID actividad de tratamiento (opcional)
              <input className={inputCls} value={String(form.processing_activity_id)} onChange={e => setForm({ ...form, processing_activity_id: e.target.value })} placeholder="UUID del RAT vinculado" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Evaluación de necesidad y proporcionalidad
              <textarea className={inputCls} rows={2} value={String(form.necessity_assessment)} onChange={e => setForm({ ...form, necessity_assessment: e.target.value })} placeholder="Por qué es necesario el tratamiento" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Riesgos identificados
              <textarea className={inputCls} rows={2} value={String(form.risks_identified)} onChange={e => setForm({ ...form, risks_identified: e.target.value })} placeholder="Riesgos para los derechos y libertades" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Medidas de mitigación
              <textarea className={inputCls} rows={2} value={String(form.mitigation_measures)} onChange={e => setForm({ ...form, mitigation_measures: e.target.value })} placeholder="Controles para reducir los riesgos" />
            </label>
            <label className="text-xs text-gray-400">Riesgo residual
              <select className={inputCls} value={String(form.residual_risk)} onChange={e => setForm({ ...form, residual_risk: e.target.value })}>
                {Object.entries(RESIDUAL).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="flex items-center gap-2 text-xs text-gray-300 mt-5">
              <input type="checkbox" checked={Boolean(form.prior_consultation)} onChange={e => setForm({ ...form, prior_consultation: e.target.checked })} />
              Consulta previa a la AEPD (art.36)
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear DPIA'}
            </button>
          </div>
        </div>
      )}

      {/* Tabla */}
      <div className="rounded-xl border border-gray-700 bg-gray-800/50 overflow-hidden">
        {loading ? (
          <div className="py-12 text-center text-gray-400 text-sm">Cargando…</div>
        ) : rows.length === 0 ? (
          <div className="py-12 text-center text-gray-400 text-sm flex flex-col items-center gap-2">
            <ClipboardCheck size={32} className="opacity-40" /> Sin DPIA todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Ref.</th>
                <th className="text-left px-3 py-2">Título</th>
                <th className="text-center px-3 py-2">Riesgo residual</th>
                <th className="text-center px-3 py-2">DPO</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.dpia_ref || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.title || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${residualClasses(r.residual_risk)}`}>
                        {RESIDUAL[String(r.residual_risk)] || r.residual_risk || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-center text-xs">
                      {r.dpo_approved_at
                        ? <span className="text-green-300">Aprobada DPO</span>
                        : <span className="text-gray-500">Pendiente</span>}
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUS[String(r.status)] || 'Borrador'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      <div className="inline-flex items-center gap-3">
                        {!r.dpo_approved_at && (
                          <button onClick={() => void action(r.id, 'dpo-approve', 'No se pudo registrar la aprobación del DPO.')}
                            className="inline-flex items-center gap-1 text-blue-300 hover:underline text-xs">
                            <UserCheck size={14} /> Aprobar DPO
                          </button>
                        )}
                        {r.status !== 'approved' && r.status !== 'closed' && (
                          <button onClick={() => void action(r.id, 'approve', 'No se pudo aprobar la DPIA.')}
                            className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                            <CheckCircle2 size={14} /> Aprobar
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                </Fragment>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}
