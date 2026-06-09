/**
 * DataBreachRegister — Registro de Brechas de Datos.
 * RGPD art.33-34. Ola 2 (2026-06-08): conecta el backend ya existente
 * (/api/v1/compliance/data-breaches). Lista + alta + aprobar + notificar AEPD/interesados.
 * Incluye semáforo 72h. Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { ShieldAlert, Plus, RefreshCw, X, Save, ClipboardCheck, CheckCircle2, Bell, Users } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface DataBreach {
  id: string
  breach_ref?: string
  detected_at?: string
  description?: string
  breach_type?: string
  affected_data?: string
  affected_count?: number | null
  risk_level?: string
  containment_measures?: string | null
  notified_aepd?: boolean
  notified_aepd_at?: string | null
  notified_subjects?: boolean
  within_72h?: number | boolean
  breach_state?: string
  status?: string
  created_at?: string
  [k: string]: unknown
}

const BASE = '/compliance/data-breaches'

const BREACH_TYPES: Record<string, string> = {
  confidencialidad: 'Confidencialidad', integridad: 'Integridad',
  disponibilidad: 'Disponibilidad', mixta: 'Mixta',
}
const RISK_LEVELS: Record<string, string> = { bajo: 'Bajo', medio: 'Medio', alto: 'Alto' }
const STATUS: Record<string, string> = { draft: 'Borrador', approved: 'Aprobada', closed: 'Cerrada' }
function riskClasses(v?: string): string {
  switch (v) {
    case 'bajo': return 'bg-green-900/60 text-green-300'
    case 'medio': return 'bg-yellow-900/60 text-yellow-300'
    case 'alto': return 'bg-red-900/60 text-red-300'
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

/** Semáforo 72h: horas transcurridas desde detección hasta notificación AEPD (o ahora). */
function deadline72(r: DataBreach): { label: string; cls: string } {
  if (!r.detected_at) return { label: '—', cls: 'bg-gray-700/60 text-gray-300' }
  if (r.notified_aepd && r.notified_aepd_at) {
    const within = r.within_72h === 1 || r.within_72h === true
    return within
      ? { label: 'Notificada (≤72h)', cls: 'bg-green-900/60 text-green-300' }
      : { label: 'Notificada (>72h)', cls: 'bg-red-900/60 text-red-300' }
  }
  const detected = new Date(r.detected_at).getTime()
  const hours = (Date.now() - detected) / 3_600_000
  const remaining = 72 - hours
  if (remaining <= 0) return { label: 'VENCIDO >72h', cls: 'bg-red-900/70 text-red-200 font-semibold' }
  if (remaining <= 24) return { label: `${Math.floor(remaining)}h restantes`, cls: 'bg-yellow-900/60 text-yellow-300' }
  return { label: `${Math.floor(remaining)}h restantes`, cls: 'bg-green-900/60 text-green-300' }
}

const emptyForm = {
  detected_at: new Date().toISOString().slice(0, 16),
  description: '', breach_type: 'confidencialidad', affected_data: '',
  affected_count: '', risk_level: 'medio', containment_measures: '',
}

export default function DataBreachRegister() {
  const [rows, setRows] = useState<DataBreach[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get(BASE)
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: DataBreach[] })?.items ?? [])
      setRows(list as DataBreach[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Seguridad (nivel 5+).' : 'No se pudo cargar el registro de brechas.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        affected_count: form.affected_count === '' ? null : Number(form.affected_count),
        containment_measures: form.containment_measures === '' ? null : form.containment_measures,
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo registrar la brecha.')
    } finally { setSaving(false) }
  }

  const action = async (id: string, path: string, errMsg: string) => {
    setError(null)
    try {
      await api.post(`${BASE}/${id}/${path}`, {})
      await load()
    } catch {
      setError(errMsg)
    }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Registro de Brechas de Datos</h1>
          <p className="text-xs text-gray-400">RGPD art.33-34 · Notificación a la AEPD en 72h</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva brecha
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Registrar nueva brecha</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <label className="text-xs text-gray-400">Fecha/hora de detección
              <input type="datetime-local" className={inputCls} value={String(form.detected_at)} onChange={e => setForm({ ...form, detected_at: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Tipo de brecha
              <select className={inputCls} value={String(form.breach_type)} onChange={e => setForm({ ...form, breach_type: e.target.value })}>
                {Object.entries(BREACH_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Descripción
              <textarea className={inputCls} rows={2} value={String(form.description)} onChange={e => setForm({ ...form, description: e.target.value })} placeholder="Qué ocurrió y cómo se detectó" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Datos afectados
              <textarea className={inputCls} rows={2} value={String(form.affected_data)} onChange={e => setForm({ ...form, affected_data: e.target.value })} placeholder="Categorías de datos comprometidos" />
            </label>
            <label className="text-xs text-gray-400">Nº de afectados
              <input type="number" className={inputCls} value={String(form.affected_count)} onChange={e => setForm({ ...form, affected_count: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Nivel de riesgo
              <select className={inputCls} value={String(form.risk_level)} onChange={e => setForm({ ...form, risk_level: e.target.value })}>
                {Object.entries(RISK_LEVELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Medidas de contención
              <textarea className={inputCls} rows={2} value={String(form.containment_measures)} onChange={e => setForm({ ...form, containment_measures: e.target.value })} placeholder="Acciones tomadas para contener la brecha" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar brecha'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin brechas registradas. Esperamos que siga así.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Ref.</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-center px-3 py-2">Riesgo</th>
                <th className="text-center px-3 py-2">Plazo 72h</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => {
                const sem = deadline72(r)
                return (
                  <Fragment key={r.id}>
                    <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                      <td className="px-3 py-2 font-mono text-gray-200">{r.breach_ref || '—'}</td>
                      <td className="px-3 py-2 text-gray-300">{BREACH_TYPES[String(r.breach_type)] || r.breach_type || '—'}</td>
                      <td className="px-3 py-2 text-center">
                        <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${riskClasses(r.risk_level)}`}>
                          {RISK_LEVELS[String(r.risk_level)] || r.risk_level || '—'}
                        </span>
                      </td>
                      <td className="px-3 py-2 text-center">
                        <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${sem.cls}`}>{sem.label}</span>
                      </td>
                      <td className="px-3 py-2 text-center">
                        <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                          {STATUS[String(r.status)] || 'Borrador'}
                        </span>
                      </td>
                      <td className="px-3 py-2 text-right">
                        <div className="inline-flex items-center gap-3">
                          {!r.notified_aepd && (
                            <button onClick={() => void action(r.id, 'notify-aepd', 'No se pudo notificar a la AEPD.')}
                              className="inline-flex items-center gap-1 text-yellow-300 hover:underline text-xs" title="Notificar a la AEPD">
                              <Bell size={14} /> AEPD
                            </button>
                          )}
                          {!r.notified_subjects && (
                            <button onClick={() => void action(r.id, 'notify-subjects', 'No se pudo notificar a los interesados.')}
                              className="inline-flex items-center gap-1 text-blue-300 hover:underline text-xs" title="Notificar a los interesados">
                              <Users size={14} /> Interesados
                            </button>
                          )}
                          {r.status !== 'approved' && r.status !== 'closed' && (
                            <button onClick={() => void action(r.id, 'approve', 'No se pudo aprobar la brecha.')}
                              className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                              <CheckCircle2 size={14} /> Aprobar
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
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
