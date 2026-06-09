/**
 * MedicalSurveillance — Vigilancia de la salud / aptitud médica (PRL, ISO 45001
 * §9.1; Ley 31/1995 art. 22; RGPD dato sensible de salud).
 * Ola PRL (2026-06-08): conecta el backend ya existente. El perfil médico está
 * cifrado (AES-256) y restringido a nivel 5 (L5). NO hay endpoint de listado:
 * solo UPSERT (POST /rrhh/medical) y consulta por empleado (GET /rrhh/medical/{staff_id}).
 * Por eso esta pantalla es de ALTA + consulta puntual, no lista.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useCallback } from 'react'
import { HeartPulse, Save, Search, Lock } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface MedicalProfile {
  id?: string
  blood_type_enc?: string | null
  allergies_enc?: string | null
  chronic_conditions_enc?: string | null
  emergency_contact_enc?: string | null
  medical_clearance_date?: string | null
  medical_clearance_expires?: string | null
  has_physical_restrictions?: boolean
  access_log_required?: boolean
  [k: string]: unknown
}

const emptyForm = {
  staff_id: '', blood_type_enc: '', allergies_enc: '',
  chronic_conditions_enc: '', emergency_contact_enc: '',
  medical_clearance_date: '', medical_clearance_expires: '',
  has_physical_restrictions: false,
}

export default function MedicalSurveillance() {
  const [form, setForm] = useState<Record<string, unknown>>({ ...emptyForm })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [ok, setOk] = useState<string | null>(null)
  const [lookup, setLookup] = useState<MedicalProfile | null>(null)

  const submit = useCallback(async () => {
    setSaving(true); setError(null); setOk(null)
    try {
      if (!form.staff_id) { setError('Indica el ID del empleado.'); setSaving(false); return }
      const payload: Record<string, unknown> = {
        staff_id: form.staff_id,
        blood_type_enc: form.blood_type_enc === '' ? null : form.blood_type_enc,
        allergies_enc: form.allergies_enc === '' ? null : form.allergies_enc,
        chronic_conditions_enc: form.chronic_conditions_enc === '' ? null : form.chronic_conditions_enc,
        emergency_contact_enc: form.emergency_contact_enc === '' ? null : form.emergency_contact_enc,
        medical_clearance_date: form.medical_clearance_date === '' ? null : form.medical_clearance_date,
        medical_clearance_expires: form.medical_clearance_expires === '' ? null : form.medical_clearance_expires,
        has_physical_restrictions: Boolean(form.has_physical_restrictions),
      }
      await api.post('/rrhh/medical', payload)
      setOk('Perfil médico guardado (cifrado AES-256).')
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere nivel L5 (Director/Admin): dato de salud sensible.' : status === 404 ? 'Empleado no encontrado.' : 'No se pudo guardar el perfil médico.')
    } finally { setSaving(false) }
  }, [form])

  const doLookup = useCallback(async () => {
    setError(null); setOk(null); setLookup(null)
    try {
      if (!form.staff_id) { setError('Indica el ID del empleado para consultar.'); return }
      const r = await api.get(`/rrhh/medical/${form.staff_id}`)
      setLookup(r.data as MedicalProfile)
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere nivel L5 (Director/Admin).' : status === 404 ? 'Este empleado no tiene perfil médico todavía.' : 'No se pudo consultar el perfil médico.')
    }
  }, [form.staff_id])

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <HeartPulse className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Vigilancia de la salud</h1>
          <p className="text-xs text-gray-400">ISO 45001 §9.1 · Ley 31/1995 art. 22 · Aptitud médica (dato sensible · L5)</p>
        </div>
      </div>

      <div className="p-3 rounded-lg bg-amber-900/30 text-amber-200 text-xs flex items-center gap-2">
        <Lock size={14} /> Datos de salud cifrados (AES-256) y de acceso restringido (RGPD art. 9). Todo acceso queda auditado.
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}
      {ok && <div className="p-3 rounded-lg bg-green-900/40 text-green-300 text-sm">{ok}</div>}

      {/* Form de alta / actualización */}
      <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
        <h2 className="text-sm font-semibold text-gray-200">Perfil médico del empleado</h2>
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          <label className="text-xs text-gray-400 sm:col-span-2">ID empleado (UUID)
            <input className={inputCls} value={String(form.staff_id)} onChange={e => setForm({ ...form, staff_id: e.target.value })} placeholder="11111111-1111-1111-1111-111111111111" />
          </label>
          <div className="flex items-end">
            <button onClick={() => void doLookup()}
              className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50">
              <Search size={15} /> Consultar
            </button>
          </div>
          <label className="text-xs text-gray-400">Grupo sanguíneo
            <input className={inputCls} value={String(form.blood_type_enc)} onChange={e => setForm({ ...form, blood_type_enc: e.target.value })} placeholder="Ej. 0+" />
          </label>
          <label className="text-xs text-gray-400">Apto desde
            <input type="date" className={inputCls} value={String(form.medical_clearance_date)} onChange={e => setForm({ ...form, medical_clearance_date: e.target.value })} />
          </label>
          <label className="text-xs text-gray-400">Apto hasta (caducidad)
            <input type="date" className={inputCls} value={String(form.medical_clearance_expires)} onChange={e => setForm({ ...form, medical_clearance_expires: e.target.value })} />
          </label>
          <label className="text-xs text-gray-400 sm:col-span-3">Alergias
            <input className={inputCls} value={String(form.allergies_enc)} onChange={e => setForm({ ...form, allergies_enc: e.target.value })} placeholder="Opcional" />
          </label>
          <label className="text-xs text-gray-400 sm:col-span-3">Patologías crónicas
            <input className={inputCls} value={String(form.chronic_conditions_enc)} onChange={e => setForm({ ...form, chronic_conditions_enc: e.target.value })} placeholder="Opcional" />
          </label>
          <label className="text-xs text-gray-400 sm:col-span-2">Contacto de emergencia
            <input className={inputCls} value={String(form.emergency_contact_enc)} onChange={e => setForm({ ...form, emergency_contact_enc: e.target.value })} placeholder="Nombre y teléfono" />
          </label>
          <label className="text-xs text-gray-400 flex items-center gap-2 mt-5">
            <input type="checkbox" checked={Boolean(form.has_physical_restrictions)} onChange={e => setForm({ ...form, has_physical_restrictions: e.target.checked })} /> Restricciones físicas
          </label>
        </div>
        <div className="flex justify-end">
          <button onClick={() => void submit()} disabled={saving}
            className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
            <Save size={15} /> {saving ? 'Guardando…' : 'Guardar perfil médico'}
          </button>
        </div>
      </div>

      {/* Resultado de consulta puntual */}
      {lookup && (
        <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-2">
          <h2 className="text-sm font-semibold text-gray-200">Perfil médico actual</h2>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 text-sm">
            <div className="text-gray-400">Grupo sanguíneo: <span className="text-gray-200">{lookup.blood_type_enc || '—'}</span></div>
            <div className="text-gray-400">Restricciones físicas: <span className="text-gray-200">{lookup.has_physical_restrictions ? 'Sí' : 'No'}</span></div>
            <div className="text-gray-400">Apto desde: <span className="text-gray-200">{lookup.medical_clearance_date ? String(lookup.medical_clearance_date).slice(0, 10) : '—'}</span></div>
            <div className="text-gray-400">Apto hasta: <span className="text-gray-200">{lookup.medical_clearance_expires ? String(lookup.medical_clearance_expires).slice(0, 10) : '—'}</span></div>
            <div className="text-gray-400">Alergias: <span className="text-gray-200">{lookup.allergies_enc || '—'}</span></div>
            <div className="text-gray-400">Patologías crónicas: <span className="text-gray-200">{lookup.chronic_conditions_enc || '—'}</span></div>
          </div>
        </div>
      )}
    </div>
  )
}
