/**
 * MsaList — Estudios MSA / Gage R&R (IATF 16949 §7.1.5.1.1, ISO 17025).
 * Ola 1 (2026-06-08): conecta el backend ya existente (/api/v1/msa-studies) que
 * estaba huérfano (sin pantalla). Crear estudio + registrar resultados.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Gauge, Plus, RefreshCw, X, Save, ClipboardCheck } from 'lucide-react'
import { automotive } from '../services/api'

interface MsaStudy {
  id: string
  study_code?: string
  study_type?: string
  study_date?: string
  instrument_name?: string
  characteristic?: string
  usl?: number | null
  lsl?: number | null
  num_operators?: number
  num_parts?: number
  num_trials?: number
  grr_percent?: number | null
  ndc?: number | null
  verdict?: string
  corrective_action?: string | null
  created_at?: string
  [k: string]: unknown
}

const STUDY_TYPES: Record<string, string> = {
  gage_rr: 'Gage R&R', bias: 'Sesgo (Bias)', linearity: 'Linealidad', stability: 'Estabilidad',
}
const VERDICTS: Record<string, string> = {
  pending: 'Pendiente', acceptable: 'Aceptable', marginal: 'Marginal', unacceptable: 'No aceptable',
}
function verdictClasses(v?: string): string {
  switch (v) {
    case 'acceptable': return 'bg-green-900/60 text-green-300'
    case 'marginal': return 'bg-yellow-900/60 text-yellow-300'
    case 'unacceptable': return 'bg-red-900/60 text-red-300'
    default: return 'bg-amber-900/50 text-amber-300' // pending = falta información (ámbar)
  }
}

const emptyForm = {
  study_type: 'gage_rr', study_date: new Date().toISOString().slice(0, 10),
  instrument_name: '', characteristic: '', usl: '', lsl: '',
  num_operators: 3, num_parts: 10, num_trials: 3,
}

export default function MsaList() {
  const [rows, setRows] = useState<MsaStudy[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [resultsFor, setResultsFor] = useState<string | null>(null)
  const [resultsForm, setResultsForm] = useState<Record<string, unknown>>({})

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const data = await automotive.msaStudies()
      const list = Array.isArray(data) ? data : ((data as { items?: MsaStudy[] })?.items ?? [])
      setRows(list as MsaStudy[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudieron cargar los estudios MSA.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        usl: form.usl === '' ? null : Number(form.usl),
        lsl: form.lsl === '' ? null : Number(form.lsl),
        num_operators: Number(form.num_operators),
        num_parts: Number(form.num_parts),
        num_trials: Number(form.num_trials),
      }
      await automotive.createMsa(payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear el estudio MSA.')
    } finally { setSaving(false) }
  }

  const submitResults = async (id: string) => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = { ...resultsForm }
      if (payload.grr_percent !== undefined && payload.grr_percent !== '') payload.grr_percent = Number(payload.grr_percent)
      if (payload.ndc !== undefined && payload.ndc !== '') payload.ndc = Number(payload.ndc)
      await automotive.updateMsaResults(id, payload)
      setResultsFor(null); setResultsForm({}); await load()
    } catch {
      setError('No se pudieron guardar los resultados.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Gauge className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Estudios MSA / Gage R&amp;R</h1>
          <p className="text-xs text-gray-400">IATF 16949 §7.1.5.1.1 · Análisis de sistemas de medición</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo estudio
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo estudio MSA</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Tipo de estudio
              <select className={inputCls} value={String(form.study_type)} onChange={e => setForm({ ...form, study_type: e.target.value })}>
                {Object.entries(STUDY_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha
              <input type="date" className={inputCls} value={String(form.study_date)} onChange={e => setForm({ ...form, study_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Instrumento / equipo
              <input className={inputCls} value={String(form.instrument_name)} onChange={e => setForm({ ...form, instrument_name: e.target.value })} placeholder="Ej. Calibre pie de rey CR-014" />
            </label>
            <label className="text-xs text-gray-400">Característica medida
              <input className={inputCls} value={String(form.characteristic)} onChange={e => setForm({ ...form, characteristic: e.target.value })} placeholder="Ej. Ø 12,00 ±0,02" />
            </label>
            <label className="text-xs text-gray-400">USL (límite sup.)
              <input type="number" step="any" className={inputCls} value={String(form.usl)} onChange={e => setForm({ ...form, usl: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">LSL (límite inf.)
              <input type="number" step="any" className={inputCls} value={String(form.lsl)} onChange={e => setForm({ ...form, lsl: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Nº operarios
              <input type="number" className={inputCls} value={String(form.num_operators)} onChange={e => setForm({ ...form, num_operators: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Nº piezas
              <input type="number" className={inputCls} value={String(form.num_parts)} onChange={e => setForm({ ...form, num_parts: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Nº ensayos
              <input type="number" className={inputCls} value={String(form.num_trials)} onChange={e => setForm({ ...form, num_trials: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear estudio'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin estudios MSA todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Instrumento</th>
                <th className="text-left px-3 py-2">Característica</th>
                <th className="text-right px-3 py-2">%GRR</th>
                <th className="text-center px-3 py-2">Veredicto</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.study_code || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{STUDY_TYPES[String(r.study_type)] || r.study_type}</td>
                    <td className="px-3 py-2 text-gray-300">{r.instrument_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.characteristic || '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.grr_percent != null ? `${r.grr_percent}%` : '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${verdictClasses(r.verdict)}`}>
                        {VERDICTS[String(r.verdict)] || 'Pendiente'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      <button onClick={() => { setResultsFor(resultsFor === r.id ? null : r.id); setResultsForm({ verdict: r.verdict || 'pending', grr_percent: r.grr_percent ?? '', ndc: r.ndc ?? '', corrective_action: r.corrective_action ?? '' }) }}
                        className="text-[#c8a96e] hover:underline text-xs">Resultados</button>
                    </td>
                  </tr>
                  {resultsFor === r.id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={7} className="px-4 py-3">
                        <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
                          <label className="text-xs text-gray-400">%GRR
                            <input type="number" step="any" className={inputCls} value={String(resultsForm.grr_percent ?? '')} onChange={e => setResultsForm({ ...resultsForm, grr_percent: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400">ndc
                            <input type="number" className={inputCls} value={String(resultsForm.ndc ?? '')} onChange={e => setResultsForm({ ...resultsForm, ndc: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400">Veredicto
                            <select className={inputCls} value={String(resultsForm.verdict ?? 'pending')} onChange={e => setResultsForm({ ...resultsForm, verdict: e.target.value })}>
                              {Object.entries(VERDICTS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                            </select>
                          </label>
                          <label className="text-xs text-gray-400">Acción correctiva
                            <input className={inputCls} value={String(resultsForm.corrective_action ?? '')} onChange={e => setResultsForm({ ...resultsForm, corrective_action: e.target.value })} />
                          </label>
                        </div>
                        <div className="flex justify-end mt-3">
                          <button onClick={() => void submitResults(r.id)} disabled={saving}
                            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                            <Save size={14} /> {saving ? 'Guardando…' : 'Guardar resultados'}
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
