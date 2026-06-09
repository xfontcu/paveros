/**
 * ProductAuditPage — Auditoria de Producto VDA 6.5.
 * Ola 2 (2026-06-08): conecta el backend /api/v1/sgc/product-audits.
 * Cabecera + caracteristicas medidas (seq, caracteristica, nominal, tol, medido).
 * Alta con array de caracteristicas; aprobacion (status draft -> approved).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { PackageCheck, Plus, RefreshCw, X, Save, ClipboardCheck, Trash2, ChevronDown, ChevronRight, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

const BASE = '/sgc/product-audits'

interface AuditChar {
  id?: string
  seq?: number
  characteristic?: string
  spec_nominal?: number | string | null
  spec_tol_low?: number | string | null
  spec_tol_high?: number | string | null
  measured_value?: number | string | null
  result?: string
  [k: string]: unknown
}
interface ProductAudit {
  id: string
  audit_ref?: string
  product_ref?: string
  die_id?: string | null
  lot_ref?: string | null
  sample_size?: number | null
  audit_date?: string
  result?: string | null
  score_pct?: number | null
  status?: string
  created_at?: string
  characteristics?: AuditChar[]
  [k: string]: unknown
}

const STATUS: Record<string, string> = { draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado' }
const RESULTS: Record<string, string> = { conforme: 'Conforme', no_conforme: 'No conforme', condicional: 'Condicional' }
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
    case 'condicional': return 'bg-yellow-900/60 text-yellow-300'
    default: return 'bg-gray-700/40 text-gray-400'
  }
}

const emptyChar: AuditChar = { seq: 1, characteristic: '', spec_nominal: '', spec_tol_low: '', spec_tol_high: '', measured_value: '' }
const emptyForm = () => ({
  audit_ref: '', product_ref: '', die_id: '', lot_ref: '', sample_size: '',
  audit_date: new Date().toISOString().slice(0, 10),
})

const numOrNull = (v: unknown) => (v === '' || v == null ? null : Number(v))

export default function ProductAuditPage() {
  const [rows, setRows] = useState<ProductAudit[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>(emptyForm())
  const [chars, setChars] = useState<AuditChar[]>([{ ...emptyChar }])
  const [saving, setSaving] = useState(false)
  const [expanded, setExpanded] = useState<string | null>(null)
  const [detail, setDetail] = useState<Record<string, ProductAudit>>({})

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get(BASE)
      const data = res.data
      const list = Array.isArray(data) ? data : (data?.items ?? [])
      setRows(list as ProductAudit[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudieron cargar las auditorias de producto.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const toggleDetail = async (id: string) => {
    if (expanded === id) { setExpanded(null); return }
    setExpanded(id)
    if (!detail[id]) {
      try {
        const res = await api.get(`${BASE}/${id}`)
        setDetail(d => ({ ...d, [id]: res.data as ProductAudit }))
      } catch { /* deja la cabecera ya cargada */ }
    }
  }

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        audit_ref: form.audit_ref,
        product_ref: form.product_ref,
        die_id: form.die_id || null,
        lot_ref: form.lot_ref || null,
        sample_size: numOrNull(form.sample_size),
        audit_date: form.audit_date,
        characteristics: chars
          .filter(c => (c.characteristic || '').toString().trim() !== '')
          .map((c, idx) => ({
            seq: Number(c.seq) || idx + 1,
            characteristic: c.characteristic,
            spec_nominal: numOrNull(c.spec_nominal),
            spec_tol_low: numOrNull(c.spec_tol_low),
            spec_tol_high: numOrNull(c.spec_tol_high),
            measured_value: numOrNull(c.measured_value),
          })),
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm(emptyForm()); setChars([{ ...emptyChar }]); await load()
    } catch {
      setError('No se pudo crear la auditoria de producto.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`${BASE}/${id}/approve`, {})
      setDetail(d => { const c = { ...d }; delete c[id]; return c }); await load()
    } catch {
      setError('No se pudo aprobar la auditoria de producto.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  const setChar = (i: number, patch: Partial<AuditChar>) =>
    setChars(cs => cs.map((c, idx) => idx === i ? { ...c, ...patch } : c))

  return (
    <div className="space-y-6 p-2">
      <div className="flex items-center gap-3">
        <PackageCheck className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Auditorias de Producto</h1>
          <p className="text-xs text-gray-400">VDA 6.5 · Auditoria de producto sobre lote</p>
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
            <h2 className="text-sm font-semibold text-gray-200">Nueva auditoria de producto (VDA 6.5)</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Referencia
              <input className={inputCls} value={String(form.audit_ref)} onChange={e => setForm({ ...form, audit_ref: e.target.value })} placeholder="Ej. AP-2026-021" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Producto / referencia
              <input className={inputCls} value={String(form.product_ref)} onChange={e => setForm({ ...form, product_ref: e.target.value })} placeholder="Ej. Pieza estampada M-2110" />
            </label>
            <label className="text-xs text-gray-400">Lote
              <input className={inputCls} value={String(form.lot_ref)} onChange={e => setForm({ ...form, lot_ref: e.target.value })} placeholder="opcional" />
            </label>
            <label className="text-xs text-gray-400">Tamaño muestra
              <input type="number" className={inputCls} value={String(form.sample_size)} onChange={e => setForm({ ...form, sample_size: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Fecha
              <input type="date" className={inputCls} value={String(form.audit_date)} onChange={e => setForm({ ...form, audit_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Troquel / die (UUID)
              <input className={inputCls} value={String(form.die_id)} onChange={e => setForm({ ...form, die_id: e.target.value })} placeholder="opcional" />
            </label>
          </div>

          {/* Caracteristicas */}
          <div className="space-y-2">
            <div className="flex items-center justify-between">
              <h3 className="text-xs font-semibold text-gray-300 uppercase">Caracteristicas medidas</h3>
              <button onClick={() => setChars(cs => [...cs, { ...emptyChar, seq: cs.length + 1 }])}
                className="inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:underline"><Plus size={14} /> Añadir caracteristica</button>
            </div>
            {chars.map((c, i) => (
              <div key={i} className="grid grid-cols-1 sm:grid-cols-12 gap-2 items-end">
                <label className="text-xs text-gray-400 sm:col-span-1">Seq
                  <input type="number" className={inputCls} value={String(c.seq ?? i + 1)} onChange={e => setChar(i, { seq: Number(e.target.value) })} />
                </label>
                <label className="text-xs text-gray-400 sm:col-span-4">Caracteristica
                  <input className={inputCls} value={String(c.characteristic ?? '')} onChange={e => setChar(i, { characteristic: e.target.value })} placeholder="Ej. Ø interior" />
                </label>
                <label className="text-xs text-gray-400 sm:col-span-2">Nominal
                  <input type="number" step="any" className={inputCls} value={String(c.spec_nominal ?? '')} onChange={e => setChar(i, { spec_nominal: e.target.value })} />
                </label>
                <label className="text-xs text-gray-400 sm:col-span-1">Tol-
                  <input type="number" step="any" className={inputCls} value={String(c.spec_tol_low ?? '')} onChange={e => setChar(i, { spec_tol_low: e.target.value })} />
                </label>
                <label className="text-xs text-gray-400 sm:col-span-1">Tol+
                  <input type="number" step="any" className={inputCls} value={String(c.spec_tol_high ?? '')} onChange={e => setChar(i, { spec_tol_high: e.target.value })} />
                </label>
                <div className="flex gap-1 sm:col-span-3">
                  <label className="text-xs text-gray-400 flex-1">Medido
                    <input type="number" step="any" className={inputCls} value={String(c.measured_value ?? '')} onChange={e => setChar(i, { measured_value: e.target.value })} />
                  </label>
                  {chars.length > 1 && (
                    <button onClick={() => setChars(cs => cs.filter((_, idx) => idx !== i))}
                      className="mb-1 p-2 text-red-400 hover:text-red-300" title="Eliminar caracteristica"><Trash2 size={15} /></button>
                  )}
                </div>
              </div>
            ))}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin auditorias de producto todavia. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2 w-8"></th>
                <th className="text-left px-3 py-2">Referencia</th>
                <th className="text-left px-3 py-2">Producto</th>
                <th className="text-left px-3 py-2">Lote</th>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-center px-3 py-2">Resultado</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => {
                const d = detail[r.id] ?? r
                const cs = d.characteristics ?? []
                return (
                  <Fragment key={r.id}>
                    <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                      <td className="px-3 py-2">
                        <button onClick={() => void toggleDetail(r.id)} className="text-gray-400 hover:text-gray-200">
                          {expanded === r.id ? <ChevronDown size={16} /> : <ChevronRight size={16} />}
                        </button>
                      </td>
                      <td className="px-3 py-2 font-mono text-gray-200">{r.audit_ref || '—'}</td>
                      <td className="px-3 py-2 text-gray-300">{r.product_ref || '—'}</td>
                      <td className="px-3 py-2 text-gray-400">{r.lot_ref || '—'}</td>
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
                    {expanded === r.id && (
                      <tr className="bg-gray-900/30">
                        <td colSpan={8} className="px-4 py-3">
                          {cs.length === 0 ? (
                            <div className="text-xs text-gray-500">Sin caracteristicas registradas.</div>
                          ) : (
                            <table className="w-full text-xs">
                              <thead className="text-gray-500 uppercase">
                                <tr>
                                  <th className="text-left py-1 w-10">Seq</th>
                                  <th className="text-left py-1">Caracteristica</th>
                                  <th className="text-right py-1">Nominal</th>
                                  <th className="text-right py-1">Tol-</th>
                                  <th className="text-right py-1">Tol+</th>
                                  <th className="text-right py-1">Medido</th>
                                  <th className="text-center py-1">Resultado</th>
                                </tr>
                              </thead>
                              <tbody>
                                {cs.map((c, i) => (
                                  <tr key={c.id ?? i} className="border-t border-gray-700/30">
                                    <td className="py-1 text-gray-400">{c.seq ?? i + 1}</td>
                                    <td className="py-1 text-gray-300">{c.characteristic || '—'}</td>
                                    <td className="py-1 text-right text-gray-400">{c.spec_nominal ?? '—'}</td>
                                    <td className="py-1 text-right text-gray-400">{c.spec_tol_low ?? '—'}</td>
                                    <td className="py-1 text-right text-gray-400">{c.spec_tol_high ?? '—'}</td>
                                    <td className="py-1 text-right text-gray-200">{c.measured_value ?? '—'}</td>
                                    <td className="py-1 text-center">
                                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${c.result === 'nok' ? 'bg-red-900/60 text-red-300' : c.result === 'ok' ? 'bg-green-900/60 text-green-300' : 'bg-gray-700/40 text-gray-400'}`}>
                                        {c.result ? c.result.toUpperCase() : '—'}
                                      </span>
                                    </td>
                                  </tr>
                                ))}
                              </tbody>
                            </table>
                          )}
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
