/**
 * InformationAssetInventory — Inventario de Activos de Información.
 * Ola 2 (2026-06-08): conecta el backend ya existente (/api/v1/security/information-assets,
 * tabla security.information_assets de V757). Lista + alta + aprobar.
 * ISO 27001 A.5.9 · Identificación, propiedad, clasificación y CIA de los activos.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Boxes, Plus, RefreshCw, X, Save, CheckCircle2, ClipboardList } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface InformationAsset {
  id: string
  asset_code?: string
  asset_name?: string
  asset_type?: string
  owner?: string
  classification?: string
  location?: string | null
  criticality?: string
  cia_confidentiality?: number | null
  cia_integrity?: number | null
  cia_availability?: number | null
  status?: string
  approved_at?: string | null
  [k: string]: unknown
}

const ASSET_TYPES: Record<string, string> = {
  dato: 'Dato', sistema: 'Sistema', software: 'Software', hardware: 'Hardware',
  servicio: 'Servicio', soporte_fisico: 'Soporte físico', personas: 'Personas',
}
const CLASSIFICATIONS: Record<string, string> = {
  publico: 'Público', interno: 'Interno', confidencial: 'Confidencial', secreto: 'Secreto',
}
const CRITICALITIES: Record<string, string> = {
  baja: 'Baja', media: 'Media', alta: 'Alta', critica: 'Crítica',
}
const STATUS_LABELS: Record<string, string> = {
  draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado',
}
function classClasses(s?: string): string {
  switch (s) {
    case 'publico': return 'bg-green-900/60 text-green-300'
    case 'interno': return 'bg-blue-900/60 text-blue-300'
    case 'confidencial': return 'bg-orange-900/60 text-orange-300'
    case 'secreto': return 'bg-red-900/60 text-red-300'
    default: return 'bg-gray-700/60 text-gray-300'
  }
}
function critClasses(s?: string): string {
  switch (s) {
    case 'baja': return 'bg-green-900/60 text-green-300'
    case 'media': return 'bg-yellow-900/60 text-yellow-300'
    case 'alta': return 'bg-orange-900/60 text-orange-300'
    case 'critica': return 'bg-red-900/60 text-red-300'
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
  asset_code: '', asset_name: '', asset_type: 'sistema', owner: '',
  classification: 'interno', location: '', criticality: 'media',
  cia_confidentiality: 2, cia_integrity: 2, cia_availability: 2,
}

export default function InformationAssetInventory() {
  const [rows, setRows] = useState<InformationAsset[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/security/information-assets')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: InformationAsset[] })?.items ?? [])
      setRows(list as InformationAsset[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Seguridad SI (nivel 4+).' : 'No se pudo cargar el inventario de activos.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        location: form.location === '' ? null : form.location,
        cia_confidentiality: Number(form.cia_confidentiality),
        cia_integrity: Number(form.cia_integrity),
        cia_availability: Number(form.cia_availability),
      }
      await api.post('/security/information-assets', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Seguridad SI (nivel 4+).')
      else if (status === 409) setError('Ese código de activo ya existe. Usa otro.')
      else setError('No se pudo crear el activo de información.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`/security/information-assets/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de aprobación (nivel 4+).')
      else setError('No se pudo aprobar el activo de información.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'
  const cia = [1, 2, 3]

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Boxes className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Inventario de Activos de Información</h1>
          <p className="text-xs text-gray-400">ISO 27001 A.5.9 · Propiedad, clasificación y valoración CIA de los activos</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo activo
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo activo de información</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Código de activo
              <input className={inputCls} value={String(form.asset_code)} onChange={e => setForm({ ...form, asset_code: e.target.value })} placeholder="Ej. ACT-2026-001" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Nombre del activo
              <input className={inputCls} value={String(form.asset_name)} onChange={e => setForm({ ...form, asset_name: e.target.value })} placeholder="Ej. Base de datos PaverBD" />
            </label>
            <label className="text-xs text-gray-400">Tipo de activo
              <select className={inputCls} value={String(form.asset_type)} onChange={e => setForm({ ...form, asset_type: e.target.value })}>
                {Object.entries(ASSET_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Propietario
              <input className={inputCls} value={String(form.owner)} onChange={e => setForm({ ...form, owner: e.target.value })} placeholder="Ej. Responsable de TI" />
            </label>
            <label className="text-xs text-gray-400">Ubicación
              <input className={inputCls} value={String(form.location)} onChange={e => setForm({ ...form, location: e.target.value })} placeholder="Ej. Servidor PAVER-TEC-6" />
            </label>
            <label className="text-xs text-gray-400">Clasificación
              <select className={inputCls} value={String(form.classification)} onChange={e => setForm({ ...form, classification: e.target.value })}>
                {Object.entries(CLASSIFICATIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Criticidad
              <select className={inputCls} value={String(form.criticality)} onChange={e => setForm({ ...form, criticality: e.target.value })}>
                {Object.entries(CRITICALITIES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Confidencialidad (1-3)
              <select className={inputCls} value={String(form.cia_confidentiality)} onChange={e => setForm({ ...form, cia_confidentiality: e.target.value })}>
                {cia.map(n => <option key={n} value={n}>{n}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Integridad (1-3)
              <select className={inputCls} value={String(form.cia_integrity)} onChange={e => setForm({ ...form, cia_integrity: e.target.value })}>
                {cia.map(n => <option key={n} value={n}>{n}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Disponibilidad (1-3)
              <select className={inputCls} value={String(form.cia_availability)} onChange={e => setForm({ ...form, cia_availability: e.target.value })}>
                {cia.map(n => <option key={n} value={n}>{n}</option>)}
              </select>
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear activo'}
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
            <ClipboardList size={32} className="opacity-40" /> Sin activos de información todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-left px-3 py-2">Activo</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Propietario</th>
                <th className="text-center px-3 py-2">Clasificación</th>
                <th className="text-center px-3 py-2">Criticidad</th>
                <th className="text-center px-3 py-2">CIA</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.asset_code || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.asset_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{ASSET_TYPES[String(r.asset_type)] || r.asset_type || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.owner || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${classClasses(r.classification)}`}>
                        {CLASSIFICATIONS[String(r.classification)] || r.classification || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${critClasses(r.criticality)}`}>
                        {CRITICALITIES[String(r.criticality)] || r.criticality || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-center font-mono text-gray-300">
                      {r.cia_confidentiality ?? '–'}/{r.cia_integrity ?? '–'}/{r.cia_availability ?? '–'}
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
      <p className="text-[11px] text-gray-500 px-1">CIA = Confidencialidad / Integridad / Disponibilidad (escala 1-3).</p>
    </div>
  )
}
