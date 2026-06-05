/**
 * RagPermissions — Gestión de permisos RAG por usuario
 * PaverBD
 *
 * Permite a administradores (L4+) gestionar que temas RAG
 * puede consultar cada usuario del sistema.
 */
import { useState, useMemo, useCallback, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Shield, Search, Database, Lock, Unlock, Save, Users, Check, X,
  ChevronDown, Info, Loader2,
} from 'lucide-react'
import api from '../services/api'

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

interface RagTopic {
  topic_code: string
  topic_name: string
  description: string | null
  is_restricted: number
  sort_order: number
  has_access: boolean
  permission_id: string | null
  granted_at: string | null
  notes: string | null
}

interface StaffItem {
  id: string
  full_name: string
  employee_code: string
  email: string
  job_title: string | null
}

interface PermissionResponse {
  staff: { full_name: string; employee_code: string; email: string } | null
  topics: RagTopic[]
  total_allowed: number
  total_topics: number
}

// ---------------------------------------------------------------------------
// Component
// ---------------------------------------------------------------------------

export default function RagPermissions() {
  const { t } = useTranslation()
  const [staffList, setStaffList] = useState<StaffItem[]>([])
  const [staffLoading, setStaffLoading] = useState(true)
  const [selectedStaff, setSelectedStaff] = useState<string>('')
  const [staffSearch, setStaffSearch] = useState('')
  const [staffDropdownOpen, setStaffDropdownOpen] = useState(false)
  const [permData, setPermData] = useState<PermissionResponse | null>(null)
  const [permLoading, setPermLoading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [saveMessage, setSaveMessage] = useState<{ type: 'ok' | 'error'; text: string } | null>(null)

  // Estado local de checkboxes (topic_code -> checked)
  const [localPerms, setLocalPerms] = useState<Record<string, boolean>>({})
  const [dirty, setDirty] = useState(false)

  // Cargar lista de staff
  useEffect(() => {
    api.get('/ai/rag-staff-lookup')
      .then(res => { setStaffList(res.data); setStaffLoading(false) })
      .catch(() => setStaffLoading(false))
  }, [])

  // Cargar permisos cuando se seleccióna un usuario
  const loadPermissions = useCallback(async (staffId: string) => {
    if (!staffId) return
    setPermLoading(true)
    setSaveMessage(null)
    try {
      const res = await api.get(`/ai/rag-permissions/${staffId}`)
      setPermData(res.data)
      // Inicializar estado local
      const initial: Record<string, boolean> = {}
      for (const t of res.data.topics) {
        initial[t.topic_code] = t.has_access
      }
      setLocalPerms(initial)
      setDirty(false)
    } catch {
      setPermData(null)
    } finally {
      setPermLoading(false)
    }
  }, [])

  useEffect(() => {
    if (selectedStaff) loadPermissions(selectedStaff)
  }, [selectedStaff, loadPermissions])

  // Staff filtrado para dropdown
  const filteredStaff = useMemo(() => {
    if (!staffSearch.trim()) return staffList
    const q = staffSearch.toLowerCase()
    return staffList.filter(s =>
      s.full_name.toLowerCase().includes(q) ||
      s.employee_code.toLowerCase().includes(q) ||
      s.email.toLowerCase().includes(q)
    )
  }, [staffList, staffSearch])

  const selectedStaffData = useMemo(
    () => staffList.find(s => s.id === selectedStaff),
    [staffList, selectedStaff],
  )

  // Toggle permiso local
  function togglePerm(topicCode: string) {
    setLocalPerms(prev => ({ ...prev, [topicCode]: !prev[topicCode] }))
    setDirty(true)
    setSaveMessage(null)
  }

  // Guardar cambios
  async function handleSave() {
    if (!permData || !selectedStaff) return
    setSaving(true)
    setSaveMessage(null)

    try {
      for (const topic of permData.topics) {
        if (topic.is_restricted === 0) continue // publicos no se tocan

        const wasActive = topic.has_access
        const isNowActive = localPerms[topic.topic_code] ?? false

        if (!wasActive && isNowActive) {
          // Conceder
          await api.post('/ai/rag-permissions', {
            staff_id: selectedStaff,
            topic_code: topic.topic_code,
          })
        } else if (wasActive && !isNowActive && topic.permission_id) {
          // Revocar
          await api.delete(`/ai/rag-permissions/${topic.permission_id}`)
        }
      }

      setSaveMessage({ type: 'ok', text: 'Permisos actualizados correctamente' })
      // Recargar
      await loadPermissions(selectedStaff)
    } catch {
      setSaveMessage({ type: 'error', text: 'Error al guardar permisos' })
    } finally {
      setSaving(false)
    }
  }

  // Conteo de permisos activos
  const activeCount = useMemo(() => {
    return Object.values(localPerms).filter(Boolean).length
  }, [localPerms])

  const totalCount = permData?.topics.length ?? 0

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 bg-paver-blue/10 rounded-xl flex items-center justify-center">
            <Shield size={22} className="text-paver-blue" />
          </div>
          <div>
            <h1 className="text-xl font-bold text-gray-800">{t('ragPermissions.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">
              {t('ragPermissions.subtitle')}
            </p>
          </div>
        </div>
        {selectedStaff && dirty && (
          <button
            onClick={handleSave}
            disabled={saving}
            className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg
                       hover:bg-paver-blue/90 disabled:opacity-50 transition-colors text-sm font-medium"
          >
            <Save size={16} />
            {saving ? t('ragPermissions.saving') : t('ragPermissions.saveChanges')}
          </button>
        )}
      </div>

      {/* Selector de usuario */}
      <div className="bg-white rounded-xl border border-gray-200 p-5">
        <div className="flex items-center gap-2 mb-3">
          <Users size={16} className="text-gray-600 dark:text-gray-300" />
          <h2 className="text-sm font-semibold text-gray-700">{t('ragPermissions.selectUser')}</h2>
          {staffLoading && <Loader2 size={14} className="animate-spin text-paver-blue" />}
        </div>

        <div className="relative max-w-md">
          <div
            className="flex items-center gap-2 border border-gray-200 rounded-lg px-3 py-2.5 cursor-pointer
                       hover:border-paver-blue/40 transition-colors bg-white"
            onClick={() => setStaffDropdownOpen(!staffDropdownOpen)}
          >
            <Search size={16} className="text-gray-500 dark:text-gray-400" />
            <input
              type="text"
              value={staffDropdownOpen ? staffSearch : (selectedStaffData?.full_name ?? '')}
              onChange={e => { setStaffSearch(e.target.value); setStaffDropdownOpen(true) }}
              onFocus={() => setStaffDropdownOpen(true)}
              placeholder={staffLoading ? t('ragPermissions.loadingUsers') : t('ragPermissions.searchPlaceholder')}
              className="flex-1 text-sm outline-none bg-transparent placeholder:text-gray-300"
            />
            <ChevronDown size={16} className="text-gray-500 dark:text-gray-400" />
          </div>

          {staffDropdownOpen && (
            <>
              <div className="fixed inset-0 z-10" onClick={() => setStaffDropdownOpen(false)} />
              <div className="absolute z-20 mt-1 w-full bg-white border border-gray-200 rounded-lg shadow-lg max-h-60 overflow-y-auto">
                {filteredStaff.length === 0 ? (
                  <div className="px-4 py-3 text-sm text-gray-500 dark:text-gray-400">{t('ragPermissions.noResults')}</div>
                ) : (
                  filteredStaff.map(s => (
                    <button
                      key={s.id}
                      className="w-full text-left px-4 py-2.5 hover:bg-gray-50 flex items-center justify-between group transition-colors"
                      onClick={() => {
                        setSelectedStaff(s.id)
                        setStaffSearch('')
                        setStaffDropdownOpen(false)
                      }}
                    >
                      <div>
                        <div className="text-sm font-medium text-gray-700">{s.full_name}</div>
                        <div className="text-xs text-gray-500 dark:text-gray-400">
                          {s.employee_code} — {s.email}
                        </div>
                      </div>
                      {s.id === selectedStaff && (
                        <Check size={14} className="text-paver-blue flex-shrink-0" />
                      )}
                    </button>
                  ))
                )}
              </div>
            </>
          )}
        </div>

        {selectedStaffData && (
          <div className="mt-3 flex items-center gap-3 text-sm text-gray-600 dark:text-gray-300">
            <span className="px-2 py-0.5 bg-paver-blue/10 text-paver-blue rounded text-xs font-medium">
              {selectedStaffData.employee_code}
            </span>
            <span>{selectedStaffData.email}</span>
            {selectedStaffData.job_title && (
              <span className="text-gray-500 dark:text-gray-400">| {selectedStaffData.job_title}</span>
            )}
          </div>
        )}
      </div>

      {/* Mensaje de guardado */}
      {saveMessage && (
        <div className={`flex items-center gap-2 px-4 py-3 rounded-lg text-sm ${
          saveMessage.type === 'ok'
            ? 'bg-green-50 text-green-700 border border-green-200'
            : 'bg-red-50 text-red-700 border border-red-200'
        }`}>
          {saveMessage.type === 'ok' ? <Check size={16} /> : <X size={16} />}
          {saveMessage.text}
        </div>
      )}

      {/* Tabla de permisos */}
      {permLoading ? (
        <div className="bg-white rounded-xl border border-gray-200 p-8 text-center">
          <div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full mx-auto" />
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-3">{t('ragPermissions.loadingPermissions')}</p>
        </div>
      ) : permData ? (
        <div className="bg-white rounded-xl border border-gray-200 overflow-hidden">
          {/* Badge resumen */}
          <div className="px-5 py-3 border-b border-gray-100 flex items-center justify-between">
            <div className="flex items-center gap-2">
              <Database size={16} className="text-paver-blue" />
              <span className="text-sm font-semibold text-gray-700">{t('ragPermissions.ragTopics')}</span>
            </div>
            <span className="px-3 py-1 bg-paver-blue/10 text-paver-blue rounded-full text-xs font-semibold">
              {activeCount} de {totalCount} permisos activos
            </span>
          </div>

          <div className="divide-y divide-gray-50">
            {permData.topics.map(topic => {
              const isPublic = topic.is_restricted === 0
              const isChecked = localPerms[topic.topic_code] ?? false

              return (
                <div
                  key={topic.topic_code}
                  className="flex items-center gap-4 px-5 py-3 hover:bg-gray-50/50 transition-colors"
                >
                  {/* Checkbox */}
                  <button
                    onClick={() => !isPublic && togglePerm(topic.topic_code)}
                    disabled={isPublic}
                    className={`w-5 h-5 rounded border-2 flex items-center justify-center flex-shrink-0 transition-colors ${
                      isChecked
                        ? isPublic
                          ? 'bg-green-500 border-green-500 cursor-default'
                          : 'bg-paver-blue border-paver-blue cursor-pointer'
                        : isPublic
                          ? 'border-green-300 bg-green-50 cursor-default'
                          : 'border-gray-300 hover:border-paver-blue/50 cursor-pointer'
                    }`}
                  >
                    {isChecked && <Check size={12} className="text-white" />}
                  </button>

                  {/* Info */}
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="text-sm font-medium text-gray-700">
                        {topic.topic_name}
                      </span>
                      {isPublic ? (
                        <span className="flex items-center gap-1 px-1.5 py-0.5 bg-green-50 text-green-600 rounded text-[10px] font-medium">
                          <Unlock size={10} />
                          {t('ragPermissions.public')}
                        </span>
                      ) : (
                        <span className="flex items-center gap-1 px-1.5 py-0.5 bg-amber-50 text-amber-600 rounded text-[10px] font-medium">
                          <Lock size={10} />
                          {t('ragPermissions.restricted')}
                        </span>
                      )}
                    </div>
                    {topic.description && (
                      <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5 truncate">{topic.description}</p>
                    )}
                  </div>

                  {/* Fecha concesion */}
                  {topic.granted_at && (
                    <span className="text-[10px] text-gray-300 flex-shrink-0">
                      {new Date(topic.granted_at).toLocaleDateString('es-ES')}
                    </span>
                  )}
                </div>
              )
            })}
          </div>

          {/* Info footer */}
          <div className="px-5 py-3 bg-gray-50 border-t border-gray-100 flex items-start gap-2">
            <Info size={14} className="text-gray-500 dark:text-gray-400 mt-0.5 flex-shrink-0" />
            <p className="text-[11px] text-gray-500 dark:text-gray-400">
              {t('ragPermissions.infoPublic')} {t('ragPermissions.infoRestricted')}
            </p>
          </div>
        </div>
      ) : selectedStaff ? (
        <div className="bg-white rounded-xl border border-gray-200 p-8 text-center">
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('ragPermissions.errorLoadingPermissions')}</p>
        </div>
      ) : (
        <div className="bg-white rounded-xl border border-gray-200 p-12 text-center">
          <div className="w-16 h-16 bg-gray-100 rounded-2xl flex items-center justify-center mx-auto mb-4">
            <Shield size={28} className="text-gray-300" />
          </div>
          <h3 className="text-sm font-semibold text-gray-600 dark:text-gray-300 mb-1">{t('ragPermissions.selectUser')}</h3>
          <p className="text-xs text-gray-500 dark:text-gray-400 max-w-xs mx-auto">
            {t('ragPermissions.emptyStateText')}
          </p>
        </div>
      )}
    </div>
  )
}
