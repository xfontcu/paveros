/**
 * KnowledgeTransfer — Transferencia de conocimiento (ISO 30401).
 * Ola conocimiento (2026-06-08): conecta el backend ya existente
 * (/api/v1/concilio/knowledge-transfer, tabla rrhh.knowledge_transfer_sessions)
 * que estaba huérfano (sin pantalla). Lista + alta inline de sesiones mentor→aprendiz.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 *
 * Nota de ruta real: se usa concilio (sesiones mentor/aprendiz con tema libre)
 * en vez de /rrhh/knowledge-transfer, que modela requisitos KT por
 * departing_staff_id + skill_id (FKs UUID, niveles ILUO U/O) y no encaja con
 * el alta simple de quién→a quién + tema. El backend de concilio no expone un
 * campo "estado"; se usa "área/dominio" como clasificación equivalente.
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Users, Plus, RefreshCw, X, Save, GraduationCap } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface Transfer {
  id: string
  mentor_id?: string
  mentee_id?: string
  mentor_name?: string
  mentee_name?: string
  topic?: string
  domain?: string
  session_date?: string
  duration_minutes?: number
  knowledge_area?: string
  skill_level?: string
  created_at?: string
  [k: string]: unknown
}

const DOMAINS: Record<string, string> = {
  GENERAL: 'General', TECHNICAL: 'Técnico', PROCESS: 'Proceso',
  QUALITY: 'Calidad', SAFETY: 'Seguridad', MAINTENANCE: 'Mantenimiento',
}

const emptyForm = {
  mentor_id: '', mentee_id: '', topic: '', domain: 'GENERAL',
  session_date: new Date().toISOString().slice(0, 10), duration_min: 60,
}

export default function KnowledgeTransfer() {
  const [rows, setRows] = useState<Transfer[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const res = await api.get('/concilio/knowledge-transfer')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { data?: Transfer[] })?.data ?? [])
      setRows(list as Transfer[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de conocimiento (nivel 2+).' : 'No se pudieron cargar las transferencias de conocimiento.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        mentor_id: form.mentor_id,
        mentee_id: form.mentee_id,
        topic: form.topic,
        domain: form.domain,
        session_date: form.session_date,
        duration_min: Number(form.duration_min),
      }
      await api.post('/concilio/knowledge-transfer', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'El alta requiere nivel 2+.' : 'No se pudo registrar la sesión de transferencia.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Users className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Transferencia de conocimiento</h1>
          <p className="text-xs text-gray-400">ISO 30401 · Sesiones mentor → aprendiz</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva sesión
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva sesión de transferencia</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <label className="text-xs text-gray-400">De quién (mentor — ID usuario)
              <input className={inputCls} value={String(form.mentor_id)} onChange={e => setForm({ ...form, mentor_id: e.target.value })} placeholder="UUID del mentor" />
            </label>
            <label className="text-xs text-gray-400">A quién (aprendiz — ID usuario)
              <input className={inputCls} value={String(form.mentee_id)} onChange={e => setForm({ ...form, mentee_id: e.target.value })} placeholder="UUID del aprendiz" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-2">Tema
              <input className={inputCls} value={String(form.topic)} onChange={e => setForm({ ...form, topic: e.target.value })} placeholder="Ej. Ajuste de troquel de embutición profunda" />
            </label>
            <label className="text-xs text-gray-400">Área / dominio
              <select className={inputCls} value={String(form.domain)} onChange={e => setForm({ ...form, domain: e.target.value })}>
                {Object.entries(DOMAINS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha de la sesión
              <input type="date" className={inputCls} value={String(form.session_date)} onChange={e => setForm({ ...form, session_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Duración (min)
              <input type="number" className={inputCls} value={String(form.duration_min)} onChange={e => setForm({ ...form, duration_min: e.target.value })} />
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Registrar sesión'}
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
            <GraduationCap size={32} className="opacity-40" /> Sin transferencias registradas todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">De (mentor)</th>
                <th className="text-left px-3 py-2">A (aprendiz)</th>
                <th className="text-left px-3 py-2">Tema</th>
                <th className="text-left px-3 py-2">Área</th>
                <th className="text-left px-3 py-2">Fecha</th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-gray-200">{r.mentor_name || r.mentor_id || '—'}</td>
                    <td className="px-3 py-2 text-gray-200">{r.mentee_name || r.mentee_id || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{r.topic || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{DOMAINS[String(r.domain)] || r.domain || '—'}</td>
                    <td className="px-3 py-2 text-gray-400">{r.session_date ? String(r.session_date).slice(0, 10) : '—'}</td>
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
