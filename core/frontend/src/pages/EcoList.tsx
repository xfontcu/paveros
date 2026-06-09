/**
 * EcoList — Cambios de ingeniería (ECR/ECO, ISO 9001 §8.5.6 control de cambios).
 * Ola 1 (2026-06-08): conecta el backend ya existente (/api/v1/engineering/eco)
 * que estaba huérfano (sin pantalla). Crear ECO + aprobar.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { GitPullRequestArrow, Plus, RefreshCw, X, Save, ClipboardCheck, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface Eco {
  id: string
  eco_number?: string
  title?: string
  change_type?: string
  priority?: string
  status?: string
  requested_by?: string
  approved_by?: string | null
  created_at?: string
  approved_at?: string | null
  implemented_at?: string | null
  [k: string]: unknown
}

const CHANGE_TYPES: Record<string, string> = {
  design: 'Diseño', process: 'Proceso', material: 'Material',
  tooling: 'Utillaje', document: 'Documental',
}
const PRIORITIES: Record<string, string> = {
  low: 'Baja', normal: 'Normal', high: 'Alta', urgent: 'Urgente',
}
const STATUSES: Record<string, string> = {
  draft: 'Borrador', pending: 'Pendiente', approved: 'Aprobada',
  rejected: 'Rechazada', implemented: 'Implementada',
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'implemented': return 'bg-blue-900/60 text-blue-300'
    case 'rejected': return 'bg-red-900/60 text-red-300'
    case 'pending': return 'bg-yellow-900/60 text-yellow-300'
    default: return 'bg-amber-900/50 text-amber-300' // draft = falta información (ámbar)
  }
}

const emptyForm = {
  eco_number: '', title: '', description: '',
  change_type: 'design', priority: 'normal',
  affected_die_id: '', affected_product_id: '',
}

export default function EcoList() {
  const [rows, setRows] = useState<Eco[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [approvingId, setApprovingId] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/engineering/eco')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { ecos?: Eco[] })?.ecos ?? [])
      setRows(list as Eco[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Ingeniería (nivel 2+).' : 'No se pudieron cargar los cambios de ingeniería.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        eco_number: form.eco_number,
        title: form.title,
        description: form.description === '' ? null : form.description,
        change_type: form.change_type,
        priority: form.priority,
        affected_die_id: form.affected_die_id === '' ? null : form.affected_die_id,
        affected_product_id: form.affected_product_id === '' ? null : form.affected_product_id,
      }
      await api.post('/engineering/eco', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear el cambio de ingeniería.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setApprovingId(id); setError(null)
    try {
      await api.put(`/engineering/eco/${id}/approve`)
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'La aprobación requiere nivel 4+.' : 'No se pudo aprobar la ECO.')
    } finally { setApprovingId(null) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <GitPullRequestArrow className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Cambios de ingeniería (ECR/ECO)</h1>
          <p className="text-xs text-gray-400">ISO 9001 §8.5.6 · Control de cambios de diseño y proceso</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo cambio
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo cambio de ingeniería</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Nº de ECO
              <input className={inputCls} value={String(form.eco_number)} onChange={e => setForm({ ...form, eco_number: e.target.value })} placeholder="Ej. ECO-2026-014" />
            </label>
            <label className="text-xs text-gray-400">Tipo de cambio
              <select className={inputCls} value={String(form.change_type)} onChange={e => setForm({ ...form, change_type: e.target.value })}>
                {Object.entries(CHANGE_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Prioridad
              <select className={inputCls} value={String(form.priority)} onChange={e => setForm({ ...form, priority: e.target.value })}>
                {Object.entries(PRIORITIES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Título
              <input className={inputCls} value={String(form.title)} onChange={e => setForm({ ...form, title: e.target.value })} placeholder="Ej. Cambio de tolerancia en troquel T-014" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Descripción / motivo
              <textarea className={inputCls} rows={3} value={String(form.description)} onChange={e => setForm({ ...form, description: e.target.value })} placeholder="Motivo del cambio, impacto y justificación" />
            </label>
            <label className="text-xs text-gray-400">Troquel afectado (UUID, opcional)
              <input className={inputCls} value={String(form.affected_die_id)} onChange={e => setForm({ ...form, affected_die_id: e.target.value })} placeholder="UUID del troquel" />
            </label>
            <label className="text-xs text-gray-400">Producto afectado (UUID, opcional)
              <input className={inputCls} value={String(form.affected_product_id)} onChange={e => setForm({ ...form, affected_product_id: e.target.value })} placeholder="UUID del producto" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !form.eco_number || !form.title}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear cambio'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin cambios de ingeniería todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Nº ECO</th>
                <th className="text-left px-3 py-2">Título</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Prioridad</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.eco_number || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.title || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{CHANGE_TYPES[String(r.change_type)] || r.change_type || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{PRIORITIES[String(r.priority)] || r.priority || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUSES[String(r.status)] || r.status || 'Borrador'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      {(r.status === 'draft' || r.status === 'pending') ? (
                        <button onClick={() => void approve(r.id)} disabled={approvingId === r.id}
                          className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs disabled:opacity-50">
                          <CheckCircle2 size={14} /> {approvingId === r.id ? 'Aprobando…' : 'Aprobar'}
                        </button>
                      ) : <span className="text-gray-600 text-xs">—</span>}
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
