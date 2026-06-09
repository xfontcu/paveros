/**
 * LessonsLearned — Lecciones aprendidas (ISO 30401 gestión del conocimiento).
 * Ola conocimiento (2026-06-08): conecta el backend ya existente
 * (/api/v1/concilio/lessons-learned, tabla rdi.lessons_learned) que estaba
 * huérfano (sin pantalla). Lista + alta inline.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 *
 * Nota de ruta real (verificada en backend): se usa el POST de concilio_v27
 * en vez de /rdi/lessons-learned porque éste exige research_project_id +
 * lesson_code (FK/código obligatorios ausentes en el alta simple) y su GET
 * tiene un bug (NameError sobre `q`). Ambos escriben en rdi.lessons_learned.
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { BookOpen, Plus, RefreshCw, X, Save, Lightbulb } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface Lesson {
  id: string
  title?: string
  category?: string
  source_type?: string
  status?: string
  description?: string
  keywords?: string
  impact_area?: string
  author_name?: string
  created_at?: string
  [k: string]: unknown
}

const CATEGORIES: Record<string, string> = {
  TECHNICAL: 'Técnica', PROCESS: 'Proceso', QUALITY: 'Calidad',
  SAFETY: 'Seguridad', COST: 'Coste', GENERAL: 'General',
}
const IMPACT_LEVELS: Record<string, string> = {
  LOW: 'Bajo', MEDIUM: 'Medio', HIGH: 'Alto', STRATEGIC: 'Estratégico',
}
function impactClasses(v?: string): string {
  switch (v) {
    case 'LOW': return 'bg-green-900/60 text-green-300'
    case 'MEDIUM': return 'bg-yellow-900/60 text-yellow-300'
    case 'HIGH': return 'bg-orange-900/60 text-orange-300'
    case 'STRATEGIC': return 'bg-red-900/60 text-red-300'
    default: return 'bg-gray-700 text-gray-300'
  }
}

const emptyForm = {
  title: '', category: 'TECHNICAL', problem_desc: '', solution: '',
  impact_level: 'MEDIUM', source_type: 'INCIDENT',
}

export default function LessonsLearned() {
  const [rows, setRows] = useState<Lesson[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/concilio/lessons-learned')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { data?: Lesson[] })?.data ?? [])
      setRows(list as Lesson[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de conocimiento (nivel 2+).' : 'No se pudieron cargar las lecciones aprendidas.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        title: form.title,
        category: form.category,
        source_type: form.source_type,
        problem_desc: form.problem_desc,
        solution: form.solution,
        impact_level: form.impact_level,
      }
      await api.post('/concilio/lessons-learned', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'El alta requiere nivel 2+.' : 'No se pudo registrar la lección aprendida.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <BookOpen className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Lecciones aprendidas</h1>
          <p className="text-xs text-gray-400">ISO 30401 · Gestión del conocimiento organizativo</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva lección
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva lección aprendida</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <label className="text-xs text-gray-400 sm:col-span-2">Título
              <input className={inputCls} value={String(form.title)} onChange={e => setForm({ ...form, title: e.target.value })} placeholder="Ej. Reventón de troquel por falta de lubricación" />
            </label>
            <label className="text-xs text-gray-400">Categoría
              <select className={inputCls} value={String(form.category)} onChange={e => setForm({ ...form, category: e.target.value })}>
                {Object.entries(CATEGORIES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Impacto
              <select className={inputCls} value={String(form.impact_level)} onChange={e => setForm({ ...form, impact_level: e.target.value })}>
                {Object.entries(IMPACT_LEVELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Contexto / qué ocurrió
              <textarea className={inputCls} rows={3} value={String(form.problem_desc)} onChange={e => setForm({ ...form, problem_desc: e.target.value })} placeholder="Describe la situación, el problema y su origen…" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Lección / solución aplicada
              <textarea className={inputCls} rows={3} value={String(form.solution)} onChange={e => setForm({ ...form, solution: e.target.value })} placeholder="Qué se aprendió y qué hacer para evitar la recurrencia…" />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar lección'}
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
            <Lightbulb size={32} className="opacity-40" /> Sin lecciones aprendidas todavía. Registra la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Título</th>
                <th className="text-left px-3 py-2">Categoría</th>
                <th className="text-left px-3 py-2">Contexto</th>
                <th className="text-center px-3 py-2">Impacto</th>
                <th className="text-left px-3 py-2">Autor</th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.title || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{CATEGORIES[String(r.category)] || r.category || '—'}</td>
                    <td className="px-3 py-2 text-gray-400 max-w-md truncate">{r.description || '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${impactClasses(String(r.impact_area ?? r.status))}`}>
                        {IMPACT_LEVELS[String(r.impact_area ?? r.status)] || '—'}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-gray-400">{r.author_name || '—'}</td>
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
