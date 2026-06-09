/**
 * IncidentesSeguridad — Gestión de incidentes de seguridad de la información (ISO 27001 A.5.24–A.5.27).
 * Ola 3A (2026-06-08, gobierno multi-sistema): conecta /api/v1/governance/security-incidents.
 * Registra detección, severidad, contención, erradicación, recuperación y lecciones aprendidas.
 * Fila desplegable para ver/editar las acciones del ciclo de respuesta vía PUT.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldAlert, Plus, RefreshCw, X, Save, Check, ClipboardList, ChevronDown, ChevronRight } from 'lucide-react'
import { api } from '../api/common/httpClient'

const base = '/governance/security-incidents'

const SEVERITIES: Record<string, string> = {
  low: 'Baja',
  medium: 'Media',
  high: 'Alta',
  critical: 'Crítica',
}

function severityClasses(s?: string): string {
  switch (s) {
    case 'critical': return 'bg-red-900/60 text-red-300'
    case 'high': return 'bg-orange-900/60 text-orange-300'
    case 'medium': return 'bg-amber-900/50 text-amber-300'
    default: return 'bg-gray-700/60 text-gray-300'
  }
}

const INCIDENT_STATUSES: Record<string, string> = {
  open: 'Abierto',
  contained: 'Contenido',
  resolved: 'Resuelto',
  closed: 'Cerrado',
}

const STATUSES: Record<string, string> = {
  draft: 'Borrador',
  approved: 'Aprobado',
  closed: 'Cerrado',
}

function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

interface IncidentRow {
  id: string
  incident_ref?: string
  detected_at?: string
  category?: string
  severity?: string
  affected_assets?: string
  description?: string
  impact?: string
  detection_source?: string
  containment_actions?: string
  eradication_actions?: string
  recovery_actions?: string
  root_cause?: string
  lessons_learned?: string
  reported_to_authority?: boolean
  is_data_breach?: boolean
  incident_status?: string
  status?: string
  [k: string]: unknown
}

const emptyForm = {
  incident_ref: '',
  detected_at: '',
  category: '',
  severity: 'medium',
  affected_assets: '',
  description: '',
  impact: '',
  detection_source: '',
  containment_actions: '',
  eradication_actions: '',
  recovery_actions: '',
  root_cause: '',
  lessons_learned: '',
  reported_to_authority: false,
  is_data_breach: false,
  incident_status: 'open',
}

export default function IncidentesSeguridad() {
  const [rows, setRows] = useState<IncidentRow[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [expanded, setExpanded] = useState<string | null>(null)
  const [detailForm, setDetailForm] = useState<Record<string, unknown>>({})
  const [detailLoading, setDetailLoading] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const { data } = await api.get(base)
      const list = Array.isArray(data) ? data : ((data as { items?: IncidentRow[] })?.items ?? [])
      setRows(list as IncidentRow[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudieron cargar los incidentes de seguridad.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = { ...form }
      if (!String(payload.incident_ref).trim()) delete payload.incident_ref
      await api.post(base, payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudo crear el incidente.')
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

  const toggleDetail = async (id: string) => {
    if (expanded === id) { setExpanded(null); return }
    setExpanded(id); setDetailLoading(true); setError(null)
    try {
      const { data } = await api.get(`${base}/${id}`)
      const d = (data ?? {}) as IncidentRow
      setDetailForm({
        incident_status: d.incident_status ?? 'open',
        containment_actions: d.containment_actions ?? '',
        eradication_actions: d.eradication_actions ?? '',
        recovery_actions: d.recovery_actions ?? '',
        root_cause: d.root_cause ?? '',
        lessons_learned: d.lessons_learned ?? '',
      })
    } catch {
      const r = rows.find(x => x.id === id)
      setDetailForm({
        incident_status: r?.incident_status ?? 'open',
        containment_actions: r?.containment_actions ?? '',
        eradication_actions: r?.eradication_actions ?? '',
        recovery_actions: r?.recovery_actions ?? '',
        root_cause: r?.root_cause ?? '',
        lessons_learned: r?.lessons_learned ?? '',
      })
    } finally { setDetailLoading(false) }
  }

  const saveDetail = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.put(`${base}/${id}`, { ...detailForm })
      setExpanded(null); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso (nivel 2+).' : 'No se pudieron guardar las acciones.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Incidentes de seguridad de la información</h1>
          <p className="text-xs text-gray-400">ISO 27001 A.5.24–A.5.27 · Gestión del ciclo de respuesta a incidentes</p>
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

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo incidente de seguridad</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Referencia
              <input className={inputCls} value={String(form.incident_ref)} onChange={e => setForm({ ...form, incident_ref: e.target.value })} placeholder="(autogenera si vacío)" />
            </label>
            <label className="text-xs text-gray-400">Detectado *
              <input type="datetime-local" className={inputCls} value={String(form.detected_at)} onChange={e => setForm({ ...form, detected_at: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Categoría
              <input className={inputCls} value={String(form.category)} onChange={e => setForm({ ...form, category: e.target.value })} placeholder="malware / phishing / acceso_no_autorizado / perdida_datos / dos / fisico / otro" />
            </label>
            <label className="text-xs text-gray-400">Severidad
              <select className={inputCls} value={String(form.severity)} onChange={e => setForm({ ...form, severity: e.target.value })}>
                {Object.entries(SEVERITIES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Origen de detección
              <input className={inputCls} value={String(form.detection_source)} onChange={e => setForm({ ...form, detection_source: e.target.value })} placeholder="Ej. SIEM / usuario / proveedor" />
            </label>
            <label className="text-xs text-gray-400">Estado del incidente
              <select className={inputCls} value={String(form.incident_status)} onChange={e => setForm({ ...form, incident_status: e.target.value })}>
                {Object.entries(INCIDENT_STATUSES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Activos afectados
              <textarea rows={2} className={inputCls} value={String(form.affected_assets)} onChange={e => setForm({ ...form, affected_assets: e.target.value })} placeholder="Sistemas, datos o equipos afectados" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Descripción *
              <textarea rows={2} className={inputCls} value={String(form.description)} onChange={e => setForm({ ...form, description: e.target.value })} placeholder="Qué ocurrió" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Impacto
              <textarea rows={2} className={inputCls} value={String(form.impact)} onChange={e => setForm({ ...form, impact: e.target.value })} placeholder="Consecuencias en confidencialidad, integridad o disponibilidad" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Acciones de contención
              <textarea rows={2} className={inputCls} value={String(form.containment_actions)} onChange={e => setForm({ ...form, containment_actions: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Acciones de erradicación
              <textarea rows={2} className={inputCls} value={String(form.eradication_actions)} onChange={e => setForm({ ...form, eradication_actions: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Acciones de recuperación
              <textarea rows={2} className={inputCls} value={String(form.recovery_actions)} onChange={e => setForm({ ...form, recovery_actions: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Causa raíz
              <textarea rows={2} className={inputCls} value={String(form.root_cause)} onChange={e => setForm({ ...form, root_cause: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Lecciones aprendidas
              <textarea rows={2} className={inputCls} value={String(form.lessons_learned)} onChange={e => setForm({ ...form, lessons_learned: e.target.value })} />
            </label>
            <label className="flex items-center gap-2 text-xs text-gray-300">
              <input type="checkbox" className="accent-[#c8a96e]" checked={Boolean(form.reported_to_authority)} onChange={e => setForm({ ...form, reported_to_authority: e.target.checked })} />
              Notificado a la autoridad
            </label>
            <label className="flex items-center gap-2 text-xs text-gray-300">
              <input type="checkbox" className="accent-[#c8a96e]" checked={Boolean(form.is_data_breach)} onChange={e => setForm({ ...form, is_data_breach: e.target.checked })} />
              Es brecha de datos
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving || !String(form.detected_at).trim() || !String(form.description).trim()}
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
            <ClipboardList size={32} className="opacity-40" /> Sin incidentes de seguridad todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="w-6 px-2 py-2"></th>
                <th className="text-left px-3 py-2">Ref</th>
                <th className="text-left px-3 py-2">Detectado</th>
                <th className="text-left px-3 py-2">Categoría</th>
                <th className="text-center px-3 py-2">Severidad</th>
                <th className="text-center px-3 py-2">Estado incidente</th>
                <th className="text-center px-3 py-2">¿Brecha datos?</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-2 py-2 text-center">
                      <button onClick={() => void toggleDetail(r.id)} className="text-gray-400 hover:text-[#c8a96e]">
                        {expanded === r.id ? <ChevronDown size={16} /> : <ChevronRight size={16} />}
                      </button>
                    </td>
                    <td className="px-3 py-2 font-mono text-gray-200">{r.incident_ref || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.detected_at ? String(r.detected_at).replace('T', ' ').slice(0, 16) : '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.category || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${severityClasses(r.severity)}`}>
                        {SEVERITIES[String(r.severity)] || r.severity || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-center text-gray-300">{INCIDENT_STATUSES[String(r.incident_status)] || r.incident_status || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      {r.is_data_breach
                        ? <span className="inline-flex px-2 py-0.5 rounded-full text-xs font-medium bg-red-900/60 text-red-300">Sí</span>
                        : <span className="text-gray-500 text-xs">No</span>}
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUSES[String(r.status)] || 'Borrador'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      {r.status === 'draft' && (
                        <button onClick={() => void approve(r.id)}
                          className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                          <Check size={13} /> Aprobar
                        </button>
                      )}
                    </td>
                  </tr>
                  {expanded === r.id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={9} className="px-4 py-3">
                        {detailLoading ? (
                          <div className="py-4 text-center text-gray-400 text-sm">Cargando detalle…</div>
                        ) : (
                          <>
                            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                              <label className="text-xs text-gray-400">Estado del incidente
                                <select className={inputCls} value={String(detailForm.incident_status ?? 'open')} onChange={e => setDetailForm({ ...detailForm, incident_status: e.target.value })}>
                                  {Object.entries(INCIDENT_STATUSES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                                </select>
                              </label>
                              <label className="text-xs text-gray-400 sm:col-span-3">Acciones de contención
                                <textarea rows={2} className={inputCls} value={String(detailForm.containment_actions ?? '')} onChange={e => setDetailForm({ ...detailForm, containment_actions: e.target.value })} />
                              </label>
                              <label className="text-xs text-gray-400 sm:col-span-3">Acciones de erradicación
                                <textarea rows={2} className={inputCls} value={String(detailForm.eradication_actions ?? '')} onChange={e => setDetailForm({ ...detailForm, eradication_actions: e.target.value })} />
                              </label>
                              <label className="text-xs text-gray-400 sm:col-span-3">Acciones de recuperación
                                <textarea rows={2} className={inputCls} value={String(detailForm.recovery_actions ?? '')} onChange={e => setDetailForm({ ...detailForm, recovery_actions: e.target.value })} />
                              </label>
                              <label className="text-xs text-gray-400 sm:col-span-3">Causa raíz
                                <textarea rows={2} className={inputCls} value={String(detailForm.root_cause ?? '')} onChange={e => setDetailForm({ ...detailForm, root_cause: e.target.value })} />
                              </label>
                              <label className="text-xs text-gray-400 sm:col-span-3">Lecciones aprendidas
                                <textarea rows={2} className={inputCls} value={String(detailForm.lessons_learned ?? '')} onChange={e => setDetailForm({ ...detailForm, lessons_learned: e.target.value })} />
                              </label>
                            </div>
                            <div className="flex justify-end mt-3">
                              <button onClick={() => void saveDetail(r.id)} disabled={saving}
                                className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                                <Save size={14} /> {saving ? 'Guardando…' : 'Guardar acciones'}
                              </button>
                            </div>
                          </>
                        )}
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
