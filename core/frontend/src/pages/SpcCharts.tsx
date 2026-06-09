/**
 * SpcCharts — Cartas SPC (Control Estadístico de Proceso, IATF 16949 §9.1.1.1).
 * Ola 1 (2026-06-08): conecta el backend ya existente (/api/v1/quality/spc/charts)
 * que estaba huérfano (sin pantalla). Crear carta + capturar lectura (subgrupo).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { LineChart, Plus, RefreshCw, X, Save, ClipboardCheck } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface SpcChart {
  id: string
  chart_name?: string
  chart_type?: string
  characteristic_name?: string
  nominal_value?: number | null
  upper_spec_limit?: number | null
  lower_spec_limit?: number | null
  ucl?: number | null
  lcl?: number | null
  center_line?: number | null
  sample_size?: number
  is_active?: boolean
  created_at?: string
  [k: string]: unknown
}

const CHART_TYPES: Record<string, string> = {
  xbar_r: 'X̄-R (media-rango)', xbar_s: 'X̄-S (media-desv.)',
  p: 'p (proporción)', np: 'np (defectuosos)',
  c: 'c (defectos)', u: 'u (defectos/unidad)', imr: 'I-MR (individuales)',
}

const emptyForm = {
  chart_name: '', chart_type: 'xbar_r', characteristic_name: '',
  nominal_value: '', upper_spec_limit: '', lower_spec_limit: '',
  ucl: '', lcl: '', center_line: '', sample_size: 5,
}

export default function SpcCharts() {
  const [rows, setRows] = useState<SpcChart[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [readingFor, setReadingFor] = useState<string | null>(null)
  const [readingForm, setReadingForm] = useState<Record<string, unknown>>({})

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/quality/spc/charts')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: SpcChart[] })?.items ?? [])
      setRows(list as SpcChart[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudieron cargar las cartas SPC.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const numOrNull = (v: unknown) => (v === '' || v === undefined ? null : Number(v))

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        // company_id es obligatorio en el schema (default backend = 20)
        company_id: 20,
        chart_name: form.chart_name,
        chart_type: form.chart_type,
        characteristic_name: form.characteristic_name,
        nominal_value: numOrNull(form.nominal_value),
        upper_spec_limit: numOrNull(form.upper_spec_limit),
        lower_spec_limit: numOrNull(form.lower_spec_limit),
        ucl: numOrNull(form.ucl),
        lcl: numOrNull(form.lcl),
        center_line: numOrNull(form.center_line),
        sample_size: Number(form.sample_size),
      }
      await api.post('/quality/spc/charts', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear la carta SPC.')
    } finally { setSaving(false) }
  }

  const submitReading = async (id: string) => {
    setSaving(true); setError(null)
    try {
      const raw = String(readingForm.values ?? '')
      const values = raw.split(/[,\s;]+/).map(s => s.trim()).filter(s => s !== '').map(Number)
      if (values.length === 0 || values.some(v => Number.isNaN(v))) {
        setError('Introduce al menos un valor numérico válido (separados por comas).')
        setSaving(false); return
      }
      const payload: Record<string, unknown> = { values }
      if (readingForm.operator_id) payload.operator_id = readingForm.operator_id
      if (readingForm.notes) payload.notes = readingForm.notes
      await api.post(`/quality/spc/charts/${id}/readings`, payload)
      setReadingFor(null); setReadingForm({}); await load()
    } catch {
      setError('No se pudo registrar la lectura SPC.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <LineChart className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Cartas SPC</h1>
          <p className="text-xs text-gray-400">IATF 16949 §9.1.1.1 · Control estadístico de proceso · Captura de lecturas</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva carta
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva carta SPC</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Nombre de la carta
              <input className={inputCls} value={String(form.chart_name)} onChange={e => setForm({ ...form, chart_name: e.target.value })} placeholder="Ej. Diámetro punzón P-12" />
            </label>
            <label className="text-xs text-gray-400">Tipo de carta
              <select className={inputCls} value={String(form.chart_type)} onChange={e => setForm({ ...form, chart_type: e.target.value })}>
                {Object.entries(CHART_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Característica
              <input className={inputCls} value={String(form.characteristic_name)} onChange={e => setForm({ ...form, characteristic_name: e.target.value })} placeholder="Ej. Ø 12,00 ±0,02" />
            </label>
            <label className="text-xs text-gray-400">Valor nominal
              <input type="number" step="any" className={inputCls} value={String(form.nominal_value)} onChange={e => setForm({ ...form, nominal_value: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">USL (límite spec. sup.)
              <input type="number" step="any" className={inputCls} value={String(form.upper_spec_limit)} onChange={e => setForm({ ...form, upper_spec_limit: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">LSL (límite spec. inf.)
              <input type="number" step="any" className={inputCls} value={String(form.lower_spec_limit)} onChange={e => setForm({ ...form, lower_spec_limit: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">UCL (límite control sup.)
              <input type="number" step="any" className={inputCls} value={String(form.ucl)} onChange={e => setForm({ ...form, ucl: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">LCL (límite control inf.)
              <input type="number" step="any" className={inputCls} value={String(form.lcl)} onChange={e => setForm({ ...form, lcl: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Línea central
              <input type="number" step="any" className={inputCls} value={String(form.center_line)} onChange={e => setForm({ ...form, center_line: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Tamaño subgrupo
              <input type="number" min={1} className={inputCls} value={String(form.sample_size)} onChange={e => setForm({ ...form, sample_size: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear carta'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin cartas SPC todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Carta</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Característica</th>
                <th className="text-right px-3 py-2">UCL</th>
                <th className="text-right px-3 py-2">LC</th>
                <th className="text-right px-3 py-2">LCL</th>
                <th className="text-right px-3 py-2">n</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.chart_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{CHART_TYPES[String(r.chart_type)] || r.chart_type}</td>
                    <td className="px-3 py-2 text-gray-400">{r.characteristic_name || '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.ucl != null ? r.ucl : '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.center_line != null ? r.center_line : '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.lcl != null ? r.lcl : '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-300">{r.sample_size ?? '—'}</td>
                    <td className="px-3 py-2 text-right">
                      <button onClick={() => { setReadingFor(readingFor === r.id ? null : r.id); setReadingForm({ values: '', operator_id: '', notes: '' }) }}
                        className="text-[#c8a96e] hover:underline text-xs">Lectura</button>
                    </td>
                  </tr>
                  {readingFor === r.id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={8} className="px-4 py-3">
                        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                          <label className="text-xs text-gray-400 sm:col-span-3">Valores del subgrupo (separados por comas)
                            <input className={inputCls} value={String(readingForm.values ?? '')} onChange={e => setReadingForm({ ...readingForm, values: e.target.value })} placeholder="Ej. 12,01  11,99  12,00  12,02  11,98" />
                          </label>
                          <label className="text-xs text-gray-400">Operario (ID, opcional)
                            <input className={inputCls} value={String(readingForm.operator_id ?? '')} onChange={e => setReadingForm({ ...readingForm, operator_id: e.target.value })} placeholder="UUID de operario" />
                          </label>
                          <label className="text-xs text-gray-400 sm:col-span-2">Notas
                            <input className={inputCls} value={String(readingForm.notes ?? '')} onChange={e => setReadingForm({ ...readingForm, notes: e.target.value })} />
                          </label>
                        </div>
                        <div className="flex justify-end mt-3">
                          <button onClick={() => void submitReading(r.id)} disabled={saving}
                            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                            <Save size={14} /> {saving ? 'Guardando…' : 'Registrar lectura'}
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
