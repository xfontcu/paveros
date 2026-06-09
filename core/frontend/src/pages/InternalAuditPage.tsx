/**
 * InternalAuditPage — Auditoria Interna (ISO 9001 9.2).
 * Ola 2 (2026-06-08): conecta el backend /api/v1/sgc/internal-audits.
 * Alta de auditoria interna + aprobacion (status draft -> approved).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback } from 'react'
import { ShieldCheck, Plus, RefreshCw, X, Save, ClipboardCheck, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

const BASE = '/sgc/internal-audits'

interface InternalAudit {
  id: string
  audit_ref?: string
  standard_code?: string
  area?: string
  auditor_id?: string | null
  auditee_id?: string | null
  audit_date?: string
  result?: string | null
  summary?: string | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

const STATUS: Record<string, string> = { draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado' }
const RESULTS: Record<string, string> = { conforme: 'Conforme', no_conforme: 'No conforme', observaciones: 'Observaciones' }
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}
function resultClasses(r?: string | null): string {
  switch (r) {
    case 'conforme': return 'bg-green-900/60 text-green-300'
    case 'no_conforme': return 'bg-red-900/60 text-red-300'
    case 'observaciones': return 'bg-yellow-900/60 text-yellow-300'
    default: return 'bg-gray-700/40 text-gray-400'
  }
}

const emptyForm = () => ({
  audit_ref: '', standard_code: 'IATF 16949', area: '',
  auditor_id: '', auditee_id: '',
  audit_date: new Date().toISOString().slice(0, 10),
  result: '', summary: '',
})

export default function InternalAuditPage() {
  const [rows, setRows] = useState<InternalAudit[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>(emptyForm())
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get(BASE)
      const data = res.data
      const list = Array.isArray(data) ? data : (data?.items ?? [])
      setRows(list as InternalAudit[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudieron cargar las auditorias internas.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        audit_ref: form.audit_ref,
        standard_code: form.standard_code || null,
        area: form.area,
        auditor_id: form.auditor_id || null,
        auditee_id: form.auditee_id || null,
        audit_date: form.audit_date,
        result: form.result || null,
        summary: form.summary || null,
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm(emptyForm()); await load()
    } catch {
      setError('No se pudo crear la auditoria interna.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`${BASE}/${id}/approve`, {})
      await load()
    } catch {
      setError('No se pudo aprobar la auditoria.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      <div className="flex items-center gap-3">
        <ShieldCheck className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Auditorias Internas</h1>
          <p className="text-xs text-gray-400">ISO 9001 §9.2 · Auditorias internas del SGC</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva auditoria
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva auditoria interna</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Referencia
              <input className={inputCls} value={String(form.audit_ref)} onChange={e => setForm({ ...form, audit_ref: e.target.value })} placeholder="Ej. AI-2026-001" />
            </label>
            <label className="text-xs text-gray-400">Norma
              <input className={inputCls} value={String(form.standard_code)} onChange={e => setForm({ ...form, standard_code: e.target.value })} placeholder="IATF 16949" />
            </label>
            <label className="text-xs text-gray-400">Fecha
              <input type="date" className={inputCls} value={String(form.audit_date)} onChange={e => setForm({ ...form, audit_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Area
              <input className={inputCls} value={String(form.area)} onChange={e => setForm({ ...form, area: e.target.value })} placeholder="Ej. Diseño de troqueles" />
            </label>
            <label className="text-xs text-gray-400">Auditor (UUID)
              <input className={inputCls} value={String(form.auditor_id)} onChange={e => setForm({ ...form, auditor_id: e.target.value })} placeholder="opcional" />
            </label>
            <label className="text-xs text-gray-400">Auditado (UUID)
              <input className={inputCls} value={String(form.auditee_id)} onChange={e => setForm({ ...form, auditee_id: e.target.value })} placeholder="opcional" />
            </label>
            <label className="text-xs text-gray-400">Resultado
              <select className={inputCls} value={String(form.result)} onChange={e => setForm({ ...form, result: e.target.value })}>
                <option value="">— Sin determinar —</option>
                {Object.entries(RESULTS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Resumen
              <textarea className={inputCls} rows={3} value={String(form.summary)} onChange={e => setForm({ ...form, summary: e.target.value })} placeholder="Hallazgos, conclusiones, no conformidades..." />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear auditoria'}
            </button>
          </div>
        </div>
      )}

      <div className="rounded-xl border border-gray-700 bg-gray-800/50 overflow-hidden">
        {loading ? (
          <div className="py-12 text-center text-gray-400 text-sm">Cargando…</div>
        ) : rows.length === 0 ? (
          <div className="py-12 text-center text-gray-400 text-sm flex flex-col items-center gap-2">
            <ClipboardCheck size={32} className="opacity-40" /> Sin auditorias internas todavia. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Referencia</th>
                <th className="text-left px-3 py-2">Area</th>
                <th className="text-left px-3 py-2">Norma</th>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-center px-3 py-2">Resultado</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <tr key={r.id} className="border-t border-gray-700/40 hover:bg-gray-700/20">
                  <td className="px-3 py-2 font-mono text-gray-200">{r.audit_ref || '—'}</td>
                  <td className="px-3 py-2 text-gray-300">{r.area || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.standard_code || '—'}</td>
                  <td className="px-3 py-2 text-gray-400">{r.audit_date || '—'}</td>
                  <td className="px-3 py-2 text-center">
                    <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${resultClasses(r.result)}`}>
                      {r.result ? (RESULTS[String(r.result)] || r.result) : '—'}
                    </span>
                  </td>
                  <td className="px-3 py-2 text-center">
                    <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                      {STATUS[String(r.status)] || 'Borrador'}
                    </span>
                  </td>
                  <td className="px-3 py-2 text-right">
                    {r.status !== 'approved' && r.status !== 'closed' && (
                      <button onClick={() => void approve(r.id)} disabled={saving}
                        className="inline-flex items-center gap-1 text-green-400 hover:underline text-xs disabled:opacity-50">
                        <CheckCircle2 size={14} /> Aprobar
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}
