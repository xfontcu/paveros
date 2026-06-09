/**
 * CustomerSatisfaction — Encuesta de satisfacción de cliente (ISO 9001 §9.1.2).
 * Ola 1 (2026-06-08): conecta el backend ya existente
 * (/api/v1/rrhh/pgo/customer-satisfaction) que estaba huérfano (sin pantalla).
 * Lista + alta de encuesta. Tema oscuro, autocontenido. Castellano (deuda i18n).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Smile, Plus, RefreshCw, X, Save, ClipboardCheck } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface Survey {
  id: string
  customer_name?: string
  survey_date?: string
  survey_type?: string
  overall_score?: number | null
  quality_score?: number | null
  delivery_score?: number | null
  communication_score?: number | null
  flexibility_score?: number | null
  nps_score?: number | null
  comments?: string | null
  action_required?: boolean | number
  [k: string]: unknown
}

const SURVEY_TYPES: Record<string, string> = {
  annual: 'Anual',
  semi_annual: 'Semestral',
  quarterly: 'Trimestral',
  post_delivery: 'Post-entrega',
  complaint_followup: 'Seguimiento reclamación',
}
function scoreClasses(v?: number | null): string {
  if (v == null) return 'bg-amber-900/50 text-amber-300' // sin puntuación (ámbar)
  if (v >= 8) return 'bg-green-900/60 text-green-300'
  if (v >= 5) return 'bg-yellow-900/60 text-yellow-300'
  return 'bg-red-900/60 text-red-300'
}

const emptyForm = {
  customer_name: '', customer_id: '',
  survey_date: new Date().toISOString().slice(0, 10),
  survey_type: 'annual',
  overall_score: 8, quality_score: '', delivery_score: '',
  communication_score: '', flexibility_score: '', nps_score: '',
  comments: '', action_required: false, action_notes: '',
}

export default function CustomerSatisfaction() {
  const [rows, setRows] = useState<Survey[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/rrhh/pgo/customer-satisfaction')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: Survey[] })?.items ?? [])
      setRows(list as Survey[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad/RRHH (nivel 2+).' : 'No se pudieron cargar las encuestas de satisfacción.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const numOrNull = (v: unknown) => (v === '' || v === undefined || v === null ? null : Number(v))

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        customer_name: form.customer_name,
        customer_id: form.customer_id === '' ? null : form.customer_id,
        survey_date: form.survey_date,
        survey_type: form.survey_type,
        overall_score: Number(form.overall_score),
        quality_score: numOrNull(form.quality_score),
        delivery_score: numOrNull(form.delivery_score),
        communication_score: numOrNull(form.communication_score),
        flexibility_score: numOrNull(form.flexibility_score),
        nps_score: numOrNull(form.nps_score),
        comments: form.comments === '' ? null : form.comments,
        action_required: Boolean(form.action_required),
        action_notes: form.action_notes === '' ? null : form.action_notes,
      }
      await api.post('/rrhh/pgo/customer-satisfaction', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo registrar la encuesta de satisfacción.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Smile className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Satisfacción de cliente</h1>
          <p className="text-xs text-gray-400">ISO 9001 §9.1.2 · Seguimiento de la percepción del cliente</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva encuesta
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva encuesta de satisfacción</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Cliente
              <input className={inputCls} value={String(form.customer_name)} onChange={e => setForm({ ...form, customer_name: e.target.value })} placeholder="Nombre del cliente" />
            </label>
            <label className="text-xs text-gray-400">Cliente (UUID, opcional)
              <input className={inputCls} value={String(form.customer_id)} onChange={e => setForm({ ...form, customer_id: e.target.value })} placeholder="UUID del cliente si aplica" />
            </label>
            <label className="text-xs text-gray-400">Periodo / tipo de encuesta
              <select className={inputCls} value={String(form.survey_type)} onChange={e => setForm({ ...form, survey_type: e.target.value })}>
                {Object.entries(SURVEY_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha
              <input type="date" className={inputCls} value={String(form.survey_date)} onChange={e => setForm({ ...form, survey_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Puntuación global (0-10)
              <input type="number" step="any" min={0} max={10} className={inputCls} value={String(form.overall_score)} onChange={e => setForm({ ...form, overall_score: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">NPS (-100 a 100, opcional)
              <input type="number" className={inputCls} value={String(form.nps_score)} onChange={e => setForm({ ...form, nps_score: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Calidad (0-10)
              <input type="number" step="any" min={0} max={10} className={inputCls} value={String(form.quality_score)} onChange={e => setForm({ ...form, quality_score: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Plazo de entrega (0-10)
              <input type="number" step="any" min={0} max={10} className={inputCls} value={String(form.delivery_score)} onChange={e => setForm({ ...form, delivery_score: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Comunicación (0-10)
              <input type="number" step="any" min={0} max={10} className={inputCls} value={String(form.communication_score)} onChange={e => setForm({ ...form, communication_score: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Flexibilidad (0-10)
              <input type="number" step="any" min={0} max={10} className={inputCls} value={String(form.flexibility_score)} onChange={e => setForm({ ...form, flexibility_score: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Comentarios
              <textarea className={inputCls} rows={2} value={String(form.comments)} onChange={e => setForm({ ...form, comments: e.target.value })} placeholder="Observaciones del cliente" />
            </label>
            <label className="text-xs text-gray-400 flex items-center gap-2 mt-2">
              <input type="checkbox" className="accent-[#c8a96e]" checked={Boolean(form.action_required)} onChange={e => setForm({ ...form, action_required: e.target.checked })} />
              Requiere acción
            </label>
            {Boolean(form.action_required) && (
              <label className="text-xs text-gray-400 sm:col-span-2">Notas de la acción
                <input className={inputCls} value={String(form.action_notes)} onChange={e => setForm({ ...form, action_notes: e.target.value })} placeholder="Acción a emprender" />
              </label>
            )}
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !form.customer_name}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar encuesta'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin encuestas de satisfacción todavía. Registra la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Cliente</th>
                <th className="text-left px-3 py-2">Periodo</th>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-center px-3 py-2">Global</th>
                <th className="text-right px-3 py-2">NPS</th>
                <th className="text-center px-3 py-2">Acción</th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.customer_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{SURVEY_TYPES[String(r.survey_type)] || r.survey_type || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.survey_date ? String(r.survey_date).slice(0, 10) : '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${scoreClasses(r.overall_score)}`}>
                        {r.overall_score != null ? r.overall_score : '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right text-gray-300">{r.nps_score != null ? r.nps_score : '—'}</td>
                    <td className="px-3 py-2 text-center">
                      {r.action_required ? <span className="inline-flex px-2 py-0.5 rounded-full text-xs font-medium bg-red-900/60 text-red-300">Sí</span>
                        : <span className="text-gray-600 text-xs">No</span>}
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
