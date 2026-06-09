/**
 * PlanComunicacion — Plan de comunicación multi-sistema (ISO 9001/14001/27001/45001/50001 cláusula 7.4).
 * Ola 3A (2026-06-08, gobierno multi-sistema): conecta /api/v1/governance/communication.
 * Define qué se comunica, a quién, cómo, cuándo y en qué dirección, por sistema de gestión.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback } from 'react'
import { Megaphone, Plus, RefreshCw, X, Save, Check, ClipboardList } from 'lucide-react'
import { api } from '../api/common/httpClient'

const base = '/governance/communication'

const SISTEMAS: Record<string, string> = {
  CALIDAD: 'Calidad (ISO 9001/IATF)',
  SGSI: 'Seguridad Información (ISO 27001)',
  SST: 'PRL (ISO 45001)',
  AMBIENTAL: 'Medio Ambiente (ISO 14001)',
  ENERGIA: 'Energía (ISO 50001)',
}

const DIRECTIONS: Record<string, string> = {
  internal: 'Interna',
  external: 'Externa',
  both: 'Ambas',
}

const STATUSES: Record<string, string> = {
  draft: 'Borrador',
  approved: 'Aprobado',
  closed: 'Cerrado',
}

function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

interface CommunicationRow {
  id: string
  mgmt_system?: string
  topic?: string
  what_content?: string
  audience?: string
  channel?: string
  frequency?: string
  direction?: string
  status?: string
  [k: string]: unknown
}

const emptyForm = {
  mgmt_system: 'CALIDAD',
  topic: '',
  what_content: '',
  audience: '',
  channel: '',
  frequency: '',
  direction: 'internal',
}

export default function PlanComunicacion() {
  const [rows, setRows] = useState<CommunicationRow[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [systemFilter, setSystemFilter] = useState<string>('')

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const params: Record<string, unknown> = {}
      if (systemFilter) params.mgmt_system = systemFilter
      const { data } = await api.get(base, { params })
      const list = Array.isArray(data) ? data : ((data as { items?: CommunicationRow[] })?.items ?? [])
      setRows(list as CommunicationRow[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo cargar el plan de comunicación.')
    } finally { setLoading(false) }
  }, [systemFilter])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      await api.post(base, { ...form })
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo crear la entrada de comunicación.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setError(null)
    try {
      await api.post(`${base}/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo aprobar.')
    }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Megaphone className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Plan de comunicación</h1>
          <p className="text-xs text-gray-400">Cláusula 7.4 · Qué, a quién, cómo y cuándo comunicar — por sistema de gestión</p>
        </div>
        <div className="ml-auto flex items-center gap-2">
          <select className="px-3 py-2 text-sm bg-gray-900 border border-gray-700 rounded-lg text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30"
            value={systemFilter} onChange={e => setSystemFilter(e.target.value)}>
            <option value="">Todos los sistemas</option>
            {Object.entries(SISTEMAS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva entrada de comunicación</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Sistema de gestión
              <select className={inputCls} value={String(form.mgmt_system)} onChange={e => setForm({ ...form, mgmt_system: e.target.value })}>
                {Object.entries(SISTEMAS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Tema *
              <input className={inputCls} value={String(form.topic)} onChange={e => setForm({ ...form, topic: e.target.value })} placeholder="Ej. Política de calidad y objetivos anuales" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Qué se comunica
              <textarea rows={2} className={inputCls} value={String(form.what_content)} onChange={e => setForm({ ...form, what_content: e.target.value })} placeholder="Contenido del mensaje a transmitir" />
            </label>
            <label className="text-xs text-gray-400">A quién (audiencia)
              <input className={inputCls} value={String(form.audience)} onChange={e => setForm({ ...form, audience: e.target.value })} placeholder="Ej. Todo el personal de planta" />
            </label>
            <label className="text-xs text-gray-400">Cómo (canal)
              <input className={inputCls} value={String(form.channel)} onChange={e => setForm({ ...form, channel: e.target.value })} placeholder="Ej. Tablón / correo / reunión" />
            </label>
            <label className="text-xs text-gray-400">Cuándo (frecuencia)
              <input className={inputCls} value={String(form.frequency)} onChange={e => setForm({ ...form, frequency: e.target.value })} placeholder="Ej. Anual / mensual / a demanda" />
            </label>
            <label className="text-xs text-gray-400">Dirección
              <select className={inputCls} value={String(form.direction)} onChange={e => setForm({ ...form, direction: e.target.value })}>
                {Object.entries(DIRECTIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !String(form.topic).trim()}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear'}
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
            <ClipboardList size={32} className="opacity-40" /> Sin entradas de comunicación todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Sistema</th>
                <th className="text-left px-3 py-2">Tema</th>
                <th className="text-left px-3 py-2">A quién</th>
                <th className="text-left px-3 py-2">Canal</th>
                <th className="text-left px-3 py-2">Frecuencia</th>
                <th className="text-left px-3 py-2">Dirección</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <tr key={r.id} className="border-t border-gray-700/40 hover:bg-gray-700/20">
                  <td className="px-3 py-2 text-gray-300">{SISTEMAS[String(r.mgmt_system)] || r.mgmt_system || '—'}</td>
                  <td className="px-3 py-2 text-gray-200">{r.topic || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.audience || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.channel || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.frequency || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{DIRECTIONS[String(r.direction)] || r.direction || '—'}</td>
                  <td className="px-3 py-2 text-center">
                    <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                      {STATUSES[String(r.status)] || 'Borrador'}
                    </span>
                  </td>
                  <td className="px-3 py-2 text-right">
                    {r.status === 'draft' && (
                      <button onClick={() => void approve(r.id)}
                        className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                        <Check size={13} /> Aprobar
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
