/**
 * SafetyRisks — Evaluación de riesgos laborales (PRL, ISO 45001 §6.1.2).
 * Ola PRL (2026-06-08): conecta el backend ya existente (/rrhh/safety/risks) que
 * estaba huérfano (sin pantalla). Lista evaluaciones + alta inline.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldAlert, Plus, RefreshCw, X, Save, ClipboardCheck } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface RiskAssessment {
  id: string
  assessment_code?: string
  assessment_date?: string
  area?: string
  workstation?: string | null
  hazard_description?: string
  hazard_category?: string
  probability?: number | null
  severity_score?: number | null
  exposure?: number | null
  risk_score?: number | null
  risk_level?: string
  existing_controls?: string | null
  proposed_controls?: string | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

// Categorías de peligro (ISO 45001 / Ley 31/1995 PRL)
const HAZARD_CATEGORIES: Record<string, string> = {
  mechanical: 'Mecánico', electrical: 'Eléctrico', chemical: 'Químico',
  biological: 'Biológico', ergonomic: 'Ergonómico', psychosocial: 'Psicosocial',
  physical: 'Físico (ruido/vibración)', fire: 'Incendio/explosión', fall: 'Caída de altura',
}
const RISK_LEVELS: Record<string, string> = {
  trivial: 'Trivial', tolerable: 'Tolerable', moderate: 'Moderado',
  important: 'Importante', intolerable: 'Intolerable',
}
function riskLevelClasses(v?: string): string {
  switch (v) {
    case 'trivial': return 'bg-green-900/60 text-green-300'
    case 'tolerable': return 'bg-emerald-900/60 text-emerald-300'
    case 'moderate': return 'bg-yellow-900/60 text-yellow-300'
    case 'important': return 'bg-orange-900/60 text-orange-300'
    case 'intolerable': return 'bg-red-900/60 text-red-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyForm = {
  area: '', workstation: '', machine_id: '',
  hazard_description: '', hazard_category: 'mechanical',
  probability: 3, severity_score: 3, exposure: 1,
  existing_controls: '', control_hierarchy: '', proposed_controls: '',
}

export default function SafetyRisks() {
  const [rows, setRows] = useState<RiskAssessment[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const r = await api.get('/rrhh/safety/risks')
      const data = r.data
      const list = Array.isArray(data) ? data : ((data as { items?: RiskAssessment[] })?.items ?? [])
      setRows(list as RiskAssessment[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de RRHH/PRL (nivel 2+).' : 'No se pudieron cargar las evaluaciones de riesgo.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        workstation: form.workstation === '' ? null : form.workstation,
        machine_id: form.machine_id === '' ? null : form.machine_id,
        probability: Number(form.probability),
        severity_score: Number(form.severity_score),
        exposure: Number(form.exposure),
        existing_controls: form.existing_controls === '' ? null : form.existing_controls,
        control_hierarchy: form.control_hierarchy === '' ? null : form.control_hierarchy,
        proposed_controls: form.proposed_controls === '' ? null : form.proposed_controls,
      }
      await api.post('/rrhh/safety/risks', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear la evaluación de riesgo.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Evaluación de riesgos laborales</h1>
          <p className="text-xs text-gray-400">ISO 45001 §6.1.2 · Ley 31/1995 PRL · Identificación de peligros</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva evaluación
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva evaluación de riesgo</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Área
              <input className={inputCls} value={String(form.area)} onChange={e => setForm({ ...form, area: e.target.value })} placeholder="Ej. Taller de troquelado" />
            </label>
            <label className="text-xs text-gray-400">Puesto de trabajo
              <input className={inputCls} value={String(form.workstation)} onChange={e => setForm({ ...form, workstation: e.target.value })} placeholder="Ej. Prensa P-04" />
            </label>
            <label className="text-xs text-gray-400">Categoría de peligro
              <select className={inputCls} value={String(form.hazard_category)} onChange={e => setForm({ ...form, hazard_category: e.target.value })}>
                {Object.entries(HAZARD_CATEGORIES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Descripción del peligro
              <input className={inputCls} value={String(form.hazard_description)} onChange={e => setForm({ ...form, hazard_description: e.target.value })} placeholder="Ej. Atrapamiento entre matriz y punzón" />
            </label>
            <label className="text-xs text-gray-400">Probabilidad (1-5)
              <input type="number" min={1} max={5} className={inputCls} value={String(form.probability)} onChange={e => setForm({ ...form, probability: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Severidad (1-5)
              <input type="number" min={1} max={5} className={inputCls} value={String(form.severity_score)} onChange={e => setForm({ ...form, severity_score: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Exposición (1-5)
              <input type="number" min={1} max={5} className={inputCls} value={String(form.exposure)} onChange={e => setForm({ ...form, exposure: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Controles existentes
              <input className={inputCls} value={String(form.existing_controls)} onChange={e => setForm({ ...form, existing_controls: e.target.value })} placeholder="Ej. Resguardo fijo + parada de emergencia" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Controles propuestos
              <input className={inputCls} value={String(form.proposed_controls)} onChange={e => setForm({ ...form, proposed_controls: e.target.value })} placeholder="Ej. Cortina fotoeléctrica categoría 4" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear evaluación'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin evaluaciones de riesgo todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-left px-3 py-2">Área</th>
                <th className="text-left px-3 py-2">Peligro</th>
                <th className="text-left px-3 py-2">Categoría</th>
                <th className="text-right px-3 py-2">Puntuación</th>
                <th className="text-center px-3 py-2">Nivel de riesgo</th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.assessment_code || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.area || '—'}{r.workstation ? ` · ${r.workstation}` : ''}</td>
                    <td className="px-3 py-2 text-gray-400">{r.hazard_description || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{HAZARD_CATEGORIES[String(r.hazard_category)] || r.hazard_category || '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.risk_score != null ? r.risk_score : '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${riskLevelClasses(r.risk_level)}`}>
                        {RISK_LEVELS[String(r.risk_level)] || 'Pendiente'}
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
