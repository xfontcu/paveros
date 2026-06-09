/**
 * QualityObjectivesPage — Objetivos de Calidad (ISO 9001 §6.2, V756).
 * Ola 2 (2026-06-08): conecta el backend SGC ya existente y verificado (200).
 * Lista objetivos, permite dar de alta (status='draft'), actualizar el valor
 * actual (PUT) y aprobar (status='approved' = evidencia real). Muestra el
 * progreso target vs current según la dirección (subir/bajar).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Target, Plus, RefreshCw, X, Save, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface QualityObjective {
  id: string
  objective_code?: string | null
  objective?: string
  process_area?: string | null
  indicator?: string
  unit?: string | null
  target_value?: number | null
  current_value?: number | null
  baseline_value?: number | null
  direction?: string
  due_date?: string | null
  objective_state?: string
  status?: string
  approved_by?: string | null
  approved_at?: string | null
  created_at?: string
  [k: string]: unknown
}

const STATUS_LABELS: Record<string, string> = {
  draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado',
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}
const DIRECTIONS: Record<string, string> = { up: 'Subir (mayor mejor)', down: 'Bajar (menor mejor)' }

/** Progreso 0..1 respecto al objetivo, considerando baseline y dirección. */
function progressFraction(o: QualityObjective): number | null {
  const target = o.target_value, current = o.current_value
  if (target == null || current == null) return null
  const base = o.baseline_value ?? 0
  const span = target - base
  if (span === 0) return current === target ? 1 : 0
  const frac = (current - base) / span
  return Math.max(0, Math.min(1, frac))
}

const emptyForm = {
  objective: '', indicator: '', unit: '', target_value: '', baseline_value: '',
  direction: 'up', due_date: '', process_area: '',
}

export default function QualityObjectivesPage() {
  const [rows, setRows] = useState<QualityObjective[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [editFor, setEditFor] = useState<string | null>(null)
  const [editValue, setEditValue] = useState<string>('')

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/sgc/quality-objectives')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: QualityObjective[] })?.items ?? [])
      setRows(list as QualityObjective[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudieron cargar los objetivos de calidad.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        objective: form.objective,
        indicator: form.indicator,
        unit: form.unit === '' ? null : form.unit,
        target_value: form.target_value === '' ? null : Number(form.target_value),
        baseline_value: form.baseline_value === '' ? null : Number(form.baseline_value),
        direction: form.direction,
        due_date: form.due_date === '' ? null : form.due_date,
        process_area: form.process_area === '' ? null : form.process_area,
      }
      await api.post('/sgc/quality-objectives', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Calidad (nivel 2+).')
      else setError('No se pudo crear el objetivo de calidad.')
    } finally { setSaving(false) }
  }

  const submitUpdate = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.put(`/sgc/quality-objectives/${id}`, { current_value: editValue === '' ? null : Number(editValue) })
      setEditFor(null); setEditValue(''); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Calidad (nivel 2+).')
      else setError('No se pudo actualizar el valor actual.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`/sgc/quality-objectives/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso para aprobar (nivel 2+).')
      else setError('No se pudo aprobar el objetivo.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Target className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Objetivos de Calidad</h1>
          <p className="text-xs text-gray-400">ISO 9001 §6.2 · Indicadores, metas y seguimiento</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo objetivo
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo objetivo de calidad</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400 sm:col-span-2">Objetivo
              <input className={inputCls} value={String(form.objective)} onChange={e => setForm({ ...form, objective: e.target.value })} placeholder="Ej. Reducir el % de rechazos de cliente" />
            </label>
            <label className="text-xs text-gray-400">Área / proceso
              <input className={inputCls} value={String(form.process_area)} onChange={e => setForm({ ...form, process_area: e.target.value })} placeholder="Ej. Producción" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Indicador
              <input className={inputCls} value={String(form.indicator)} onChange={e => setForm({ ...form, indicator: e.target.value })} placeholder="Ej. PPM rechazadas por cliente" />
            </label>
            <label className="text-xs text-gray-400">Unidad
              <input className={inputCls} value={String(form.unit)} onChange={e => setForm({ ...form, unit: e.target.value })} placeholder="Ej. PPM, %" />
            </label>
            <label className="text-xs text-gray-400">Valor objetivo
              <input type="number" step="any" className={inputCls} value={String(form.target_value)} onChange={e => setForm({ ...form, target_value: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Valor base (baseline)
              <input type="number" step="any" className={inputCls} value={String(form.baseline_value)} onChange={e => setForm({ ...form, baseline_value: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Dirección
              <select className={inputCls} value={String(form.direction)} onChange={e => setForm({ ...form, direction: e.target.value })}>
                {Object.entries(DIRECTIONS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha límite
              <input type="date" className={inputCls} value={String(form.due_date)} onChange={e => setForm({ ...form, due_date: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear objetivo'}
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
            <Target size={32} className="opacity-40" /> Sin objetivos de calidad todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Objetivo</th>
                <th className="text-left px-3 py-2">Indicador</th>
                <th className="text-right px-3 py-2">Actual / Meta</th>
                <th className="text-left px-3 py-2 w-40">Progreso</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => {
                const frac = progressFraction(r)
                return (
                  <Fragment key={r.id}>
                    <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                      <td className="px-3 py-2 text-gray-200">{r.objective || '—'}</td>
                      <td className="px-3 py-2 text-gray-400">{r.indicator || '—'}</td>
                      <td className="px-3 py-2 text-right text-gray-200">
                        {r.current_value != null ? r.current_value : '—'} / {r.target_value != null ? r.target_value : '—'}
                        {r.unit ? ` ${r.unit}` : ''}
                      </td>
                      <td className="px-3 py-2">
                        {frac == null ? <span className="text-gray-500 text-xs">—</span> : (
                          <div className="h-2 rounded-full bg-gray-700 overflow-hidden">
                            <div className="h-full bg-[#c8a96e]" style={{ width: `${Math.round(frac * 100)}%` }} />
                          </div>
                        )}
                      </td>
                      <td className="px-3 py-2 text-center">
                        <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                          {STATUS_LABELS[String(r.status)] || r.status || '—'}
                        </span>
                      </td>
                      <td className="px-3 py-2 text-right whitespace-nowrap">
                        <button onClick={() => { setEditFor(editFor === r.id ? null : r.id); setEditValue(r.current_value != null ? String(r.current_value) : '') }}
                          className="text-[#c8a96e] hover:underline text-xs mr-3">Actualizar</button>
                        {r.status === 'draft' ? (
                          <button onClick={() => void approve(r.id)} disabled={saving}
                            className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs disabled:opacity-50">
                            <CheckCircle2 size={13} /> Aprobar
                          </button>
                        ) : null}
                      </td>
                    </tr>
                    {editFor === r.id && (
                      <tr className="bg-gray-900/30">
                        <td colSpan={6} className="px-4 py-3">
                          <div className="flex items-end gap-3">
                            <label className="text-xs text-gray-400 w-48">Valor actual
                              <input type="number" step="any" className={inputCls} value={editValue} onChange={e => setEditValue(e.target.value)} />
                            </label>
                            <button onClick={() => void submitUpdate(r.id)} disabled={saving}
                              className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                              <Save size={14} /> {saving ? 'Guardando…' : 'Guardar valor'}
                            </button>
                          </div>
                        </td>
                      </tr>
                    )}
                  </Fragment>
                )
              })}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}
