/**
 * AssetLifecycle — Ciclo de vida / depreciación de activos (ISO 55001).
 * Ola activos (2026-06-08): conecta el backend ya existente
 * (/api/v1/concilio/asset-lifecycle, tabla master.asset_lifecycle) que estaba
 * huérfano (sin pantalla). Lista + alta inline.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Factory, Plus, RefreshCw, X, Save, Package } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface Asset {
  id: string
  asset_type?: string
  asset_ref_id?: string
  asset_name?: string
  manufacturer?: string
  model?: string
  serial_number?: string
  purchase_date?: string
  warranty_end?: string
  expected_eol?: string
  depreciation_years?: number | null
  current_book_value_eur?: number | null
  risk_of_failure?: string
  notes?: string
  created_at?: string
  [k: string]: unknown
}

const ASSET_TYPES: Record<string, string> = {
  MACHINE: 'Máquina', DIE: 'Troquel', TOOL: 'Herramienta',
  INSTRUMENT: 'Instrumento', IT: 'Equipo TI', VEHICLE: 'Vehículo', OTHER: 'Otro',
}
const RISKS: Record<string, string> = {
  LOW: 'Bajo', MEDIUM: 'Medio', HIGH: 'Alto', CRITICAL: 'Crítico',
}
function riskClasses(v?: string): string {
  switch (v) {
    case 'LOW': return 'bg-green-900/60 text-green-300'
    case 'MEDIUM': return 'bg-yellow-900/60 text-yellow-300'
    case 'HIGH': return 'bg-orange-900/60 text-orange-300'
    case 'CRITICAL': return 'bg-red-900/60 text-red-300'
    default: return 'bg-gray-700 text-gray-300'
  }
}

const emptyForm = {
  asset_type: 'MACHINE', asset_ref_id: '', asset_name: '',
  manufacturer: '', model: '', purchase_date: '', expected_eol: '',
  depreciation_years: 10, current_book_value_eur: '', risk_of_failure: 'LOW',
}

export default function AssetLifecycle() {
  const [rows, setRows] = useState<Asset[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/concilio/asset-lifecycle')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { data?: Asset[] })?.data ?? [])
      setRows(list as Asset[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de activos (nivel 2+).' : 'No se pudieron cargar los activos.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        asset_type: form.asset_type,
        asset_ref_id: form.asset_ref_id,
        asset_name: form.asset_name,
        manufacturer: form.manufacturer === '' ? null : form.manufacturer,
        model: form.model === '' ? null : form.model,
        purchase_date: form.purchase_date === '' ? null : form.purchase_date,
        expected_eol: form.expected_eol === '' ? null : form.expected_eol,
        depreciation_years: form.depreciation_years === '' ? null : Number(form.depreciation_years),
        current_book_value_eur: form.current_book_value_eur === '' ? null : Number(form.current_book_value_eur),
        risk_of_failure: form.risk_of_failure,
      }
      await api.post('/concilio/asset-lifecycle', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'El alta requiere nivel 2+.' : 'No se pudo registrar el activo.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Factory className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Ciclo de vida de activos</h1>
          <p className="text-xs text-gray-400">ISO 55001 · Depreciación y obsolescencia planificada</p>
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
            <h2 className="text-sm font-semibold text-gray-200">Nuevo activo en ciclo de vida</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Tipo de activo (fase/clase)
              <select className={inputCls} value={String(form.asset_type)} onChange={e => setForm({ ...form, asset_type: e.target.value })}>
                {Object.entries(ASSET_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Referencia del activo
              <input className={inputCls} value={String(form.asset_ref_id)} onChange={e => setForm({ ...form, asset_ref_id: e.target.value })} placeholder="Ej. M-2395 / TRQ-014" />
            </label>
            <label className="text-xs text-gray-400">Nombre del activo
              <input className={inputCls} value={String(form.asset_name)} onChange={e => setForm({ ...form, asset_name: e.target.value })} placeholder="Ej. Prensa Schuler 630T" />
            </label>
            <label className="text-xs text-gray-400">Fabricante
              <input className={inputCls} value={String(form.manufacturer)} onChange={e => setForm({ ...form, manufacturer: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Modelo
              <input className={inputCls} value={String(form.model)} onChange={e => setForm({ ...form, model: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Riesgo de fallo
              <select className={inputCls} value={String(form.risk_of_failure)} onChange={e => setForm({ ...form, risk_of_failure: e.target.value })}>
                {Object.entries(RISKS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha de compra
              <input type="date" className={inputCls} value={String(form.purchase_date)} onChange={e => setForm({ ...form, purchase_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Fin de vida estimado
              <input type="date" className={inputCls} value={String(form.expected_eol)} onChange={e => setForm({ ...form, expected_eol: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Años de depreciación
              <input type="number" className={inputCls} value={String(form.depreciation_years)} onChange={e => setForm({ ...form, depreciation_years: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Valor contable actual (€)
              <input type="number" step="any" className={inputCls} value={String(form.current_book_value_eur)} onChange={e => setForm({ ...form, current_book_value_eur: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar activo'}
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
            <Package size={32} className="opacity-40" /> Sin activos registrados todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Activo</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Referencia</th>
                <th className="text-right px-3 py-2">Valor contable</th>
                <th className="text-left px-3 py-2">Fin de vida</th>
                <th className="text-center px-3 py-2">Riesgo</th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.asset_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{ASSET_TYPES[String(r.asset_type)] || r.asset_type || '—'}</td>
                    <td className="px-3 py-2 font-mono text-gray-400">{r.asset_ref_id || '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.current_book_value_eur != null ? `${Number(r.current_book_value_eur).toLocaleString('es-ES')} €` : '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.expected_eol ? String(r.expected_eol).slice(0, 10) : '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${riskClasses(r.risk_of_failure)}`}>
                        {RISKS[String(r.risk_of_failure)] || '—'}
                      </span>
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
