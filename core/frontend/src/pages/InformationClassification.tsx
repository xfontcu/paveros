/**
 * InformationClassification — Clasificación de Información (TISAX / ISO 27001 A.5.12-13).
 * Ola 2 (2026-06-08): conecta el backend ya existente (V757):
 *   - Niveles:      /api/v1/security/classification-levels       (security.classification_levels)
 *   - Asignaciones: /api/v1/security/classification-assignments  (security.classification_assignments)
 * Dos secciones en una pantalla: definición de los niveles (con reglas de manejo y color)
 * y asignación de niveles a objetos. Lista + alta en cada sección.
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { Tags, Plus, RefreshCw, X, Save, ClipboardList } from 'lucide-react'
import { api } from '../api/common/httpClient'

interface ClassificationLevel {
  id: string
  level_code?: string
  level_order?: number
  level_name?: string
  handling_rules?: string
  color_hex?: string | null
  status?: string
  [k: string]: unknown
}
interface ClassificationAssignment {
  id: string
  object_type?: string
  object_ref?: string
  level_code?: string
  classified_reason?: string | null
  status?: string
  [k: string]: unknown
}

const LEVEL_CODES: Record<string, string> = {
  publico: 'Público', interno: 'Interno', confidencial: 'Confidencial', secreto: 'Secreto',
}
const OBJECT_TYPES: Record<string, string> = {
  documento: 'Documento', activo: 'Activo', tabla: 'Tabla', dato: 'Dato', otro: 'Otro',
}

const emptyLevel = {
  level_code: 'interno', level_order: 2, level_name: '', handling_rules: '', color_hex: '#3b82f6',
}
const emptyAssign = {
  object_type: 'documento', object_ref: '', level_code: 'interno', classified_reason: '',
}

export default function InformationClassification() {
  const [levels, setLevels] = useState<ClassificationLevel[]>([])
  const [assigns, setAssigns] = useState<ClassificationAssignment[]>([])
  const [loadingL, setLoadingL] = useState(true)
  const [loadingA, setLoadingA] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showLevel, setShowLevel] = useState(false)
  const [showAssign, setShowAssign] = useState(false)
  const [levelForm, setLevelForm] = useState<Record<string, unknown>>({ ...emptyLevel })
  const [assignForm, setAssignForm] = useState<Record<string, unknown>>({ ...emptyAssign })
  const [saving, setSaving] = useState(false)

  const loadLevels = useCallback(async () => {
    setLoadingL(true); setError(null)
    try {
      const res = await api.get('/security/classification-levels')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: ClassificationLevel[] })?.items ?? [])
      setLevels(list as ClassificationLevel[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Seguridad SI (nivel 4+).' : 'No se pudieron cargar los niveles de clasificación.')
    } finally { setLoadingL(false) }
  }, [])

  const loadAssigns = useCallback(async () => {
    setLoadingA(true)
    try {
      const res = await api.get('/security/classification-assignments')
      const data = res.data
      const list = Array.isArray(data) ? data : ((data as { items?: ClassificationAssignment[] })?.items ?? [])
      setAssigns(list as ClassificationAssignment[])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere permiso de Seguridad SI (nivel 4+).' : 'No se pudieron cargar las asignaciones de clasificación.')
    } finally { setLoadingA(false) }
  }, [])

  useEffect(() => { void loadLevels(); void loadAssigns() }, [loadLevels, loadAssigns])

  const submitLevel = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...levelForm,
        level_order: Number(levelForm.level_order),
        color_hex: levelForm.color_hex === '' ? null : levelForm.color_hex,
      }
      await api.post('/security/classification-levels', payload)
      setShowLevel(false); setLevelForm({ ...emptyLevel }); await loadLevels()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Seguridad SI (nivel 4+).')
      else if (status === 409) setError('Ese código de nivel ya existe.')
      else setError('No se pudo crear el nivel de clasificación.')
    } finally { setSaving(false) }
  }

  const submitAssign = async () => {
    setSaving(true); setError(null)
    try {
      const payload: Record<string, unknown> = {
        ...assignForm,
        classified_reason: assignForm.classified_reason === '' ? null : assignForm.classified_reason,
      }
      await api.post('/security/classification-assignments', payload)
      setShowAssign(false); setAssignForm({ ...emptyAssign }); await loadAssigns()
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      if (status === 403) setError('Requiere permiso de Seguridad SI (nivel 4+).')
      else setError('No se pudo crear la asignación de clasificación.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Tags className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Clasificación de Información</h1>
          <p className="text-xs text-gray-400">TISAX · ISO 27001 A.5.12-13 · Niveles de clasificación y asignación a objetos</p>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => { void loadLevels(); void loadAssigns() }} disabled={loadingL || loadingA}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-600 text-gray-300 hover:bg-gray-700/50 disabled:opacity-50">
            <RefreshCw size={15} className={(loadingL || loadingA) ? 'animate-spin' : ''} /> Recargar
          </button>
        </div>
      </div>

      {error && <div className="p-3 rounded-lg bg-red-900/40 text-red-300 text-sm">{error}</div>}

      {/* ============ Sección 1: Niveles de clasificación ============ */}
      <div className="space-y-3">
        <div className="flex items-center gap-2">
          <h2 className="text-sm font-semibold text-gray-200">Niveles de clasificación</h2>
          <button onClick={() => setShowLevel(s => !s)}
            className="ml-auto inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={15} /> Nuevo nivel
          </button>
        </div>

        {showLevel && (
          <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-semibold text-gray-200">Nuevo nivel</h3>
              <button onClick={() => setShowLevel(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <label className="text-xs text-gray-400">Código de nivel
                <select className={inputCls} value={String(levelForm.level_code)} onChange={e => setLevelForm({ ...levelForm, level_code: e.target.value })}>
                  {Object.entries(LEVEL_CODES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                </select>
              </label>
              <label className="text-xs text-gray-400">Orden
                <input type="number" min={1} className={inputCls} value={String(levelForm.level_order)} onChange={e => setLevelForm({ ...levelForm, level_order: e.target.value })} />
              </label>
              <label className="text-xs text-gray-400">Nombre del nivel
                <input className={inputCls} value={String(levelForm.level_name)} onChange={e => setLevelForm({ ...levelForm, level_name: e.target.value })} placeholder="Ej. Uso interno" />
              </label>
              <label className="text-xs text-gray-400 sm:col-span-2">Reglas de manejo
                <textarea rows={2} className={inputCls} value={String(levelForm.handling_rules)} onChange={e => setLevelForm({ ...levelForm, handling_rules: e.target.value })} placeholder="Ej. No compartir fuera de la organización; cifrar en tránsito" />
              </label>
              <label className="text-xs text-gray-400">Color
                <input type="color" className={`${inputCls} h-[38px] p-1`} value={String(levelForm.color_hex || '#3b82f6')} onChange={e => setLevelForm({ ...levelForm, color_hex: e.target.value })} />
              </label>
            </div>
            <div className="flex justify-end">
              <button onClick={() => void submitLevel()} disabled={saving}
                className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                <Save size={15} /> {saving ? 'Guardando…' : 'Crear nivel'}
              </button>
            </div>
          </div>
        )}

        <div className="rounded-xl border border-gray-700 bg-gray-800/50 overflow-hidden">
          {loadingL ? (
            <div className="py-10 text-center text-gray-400 text-sm">Cargando…</div>
          ) : levels.length === 0 ? (
            <div className="py-10 text-center text-gray-400 text-sm flex flex-col items-center gap-2">
              <ClipboardList size={28} className="opacity-40" /> Sin niveles definidos. Crea el primero.
            </div>
          ) : (
            <table className="w-full text-sm">
              <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
                <tr>
                  <th className="text-center px-3 py-2">Color</th>
                  <th className="text-left px-3 py-2">Código</th>
                  <th className="text-center px-3 py-2">Orden</th>
                  <th className="text-left px-3 py-2">Nombre</th>
                  <th className="text-left px-3 py-2">Reglas de manejo</th>
                </tr>
              </thead>
              <tbody>
                {levels.map(l => (
                  <tr key={l.id} className="border-t border-gray-700/40 hover:bg-gray-700/20">
                    <td className="px-3 py-2 text-center">
                      <span className="inline-block w-4 h-4 rounded-full border border-gray-600" style={{ backgroundColor: l.color_hex || '#6b7280' }} />
                    </td>
                    <td className="px-3 py-2 text-gray-300">{LEVEL_CODES[String(l.level_code)] || l.level_code || '—'}</td>
                    <td className="px-3 py-2 text-center text-gray-400">{l.level_order ?? '—'}</td>
                    <td className="px-3 py-2 text-gray-200">{l.level_name || '—'}</td>
                    <td className="px-3 py-2 text-gray-400 text-xs">{l.handling_rules || '—'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </div>

      {/* ============ Sección 2: Asignaciones de clasificación ============ */}
      <div className="space-y-3">
        <div className="flex items-center gap-2">
          <h2 className="text-sm font-semibold text-gray-200">Asignaciones de clasificación</h2>
          <button onClick={() => setShowAssign(s => !s)}
            className="ml-auto inline-flex items-center gap-1.5 px-3 py-1.5 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90">
            <Plus size={15} /> Nueva asignación
          </button>
        </div>

        {showAssign && (
          <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
            <div className="flex items-center justify-between">
              <h3 className="text-sm font-semibold text-gray-200">Nueva asignación</h3>
              <button onClick={() => setShowAssign(false)} className="text-gray-400 hover:text-gray-200"><X size={18} /></button>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <label className="text-xs text-gray-400">Tipo de objeto
                <select className={inputCls} value={String(assignForm.object_type)} onChange={e => setAssignForm({ ...assignForm, object_type: e.target.value })}>
                  {Object.entries(OBJECT_TYPES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                </select>
              </label>
              <label className="text-xs text-gray-400 sm:col-span-2">Referencia del objeto
                <input className={inputCls} value={String(assignForm.object_ref)} onChange={e => setAssignForm({ ...assignForm, object_ref: e.target.value })} placeholder="Ej. Plan estratégico 2026 / tabla dome_iam.users" />
              </label>
              <label className="text-xs text-gray-400">Nivel
                <select className={inputCls} value={String(assignForm.level_code)} onChange={e => setAssignForm({ ...assignForm, level_code: e.target.value })}>
                  {Object.entries(LEVEL_CODES).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
                </select>
              </label>
              <label className="text-xs text-gray-400 sm:col-span-3">Motivo de la clasificación
                <textarea rows={2} className={inputCls} value={String(assignForm.classified_reason)} onChange={e => setAssignForm({ ...assignForm, classified_reason: e.target.value })} placeholder="Por qué se clasifica el objeto en este nivel" />
              </label>
            </div>
            <div className="flex justify-end">
              <button onClick={() => void submitAssign()} disabled={saving}
                className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
                <Save size={15} /> {saving ? 'Guardando…' : 'Crear asignación'}
              </button>
            </div>
          </div>
        )}

        <div className="rounded-xl border border-gray-700 bg-gray-800/50 overflow-hidden">
          {loadingA ? (
            <div className="py-10 text-center text-gray-400 text-sm">Cargando…</div>
          ) : assigns.length === 0 ? (
            <div className="py-10 text-center text-gray-400 text-sm flex flex-col items-center gap-2">
              <ClipboardList size={28} className="opacity-40" /> Sin asignaciones todavía. Crea la primera.
            </div>
          ) : (
            <table className="w-full text-sm">
              <thead className="bg-gray-900/40 text-gray-400 text-xs uppercase">
                <tr>
                  <th className="text-left px-3 py-2">Tipo</th>
                  <th className="text-left px-3 py-2">Objeto</th>
                  <th className="text-center px-3 py-2">Nivel</th>
                  <th className="text-left px-3 py-2">Motivo</th>
                </tr>
              </thead>
              <tbody>
                {assigns.map(a => (
                  <Fragment key={a.id}>
                    <tr className="border-t border-gray-700/40 hover:bg-gray-700/20">
                      <td className="px-3 py-2 text-gray-400">{OBJECT_TYPES[String(a.object_type)] || a.object_type || '—'}</td>
                      <td className="px-3 py-2 text-gray-200">{a.object_ref || '—'}</td>
                      <td className="px-3 py-2 text-center text-gray-300">{LEVEL_CODES[String(a.level_code)] || a.level_code || '—'}</td>
                      <td className="px-3 py-2 text-gray-400 text-xs">{a.classified_reason || '—'}</td>
                    </tr>
                  </Fragment>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </div>
    </div>
  )
}
