/**
 * AuditProgramPage — Programa / Plan de Auditoria (ISO 9001 9.2 / ISO 19011).
 * Ola 2 (2026-06-08): conecta el backend /api/v1/sgc/audit-programs.
 * Cabecera + lineas planificadas (area, norma, frecuencia, fecha, auditor).
 * Alta con array de lineas; aprobacion (status draft -> approved).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { CalendarCheck, Plus, RefreshCw, X, Save, ClipboardCheck, Trash2, ChevronDown, ChevronRight, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

const BASE = '/sgc/audit-programs'

interface ProgramLine {
  id?: string
  area?: string
  standard_code?: string
  frequency?: string
  planned_date?: string | null
  auditor_id?: string | null
  line_status?: string
  [k: string]: unknown
}
interface AuditProgram {
  id: string
  program_year?: number
  title?: string
  scope?: string
  objectives?: string
  status?: string
  approved_at?: string | null
  created_at?: string
  lines?: ProgramLine[]
  [k: string]: unknown
}

const STATUS: Record<string, string> = { draft: 'Borrador', approved: 'Aprobado', closed: 'Cerrado' }
function statusClasses(s?: string): string {
  switch (s) {
    case 'approved': return 'bg-green-900/60 text-green-300'
    case 'closed': return 'bg-gray-700/60 text-gray-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyLine: ProgramLine = { area: '', standard_code: '', frequency: '', planned_date: '', auditor_id: '' }
const emptyForm = () => ({
  program_year: new Date().getFullYear(),
  title: '', scope: '', objectives: '',
})

export default function AuditProgramPage() {
  const [rows, setRows] = useState<AuditProgram[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>(emptyForm())
  const [lines, setLines] = useState<ProgramLine[]>([{ ...emptyLine }])
  const [saving, setSaving] = useState(false)
  const [expanded, setExpanded] = useState<string | null>(null)
  const [detail, setDetail] = useState<Record<string, AuditProgram>>({})

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get(BASE)
      const data = res.data
      const list = Array.isArray(data) ? data : (data?.items ?? [])
      setRows(list as AuditProgram[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Calidad (nivel 2+).' : 'No se pudo cargar el programa de auditorias.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const toggleDetail = async (id: string) => {
    if (expanded === id) { setExpanded(null); return }
    setExpanded(id)
    if (!detail[id]) {
      try {
        const res = await api.get(`${BASE}/${id}`)
        setDetail(d => ({ ...d, [id]: res.data as AuditProgram }))
      } catch { /* deja la cabecera ya cargada */ }
    }
  }

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...form,
        program_year: Number(form.program_year),
        lines: lines
          .filter(l => (l.area || '').toString().trim() !== '')
          .map(l => ({
            area: l.area,
            standard_code: l.standard_code || null,
            frequency: l.frequency || null,
            planned_date: l.planned_date || null,
            auditor_id: l.auditor_id || null,
          })),
      }
      await api.post(BASE, payload)
      setShowCreate(false); setForm(emptyForm()); setLines([{ ...emptyLine }]); await load()
    } catch {
      setError('No se pudo crear el programa de auditorias.')
    } finally { setSaving(false) }
  }

  const approve = async (id: string) => {
    setSaving(true); setError(null)
    try {
      await api.post(`${BASE}/${id}/approve`, {})
      setDetail(d => { const c = { ...d }; delete c[id]; return c }); await load()
    } catch {
      setError('No se pudo aprobar el programa.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  const setLine = (i: number, patch: Partial<ProgramLine>) =>
    setLines(ls => ls.map((l, idx) => idx === i ? { ...l, ...patch } : l))

  return (
    <div className="space-y-6 p-2">
      <div className="flex items-center gap-3">
        <CalendarCheck className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Programa de Auditorias</h1>
          <p className="text-xs text-gray-400">ISO 9001 §9.2 · ISO 19011 · Plan anual de auditorias</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nuevo programa
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nuevo programa de auditorias</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Año
              <input type="number" className={inputCls} value={String(form.program_year)} onChange={e => setForm({ ...form, program_year: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Titulo
              <input className={inputCls} value={String(form.title)} onChange={e => setForm({ ...form, title: e.target.value })} placeholder="Ej. Programa anual de auditorias internas 2026" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Alcance
              <textarea className={inputCls} rows={2} value={String(form.scope)} onChange={e => setForm({ ...form, scope: e.target.value })} placeholder="Procesos / areas / normas cubiertas" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Objetivos
              <textarea className={inputCls} rows={2} value={String(form.objectives)} onChange={e => setForm({ ...form, objectives: e.target.value })} />
            </label>
          </div>

          {/* Lineas */}
          <div className="space-y-2">
            <div className="flex items-center justify-between">
              <h3 className="text-xs font-semibold text-gray-300 uppercase">Lineas planificadas</h3>
              <button onClick={() => setLines(ls => [...ls, { ...emptyLine }])}
                className="inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:underline"><Plus size={14} /> Añadir linea</button>
            </div>
            {lines.map((l, i) => (
              <div key={i} className="grid grid-cols-1 sm:grid-cols-6 gap-2 items-end">
                <label className="text-xs text-gray-400 sm:col-span-2">Area
                  <input className={inputCls} value={String(l.area ?? '')} onChange={e => setLine(i, { area: e.target.value })} placeholder="Ej. Produccion troqueles" />
                </label>
                <label className="text-xs text-gray-400">Norma
                  <input className={inputCls} value={String(l.standard_code ?? '')} onChange={e => setLine(i, { standard_code: e.target.value })} placeholder="IATF 16949" />
                </label>
                <label className="text-xs text-gray-400">Frecuencia
                  <input className={inputCls} value={String(l.frequency ?? '')} onChange={e => setLine(i, { frequency: e.target.value })} placeholder="Anual" />
                </label>
                <label className="text-xs text-gray-400">Fecha prevista
                  <input type="date" className={inputCls} value={String(l.planned_date ?? '')} onChange={e => setLine(i, { planned_date: e.target.value })} />
                </label>
                <div className="flex gap-1">
                  <label className="text-xs text-gray-400 flex-1">Auditor (UUID)
                    <input className={inputCls} value={String(l.auditor_id ?? '')} onChange={e => setLine(i, { auditor_id: e.target.value })} placeholder="opcional" />
                  </label>
                  {lines.length > 1 && (
                    <button onClick={() => setLines(ls => ls.filter((_, idx) => idx !== i))}
                      className="mb-1 p-2 text-red-400 hover:text-red-300" title="Eliminar linea"><Trash2 size={15} /></button>
                  )}
                </div>
              </div>
            ))}
          </div>

          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear programa'}
            </button>
          </div>
        </div>
      )}

      <div className="rounded-xl border border-gray-700 bg-gray-800/50 overflow-hidden">
        {loading ? (
          <div className="py-12 text-center text-gray-400 text-sm">Cargando…</div>
        ) : rows.length === 0 ? (
          <div className="py-12 text-center text-gray-400 text-sm flex flex-col items-center gap-2">
            <ClipboardCheck size={32} className="opacity-40" /> Sin programas de auditoria todavia. Crea el primero.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2 w-8"></th>
                <th className="text-left px-3 py-2">Año</th>
                <th className="text-left px-3 py-2">Titulo</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => {
                const d = detail[r.id] ?? r
                const ls = d.lines ?? []
                return (
                  <Fragment key={r.id}>
                    <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                      <td className="px-3 py-2">
                        <button onClick={() => void toggleDetail(r.id)} className="text-gray-400 hover:text-gray-200">
                          {expanded === r.id ? <ChevronDown size={16} /> : <ChevronRight size={16} />}
                        </button>
                      </td>
                      <td className="px-3 py-2 font-mono text-gray-200">{r.program_year ?? '—'}</td>
                      <td className="px-3 py-2 text-gray-300">{r.title || '—'}</td>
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
                        <td colSpan={5} className="px-4 py-3">
                          {(d.scope || d.objectives) && (
                            <div className="mb-3 text-xs text-gray-400 space-y-1">
                              {d.scope && <div><span className="text-gray-500">Alcance:</span> {d.scope}</div>}
                              {d.objectives && <div><span className="text-gray-500">Objetivos:</span> {d.objectives}</div>}
                            </div>
                          )}
                          {ls.length === 0 ? (
                            <div className="text-xs text-gray-500">Sin lineas registradas.</div>
                          ) : (
                            <table className="w-full text-xs">
                              <thead className="text-gray-500 uppercase">
                                <tr>
                                  <th className="text-left py-1">Area</th>
                                  <th className="text-left py-1">Norma</th>
                                  <th className="text-left py-1">Frecuencia</th>
                                  <th className="text-left py-1">Fecha prevista</th>
                                  <th className="text-center py-1">Estado</th>
                                </tr>
                              </thead>
                              <tbody>
                                {ls.map((l, i) => (
                                  <tr key={l.id ?? i} className="border-t border-gray-700/30">
                                    <td className="py-1 text-gray-300">{l.area || '—'}</td>
                                    <td className="py-1 text-gray-400">{l.standard_code || '—'}</td>
                                    <td className="py-1 text-gray-400">{l.frequency || '—'}</td>
                                    <td className="py-1 text-gray-400">{l.planned_date || '—'}</td>
                                    <td className="py-1 text-center text-gray-400">{l.line_status || '—'}</td>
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
