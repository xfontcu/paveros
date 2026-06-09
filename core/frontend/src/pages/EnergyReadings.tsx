/**
 * EnergyReadings — Lecturas energéticas (ISO 50001 §6.6, ISO 14001).
 * Ola 2 (2026-06-08): conecta el backend ya existente (sustainability_esg.router,
 * montado en /api/v1) que tenía POST pero sin pantalla de alta.
 *   GET  /api/v1/energy          → lista de lecturas
 *   GET  /api/v1/energy/summary  → agregado por fuente y mes
 *   POST /api/v1/energy          → alta (require_permission nivel 2)
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Zap, Plus, RefreshCw, X, Save, Gauge } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface EnergyReading {
  id?: string
  machine_id?: string | null
  energy_source?: string
  kwh_consumed?: number | null
  shift_date?: string
  shift_number?: number | null
  cost_eur?: number | null
  company_id?: number | null
  [k: string]: unknown
}

interface EnergySummaryRow {
  energy_source?: string
  year?: number
  month?: number
  total_kwh?: number | null
  total_cost_eur?: number | null
  reading_count?: number
  [k: string]: unknown
}

// Fuentes de energía habituales (campo libre en backend; aquí guiamos la entrada).
const ENERGY_SOURCES: Record<string, string> = {
  grid_electricity: 'Electricidad de red',
  solar_pv: 'Solar fotovoltaica',
  natural_gas: 'Gas natural',
  diesel: 'Gasóleo',
  compressed_air: 'Aire comprimido',
  other: 'Otra',
}

const emptyForm = {
  energy_source: 'grid_electricity',
  shift_date: new Date().toISOString().slice(0, 10),
  shift_number: 1,
  machine_id: '',
  kwh_consumed: '',
  cost_eur: '',
}

export default function EnergyReadings() {
  const [rows, setRows] = useState<EnergyReading[]>([])
  const [summary, setSummary] = useState<EnergySummaryRow[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const [listRes, sumRes] = await Promise.all([
        api.get<{ energy_readings?: EnergyReading[] }>('/energy'),
        api.get<{ summary?: EnergySummaryRow[] }>('/energy/summary'),
      ])
      setRows(listRes.data?.energy_readings ?? [])
      setSummary(sumRes.data?.summary ?? [])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Sostenibilidad (nivel 2+).' : 'No se pudieron cargar las lecturas energéticas.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        energy_source: form.energy_source,
        shift_date: form.shift_date,
        shift_number: form.shift_number === '' ? null : Number(form.shift_number),
        machine_id: form.machine_id === '' ? null : form.machine_id,
        kwh_consumed: Number(form.kwh_consumed),
        cost_eur: form.cost_eur === '' ? null : Number(form.cost_eur),
      }
      await api.post('/energy', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Sin permiso para registrar lecturas (nivel 2+).' : 'No se pudo registrar la lectura energética.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Zap className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Lecturas energéticas</h1>
          <p className="text-xs text-gray-400">ISO 50001 §6.6 · Consumo energético por turno y máquina</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva lectura
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Resumen por fuente/mes */}
      {summary.length > 0 && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4">
          <h2 className="text-sm font-semibold text-gray-200 mb-3">Resumen de consumo</h2>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
            {summary.map((s, i) => (
              <div key={`${s.energy_source}-${s.year}-${s.month}-${i}`} className="rounded-lg border border-gray-700/60 bg-gray-900/40 p-3">
                <div className="text-xs text-gray-400">{ENERGY_SOURCES[String(s.energy_source)] || s.energy_source} · {s.month}/{s.year}</div>
                <div className="text-lg font-bold text-gray-100">{s.total_kwh != null ? `${Number(s.total_kwh).toLocaleString('es-ES')} kWh` : '—'}</div>
                <div className="text-xs text-gray-400">{s.total_cost_eur != null ? `${Number(s.total_cost_eur).toLocaleString('es-ES')} € · ` : ''}{s.reading_count} lecturas</div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva lectura energética</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Fuente de energía
              <select className={inputCls} value={String(form.energy_source)} onChange={e => setForm({ ...form, energy_source: e.target.value })}>
                {Object.entries(ENERGY_SOURCES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha (turno)
              <input type="date" className={inputCls} value={String(form.shift_date)} onChange={e => setForm({ ...form, shift_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Nº turno
              <input type="number" className={inputCls} value={String(form.shift_number)} onChange={e => setForm({ ...form, shift_number: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Máquina (ID, opcional)
              <input className={inputCls} value={String(form.machine_id)} onChange={e => setForm({ ...form, machine_id: e.target.value })} placeholder="UUID de máquina o vacío" />
            </label>
            <label className="text-xs text-gray-400">kWh consumidos
              <input type="number" step="any" className={inputCls} value={String(form.kwh_consumed)} onChange={e => setForm({ ...form, kwh_consumed: e.target.value })} placeholder="Ej. 1250.5" />
            </label>
            <label className="text-xs text-gray-400">Coste (€, opcional)
              <input type="number" step="any" className={inputCls} value={String(form.cost_eur)} onChange={e => setForm({ ...form, cost_eur: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || form.kwh_consumed === ''}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar lectura'}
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
            <Gauge size={32} className="opacity-40" /> Sin lecturas energéticas todavía. Registra la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-left px-3 py-2">Fuente</th>
                <th className="text-center px-3 py-2">Turno</th>
                <th className="text-right px-3 py-2">kWh</th>
                <th className="text-right px-3 py-2">Coste (€)</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r, i) => (
                <Fragment key={r.id ?? `row-${i}`}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.shift_date ? String(r.shift_date).slice(0, 10) : '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{ENERGY_SOURCES[String(r.energy_source)] || r.energy_source || '—'}</td>
                    <td className="px-3 py-2 text-center text-gray-400">{r.shift_number ?? '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.kwh_consumed != null ? Number(r.kwh_consumed).toLocaleString('es-ES') : '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-300">{r.cost_eur != null ? Number(r.cost_eur).toLocaleString('es-ES') : '—'}</td>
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
