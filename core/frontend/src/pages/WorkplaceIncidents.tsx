/**
 * WorkplaceIncidents — Accidentes y casi-accidentes laborales + investigación
 * (PRL, ISO 45001 §10.2). Ola PRL (2026-06-08): conecta el backend ya existente
 * (/rrhh/safety/incidents) que estaba huérfano. Lista + alta + investigación inline.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { AlertTriangle, Plus, RefreshCw, X, Save, ClipboardCheck } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface WorkplaceIncident {
  id: string
  incident_code?: string
  incident_date?: string
  incident_type?: string
  severity?: string
  staff_id?: string | null
  staff_name?: string | null
  external_person_name?: string | null
  area?: string
  specific_location?: string | null
  description?: string
  body_part_affected?: string | null
  injury_type?: string | null
  immediate_cause?: string | null
  status?: string
  root_cause?: string | null
  root_cause_category?: string | null
  corrective_actions?: string | null
  preventive_actions?: string | null
  investigated_by?: string | null
  investigation_date?: string | null
  days_lost?: number | null
  created_at?: string
  [k: string]: unknown
}

const INCIDENT_TYPES: Record<string, string> = {
  accident: 'Accidente', near_miss: 'Casi-accidente', first_aid: 'Primeros auxilios',
  medical_treatment: 'Tratamiento médico', lost_time: 'Con baja', fatality: 'Mortal',
  occupational_disease: 'Enfermedad profesional', property_damage: 'Daño material',
}
const SEVERITIES: Record<string, string> = {
  low: 'Leve', medium: 'Media', high: 'Alta', critical: 'Crítica',
}
const STATUSES: Record<string, string> = {
  reported: 'Reportado', investigating: 'En investigación', closed: 'Cerrado',
}
function severityClasses(v?: string): string {
  switch (v) {
    case 'low': return 'bg-green-900/60 text-green-300'
    case 'medium': return 'bg-yellow-900/60 text-yellow-300'
    case 'high': return 'bg-orange-900/60 text-orange-300'
    case 'critical': return 'bg-red-900/60 text-red-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyForm = {
  incident_date: new Date().toISOString().slice(0, 16),
  incident_type: 'near_miss', severity: 'low',
  staff_id: '', external_person_name: '', area: '',
  specific_location: '', description: '',
  body_part_affected: '', injury_type: '', immediate_cause: '',
}

export default function WorkplaceIncidents() {
  const [rows, setRows] = useState<WorkplaceIncident[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [investigateFor, setInvestigateFor] = useState<string | null>(null)
  const [investigateForm, setInvestigateForm] = useState<Record<string, unknown>>({})

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const r = await api.get('/rrhh/safety/incidents')
      const data = r.data
      const list = Array.isArray(data) ? data : ((data as { items?: WorkplaceIncident[] })?.items ?? [])
      setRows(list as WorkplaceIncident[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de RRHH/PRL (nivel 2+).' : 'No se pudieron cargar los accidentes.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        incident_date: form.incident_date,
        incident_type: form.incident_type,
        severity: form.severity,
        staff_id: form.staff_id === '' ? null : form.staff_id,
        external_person_name: form.external_person_name === '' ? null : form.external_person_name,
        area: form.area,
        specific_location: form.specific_location === '' ? null : form.specific_location,
        description: form.description,
        body_part_affected: form.body_part_affected === '' ? null : form.body_part_affected,
        injury_type: form.injury_type === '' ? null : form.injury_type,
        immediate_cause: form.immediate_cause === '' ? null : form.immediate_cause,
      }
      await api.post('/rrhh/safety/incidents', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo registrar el accidente.')
    } finally { setSaving(false) }
  }

  const submitInvestigation = async (id: string) => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {}
      const f = investigateForm
      if (f.status !== undefined && f.status !== '') payload.status = f.status
      if (f.root_cause !== undefined && f.root_cause !== '') payload.root_cause = f.root_cause
      if (f.root_cause_category !== undefined && f.root_cause_category !== '') payload.root_cause_category = f.root_cause_category
      if (f.corrective_actions !== undefined && f.corrective_actions !== '') payload.corrective_actions = f.corrective_actions
      if (f.preventive_actions !== undefined && f.preventive_actions !== '') payload.preventive_actions = f.preventive_actions
      if (f.days_lost !== undefined && f.days_lost !== '') payload.days_lost = Number(f.days_lost)
      await api.put(`/rrhh/safety/incidents/${id}`, payload)
      setInvestigateFor(null); setInvestigateForm({}); await load()
    } catch {
      setError('No se pudo guardar la investigación.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <AlertTriangle className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Accidentes y casi-accidentes</h1>
          <p className="text-xs text-gray-400">ISO 45001 §10.2 · Investigación de incidentes laborales</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Reportar incidente
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Reportar accidente / casi-accidente</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Tipo
              <select className={inputCls} value={String(form.incident_type)} onChange={e => setForm({ ...form, incident_type: e.target.value })}>
                {Object.entries(INCIDENT_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Gravedad
              <select className={inputCls} value={String(form.severity)} onChange={e => setForm({ ...form, severity: e.target.value })}>
                {Object.entries(SEVERITIES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha y hora
              <input type="datetime-local" className={inputCls} value={String(form.incident_date)} onChange={e => setForm({ ...form, incident_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Área
              <input className={inputCls} value={String(form.area)} onChange={e => setForm({ ...form, area: e.target.value })} placeholder="Ej. Almacén de matrices" />
            </label>
            <label className="text-xs text-gray-400">Ubicación específica
              <input className={inputCls} value={String(form.specific_location)} onChange={e => setForm({ ...form, specific_location: e.target.value })} placeholder="Ej. Estantería E-12" />
            </label>
            <label className="text-xs text-gray-400">ID empleado afectado
              <input className={inputCls} value={String(form.staff_id)} onChange={e => setForm({ ...form, staff_id: e.target.value })} placeholder="UUID (opcional)" />
            </label>
            <label className="text-xs text-gray-400">Persona externa (si aplica)
              <input className={inputCls} value={String(form.external_person_name)} onChange={e => setForm({ ...form, external_person_name: e.target.value })} placeholder="Nombre (opcional)" />
            </label>
            <label className="text-xs text-gray-400">Parte del cuerpo afectada
              <input className={inputCls} value={String(form.body_part_affected)} onChange={e => setForm({ ...form, body_part_affected: e.target.value })} placeholder="Opcional" />
            </label>
            <label className="text-xs text-gray-400">Tipo de lesión
              <input className={inputCls} value={String(form.injury_type)} onChange={e => setForm({ ...form, injury_type: e.target.value })} placeholder="Opcional" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Descripción
              <input className={inputCls} value={String(form.description)} onChange={e => setForm({ ...form, description: e.target.value })} placeholder="Qué ocurrió" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Causa inmediata
              <input className={inputCls} value={String(form.immediate_cause)} onChange={e => setForm({ ...form, immediate_cause: e.target.value })} placeholder="Opcional" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Reportar incidente'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin incidentes registrados. Reporta el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Área</th>
                <th className="text-left px-3 py-2">Afectado</th>
                <th className="text-center px-3 py-2">Gravedad</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.incident_code || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{INCIDENT_TYPES[String(r.incident_type)] || r.incident_type}</td>
                    <td className="px-3 py-2 text-gray-300">{r.area || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.staff_name || r.external_person_name || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${severityClasses(r.severity)}`}>
                        {SEVERITIES[String(r.severity)] || r.severity}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-center text-gray-300">{STATUSES[String(r.status)] || r.status || '—'}</td>
                    <td className="px-3 py-2 text-right">
                      <button onClick={() => { setInvestigateFor(investigateFor === r.id ? null : r.id); setInvestigateForm({ status: r.status === 'reported' ? 'investigating' : (r.status || 'investigating'), root_cause: r.root_cause ?? '', root_cause_category: r.root_cause_category ?? '', corrective_actions: r.corrective_actions ?? '', preventive_actions: r.preventive_actions ?? '', days_lost: r.days_lost ?? '' }) }}
                        className="text-[#c8a96e] hover:underline text-xs">Investigación</button>
                    </td>
                  </tr>
                  {investigateFor === r.id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={7} className="px-4 py-3">
                        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                          <label className="text-xs text-gray-400">Estado
                            <select className={inputCls} value={String(investigateForm.status ?? 'investigating')} onChange={e => setInvestigateForm({ ...investigateForm, status: e.target.value })}>
                              {Object.entries(STATUSES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                            </select>
                          </label>
                          <label className="text-xs text-gray-400">Categoría causa raíz
                            <input className={inputCls} value={String(investigateForm.root_cause_category ?? '')} onChange={e => setInvestigateForm({ ...investigateForm, root_cause_category: e.target.value })} placeholder="Ej. Falta de resguardo" />
                          </label>
                          <label className="text-xs text-gray-400">Días perdidos
                            <input type="number" min={0} className={inputCls} value={String(investigateForm.days_lost ?? '')} onChange={e => setInvestigateForm({ ...investigateForm, days_lost: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400 sm:col-span-3">Causa raíz
                            <input className={inputCls} value={String(investigateForm.root_cause ?? '')} onChange={e => setInvestigateForm({ ...investigateForm, root_cause: e.target.value })} placeholder="Análisis (5 porqués / Ishikawa)" />
                          </label>
                          <label className="text-xs text-gray-400 sm:col-span-3">Acciones correctivas
                            <input className={inputCls} value={String(investigateForm.corrective_actions ?? '')} onChange={e => setInvestigateForm({ ...investigateForm, corrective_actions: e.target.value })} />
                          </label>
                          <label className="text-xs text-gray-400 sm:col-span-3">Acciones preventivas
                            <input className={inputCls} value={String(investigateForm.preventive_actions ?? '')} onChange={e => setInvestigateForm({ ...investigateForm, preventive_actions: e.target.value })} />
                          </label>
                        </div>
                        <p className="text-[11px] text-gray-500 mt-2">El investigador y la fecha se registran automáticamente al pasar a «En investigación».</p>
                        <div className="flex justify-end mt-3">
                          <button onClick={() => void submitInvestigation(r.id)} disabled={saving}
                            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                            <Save size={14} /> {saving ? 'Guardando…' : 'Guardar investigación'}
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
