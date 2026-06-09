/**
 * WasteRecords — Registro de residuos (ISO 14001 §8.1, RD 553/2020 LER).
 * Ola 2 (2026-06-08): conecta el backend ya existente (sustainability_esg.router,
 * montado en /api/v1) que tenía POST pero sin pantalla de alta.
 *   GET  /api/v1/waste          → lista de residuos
 *   POST /api/v1/waste          → alta (require_permission nivel 2)
 * Nota de campos: el backend acepta waste_type, material_type, weight_kg,
 * destination, waste_date, recycler_name, revenue_eur. NO existe campo
 * dedicado a código LER ni a "gestor autorizado", por lo que se mapean:
 *   - material_type ← clasificación / código LER (texto libre)
 *   - recycler_name ← gestor autorizado
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Trash2, Plus, RefreshCw, X, Save, Recycle } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface WasteRecord {
  id?: string
  waste_type?: string
  material_type?: string | null
  weight_kg?: number | null
  destination?: string
  waste_date?: string
  recycler_name?: string | null
  revenue_eur?: number | null
  company_id?: number | null
  [k: string]: unknown
}

// Tipo de residuo (peligrosidad). Campo libre en backend; guiamos la entrada.
const WASTE_TYPES: Record<string, string> = {
  non_hazardous: 'No peligroso',
  hazardous: 'Peligroso',
  recyclable: 'Reciclable',
  metal_scrap: 'Chatarra metálica',
  oil: 'Aceite / taladrina',
  other: 'Otro',
}

// Destino de gestión.
const DESTINATIONS: Record<string, string> = {
  recycling: 'Reciclaje',
  landfill: 'Vertedero',
  incineration: 'Incineración',
  authorized_manager: 'Gestor autorizado',
  reuse: 'Reutilización',
  other: 'Otro',
}

const emptyForm = {
  waste_type: 'non_hazardous',
  material_type: '',
  weight_kg: '',
  destination: 'recycling',
  waste_date: new Date().toISOString().slice(0, 10),
  recycler_name: '',
  revenue_eur: '',
}

export default function WasteRecords() {
  const [rows, setRows] = useState<WasteRecord[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get<{ waste?: WasteRecord[] }>('/waste')
      setRows(res.data?.waste ?? [])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Sostenibilidad (nivel 2+).' : 'No se pudieron cargar los registros de residuos.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        waste_type: form.waste_type,
        material_type: form.material_type === '' ? null : form.material_type,
        weight_kg: Number(form.weight_kg),
        destination: form.destination,
        waste_date: form.waste_date,
        recycler_name: form.recycler_name === '' ? null : form.recycler_name,
        revenue_eur: form.revenue_eur === '' ? null : Number(form.revenue_eur),
      }
      await api.post('/waste', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Sin permiso para registrar residuos (nivel 2+).' : 'No se pudo registrar el residuo.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Trash2 className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Registro de residuos</h1>
          <p className="text-xs text-gray-400">ISO 14001 §8.1 · Clasificación LER, peso y destino de gestión</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo residuo
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo registro de residuo</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Tipo de residuo
              <select className={inputCls} value={String(form.waste_type)} onChange={e => setForm({ ...form, waste_type: e.target.value })}>
                {Object.entries(WASTE_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Código LER / material
              <input className={inputCls} value={String(form.material_type)} onChange={e => setForm({ ...form, material_type: e.target.value })} placeholder="Ej. 120101 — virutas de metales férreos" />
            </label>
            <label className="text-xs text-gray-400">Fecha
              <input type="date" className={inputCls} value={String(form.waste_date)} onChange={e => setForm({ ...form, waste_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Peso (kg)
              <input type="number" step="any" className={inputCls} value={String(form.weight_kg)} onChange={e => setForm({ ...form, weight_kg: e.target.value })} placeholder="Ej. 340.0" />
            </label>
            <label className="text-xs text-gray-400">Destino
              <select className={inputCls} value={String(form.destination)} onChange={e => setForm({ ...form, destination: e.target.value })}>
                {Object.entries(DESTINATIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Gestor autorizado (opcional)
              <input className={inputCls} value={String(form.recycler_name)} onChange={e => setForm({ ...form, recycler_name: e.target.value })} placeholder="Nombre del gestor / nº autorización" />
            </label>
            <label className="text-xs text-gray-400">Ingreso por venta (€, opcional)
              <input type="number" step="any" className={inputCls} value={String(form.revenue_eur)} onChange={e => setForm({ ...form, revenue_eur: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || form.weight_kg === ''}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar residuo'}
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
            <Recycle size={32} className="opacity-40" /> Sin residuos registrados todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">LER / material</th>
                <th className="text-right px-3 py-2">Peso (kg)</th>
                <th className="text-left px-3 py-2">Destino</th>
                <th className="text-left px-3 py-2">Gestor</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r, i) => (
                <Fragment key={r.id ?? `row-${i}`}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.waste_date ? String(r.waste_date).slice(0, 10) : '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{WASTE_TYPES[String(r.waste_type)] || r.waste_type || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.material_type || '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.weight_kg != null ? Number(r.weight_kg).toLocaleString('es-ES') : '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{DESTINATIONS[String(r.destination)] || r.destination || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.recycler_name || '—'}</td>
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
