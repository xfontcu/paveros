/**
 * SalidasNoConformes — Control de salidas no conformes (ISO 9001 §8.7).
 * Ola 3A (2026-06-08, gobierno multi-sistema): conecta /api/v1/governance/nonconforming-outputs.
 * Registra producto/proceso no conforme detectado y su disposición (desecho, retrabajo, concesión…).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback } from 'react'
import { AlertTriangle, Plus, RefreshCw, X, Save, Check, ClipboardList } from 'lucide-react'
import { api } from '../api/common/httpClient'

const base = '/governance/nonconforming-outputs'

const SOURCES: Record<string, string> = {
  recepcion: 'Recepción',
  proceso: 'Proceso',
  final: 'Final',
  cliente: 'Cliente',
}

const DISPOSITIONS: Record<string, string> = {
  scrap: 'Desecho/Scrap',
  retrabajo: 'Retrabajo',
  concesion: 'Concesión',
  reclasificacion: 'Reclasificación',
  devolucion: 'Devolución',
  uso_como_esta: 'Uso como está',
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

interface NcoRow {
  id: string
  nc_ref?: string
  detected_date?: string
  source?: string
  product_ref?: string
  lot_ref?: string
  quantity?: number | null
  description?: string
  disposition?: string
  disposition_justification?: string
  concession_ref?: string
  status?: string
  [k: string]: unknown
}

const emptyForm = {
  nc_ref: '',
  detected_date: new Date().toISOString().slice(0, 10),
  source: 'proceso',
  product_ref: '',
  lot_ref: '',
  quantity: '',
  description: '',
  disposition: 'scrap',
  disposition_justification: '',
  concession_ref: '',
}

export default function SalidasNoConformes() {
  const [rows, setRows] = useState<NcoRow[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const { data } = await api.get(base)
      const list = Array.isArray(data) ? data : ((data as { items?: NcoRow[] })?.items ?? [])
      setRows(list as NcoRow[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudieron cargar las salidas no conformes.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        quantity: form.quantity === '' ? null : Number(form.quantity),
      }
      if (!String(payload.nc_ref).trim()) delete payload.nc_ref
      await api.post(base, payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo crear la salida no conforme.')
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
        <AlertTriangle className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Salidas no conformes</h1>
          <p className="text-xs text-gray-400">ISO 9001 §8.7 · Control de productos/salidas no conformes y su disposición</p>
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

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva salida no conforme</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Referencia NC
              <input className={inputCls} value={String(form.nc_ref)} onChange={e => setForm({ ...form, nc_ref: e.target.value })} placeholder="(autogenera si vacío)" />
            </label>
            <label className="text-xs text-gray-400">Fecha detección *
              <input type="date" className={inputCls} value={String(form.detected_date)} onChange={e => setForm({ ...form, detected_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Origen
              <select className={inputCls} value={String(form.source)} onChange={e => setForm({ ...form, source: e.target.value })}>
                {Object.entries(SOURCES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Producto / referencia
              <input className={inputCls} value={String(form.product_ref)} onChange={e => setForm({ ...form, product_ref: e.target.value })} placeholder="Ej. M-2110 troquel" />
            </label>
            <label className="text-xs text-gray-400">Lote
              <input className={inputCls} value={String(form.lot_ref)} onChange={e => setForm({ ...form, lot_ref: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Cantidad
              <input type="number" step="any" className={inputCls} value={String(form.quantity)} onChange={e => setForm({ ...form, quantity: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Descripción *
              <textarea rows={2} className={inputCls} value={String(form.description)} onChange={e => setForm({ ...form, description: e.target.value })} placeholder="Qué no conformidad se detectó" />
            </label>
            <label className="text-xs text-gray-400">Disposición
              <select className={inputCls} value={String(form.disposition)} onChange={e => setForm({ ...form, disposition: e.target.value })}>
                {Object.entries(DISPOSITIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Ref. concesión
              <input className={inputCls} value={String(form.concession_ref)} onChange={e => setForm({ ...form, concession_ref: e.target.value })} placeholder="Si aplica concesión" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Justificación de la disposición
              <textarea rows={2} className={inputCls} value={String(form.disposition_justification)} onChange={e => setForm({ ...form, disposition_justification: e.target.value })} placeholder="Motivo y autorización de la disposición" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !String(form.detected_date).trim() || !String(form.description).trim()}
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
            <ClipboardList size={32} className="opacity-40" /> Sin salidas no conformes todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Ref</th>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-left px-3 py-2">Origen</th>
                <th className="text-left px-3 py-2">Producto</th>
                <th className="text-left px-3 py-2">Lote</th>
                <th className="text-right px-3 py-2">Cantidad</th>
                <th className="text-left px-3 py-2">Disposición</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <tr key={r.id} className="border-t border-gray-700/40 hover:bg-gray-700/20">
                  <td className="px-3 py-2 font-mono text-gray-200">{r.nc_ref || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.detected_date ? String(r.detected_date).slice(0, 10) : '—'}</td>
                  <td className="px-3 py-2 text-gray-300">{SOURCES[String(r.source)] || r.source || '—'}</td>
                  <td className="px-3 py-2 text-gray-300">{r.product_ref || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.lot_ref || '—'}</td>
                  <td className="px-3 py-2 text-right text-gray-200">{r.quantity != null ? r.quantity : '—'}</td>
                  <td className="px-3 py-2 text-gray-300">{DISPOSITIONS[String(r.disposition)] || r.disposition || '—'}</td>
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
