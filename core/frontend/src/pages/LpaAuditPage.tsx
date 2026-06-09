/**
 * LpaAuditPage — Layered Process Audit / Auditoria por Capas (IATF / CQI-8).
 * Ola 2 (2026-06-08): conecta el backend /api/v1/sgc/lpa.
 * Cabecera + items de checklist (seq, pregunta, resultado ok/nok/na, observacion).
 * Alta con array de items; aprobacion (status draft -> approved).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Layers, Plus, RefreshCw, X, Save, ClipboardCheck, Trash2, ChevronDown, ChevronRight, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

const BASE = '/sgc/lpa'

interface LpaItem {
  id?: string
  seq?: number
  question?: string
  result?: string
  observation?: string | null
  [k: string]: unknown
}
interface Lpa {
  id: string
  lpa_ref?: string
  process_line?: string
  machine_id?: string | null
  layer?: string
  shift?: string | null
  audit_date?: string
  conformity_pct?: number | null
  status?: string
  created_at?: string
  items?: LpaItem[]
  [k: string]: unknown
}

const STATUS: Record<string, string> = { draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado' }
const ITEM_RESULTS: Record<string, string> = { ok: 'OK', nok: 'NOK', na: 'N/A' }
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}
function itemResultClasses(r?: string): string {
  switch (r) {
    case 'ok': return 'bg-green-900/60 text-green-300'
    case 'nok': return 'bg-red-900/60 text-red-300'
    default: return 'bg-gray-700/40 text-gray-400'
  }
}

const emptyItem: LpaItem = { seq: 1, question: '', result: 'na', observation: '' }
const emptyForm = () => ({
  lpa_ref: '', process_line: '', machine_id: '', layer: '', shift: '',
  audit_date: new Date().toISOString().slice(0, 10),
})

export default function LpaAuditPage() {
  const [rows, setRows] = useState<Lpa[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>(emptyForm())
  const [items, setItems] = useState<LpaItem[]>([{ ...emptyItem }])
  const [saving, setSaving] = useState(false)
  const [expanded, setExpanded] = useState<string | null>(null)
  const [detail, setDetail] = useState<Record<string, Lpa>>({})

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get(BASE)
      const data = res.data
      const list = Array.isArray(data) ? data : (data?.items ?? [])
      setRows(list as Lpa[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudieron cargar las auditorias LPA.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const toggleDetail = async (id: string) => {
    if (expanded === id) { setExpanded(null); return }
    setExpanded(id)
    if (!detail[id]) {
      try {
        const res = await api.get(`${BASE}/${id}`)
        setDetail(d => ({ ...d, [id]: res.data as Lpa }))
      } catch { /* deja la cabecera ya cargada */ }
    }
  }

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        lpa_ref: form.lpa_ref,
        process_line: form.process_line,
        machine_id: form.machine_id || null,
        layer: form.layer,
        shift: form.shift || null,
        audit_date: form.audit_date,
        items: items
          .filter(it => (it.question || '').toString().trim() !== '')
          .map((it, idx) => ({
            seq: Number(it.seq) || idx + 1,
            question: it.question,
            result: it.result || 'na',
            observation: it.observation || null,
          })),
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm(emptyForm()); setItems([{ ...emptyItem }]); await load()
    } catch {
      setError('No se pudo crear la auditoria LPA.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`${BASE}/${id}/approve`, {})
      setDetail(d => { const c = { ...d }; delete c[id]; return c }); await load()
    } catch {
      setError('No se pudo aprobar la auditoria LPA.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  const setItem = (i: number, patch: Partial<LpaItem>) =>
    setItems(its => its.map((it, idx) => idx === i ? { ...it, ...patch } : it))

  return (
    <div className="space-y-6 p-2">
      <div className="flex items-center gap-3">
        <Layers className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Auditorias por Capas (LPA)</h1>
          <p className="text-xs text-gray-400">IATF 16949 · CQI-8 · Layered Process Audit</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva LPA
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva auditoria por capas</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Referencia
              <input className={inputCls} value={String(form.lpa_ref)} onChange={e => setForm({ ...form, lpa_ref: e.target.value })} placeholder="Ej. LPA-2026-014" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Linea de proceso
              <input className={inputCls} value={String(form.process_line)} onChange={e => setForm({ ...form, process_line: e.target.value })} placeholder="Ej. Prensa estampacion L3" />
            </label>
            <label className="text-xs text-gray-400">Capa / nivel
              <input className={inputCls} value={String(form.layer)} onChange={e => setForm({ ...form, layer: e.target.value })} placeholder="Ej. Supervisor / Capa 2" />
            </label>
            <label className="text-xs text-gray-400">Turno
              <input className={inputCls} value={String(form.shift)} onChange={e => setForm({ ...form, shift: e.target.value })} placeholder="Ej. Mañana" />
            </label>
            <label className="text-xs text-gray-400">Fecha
              <input type="date" className={inputCls} value={String(form.audit_date)} onChange={e => setForm({ ...form, audit_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Maquina (UUID)
              <input className={inputCls} value={String(form.machine_id)} onChange={e => setForm({ ...form, machine_id: e.target.value })} placeholder="opcional" />
            </label>
          </div>

          {/* Items checklist */}
          <div className="space-y-2">
            <div className="flex items-center justify-between">
              <h3 className="text-xs font-semibold text-gray-300 uppercase">Checklist</h3>
              <button onClick={() => setItems(its => [...its, { ...emptyItem, seq: its.length + 1 }])}
                className="inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:underline"><Plus size={14} /> Añadir item</button>
            </div>
            {items.map((it, i) => (
              <div key={i} className="grid grid-cols-1 sm:grid-cols-12 gap-2 items-end">
                <label className="text-xs text-gray-400 sm:col-span-1">Seq
                  <input type="number" className={inputCls} value={String(it.seq ?? i + 1)} onChange={e => setItem(i, { seq: Number(e.target.value) })} />
                </label>
                <label className="text-xs text-gray-400 sm:col-span-5">Pregunta
                  <input className={inputCls} value={String(it.question ?? '')} onChange={e => setItem(i, { question: e.target.value })} placeholder="Ej. EPIs correctos en puesto" />
                </label>
                <label className="text-xs text-gray-400 sm:col-span-2">Resultado
                  <select className={inputCls} value={String(it.result ?? 'na')} onChange={e => setItem(i, { result: e.target.value })}>
                    {Object.entries(ITEM_RESULTS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                  </select>
                </label>
                <div className="flex gap-1 sm:col-span-4">
                  <label className="text-xs text-gray-400 flex-1">Observacion
                    <input className={inputCls} value={String(it.observation ?? '')} onChange={e => setItem(i, { observation: e.target.value })} placeholder="opcional" />
                  </label>
                  {items.length > 1 && (
                    <button onClick={() => setItems(its => its.filter((_, idx) => idx !== i))}
                      className="mb-1 p-2 text-red-400 hover:text-red-300" title="Eliminar item"><Trash2 size={15} /></button>
                  )}
                </div>
              </div>
            ))}
          </div>

          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear LPA'}
            </button>
          </div>
        </div>
      )}

      <div className="rounded-xl border border-gray-700 bg-gray-800/50 overflow-hidden">
        {loading ? (
          <div className="py-12 text-center text-gray-400 text-sm">Cargando…</div>
        ) : rows.length === 0 ? (
          <div className="py-12 text-center text-gray-400 text-sm flex flex-col items-center gap-2">
            <ClipboardCheck size={32} className="opacity-40" /> Sin auditorias LPA todavia. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2 w-8"></th>
                <th className="text-left px-3 py-2">Referencia</th>
                <th className="text-left px-3 py-2">Linea</th>
                <th className="text-left px-3 py-2">Capa</th>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-right px-3 py-2">Conformidad</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => {
                const d = detail[r.id] ?? r
                const its = d.items ?? []
                return (
                  <Fragment key={r.id}>
                    <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                      <td className="px-3 py-2">
                        <button onClick={() => void toggleDetail(r.id)} className="text-gray-400 hover:text-gray-200">
                          {expanded === r.id ? <ChevronDown size={16} /> : <ChevronRight size={16} />}
                        </button>
                      </td>
                      <td className="px-3 py-2 font-mono text-gray-200">{r.lpa_ref || '—'}</td>
                      <td className="px-3 py-2 text-gray-300">{r.process_line || '—'}</td>
                      <td className="px-3 py-2 text-gray-400">{r.layer || '—'}</td>
                      <td className="px-3 py-2 text-gray-400">{r.audit_date || '—'}</td>
                      <td className="px-3 py-2 text-right text-gray-200">{r.conformity_pct != null ? `${r.conformity_pct}%` : '—'}</td>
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
                          {its.length === 0 ? (
                            <div className="text-xs text-gray-500">Sin items registrados.</div>
                          ) : (
                            <table className="w-full text-xs">
                              <thead className="text-gray-500 uppercase">
                                <tr>
                                  <th className="text-left py-1 w-10">Seq</th>
                                  <th className="text-left py-1">Pregunta</th>
                                  <th className="text-center py-1 w-16">Resultado</th>
                                  <th className="text-left py-1">Observacion</th>
                                </tr>
                              </thead>
                              <tbody>
                                {its.map((it, i) => (
                                  <tr key={it.id ?? i} className="border-t border-gray-700/30">
                                    <td className="py-1 text-gray-400">{it.seq ?? i + 1}</td>
                                    <td className="py-1 text-gray-300">{it.question || '—'}</td>
                                    <td className="py-1 text-center">
                                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${itemResultClasses(it.result)}`}>
                                        {ITEM_RESULTS[String(it.result)] || it.result || '—'}
                                      </span>
                                    </td>
                                    <td className="py-1 text-gray-400">{it.observation || '—'}</td>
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
