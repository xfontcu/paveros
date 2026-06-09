/**
 * PartesInteresadas — Partes interesadas y sus requisitos (cláusula 4.2).
 * Ola 3A (gobierno multi-sistema, 2026-06-08): registro común a todos los
 * sistemas de gestión (CALIDAD/SGSI/SST/AMBIENTAL/ENERGIA) seleccionable.
 * Conecta /api/v1/governance/interested-parties. Tema oscuro autocontenido,
 * castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback } from 'react'
import { Users, Plus, RefreshCw, X, Save, CheckCircle2, Inbox } from 'lucide-react'
import { api } from '../api/common/httpClient'

const base = '/governance/interested-parties'

const SISTEMAS: Record<string, string> = {
  CALIDAD: 'Calidad (ISO 9001/IATF)',
  SGSI: 'Seguridad Información (ISO 27001)',
  SST: 'PRL (ISO 45001)',
  AMBIENTAL: 'Medio Ambiente (ISO 14001)',
  ENERGIA: 'Energía (ISO 50001)',
}

interface InterestedParty {
  id: string
  mgmt_system?: string
  party_name?: string
  party_type?: string
  needs_expectations?: string | null
  requirements?: string | null
  influence?: number | null
  monitoring_method?: string | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300' // draft
  }
}
function statusLabel(s?: string): string {
  switch (s) {
    case 'approved': return 'Aprobado'
    case 'closed': return 'Cerrado'
    default: return 'Borrador'
  }
}

const emptyForm = {
  mgmt_system: 'CALIDAD',
  party_name: '',
  party_type: '',
  needs_expectations: '',
  requirements: '',
  influence: 3,
  monitoring_method: '',
}

export default function PartesInteresadas() {
  const [rows, setRows] = useState<InterestedParty[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [filterSystem, setFilterSystem] = useState<string>('') // '' = Todos

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const params: Record<string, unknown> = {}
      if (filterSystem) params.mgmt_system = filterSystem
      const { data } = await api.get(base, { params })
      const list = Array.isArray(data) ? data : ((data as { items?: InterestedParty[] })?.items ?? [])
      setRows(list as InterestedParty[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudieron cargar las partes interesadas.')
    } finally { setLoading(false) }
  }, [filterSystem])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        mgmt_system: filterSystem || form.mgmt_system,
        influence: form.influence === '' ? null : Number(form.influence),
      }
      await api.post(base, payload)
      setShowCreate(false); setForm({ ...emptyForm, mgmt_system: filterSystem || 'CALIDAD' }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo crear la parte interesada.')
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
        <Users className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Partes interesadas</h1>
          <p className="text-xs text-gray-400">Cláusula 4.2 · Partes interesadas y sus requisitos</p>
        </div>
        <div className="ml-auto flex gap-2">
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

      {/* Selector de sistema de gestión (filtra) */}
      <div className="flex items-center gap-2">
        <span className="text-xs text-gray-400 uppercase tracking-wide">Sistema de gestión</span>
        <select className="px-3 py-1.5 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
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
            <h2 className="text-sm font-semibold text-gray-200">Nueva parte interesada</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Sistema de gestión
              <select className={inputCls} value={String(form.mgmt_system)} onChange={e => setForm({ ...form, mgmt_system: e.target.value })}>
                {Object.entries(SISTEMAS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Parte interesada *
              <input className={inputCls} value={String(form.party_name)} onChange={e => setForm({ ...form, party_name: e.target.value })} placeholder="Ej. Cliente automoción XYZ" />
            </label>
            <label className="text-xs text-gray-400">Tipo
              <input className={inputCls} value={String(form.party_type)} onChange={e => setForm({ ...form, party_type: e.target.value })} placeholder="cliente / proveedor / empleado / regulador / sociedad" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Necesidades y expectativas
              <textarea className={inputCls} rows={2} value={String(form.needs_expectations)} onChange={e => setForm({ ...form, needs_expectations: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Requisitos
              <textarea className={inputCls} rows={2} value={String(form.requirements)} onChange={e => setForm({ ...form, requirements: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Influencia (1-5)
              <input type="number" min={1} max={5} className={inputCls} value={String(form.influence)} onChange={e => setForm({ ...form, influence: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Método de seguimiento
              <input className={inputCls} value={String(form.monitoring_method)} onChange={e => setForm({ ...form, monitoring_method: e.target.value })} placeholder="Ej. Encuesta semestral, reuniones, indicadores" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !String(form.party_name).trim()}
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
            <Inbox size={32} className="opacity-40" /> Sin partes interesadas todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Sistema</th>
                <th className="text-left px-3 py-2">Parte</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-center px-3 py-2">Influencia</th>
                <th className="text-left px-3 py-2">Requisitos</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <tr key={r.id} className="border-t border-gray-700/40 hover:bg-gray-700/20">
                  <td className="px-3 py-2 text-gray-300">{SISTEMAS[String(r.mgmt_system)] || r.mgmt_system || '—'}</td>
                  <td className="px-3 py-2 text-gray-200 font-medium">{r.party_name || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.party_type || '—'}</td>
                  <td className="px-3 py-2 text-center text-gray-200">{r.influence ?? '—'}</td>
                  <td className="px-3 py-2 text-gray-400 max-w-xs truncate" title={r.requirements ?? ''}>{r.requirements || '—'}</td>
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
