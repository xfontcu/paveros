/**
 * RiskAssessmentRegister — Evaluación de Riesgos de Seguridad de la Información.
 * Ola 2 (2026-06-08): conecta el backend ya existente (/api/v1/security/risk-assessments,
 * tabla security.risk_assessments de V757). Lista + alta + aprobar, con matriz de calor
 * probabilidad×impacto (likelihood 1-5 × impact 1-5).
 * ISO 27001 §6.1 · Gestión de riesgos del SGSI.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldAlert, Plus, RefreshCw, X, Save, CheckCircle2, ClipboardList } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface RiskAssessment {
  id: string
  risk_ref?: string
  asset_description?: string
  threat?: string
  vulnerability?: string
  likelihood?: number
  impact?: number
  risk_score?: number | null
  risk_level?: string
  treatment?: string
  control_applied?: string | null
  responsible_owner?: string
  treatment_state?: string
  status?: string
  approved_at?: string | null
  [k: string]: unknown
}

const RISK_LEVELS: Record<string, string> = {
  bajo: 'Bajo', medio: 'Medio', alto: 'Alto', critico: 'Crítico',
}
const TREATMENTS: Record<string, string> = {
  mitigar: 'Mitigar', aceptar: 'Aceptar', transferir: 'Transferir', eliminar: 'Eliminar',
}
const STATUS_LABELS: Record<string, string> = {
  draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado',
}
function levelClasses(v?: string): string {
  switch (v) {
    case 'bajo': return 'bg-green-900/60 text-green-300'
    case 'medio': return 'bg-yellow-900/60 text-yellow-300'
    case 'alto': return 'bg-orange-900/60 text-orange-300'
    case 'critico': return 'bg-red-900/60 text-red-300'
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

// Color de la celda de la matriz de calor según el producto probabilidad×impacto.
function heatClasses(score: number): string {
  if (score >= 15) return 'bg-red-800/70 text-red-100'
  if (score >= 9) return 'bg-orange-800/70 text-orange-100'
  if (score >= 4) return 'bg-yellow-800/60 text-yellow-100'
  return 'bg-green-800/60 text-green-100'
}

const emptyForm = {
  risk_ref: '', asset_description: '', threat: '', vulnerability: '',
  likelihood: 3, impact: 3, risk_level: 'medio', treatment: 'mitigar',
  control_applied: '', responsible_owner: '',
}

export default function RiskAssessmentRegister() {
  const [rows, setRows] = useState<RiskAssessment[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/security/risk-assessments')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: RiskAssessment[] })?.items ?? [])
      setRows(list as RiskAssessment[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Seguridad SI (nivel 4+).' : 'No se pudieron cargar las evaluaciones de riesgo.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        likelihood: Number(form.likelihood),
        impact: Number(form.impact),
        control_applied: form.control_applied === '' ? null : form.control_applied,
      }
      await api.post('/security/risk-assessments', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Seguridad SI (nivel 4+).')
      else if (status === 409) setError('Esa referencia de riesgo ya existe. Usa otra.')
      else setError('No se pudo crear la evaluación de riesgo.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`/security/risk-assessments/${id}/approve`, {})
      await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de aprobación (nivel 4+).')
      else setError('No se pudo aprobar la evaluación de riesgo.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'
  const levels = [1, 2, 3, 4, 5]

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Evaluación de Riesgos SI</h1>
          <p className="text-xs text-gray-400">ISO 27001 §6.1 · Identificación y tratamiento de riesgos del SGSI</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo riesgo
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Matriz de calor probabilidad × impacto */}
      <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4">
        <h2 className="text-sm font-semibold text-gray-200 mb-3">Matriz de calor (Probabilidad × Impacto)</h2>
        <div className="overflow-x-auto">
          <table className="text-xs">
            <thead>
              <tr>
                <th className="px-2 py-1 text-gray-500 font-normal"></th>
                <th colSpan={5} className="px-2 py-1 text-gray-400 font-normal text-center">Impacto →</th>
              </tr>
              <tr>
                <th className="px-2 py-1 text-gray-400 font-normal text-right">Prob. ↓</th>
                {levels.map(i => <th key={i} className="px-2 py-1 text-gray-400 font-normal text-center w-12">{i}</th>)}
              </tr>
            </thead>
            <tbody>
              {[...levels].reverse().map(l => (
                <tr key={l}>
                  <td className="px-2 py-1 text-gray-400 text-right font-medium">{l}</td>
                  {levels.map(i => {
                    const score = l * i
                    const count = rows.filter(r => r.likelihood === l && r.impact === i).length
                    return (
                      <td key={i} className={`px-2 py-2 text-center font-mono rounded ${heatClasses(score)}`}>
                        <div className="font-semibold">{score}</div>
                        {count > 0 && <div className="text-[10px] opacity-90">({count})</div>}
                      </td>
                    )
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className="text-[11px] text-gray-500 mt-2">El número entre paréntesis indica cuántos riesgos registrados caen en esa celda.</p>
      </div>

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva evaluación de riesgo</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Referencia
              <input className={inputCls} value={String(form.risk_ref)} onChange={e => setForm({ ...form, risk_ref: e.target.value })} placeholder="Ej. RSI-2026-001" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Activo / descripción
              <input className={inputCls} value={String(form.asset_description)} onChange={e => setForm({ ...form, asset_description: e.target.value })} placeholder="Ej. Servidor de base de datos PaverBD" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Amenaza
              <textarea rows={2} className={inputCls} value={String(form.threat)} onChange={e => setForm({ ...form, threat: e.target.value })} placeholder="Ej. Acceso no autorizado / ransomware" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Vulnerabilidad
              <textarea rows={2} className={inputCls} value={String(form.vulnerability)} onChange={e => setForm({ ...form, vulnerability: e.target.value })} placeholder="Ej. Falta de parcheo / credenciales débiles" />
            </label>
            <label className="text-xs text-gray-400">Probabilidad (1-5)
              <select className={inputCls} value={String(form.likelihood)} onChange={e => setForm({ ...form, likelihood: e.target.value })}>
                {levels.map(n => <option key={n} value={n}>{n}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Impacto (1-5)
              <select className={inputCls} value={String(form.impact)} onChange={e => setForm({ ...form, impact: e.target.value })}>
                {levels.map(n => <option key={n} value={n}>{n}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Nivel de riesgo
              <select className={inputCls} value={String(form.risk_level)} onChange={e => setForm({ ...form, risk_level: e.target.value })}>
                {Object.entries(RISK_LEVELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Tratamiento
              <select className={inputCls} value={String(form.treatment)} onChange={e => setForm({ ...form, treatment: e.target.value })}>
                {Object.entries(TREATMENTS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Responsable
              <input className={inputCls} value={String(form.responsible_owner)} onChange={e => setForm({ ...form, responsible_owner: e.target.value })} placeholder="Ej. Responsable de TI" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Control aplicado
              <textarea rows={2} className={inputCls} value={String(form.control_applied)} onChange={e => setForm({ ...form, control_applied: e.target.value })} placeholder="Ej. Cifrado en reposo + MFA + copias offline" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear riesgo'}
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
            <ClipboardList size={32} className="opacity-40" /> Sin evaluaciones de riesgo todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Ref.</th>
                <th className="text-left px-3 py-2">Activo</th>
                <th className="text-center px-3 py-2">P×I</th>
                <th className="text-center px-3 py-2">Nivel</th>
                <th className="text-left px-3 py-2">Tratamiento</th>
                <th className="text-left px-3 py-2">Responsable</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.risk_ref || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.asset_description || '—'}</td>
                    <td className="px-3 py-2 text-center text-gray-200 font-mono">
                      {r.likelihood ?? '?'}×{r.impact ?? '?'}
                      <span className="text-gray-500"> = {r.risk_score ?? (Number(r.likelihood) * Number(r.impact) || '—')}</span>
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${levelClasses(r.risk_level)}`}>
                        {RISK_LEVELS[String(r.risk_level)] || r.risk_level || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-gray-300">{TREATMENTS[String(r.treatment)] || r.treatment || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.responsible_owner || '—'}</td>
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
    </div>
  )
}
