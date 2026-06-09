/**
 * ProcessingActivitiesRegister — RAT (Registro de Actividades de Tratamiento).
 * RGPD art.30. Ola 2 (2026-06-08): conecta el backend ya existente
 * (/api/v1/compliance/processing-activities). Lista + alta + aprobar.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { FileText, Plus, RefreshCw, X, Save, ClipboardCheck, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface ProcessingActivity {
  id: string
  activity_code?: string
  activity_name?: string
  purpose?: string
  legal_basis?: string
  data_subject_cats?: string
  data_categories?: string
  special_categories?: boolean
  recipients?: string | null
  intl_transfers?: boolean
  retention_period?: string
  security_measures?: string
  controller_name?: string
  dpo_contact?: string | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

const BASE = '/compliance/processing-activities'

const LEGAL_BASIS: Record<string, string> = {
  consentimiento: 'Consentimiento',
  contrato: 'Contrato',
  obligacion_legal: 'Obligación legal',
  interes_vital: 'Interés vital',
  interes_publico: 'Interés público',
  interes_legitimo: 'Interés legítimo',
}
const STATUS: Record<string, string> = {
  draft: 'Borrador', approved: 'Aprobada', closed: 'Cerrada',
}
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyForm = {
  activity_name: '', purpose: '', legal_basis: 'consentimiento',
  data_subject_cats: '', data_categories: '', special_categories: false,
  recipients: '', intl_transfers: false, retention_period: '',
  security_measures: '', controller_name: '', dpo_contact: '',
}

export default function ProcessingActivitiesRegister() {
  const [rows, setRows] = useState<ProcessingActivity[]>([])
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
      const list = Array.isArray(data) ? data : ((data as { items?: ProcessingActivity[] })?.items ?? [])
      setRows(list as ProcessingActivity[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Compliance (nivel 4+).' : 'No se pudo cargar el RAT.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        recipients: form.recipients === '' ? null : form.recipients,
        dpo_contact: form.dpo_contact === '' ? null : form.dpo_contact,
        special_categories: Boolean(form.special_categories),
        intl_transfers: Boolean(form.intl_transfers),
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear la actividad de tratamiento.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setError(null)
    try {
      await api.post(`${BASE}/${id}/approve`, {})
      await load()
    } catch {
      setError('No se pudo aprobar la actividad.')
    }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <FileText className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Registro de Actividades de Tratamiento (RAT)</h1>
          <p className="text-xs text-gray-400">RGPD art.30 · Registro de tratamientos de datos personales</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva actividad
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva actividad de tratamiento</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <label className="text-xs text-gray-400">Nombre de la actividad
              <input className={inputCls} value={String(form.activity_name)} onChange={e => setForm({ ...form, activity_name: e.target.value })} placeholder="Ej. Gestión de nóminas" />
            </label>
            <label className="text-xs text-gray-400">Base jurídica
              <select className={inputCls} value={String(form.legal_basis)} onChange={e => setForm({ ...form, legal_basis: e.target.value })}>
                {Object.entries(LEGAL_BASIS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Finalidad del tratamiento
              <textarea className={inputCls} rows={2} value={String(form.purpose)} onChange={e => setForm({ ...form, purpose: e.target.value })} placeholder="Para qué se tratan los datos" />
            </label>
            <label className="text-xs text-gray-400">Categorías de interesados
              <input className={inputCls} value={String(form.data_subject_cats)} onChange={e => setForm({ ...form, data_subject_cats: e.target.value })} placeholder="Ej. Empleados, candidatos" />
            </label>
            <label className="text-xs text-gray-400">Categorías de datos
              <input className={inputCls} value={String(form.data_categories)} onChange={e => setForm({ ...form, data_categories: e.target.value })} placeholder="Ej. Identificativos, económicos" />
            </label>
            <label className="text-xs text-gray-400">Destinatarios
              <input className={inputCls} value={String(form.recipients)} onChange={e => setForm({ ...form, recipients: e.target.value })} placeholder="Ej. Seguridad Social, banco" />
            </label>
            <label className="text-xs text-gray-400">Periodo de conservación
              <input className={inputCls} value={String(form.retention_period)} onChange={e => setForm({ ...form, retention_period: e.target.value })} placeholder="Ej. 5 años tras baja" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Medidas de seguridad
              <textarea className={inputCls} rows={2} value={String(form.security_measures)} onChange={e => setForm({ ...form, security_measures: e.target.value })} placeholder="Cifrado, control de acceso, etc." />
            </label>
            <label className="text-xs text-gray-400">Responsable del tratamiento
              <input className={inputCls} value={String(form.controller_name)} onChange={e => setForm({ ...form, controller_name: e.target.value })} placeholder="Razón social del responsable" />
            </label>
            <label className="text-xs text-gray-400">Contacto DPO
              <input className={inputCls} value={String(form.dpo_contact)} onChange={e => setForm({ ...form, dpo_contact: e.target.value })} placeholder="dpo@empresa.es" />
            </label>
            <label className="flex items-center gap-2 text-xs text-gray-300 mt-1">
              <input type="checkbox" checked={Boolean(form.special_categories)} onChange={e => setForm({ ...form, special_categories: e.target.checked })} />
              Categorías especiales (art.9)
            </label>
            <label className="flex items-center gap-2 text-xs text-gray-300 mt-1">
              <input type="checkbox" checked={Boolean(form.intl_transfers)} onChange={e => setForm({ ...form, intl_transfers: e.target.checked })} />
              Transferencias internacionales
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear actividad'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin actividades registradas todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-left px-3 py-2">Actividad</th>
                <th className="text-left px-3 py-2">Base jurídica</th>
                <th className="text-left px-3 py-2">Responsable</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.activity_code || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.activity_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{LEGAL_BASIS[String(r.legal_basis)] || r.legal_basis || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.controller_name || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUS[String(r.status)] || 'Borrador'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      {r.status !== 'approved' && r.status !== 'closed' && (
                        <button onClick={() => void approve(r.id)}
                          className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                          <CheckCircle2 size={14} /> Aprobar
                        </button>
                      )}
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
