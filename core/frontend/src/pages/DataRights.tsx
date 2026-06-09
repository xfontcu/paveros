/**
 * DataRights — Derechos del interesado (RGPD arts. 15-22).
 * Ola 1 (2026-06-08): conecta el backend ya existente (/api/v1/compliance/data-rights)
 * que estaba huérfano (sin pantalla). Registrar solicitud + ejecutar derecho.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 * Dato sensible: minLevel 5.
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldCheck, Plus, RefreshCw, X, Save, ClipboardCheck, Play } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface DataRightReq {
  id: string
  requester_name?: string
  right_type?: string
  request_date?: string
  response_deadline?: string
  status?: string
  response_date?: string | null
  actions_taken?: string | null
  company_id?: number
  [k: string]: unknown
}

const RIGHT_TYPES: Record<string, string> = {
  access: 'Acceso (art. 15)',
  rectification: 'Rectificación (art. 16)',
  erasure: 'Supresión (art. 17)',
  portability: 'Portabilidad (art. 20)',
}
const STATUSES: Record<string, string> = {
  pending: 'Pendiente', in_progress: 'En curso', completed: 'Completada', rejected: 'Rechazada',
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'completed': return 'bg-green-900/60 text-green-300'
    case 'in_progress': return 'bg-blue-900/60 text-blue-300'
    case 'rejected': return 'bg-red-900/60 text-red-300'
    default: return 'bg-amber-900/50 text-amber-300' // pending = falta acción (ámbar)
  }
}

const emptyForm = {
  requester_name: '', requester_email: '', right_type: 'access', staff_id: '',
}

export default function DataRights() {
  const [rows, setRows] = useState<DataRightReq[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [exercisingId, setExercisingId] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/compliance/data-rights')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { requests?: DataRightReq[] })?.requests ?? [])
      setRows(list as DataRightReq[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de protección de datos (nivel 4+).' : 'No se pudieron cargar las solicitudes RGPD.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        requester_name: form.requester_name,
        requester_email: form.requester_email === '' ? null : form.requester_email,
        right_type: form.right_type,
        staff_id: form.staff_id === '' ? null : form.staff_id,
      }
      await api.post('/compliance/data-rights', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo registrar la solicitud RGPD.')
    } finally { setSaving(false) }
  }

  const exercise = async (id: string) => {
    setExercisingId(id); setError(null)
    try {
      await api.post(`/compliance/data-rights/${id}/exercise`)
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Ejecutar el derecho requiere nivel 4+.' : 'No se pudo ejecutar el derecho.')
    } finally { setExercisingId(null) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldCheck className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Derechos del interesado (RGPD)</h1>
          <p className="text-xs text-gray-400">RGPD arts. 15-22 · Acceso, rectificación, supresión y portabilidad</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva solicitud
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva solicitud de derechos</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <label className="text-xs text-gray-400">Interesado (nombre)
              <input className={inputCls} value={String(form.requester_name)} onChange={e => setForm({ ...form, requester_name: e.target.value })} placeholder="Nombre y apellidos del solicitante" />
            </label>
            <label className="text-xs text-gray-400">Correo del interesado (opcional)
              <input type="email" className={inputCls} value={String(form.requester_email)} onChange={e => setForm({ ...form, requester_email: e.target.value })} placeholder="correo@ejemplo.com" />
            </label>
            <label className="text-xs text-gray-400">Tipo de derecho
              <select className={inputCls} value={String(form.right_type)} onChange={e => setForm({ ...form, right_type: e.target.value })}>
                {Object.entries(RIGHT_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Empleado vinculado (UUID, opcional)
              <input className={inputCls} value={String(form.staff_id)} onChange={e => setForm({ ...form, staff_id: e.target.value })} placeholder="UUID del empleado si aplica" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !form.requester_name}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar solicitud'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin solicitudes RGPD todavía. Registra la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Interesado</th>
                <th className="text-left px-3 py-2">Derecho</th>
                <th className="text-left px-3 py-2">Solicitada</th>
                <th className="text-left px-3 py-2">Plazo</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.requester_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{RIGHT_TYPES[String(r.right_type)] || r.right_type || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.request_date ? String(r.request_date).slice(0, 10) : '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.response_deadline ? String(r.response_deadline).slice(0, 10) : '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUSES[String(r.status)] || r.status || 'Pendiente'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      {(r.status === 'pending' || r.status === 'in_progress') ? (
                        <button onClick={() => void exercise(r.id)} disabled={exercisingId === r.id}
                          className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs disabled:opacity-50">
                          <Play size={13} /> {exercisingId === r.id ? 'Ejecutando…' : 'Ejecutar'}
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
