import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { MapPin, Save, X, Loader } from 'lucide-react'
import api from '../services/api'

interface Location {
  id: string
  location_code: string
  zone: string
  shelf?: string
  level_code?: string
  position_code?: string
  description?: string
}

interface LocationEditPanelProps {
  sparePartId: string
  currentLocationId?: string
  currentLocationCode?: string
  onSave?: () => void
}

export function LocationEditPanel({
  sparePartId,
  currentLocationId,
  currentLocationCode,
  onSave
}: LocationEditPanelProps) {
  const { t } = useTranslation()
  const [isEditing, setIsEditing] = useState(false)
  const [locations, setLocations] = useState<Location[]>([])
  const [selectedLocationId, setSelectedLocationId] = useState<string | undefined>(currentLocationId)
  const [loading, setLoading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [success, setSuccess] = useState<string | null>(null)

  // Load locations on component mount or when editing starts
  useEffect(() => {
    if (!isEditing) return

    setLoading(true)
    setError(null)

    api.get('/spare-parts/locations')
      .then(r => {
        const items = r.data?.items || r.data || []
        setLocations(Array.isArray(items) ? items : [])
      })
      .catch(err => {
        setError(t('dashboard.locationEdit.error', 'Error cargando ubicaciones'))
        console.error('Error loading locations:', err)
      })
      .finally(() => setLoading(false))
  }, [isEditing, t])

  const handleSave = async () => {
    if (!selectedLocationId) {
      setError(t('common.selectRequired', 'Selecciona una ubicación'))
      return
    }

    setSaving(true)
    setError(null)

    try {
      await api.patch(`/spare-parts/${sparePartId}/location`, null, {
        params: { location_id: selectedLocationId }
      })

      setSuccess(t('dashboard.locationEdit.saved', 'Ubicación actualizada'))
      setIsEditing(false)

      // Clear success message after 2 seconds
      setTimeout(() => setSuccess(null), 2000)

      if (onSave) onSave()
    } catch (err: any) {
      const errMsg = err?.response?.data?.detail || t('dashboard.locationEdit.error', 'Error al guardar')
      setError(errMsg)
    } finally {
      setSaving(false)
    }
  }

  const handleCancel = () => {
    setSelectedLocationId(currentLocationId)
    setIsEditing(false)
    setError(null)
  }

  const selectedLocation = locations.find(l => l.id === selectedLocationId)

  return (
    <div className="border border-gray-200 rounded-lg p-4 bg-gray-50">
      <div className="flex items-start justify-between mb-3">
        <div className="flex items-center gap-2">
          <MapPin size={18} className="text-gray-600" />
          <span className="text-sm font-semibold text-gray-700">
            {t('dashboard.locationEdit.title', 'Ubicación')}
          </span>
        </div>
        {!isEditing && (
          <button
            onClick={() => {
              setIsEditing(true)
              setSelectedLocationId(currentLocationId)
            }}
            className="text-xs text-blue-600 hover:text-blue-700 font-medium underline transition-colors"
          >
            {t('dashboard.locationEdit.edit', 'Editar')}
          </button>
        )}
      </div>

      {/* Display mode */}
      {!isEditing && (
        <div className="bg-white rounded border border-gray-200 p-3">
          {currentLocationCode ? (
            <div>
              <p className="text-sm font-mono font-semibold text-gray-800">{currentLocationCode}</p>
              <p className="text-xs text-gray-600 mt-1">{currentLocationId}</p>
            </div>
          ) : (
            <p className="text-sm text-gray-500 italic">
              {t('common.notAssigned', 'No asignada')}
            </p>
          )}
        </div>
      )}

      {/* Edit mode */}
      {isEditing && (
        <div className="bg-white rounded border border-gray-200 p-3 space-y-3">
          {loading ? (
            <div className="flex items-center justify-center py-6">
              <Loader size={18} className="animate-spin text-gray-400 mr-2" />
              <span className="text-sm text-gray-600">
                {t('dashboard.locationEdit.loading', 'Cargando ubicaciones...')}
              </span>
            </div>
          ) : (
            <>
              <select
                value={selectedLocationId || ''}
                onChange={e => {
                  setSelectedLocationId(e.target.value || undefined)
                  setError(null)
                }}
                className="w-full px-3 py-2 border border-gray-300 rounded-md text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"
              >
                <option value="">
                  {t('dashboard.locationEdit.selectLocation', 'Seleccionar ubicación...')}
                </option>
                {locations.map(loc => (
                  <option key={loc.id} value={loc.id}>
                    {loc.location_code} {loc.description && `- ${loc.description}`}
                  </option>
                ))}
              </select>

              {selectedLocation && (
                <div className="text-xs text-gray-600 bg-blue-50 p-2 rounded">
                  <p>
                    <span className="font-semibold">Zona:</span> {selectedLocation.zone}
                  </p>
                  {selectedLocation.shelf && (
                    <p>
                      <span className="font-semibold">Estantería:</span> {selectedLocation.shelf}
                    </p>
                  )}
                  {selectedLocation.level_code && (
                    <p>
                      <span className="font-semibold">Nivel:</span> {selectedLocation.level_code}
                    </p>
                  )}
                </div>
              )}

              {error && (
                <div className="bg-red-50 border border-red-200 rounded p-2 text-xs text-red-700">
                  {error}
                </div>
              )}

              <div className="flex gap-2 pt-2">
                <button
                  onClick={handleSave}
                  disabled={!selectedLocationId || saving}
                  className="flex-1 flex items-center justify-center gap-2 px-3 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded text-sm font-medium disabled:opacity-60 transition-colors"
                >
                  <Save size={16} />
                  {saving
                    ? t('common.saving', 'Guardando...')
                    : t('dashboard.locationEdit.save', 'Guardar')}
                </button>
                <button
                  onClick={handleCancel}
                  disabled={saving}
                  className="flex-1 flex items-center justify-center gap-2 px-3 py-2 bg-gray-200 hover:bg-gray-300 text-gray-800 rounded text-sm font-medium disabled:opacity-60 transition-colors"
                >
                  <X size={16} />
                  {t('dashboard.locationEdit.cancel', 'Cancelar')}
                </button>
              </div>
            </>
          )}
        </div>
      )}

      {success && (
        <div className="mt-2 bg-green-50 border border-green-200 rounded p-2 text-xs text-green-700 flex items-center gap-2">
          <span>✓</span>
          {success}
        </div>
      )}
    </div>
  )
}
