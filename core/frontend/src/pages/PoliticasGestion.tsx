/**
 * PoliticasGestion — Política del sistema de gestión (ISO cláusula 5.2).
 * Ola 3A (2026-06-08): esqueleto de gobierno multi-sistema. Conecta el backend
 * /api/v1/governance/policies. Cada política pertenece a un sistema de gestión
 * (mgmt_system): Calidad, SGSI, PRL, Ambiental, Energía.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback } from 'react'
import { ScrollText, Plus, RefreshCw, X, Save, CheckCircle2, FileText } from 'lucide-react'
import { api } from '../api/common/httpClient'

const SISTEMAS: Record<string, string> = {
  CALIDAD: 'Calidad (ISO 9001/IATF)',
  SGSI: 'Seguridad Información (ISO 27001)',
  SST: 'PRL (ISO 45001)',
  AMBIENTAL: 'Medio Ambiente (ISO 14001)',
  ENERGIA: 'Energía (ISO 50001)',
}

interface Policy {
  id: string
  mgmt_system?: string
  title?: string
  policy_text?: string
  version?: string
  effective_date?: string
  review_date?: string
  communicated?: boolean
  communication_notes?: string
  status?: string
  created_at?: string
  [k: string]: unknown
}

function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300' // draft = ámbar
  }
}
function statusLabel(s?: string): string {
  switch (s) {
    case 'approved': return 'Aprobado'
    case 'closed': return 'Cerrado'
    default: return 'Borrador'
  }
}

const emptyForm = () => ({
  mgmt_system: 'CALIDAD',
  title: '',
  policy_text: '',
  version: '1.0',
  effective_date: new Date().toISOString().slice(0, 10),
  review_date: '',
  communicated: false,
  communication_notes: '',
})

export default function PoliticasGestion() {
  const [rows, setRows] = useState<Policy[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>(emptyForm())
  const [saving, setSaving] = useState(false)
  const [filterSystem, setFilterSystem] = useState<string>('') // '' = Todos

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const params = filterSystem ? { mgmt_system: filterSystem } : undefined
      const res = await api.get('/governance/policies', { params })
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: Policy[] })?.items ?? [])
      setRows(list as Policy[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudieron cargar las políticas de gestión.')
    } finally { setLoading(false) }
  }, [filterSystem])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        review_date: form.review_date === '' ? null : form.review_date,
        communicated: Boolean(form.communicated),
      }
      await api.post('/governance/policies', payload)
      setShowCreate(false); setForm(emptyForm()); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo crear la política.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setError(null)
    try {
      await api.post(`/governance/policies/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo aprobar la política.')
    }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ScrollText className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Política del sistema de gestión</h1>
          <p className="text-xs text-gray-400">ISO cláusula 5.2 · Política por sistema de gestión (multi-norma)</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva
          </button>
        </div>
      </div>

      {/* Selector de sistema de gestión (filtro) */}
      <div className="flex items-center gap-3">
        <label className="text-xs text-gray-400">Sistema de gestión</label>
        <select className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          value={filterSystem} onChange={e => setFilterSystem(e.target.value)}>
          <option value="">Todos</option>
          {Object.entries(SISTEMAS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
        </select>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva política de gestión</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Sistema de gestión
              <select className={inputCls} value={String(form.mgmt_system)} onChange={e => setForm({ ...form, mgmt_system: e.target.value })}>
                {Object.entries(SISTEMAS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Título
              <input className={inputCls} value={String(form.title)} onChange={e => setForm({ ...form, title: e.target.value })} placeholder="Ej. Política de Calidad 2026" />
            </label>
            <label className="text-xs text-gray-400">Versión
              <input className={inputCls} value={String(form.version)} onChange={e => setForm({ ...form, version: e.target.value })} placeholder="Ej. 1.0" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Texto de la política
              <textarea rows={4} className={inputCls} value={String(form.policy_text)} onChange={e => setForm({ ...form, policy_text: e.target.value })} placeholder="Declaración de la política del sistema de gestión…" />
            </label>
            <label className="text-xs text-gray-400">Fecha efectiva
              <input type="date" className={inputCls} value={String(form.effective_date)} onChange={e => setForm({ ...form, effective_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Fecha de revisión
              <input type="date" className={inputCls} value={String(form.review_date)} onChange={e => setForm({ ...form, review_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 flex items-center gap-2 mt-5">
              <input type="checkbox" className="accent-[#c8a96e]" checked={Boolean(form.communicated)} onChange={e => setForm({ ...form, communicated: e.target.checked })} />
              Comunicada a la organización
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Notas de comunicación
              <textarea rows={2} className={inputCls} value={String(form.communication_notes)} onChange={e => setForm({ ...form, communication_notes: e.target.value })} placeholder="Cómo y cuándo se comunicó…" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !String(form.title).trim() || !String(form.policy_text).trim()}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear política'}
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
            <FileText size={32} className="opacity-40" /> Sin políticas todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Sistema</th>
                <th className="text-left px-3 py-2">Título</th>
                <th className="text-left px-3 py-2">Versión</th>
                <th className="text-left px-3 py-2">Fecha efectiva</th>
                <th className="text-center px-3 py-2">Comunicada</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <tr key={r.id} className="border-t border-gray-700/40 hover:bg-gray-700/20">
                  <td className="px-3 py-2 text-gray-300">{SISTEMAS[String(r.mgmt_system)] || r.mgmt_system || '—'}</td>
                  <td className="px-3 py-2 text-gray-200">{r.title || '—'}</td>
                  <td className="px-3 py-2 font-mono text-gray-300">{r.version || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.effective_date ? String(r.effective_date).slice(0, 10) : '—'}</td>
                  <td className="px-3 py-2 text-center text-gray-300">{r.communicated ? 'Sí' : 'No'}</td>
                  <td className="px-3 py-2 text-center">
                    <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                      {statusLabel(r.status)}
                    </span>
                  </td>
                  <td className="px-3 py-2 text-right">
                    {r.status === 'draft' && (
                      <button onClick={() => void approve(r.id)}
                        className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                        <CheckCircle2 size={14} /> Aprobar
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}
