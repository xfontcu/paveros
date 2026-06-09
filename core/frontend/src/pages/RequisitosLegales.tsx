/**
 * RequisitosLegales — Requisitos legales y evaluación de cumplimiento.
 * Ola 3A (gobierno multi-sistema, 2026-06-08): ISO 14001 §6.1.3 / ISO 45001
 * §9.1.2 / ISO 27001 / RGPD. Registro común a todos los sistemas de gestión
 * (CALIDAD/SGSI/SST/AMBIENTAL/ENERGIA) seleccionable.
 * Conecta /api/v1/governance/legal-requirements. Tema oscuro autocontenido,
 * castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Scale, Plus, RefreshCw, X, Save, CheckCircle2, Inbox } from 'lucide-react'
import { api } from '../api/common/httpClient'

const base = '/governance/legal-requirements'

const SISTEMAS: Record<string, string> = {
  CALIDAD: 'Calidad (ISO 9001/IATF)',
  SGSI: 'Seguridad Información (ISO 27001)',
  SST: 'PRL (ISO 45001)',
  AMBIENTAL: 'Medio Ambiente (ISO 14001)',
  ENERGIA: 'Energía (ISO 50001)',
}

const COMPLIANCE: Record<string, string> = {
  compliant: 'Cumple',
  partial: 'Parcial',
  non_compliant: 'No cumple',
  pending: 'Pendiente',
}

interface LegalRequirement {
  id: string
  mgmt_system?: string
  requirement_ref?: string | null
  title?: string
  legal_source?: string | null
  scope_area?: string | null
  applicability?: string | null
  compliance_status?: string
  last_evaluation_date?: string | null
  evidence?: string | null
  gap_action?: string | null
  next_review_date?: string | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300' // draft
  }
}
function statusLabel(s?: string): string {
  switch (s) {
    case 'approved': return 'Aprobado'
    case 'closed': return 'Cerrado'
    default: return 'Borrador'
  }
}
function complianceClasses(c?: string): string {
  switch (c) {
    case 'compliant': return 'bg-green-900/60 text-green-300'
    case 'partial': return 'bg-yellow-900/60 text-yellow-300'
    case 'non_compliant': return 'bg-red-900/60 text-red-300'
    default: return 'bg-gray-700/60 text-gray-300' // pending
  }
}

const emptyForm = {
  mgmt_system: 'AMBIENTAL',
  requirement_ref: '',
  title: '',
  legal_source: '',
  scope_area: '',
  applicability: '',
  compliance_status: 'pending',
  last_evaluation_date: '',
  evidence: '',
  gap_action: '',
  next_review_date: '',
}

export default function RequisitosLegales() {
  const [rows, setRows] = useState<LegalRequirement[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [filterSystem, setFilterSystem] = useState<string>('') // '' = Todos
  const [evalFor, setEvalFor] = useState<string | null>(null)
  const [evalForm, setEvalForm] = useState<Record<string, unknown>>({})

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const params: Record<string, unknown> = {}
      if (filterSystem) params.mgmt_system = filterSystem
      const { data } = await api.get(base, { params })
      const list = Array.isArray(data) ? data : ((data as { items?: LegalRequirement[] })?.items ?? [])
      setRows(list as LegalRequirement[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudieron cargar los requisitos legales.')
    } finally { setLoading(false) }
  }, [filterSystem])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        mgmt_system: filterSystem || form.mgmt_system,
        requirement_ref: String(form.requirement_ref).trim() || null, // backend autogenera si vacío
        last_evaluation_date: form.last_evaluation_date || null,
        next_review_date: form.next_review_date || null,
      }
      await api.post(base, payload)
      setShowCreate(false); setForm({ ...emptyForm, mgmt_system: filterSystem || 'AMBIENTAL' }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo crear el requisito legal.')
    } finally { setSaving(false) }
  }

  const submitEval = async (id: string) => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        compliance_status: evalForm.compliance_status,
        last_evaluation_date: evalForm.last_evaluation_date || null,
        evidence: evalForm.evidence,
      }
      await api.put(`${base}/${id}`, payload)
      setEvalFor(null); setEvalForm({}); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo actualizar la evaluación.')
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
        <Scale className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Requisitos legales</h1>
          <p className="text-xs text-gray-400">ISO 14001 §6.1.3 · ISO 45001 §9.1.2 · ISO 27001 · RGPD — Evaluación de cumplimiento</p>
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

      {/* Selector de sistema de gestión (filtra) */}
      <div className="flex items-center gap-2">
        <span className="text-xs text-gray-400 uppercase tracking-wide">Sistema de gestión</span>
        <select className="px-3 py-1.5 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          value={filterSystem} onChange={e => setFilterSystem(e.target.value)}>
          <option value="">Todos</option>
          {Object.entries(SISTEMAS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
        </select>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo requisito legal</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Sistema de gestión
              <select className={inputCls} value={String(form.mgmt_system)} onChange={e => setForm({ ...form, mgmt_system: e.target.value })}>
                {Object.entries(SISTEMAS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Referencia (opcional)
              <input className={inputCls} value={String(form.requirement_ref)} onChange={e => setForm({ ...form, requirement_ref: e.target.value })} placeholder="Autogenerada si se deja vacía" />
            </label>
            <label className="text-xs text-gray-400">Título *
              <input className={inputCls} value={String(form.title)} onChange={e => setForm({ ...form, title: e.target.value })} placeholder="Ej. Gestión de residuos peligrosos" />
            </label>
            <label className="text-xs text-gray-400">Fuente legal
              <input className={inputCls} value={String(form.legal_source)} onChange={e => setForm({ ...form, legal_source: e.target.value })} placeholder="Ej. Ley 7/2022, RGPD art. 30" />
            </label>
            <label className="text-xs text-gray-400">Área de alcance
              <input className={inputCls} value={String(form.scope_area)} onChange={e => setForm({ ...form, scope_area: e.target.value })} placeholder="Ej. Planta de Igualada" />
            </label>
            <label className="text-xs text-gray-400">Estado de cumplimiento
              <select className={inputCls} value={String(form.compliance_status)} onChange={e => setForm({ ...form, compliance_status: e.target.value })}>
                {Object.entries(COMPLIANCE).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Aplicabilidad
              <textarea className={inputCls} rows={2} value={String(form.applicability)} onChange={e => setForm({ ...form, applicability: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Última evaluación
              <input type="date" className={inputCls} value={String(form.last_evaluation_date)} onChange={e => setForm({ ...form, last_evaluation_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Próxima revisión
              <input type="date" className={inputCls} value={String(form.next_review_date)} onChange={e => setForm({ ...form, next_review_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Evidencia
              <textarea className={inputCls} rows={2} value={String(form.evidence)} onChange={e => setForm({ ...form, evidence: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Acción de cierre de brecha (gap)
              <textarea className={inputCls} rows={2} value={String(form.gap_action)} onChange={e => setForm({ ...form, gap_action: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !String(form.title).trim()}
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
            <Inbox size={32} className="opacity-40" /> Sin requisitos legales todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Sistema</th>
                <th className="text-left px-3 py-2">Ref</th>
                <th className="text-left px-3 py-2">Título</th>
                <th className="text-left px-3 py-2">Fuente legal</th>
                <th className="text-center px-3 py-2">Cumplimiento</th>
                <th className="text-left px-3 py-2">Próx. revisión</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-300">{SISTEMAS[String(r.mgmt_system)] || r.mgmt_system || '—'}</td>
                    <td className="px-3 py-2 font-mono text-gray-200">{r.requirement_ref || '—'}</td>
                    <td className="px-3 py-2 text-gray-200 font-medium">{r.title || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.legal_source || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${complianceClasses(r.compliance_status)}`}>
                        {COMPLIANCE[String(r.compliance_status)] || 'Pendiente'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-gray-300">{r.next_review_date || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {statusLabel(r.status)}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right whitespace-nowrap">
                      <button onClick={() => { setEvalFor(evalFor === r.id ? null : r.id); setEvalForm({ compliance_status: r.compliance_status || 'pending', last_evaluation_date: r.last_evaluation_date ?? '', evidence: r.evidence ?? '' }) }}
                        className="text-[#c8a96e] hover:underline text-xs mr-3">Evaluar</button>
                      {r.status === 'draft' && (
                        <button onClick={() => void approve(r.id)}
                          className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                          <CheckCircle2 size={14} /> Aprobar
                        </button>
                      )}
                    </td>
                  </tr>
                  {evalFor === r.id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={8} className="px-4 py-3">
                        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                          <label className="text-xs text-gray-400">Estado de cumplimiento
                            <select className={inputCls} value={String(evalForm.compliance_status ?? 'pending')} onChange={e => setEvalForm({ ...evalForm, compliance_status: e.target.value })}>
                              {Object.entries(COMPLIANCE).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                            </select>
                          </label>
                          <label className="text-xs text-gray-400">Última evaluación
                            <input type="date" className={inputCls} value={String(evalForm.last_evaluation_date ?? '')} onChange={e => setEvalForm({ ...evalForm, last_evaluation_date: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400">Evidencia
                            <input className={inputCls} value={String(evalForm.evidence ?? '')} onChange={e => setEvalForm({ ...evalForm, evidence: e.target.value })} />
                          </label>
                        </div>
                        <div className="flex justify-end mt-3">
                          <button onClick={() => void submitEval(r.id)} disabled={saving}
                            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                            <Save size={14} /> {saving ? 'Guardando…' : 'Guardar evaluación'}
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
