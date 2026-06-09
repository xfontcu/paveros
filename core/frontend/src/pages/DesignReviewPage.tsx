/**
 * DesignReviewPage — Revisiones de Diseño (ISO 9001 §8.3, V756).
 * Ola 2 (2026-06-08): conecta el backend ya existente y verificado (200).
 * El LISTADO viene de /lifecycle/design-reviews; el ALTA se hace contra
 * /sgc/design-reviews (status='draft'); la APROBACIÓN contra
 * /sgc/design-reviews/{id}/approve (status='approved' = evidencia real).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { DraftingCompass, Plus, RefreshCw, X, Save, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface DesignReview {
  id: string
  project_id?: string | null
  review_type?: string | null
  design_phase?: string | null
  scheduled_date?: string | null
  participants?: string | null
  findings?: string | null
  actions?: string | null
  result?: string | null
  status?: string
  approved_by?: string | null
  approved_at?: string | null
  created_at?: string
  [k: string]: unknown
}

const STATUS_LABELS: Record<string, string> = {
  draft: 'Borrador', approved: 'Aprobada', closed: 'Cerrada',
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}
const RESULT_LABELS: Record<string, string> = {
  conforme: 'Conforme', no_conforme: 'No conforme', condicional: 'Condicional', pending: 'Pendiente',
}
function resultClasses(r?: string | null): string {
  switch (r) {
    case 'conforme': return 'bg-green-900/60 text-green-300'
    case 'no_conforme': return 'bg-red-900/60 text-red-300'
    case 'condicional': return 'bg-yellow-900/60 text-yellow-300'
    default: return 'bg-gray-700/60 text-gray-300'
  }
}

const emptyForm = {
  project_id: '', review_type: '', design_phase: '',
  scheduled_date: new Date().toISOString().slice(0, 10),
  participants: '', findings: '', actions: '', result: '',
}

export default function DesignReviewPage() {
  const [rows, setRows] = useState<DesignReview[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/lifecycle/design-reviews')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: DesignReview[] })?.items ?? [])
      setRows(list as DesignReview[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Ingeniería (nivel 2+).' : 'No se pudieron cargar las revisiones de diseño.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        project_id: form.project_id === '' ? null : form.project_id,
        review_type: form.review_type === '' ? null : form.review_type,
        design_phase: form.design_phase === '' ? null : form.design_phase,
        scheduled_date: form.scheduled_date === '' ? null : form.scheduled_date,
        participants: form.participants === '' ? null : form.participants,
        findings: form.findings === '' ? null : form.findings,
        actions: form.actions === '' ? null : form.actions,
        result: form.result === '' ? null : form.result,
      }
      await api.post('/sgc/design-reviews', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Ingeniería (nivel 2+).')
      else setError('No se pudo crear la revisión de diseño.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`/sgc/design-reviews/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso para aprobar (nivel 2+).')
      else setError('No se pudo aprobar la revisión de diseño.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <DraftingCompass className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Revisiones de Diseño</h1>
          <p className="text-xs text-gray-400">ISO 9001 §8.3 · Diseño y desarrollo de producto</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva revisión
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva revisión de diseño</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Proyecto (project_id, UUID)
              <input className={inputCls} value={String(form.project_id)} onChange={e => setForm({ ...form, project_id: e.target.value })} placeholder="UUID del proyecto" />
            </label>
            <label className="text-xs text-gray-400">Tipo de revisión
              <input className={inputCls} value={String(form.review_type)} onChange={e => setForm({ ...form, review_type: e.target.value })} placeholder="Ej. Revisión formal, gate" />
            </label>
            <label className="text-xs text-gray-400">Fase de diseño
              <input className={inputCls} value={String(form.design_phase)} onChange={e => setForm({ ...form, design_phase: e.target.value })} placeholder="Ej. Concepto, prototipo, serie" />
            </label>
            <label className="text-xs text-gray-400">Fecha prevista
              <input type="date" className={inputCls} value={String(form.scheduled_date)} onChange={e => setForm({ ...form, scheduled_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Resultado
              <select className={inputCls} value={String(form.result)} onChange={e => setForm({ ...form, result: e.target.value })}>
                <option value="">— sin definir —</option>
                <option value="conforme">Conforme</option>
                <option value="no_conforme">No conforme</option>
                <option value="condicional">Condicional</option>
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Participantes
              <input className={inputCls} value={String(form.participants)} onChange={e => setForm({ ...form, participants: e.target.value })} placeholder="Nombres / departamentos asistentes" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Hallazgos
              <textarea rows={2} className={inputCls} value={String(form.findings)} onChange={e => setForm({ ...form, findings: e.target.value })} placeholder="Hallazgos detectados en la revisión" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Acciones
              <textarea rows={2} className={inputCls} value={String(form.actions)} onChange={e => setForm({ ...form, actions: e.target.value })} placeholder="Acciones acordadas y responsables" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear revisión'}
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
            <DraftingCompass size={32} className="opacity-40" /> Sin revisiones de diseño todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Fase</th>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-center px-3 py-2">Resultado</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.review_type || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.design_phase || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.scheduled_date || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${resultClasses(r.result)}`}>
                        {RESULT_LABELS[String(r.result)] || (r.result || 'Pendiente')}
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
