/**
 * StatementOfApplicability — Declaración de Aplicabilidad (SoA) del SGSI.
 * Ola 2 (2026-06-08): conecta el backend ya existente (/api/v1/security/soa,
 * tabla security.soa_controls de V757). Lista + alta + edición (PUT) + aprobar.
 * ISO 27001 §6.1.3 / Anexo A (93 controles). El seed de controles se carga aparte
 * (sin fabricar evidencia); aquí se gestionan código, aplicabilidad e implementación.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldCheck, Plus, RefreshCw, X, Save, CheckCircle2, Pencil, ClipboardList } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface SoaControl {
  id: string
  control_code?: string
  control_name?: string
  control_category?: string
  applicable?: boolean
  justification?: string | null
  implementation_state?: string
  evidence?: string | null
  status?: string
  approved_at?: string | null
  [k: string]: unknown
}

const CATEGORIES: Record<string, string> = {
  organizativo: 'Organizativo', personas: 'Personas', fisico: 'Físico', tecnologico: 'Tecnológico',
}
const IMPL_STATES: Record<string, string> = {
  no_implementado: 'No implementado', planificado: 'Planificado', parcial: 'Parcial',
  implementado: 'Implementado', no_aplica: 'No aplica',
}
const STATUS_LABELS: Record<string, string> = {
  draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado',
}
function implClasses(s?: string): string {
  switch (s) {
    case 'implementado': return 'bg-green-900/60 text-green-300'
    case 'parcial': return 'bg-yellow-900/60 text-yellow-300'
    case 'planificado': return 'bg-blue-900/60 text-blue-300'
    case 'no_aplica': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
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
  control_code: '', control_name: '', control_category: 'organizativo',
  applicable: true, justification: '', implementation_state: 'no_implementado', evidence: '',
}

export default function StatementOfApplicability() {
  const [rows, setRows] = useState<SoaControl[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [editId, setEditId] = useState<string | null>(null)
  const [editForm, setEditForm] = useState<Record<string, unknown>>({})
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/security/soa')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: SoaControl[] })?.items ?? [])
      setRows(list as SoaControl[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Seguridad SI (nivel 4+).' : 'No se pudo cargar la Declaración de Aplicabilidad.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        applicable: Boolean(form.applicable),
        justification: form.justification === '' ? null : form.justification,
        evidence: form.evidence === '' ? null : form.evidence,
      }
      await api.post('/security/soa', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Seguridad SI (nivel 4+).')
      else if (status === 409) setError('Ese código de control ya existe. Usa otro.')
      else setError('No se pudo crear el control SoA.')
    } finally { setSaving(false) }
  }

  const submitEdit = async (id: string) => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...editForm,
        applicable: Boolean(editForm.applicable),
        justification: editForm.justification === '' ? null : editForm.justification,
        evidence: editForm.evidence === '' ? null : editForm.evidence,
      }
      await api.put(`/security/soa/${id}`, payload)
      setEditId(null); setEditForm({}); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Seguridad SI (nivel 4+).')
      else setError('No se pudo actualizar el control SoA.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`/security/soa/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de aprobación (nivel 4+).')
      else setError('No se pudo aprobar el control SoA.')
    } finally { setSaving(false) }
  }

  const startEdit = (r: SoaControl) => {
    setEditId(editId === r.id ? null : r.id)
    setEditForm({
      control_code: r.control_code ?? '', control_name: r.control_name ?? '',
      control_category: r.control_category ?? 'organizativo', applicable: r.applicable ?? true,
      justification: r.justification ?? '', implementation_state: r.implementation_state ?? 'no_implementado',
      evidence: r.evidence ?? '',
    })
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  const renderFields = (f: Record<string, unknown>, set: (v: Record<string, unknown>) => void) => (
    <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
      <label className="text-xs text-gray-400">Código de control
        <input className={inputCls} value={String(f.control_code)} onChange={e => set({ ...f, control_code: e.target.value })} placeholder="Ej. A.5.1" />
      </label>
      <label className="text-xs text-gray-400 sm:col-span-2">Nombre del control
        <input className={inputCls} value={String(f.control_name)} onChange={e => set({ ...f, control_name: e.target.value })} placeholder="Ej. Políticas de seguridad de la información" />
      </label>
      <label className="text-xs text-gray-400">Categoría
        <select className={inputCls} value={String(f.control_category)} onChange={e => set({ ...f, control_category: e.target.value })}>
          {Object.entries(CATEGORIES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
        </select>
      </label>
      <label className="text-xs text-gray-400">Estado de implementación
        <select className={inputCls} value={String(f.implementation_state)} onChange={e => set({ ...f, implementation_state: e.target.value })}>
          {Object.entries(IMPL_STATES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
        </select>
      </label>
      <label className="text-xs text-gray-400 flex items-center gap-2 mt-5">
        <input type="checkbox" checked={Boolean(f.applicable)} onChange={e => set({ ...f, applicable: e.target.checked })}
          className="w-4 h-4 accent-[#c8a96e]" /> Aplicable
      </label>
      <label className="text-xs text-gray-400 sm:col-span-3">Justificación (inclusión / exclusión)
        <textarea rows={2} className={inputCls} value={String(f.justification)} onChange={e => set({ ...f, justification: e.target.value })} placeholder="Motivo por el que el control aplica o no aplica" />
      </label>
      <label className="text-xs text-gray-400 sm:col-span-3">Evidencia
        <textarea rows={2} className={inputCls} value={String(f.evidence)} onChange={e => set({ ...f, evidence: e.target.value })} placeholder="Referencia a la evidencia que demuestra la implementación" />
      </label>
    </div>
  )

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldCheck className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Declaración de Aplicabilidad (SoA)</h1>
          <p className="text-xs text-gray-400">ISO 27001 §6.1.3 · Anexo A · Aplicabilidad e implementación de controles</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo control
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo control SoA</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          {renderFields(form, setForm)}
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear control'}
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
            <ClipboardList size={32} className="opacity-40" /> Sin controles SoA todavía. Añade el primero o carga el seed de los 93 controles.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-left px-3 py-2">Control</th>
                <th className="text-left px-3 py-2">Categoría</th>
                <th className="text-center px-3 py-2">Aplica</th>
                <th className="text-center px-3 py-2">Implementación</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.control_code || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.control_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{CATEGORIES[String(r.control_category)] || r.control_category || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      {r.applicable
                        ? <span className="inline-flex px-2 py-0.5 rounded-full text-xs bg-green-900/60 text-green-300">Sí</span>
                        : <span className="inline-flex px-2 py-0.5 rounded-full text-xs bg-gray-700/60 text-gray-300">No</span>}
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${implClasses(r.implementation_state)}`}>
                        {IMPL_STATES[String(r.implementation_state)] || r.implementation_state || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUS_LABELS[String(r.status)] || r.status || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right whitespace-nowrap">
                      <button onClick={() => startEdit(r)} className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs mr-3">
                        <Pencil size={13} /> Editar
                      </button>
                      {r.status === 'draft' ? (
                        <button onClick={() => void approve(r.id)} disabled={saving}
                          className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs disabled:opacity-50">
                          <CheckCircle2 size={13} /> Aprobar
                        </button>
                      ) : <span className="text-gray-500 text-xs">—</span>}
                    </td>
                  </tr>
                  {editId === r.id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={7} className="px-4 py-3">
                        {renderFields(editForm, setEditForm)}
                        <div className="flex justify-end mt-3">
                          <button onClick={() => void submitEdit(r.id)} disabled={saving}
                            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                            <Save size={14} /> {saving ? 'Guardando…' : 'Guardar cambios'}
                          </button>
                        </div>
                      </td>
                    </tr>
                  )}
                </Fragment>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}
