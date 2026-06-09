/**
 * ProcessorAgreements — Contratos de Encargado de Tratamiento (DPA).
 * RGPD art.28. Ola 2 (2026-06-08): conecta el backend ya existente
 * (/api/v1/compliance/processor-agreements). Lista + alta + aprobar.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { FileSignature, Plus, RefreshCw, X, Save, ClipboardCheck, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface ProcessorAgreement {
  id: string
  dpa_ref?: string
  processor_name?: string
  processor_country?: string | null
  subject_matter?: string
  data_processed?: string
  processing_duration?: string
  subprocessors?: string | null
  guarantees?: string
  intl_transfer?: boolean
  transfer_safeguard?: string | null
  signed_date?: string | null
  expiry_date?: string | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

const BASE = '/compliance/processor-agreements'

const STATUS: Record<string, string> = { draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado' }
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyForm = {
  processor_name: '', processor_country: '', subject_matter: '', data_processed: '',
  processing_duration: '', subprocessors: '', guarantees: '', intl_transfer: false,
  transfer_safeguard: '', signed_date: '', expiry_date: '',
}

export default function ProcessorAgreements() {
  const [rows, setRows] = useState<ProcessorAgreement[]>([])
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
      const list = Array.isArray(data) ? data : ((data as { items?: ProcessorAgreement[] })?.items ?? [])
      setRows(list as ProcessorAgreement[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Compliance (nivel 4+).' : 'No se pudieron cargar los contratos.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        processor_country: form.processor_country === '' ? null : form.processor_country,
        subprocessors: form.subprocessors === '' ? null : form.subprocessors,
        transfer_safeguard: form.transfer_safeguard === '' ? null : form.transfer_safeguard,
        signed_date: form.signed_date === '' ? null : form.signed_date,
        expiry_date: form.expiry_date === '' ? null : form.expiry_date,
        intl_transfer: Boolean(form.intl_transfer),
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear el contrato de encargado.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setError(null)
    try {
      await api.post(`${BASE}/${id}/approve`, {})
      await load()
    } catch {
      setError('No se pudo aprobar el contrato.')
    }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <FileSignature className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Contratos de Encargado (DPA)</h1>
          <p className="text-xs text-gray-400">RGPD art.28 · Contratos con encargados del tratamiento</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo contrato
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo contrato de encargado</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <label className="text-xs text-gray-400">Nombre del encargado
              <input className={inputCls} value={String(form.processor_name)} onChange={e => setForm({ ...form, processor_name: e.target.value })} placeholder="Ej. Proveedor cloud SL" />
            </label>
            <label className="text-xs text-gray-400">País del encargado
              <input className={inputCls} value={String(form.processor_country)} onChange={e => setForm({ ...form, processor_country: e.target.value })} placeholder="Ej. España" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Objeto del contrato
              <textarea className={inputCls} rows={2} value={String(form.subject_matter)} onChange={e => setForm({ ...form, subject_matter: e.target.value })} placeholder="Servicio prestado por el encargado" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Datos tratados
              <textarea className={inputCls} rows={2} value={String(form.data_processed)} onChange={e => setForm({ ...form, data_processed: e.target.value })} placeholder="Categorías de datos tratados" />
            </label>
            <label className="text-xs text-gray-400">Duración del tratamiento
              <input className={inputCls} value={String(form.processing_duration)} onChange={e => setForm({ ...form, processing_duration: e.target.value })} placeholder="Ej. Vigencia del contrato" />
            </label>
            <label className="text-xs text-gray-400">Subencargados
              <input className={inputCls} value={String(form.subprocessors)} onChange={e => setForm({ ...form, subprocessors: e.target.value })} placeholder="Ej. CDN, backup externo" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Garantías ofrecidas
              <textarea className={inputCls} rows={2} value={String(form.guarantees)} onChange={e => setForm({ ...form, guarantees: e.target.value })} placeholder="Medidas técnicas y organizativas garantizadas" />
            </label>
            <label className="text-xs text-gray-400">Salvaguarda de transferencia
              <input className={inputCls} value={String(form.transfer_safeguard)} onChange={e => setForm({ ...form, transfer_safeguard: e.target.value })} placeholder="Ej. Cláusulas tipo (SCC)" />
            </label>
            <label className="flex items-center gap-2 text-xs text-gray-300 mt-5">
              <input type="checkbox" checked={Boolean(form.intl_transfer)} onChange={e => setForm({ ...form, intl_transfer: e.target.checked })} />
              Transferencia internacional
            </label>
            <label className="text-xs text-gray-400">Fecha de firma
              <input type="date" className={inputCls} value={String(form.signed_date)} onChange={e => setForm({ ...form, signed_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Fecha de expiración
              <input type="date" className={inputCls} value={String(form.expiry_date)} onChange={e => setForm({ ...form, expiry_date: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear contrato'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin contratos de encargado todavía. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Ref.</th>
                <th className="text-left px-3 py-2">Encargado</th>
                <th className="text-left px-3 py-2">País</th>
                <th className="text-left px-3 py-2">Expira</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.dpa_ref || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.processor_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.processor_country || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.expiry_date || '—'}</td>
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
