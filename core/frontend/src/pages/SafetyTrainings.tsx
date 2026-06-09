/**
 * SafetyTrainings — Formaciones de seguridad + asistentes (PRL, ISO 45001 §7.2).
 * Ola PRL (2026-06-08): conecta el backend ya existente (/rrhh/safety/trainings)
 * que estaba huérfano. Lista + alta + añadir asistentes inline.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { GraduationCap, Plus, RefreshCw, X, Save, ClipboardCheck, Users } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface SafetyTraining {
  id: string
  training_code?: string
  training_type?: string
  title?: string
  description?: string | null
  scheduled_date?: string
  duration_hours?: number | null
  trainer_name?: string | null
  trainer_external?: boolean
  location?: string | null
  max_participants?: number | null
  is_mandatory?: boolean
  recurrence_months?: number | null
  status?: string
  created_at?: string
  [k: string]: unknown
}

const TRAINING_TYPES: Record<string, string> = {
  induction: 'Acogida', refresher: 'Reciclaje', emergency: 'Emergencias/evacuación',
  ppe: 'EPI', machine: 'Manejo de máquina', chemical: 'Productos químicos',
  ergonomics: 'Ergonomía', firefighting: 'Lucha contra incendios', first_aid: 'Primeros auxilios',
}
const STATUSES: Record<string, string> = {
  planned: 'Planificada', scheduled: 'Programada', completed: 'Realizada', cancelled: 'Cancelada',
}
function statusClasses(v?: string): string {
  switch (v) {
    case 'completed': return 'bg-green-900/60 text-green-300'
    case 'scheduled': return 'bg-blue-900/60 text-blue-300'
    case 'cancelled': return 'bg-red-900/60 text-red-300'
    default: return 'bg-amber-900/50 text-amber-300'
  }
}

const emptyForm = {
  training_type: 'induction', title: '', description: '',
  scheduled_date: new Date().toISOString().slice(0, 10),
  duration_hours: 2, trainer_name: '', trainer_external: false,
  location: '', max_participants: '', is_mandatory: true, recurrence_months: '',
}

export default function SafetyTrainings() {
  const [rows, setRows] = useState<SafetyTraining[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [attendeesFor, setAttendeesFor] = useState<string | null>(null)
  const [attendeesText, setAttendeesText] = useState('')

  const load = useCallback(async () => {
    setLoading(true); setError(null)
    try {
      const r = await api.get('/rrhh/safety/trainings')
      const data = r.data
      const list = Array.isArray(data) ? data : ((data as { items?: SafetyTraining[] })?.items ?? [])
      setRows(list as SafetyTraining[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de RRHH/PRL (nivel 2+).' : 'No se pudieron cargar las formaciones.')
    } finally { setLoading(false) }
  }, [])

  useEffect(() => { void load() }, [load])

  const submitCreate = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        training_type: form.training_type,
        title: form.title,
        description: form.description === '' ? null : form.description,
        scheduled_date: form.scheduled_date,
        duration_hours: Number(form.duration_hours),
        trainer_name: form.trainer_name === '' ? null : form.trainer_name,
        trainer_external: Boolean(form.trainer_external),
        location: form.location === '' ? null : form.location,
        max_participants: form.max_participants === '' ? null : Number(form.max_participants),
        is_mandatory: Boolean(form.is_mandatory),
        recurrence_months: form.recurrence_months === '' ? null : Number(form.recurrence_months),
      }
      await api.post('/rrhh/safety/trainings', payload)
      setShowCreate(false); setForm({ ...emptyForm }); await load()
    } catch {
      setError('No se pudo crear la formación.')
    } finally { setSaving(false) }
  }

  const submitAttendees = async (id: string) => {
    setSaving(true); setError(null)
    try {
      // El backend espera un array JSON de UUIDs de staff (body: List[str])
      const staffIds = attendeesText.split(/[\s,;\n]+/).map(s => s.trim()).filter(Boolean)
      if (staffIds.length === 0) { setError('Introduce al menos un ID de empleado.'); setSaving(false); return }
      await api.post(`/rrhh/safety/trainings/${id}/attendees`, staffIds)
      setAttendeesFor(null); setAttendeesText(''); await load()
    } catch {
      setError('No se pudieron añadir los asistentes.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <GraduationCap className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Formaciones de seguridad</h1>
          <p className="text-xs text-gray-400">ISO 45001 §7.2 · Competencia y formación en PRL</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => setShowCreate(s => !s)}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={16} /> Nueva formación
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* Form de alta */}
      {showCreate && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold text-gray-200">Nueva formación de seguridad</h2>
            <button onClick={() => setShowCreate(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <label className="text-xs text-gray-400">Tipo
              <select className={inputCls} value={String(form.training_type)} onChange={e => setForm({ ...form, training_type: e.target.value })}>
                {Object.entries(TRAINING_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </label>
            <label className="text-xs text-gray-400">Fecha prevista
              <input type="date" className={inputCls} value={String(form.scheduled_date)} onChange={e => setForm({ ...form, scheduled_date: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400">Duración (horas)
              <input type="number" step="any" min={0} className={inputCls} value={String(form.duration_hours)} onChange={e => setForm({ ...form, duration_hours: e.target.value })} />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Título
              <input className={inputCls} value={String(form.title)} onChange={e => setForm({ ...form, title: e.target.value })} placeholder="Ej. Manejo seguro de prensas hidráulicas" />
            </label>
            <label className="text-xs text-gray-400 sm:col-span-3">Descripción
              <input className={inputCls} value={String(form.description)} onChange={e => setForm({ ...form, description: e.target.value })} placeholder="Opcional" />
            </label>
            <label className="text-xs text-gray-400">Formador
              <input className={inputCls} value={String(form.trainer_name)} onChange={e => setForm({ ...form, trainer_name: e.target.value })} placeholder="Nombre" />
            </label>
            <label className="text-xs text-gray-400">Lugar
              <input className={inputCls} value={String(form.location)} onChange={e => setForm({ ...form, location: e.target.value })} placeholder="Ej. Sala de formación" />
            </label>
            <label className="text-xs text-gray-400">Máx. participantes
              <input type="number" min={0} className={inputCls} value={String(form.max_participants)} onChange={e => setForm({ ...form, max_participants: e.target.value })} placeholder="Opcional" />
            </label>
            <label className="text-xs text-gray-400">Recurrencia (meses)
              <input type="number" min={0} className={inputCls} value={String(form.recurrence_months)} onChange={e => setForm({ ...form, recurrence_months: e.target.value })} placeholder="Opcional" />
            </label>
            <label className="text-xs text-gray-400 flex items-center gap-2 mt-5">
              <input type="checkbox" checked={Boolean(form.trainer_external)} onChange={e => setForm({ ...form, trainer_external: e.target.checked })} /> Formador externo
            </label>
            <label className="text-xs text-gray-400 flex items-center gap-2 mt-5">
              <input type="checkbox" checked={Boolean(form.is_mandatory)} onChange={e => setForm({ ...form, is_mandatory: e.target.checked })} /> Obligatoria
            </label>
          </div>
          <div className="flex justify-end">
            <button onClick={() => void submitCreate()} disabled={saving}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
              <Save size={15} /> {saving ? 'Guardando…' : 'Crear formación'}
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
            <ClipboardCheck size={32} className="opacity-40" /> Sin formaciones todavía. Crea la primera.
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
              <tr>
                <th className="text-left px-3 py-2">Código</th>
                <th className="text-left px-3 py-2">Tipo</th>
                <th className="text-left px-3 py-2">Título</th>
                <th className="text-left px-3 py-2">Fecha</th>
                <th className="text-right px-3 py-2">Horas</th>
                <th className="text-center px-3 py-2">Estado</th>
                <th className="text-right px-3 py-2"></th>
              </tr>
            </thead>
            <tbody>
              {rows.map(r => (
                <Fragment key={r.id}>
                  <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 font-mono text-gray-200">{r.training_code || '—'}</td>
                    <td className="px-3 py-2 text-gray-300">{TRAINING_TYPES[String(r.training_type)] || r.training_type}</td>
                    <td className="px-3 py-2 text-gray-300">{r.title || '—'}{r.is_mandatory ? ' ·' : ''}{r.is_mandatory ? <span className="text-[10px] text-amber-300"> obligatoria</span> : ''}</td>
                    <td className="px-3 py-2 text-gray-400">{r.scheduled_date ? String(r.scheduled_date).slice(0, 10) : '—'}</td>
                    <td className="px-3 py-2 text-right text-gray-200">{r.duration_hours != null ? r.duration_hours : '—'}</td>
                    <td className="px-3 py-2 text-center">
                      <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${statusClasses(r.status)}`}>
                        {STATUSES[String(r.status)] || r.status}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-right">
                      <button onClick={() => { setAttendeesFor(attendeesFor === r.id ? null : r.id); setAttendeesText('') }}
                        className="inline-flex items-center gap-1 text-[#c8a96e] hover:underline text-xs">
                        <Users size={13} /> Asistentes
                      </button>
                    </td>
                  </tr>
                  {attendeesFor === r.id && (
                    <tr className="bg-gray-900/30">
                      <td colSpan={7} className="px-4 py-3">
                        <label className="text-xs text-gray-400">IDs de empleados (UUID, separados por coma, espacio o salto de línea)
                          <textarea className={`${inputCls} mt-1 h-20 font-mono`} value={attendeesText} onChange={e => setAttendeesText(e.target.value)} placeholder="11111111-1111-1111-1111-111111111111, 22222222-2222-2222-2222-222222222222" />
                        </label>
                        <div className="flex justify-end mt-3">
                          <button onClick={() => void submitAttendees(r.id)} disabled={saving}
                            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                            <Save size={14} /> {saving ? 'Guardando…' : 'Añadir asistentes'}
                          </button>
                        </div>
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
