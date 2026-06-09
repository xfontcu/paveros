/**
 * RiskRegisterPage — Riesgos y Oportunidades del SGC (ISO 9001 §6.1, V756).
 * Ola 2 (2026-06-08): conecta el backend SGC ya existente y verificado (200).
 * Lista riesgos/oportunidades, permite dar de alta (status='draft') y aprobar
 * (status='approved' = evidencia real). El servidor calcula risk_score =
 * probabilidad × impacto (1..25).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldAlert, Plus, RefreshCw, X, Save, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface RiskItem {
  id: string
  risk_code?: string | null
  item_type?: string
  description?: string
  process_area?: string | null
  probability?: number | null
  impact?: number | null
  risk_score?: number | null
  action_plan?: string | null
  due_date?: string | null
  item_state?: string
  status?: string
  approved_by?: string | null
  approved_at?: string | null
  created_at?: string
  [k: string]: unknown
}

const TYPE_LABELS: Record<string, string> = { risk: 'Riesgo', opportunity: 'Oportunidad' }
const STATUS_LABELS: Record<string, string> = {
  draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado',
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}
function scoreClasses(item_type?: string, score?: number | null): string {
  if (score == null) return 'bg-gray-700/60 text-gray-300'
  if (item_type === 'opportunity') return 'bg-blue-900/60 text-blue-300'
  if (score >= 15) return 'bg-red-900/60 text-red-300'
  if (score >= 8) return 'bg-yellow-900/60 text-yellow-300'
  return 'bg-green-900/60 text-green-300'
}
const SCALE = [1, 2, 3, 4, 5]

const emptyForm = {
  item_type: 'risk', description: '', process_area: '',
  probability: 3, impact: 3, action_plan: '', due_date: '',
}

export default function RiskRegisterPage() {
  const [rows, setRows] = useState<RiskItem[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/sgc/risk-register')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: RiskItem[] })?.items ?? [])
      setRows(list as RiskItem[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudo cargar el registro de riesgos y oportunidades.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        item_type: form.item_type,
        description: form.description,
        process_area: form.process_area === '' ? null : form.process_area,
        probability: form.probability === '' ? null : Number(form.probability),
        impact: form.impact === '' ? null : Number(form.impact),
        action_plan: form.action_plan === '' ? null : form.action_plan,
        due_date: form.due_date === '' ? null : form.due_date,
      }
      await api.post('/sgc/risk-register', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Calidad (nivel 2+).')
      else setError('No se pudo crear el riesgo/oportunidad.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`/sgc/risk-register/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso para aprobar (nivel 2+).')
      else setError('No se pudo aprobar el elemento.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Riesgos y Oportunidades SGC</h1>
          <p className="text-xs text-gray-400">ISO 9001 §6.1 · Probabilidad × impacto (1–5) · score 1–25</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo elemento
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo riesgo / oportunidad</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Tipo
              <select className={inputCls} value={String(form.item_type)} onChange={e => setForm({ ...form, item_type: e.target.value })}>
                {Object.entries(TYPE_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Área / proceso
              <input className={inputCls} value={String(form.process_area)} onChange={e => setForm({ ...form, process_area: e.target.value })} placeholder="Ej. Compras" />
            </label>
            <label className="text-xs text-gray-400">Fecha límite
              <input type="date" className={inputCls} value={String(form.due_date)} onChange={e => setForm({ ...form, due_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Descripción
              <textarea rows={2} className={inputCls} value={String(form.description)} onChange={e => setForm({ ...form, description: e.target.value })} placeholder="Describe el riesgo u oportunidad" />
            </label>
            <label className="text-xs text-gray-400">Probabilidad (1–5)
              <select className={inputCls} value={String(form.probability)} onChange={e => setForm({ ...form, probability: e.target.value })}>
                {SCALE.map(n => <option key={n} value={n}>{n}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Impacto (1–5)
              <select className={inputCls} value={String(form.impact)} onChange={e => setForm({ ...form, impact: e.target.value })}>
                {SCALE.map(n => <option key={n} value={n}>{n}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Plan de acción
              <textarea rows={2} className={inputCls} value={String(form.action_plan)} onChange={e => setForm({ ...form, action_plan: e.target.value })} placeholder="Acciones para mitigar el riesgo / aprovechar la oportunidad" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear elemento'}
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
            <ShieldAlert size={32} className="opacity-40" /> Sin riesgos ni oportunidades todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Descripción</th>
                <th className="text-left px-3 py-2">Área</th>
                <th className="text-center px-3 py-2">P × I</th>
                <th className="text-center px-3 py-2">Score</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-300">{TYPE_LABELS[String(r.item_type)] || r.item_type}</td>
                    <td className="px-3 py-2 text-gray-200 max-w-xs truncate">{r.description || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.process_area || '—'}</td>
                    <td className="px-3 py-2 text-center text-gray-300">
                      {r.probability != null && r.impact != null ? `${r.probability} × ${r.impact}` : '—'}
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${scoreClasses(r.item_type, r.risk_score)}`}>
                        {r.risk_score != null ? r.risk_score : '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUS_LABELS[String(r.status)] || r.status || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      {r.status === 'draft' ? (
                        <button onClick={() => void approve(r.id)} disabled={saving}
                          className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs disabled:opacity-50">
                          <CheckCircle2 size={13} /> Aprobar
                        </button>
                      ) : <span className="text-gray-500 text-xs">—</span>}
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
