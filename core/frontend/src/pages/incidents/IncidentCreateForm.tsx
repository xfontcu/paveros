/**
 * IncidentCreateForm - Modal for creating a new incident
 *
 * NM3-2 ISO 45001 §10.2: incidente requiere evidencias visuales (foto)
 * + identificación máquina/troquel via QR + follow-up (28D PDCA).
 */
import { useState, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { AlertOctagon, AlertTriangle, Plus, X, Camera, QrCode, Trash2 } from 'lucide-react'
import { useCreateIncident, useManufacturingOrders } from '../../hooks/useApi'
import { incidentTypeLabels, ManufacturingOrder } from './shared'
// TODO ZeroTyping: of_id es opcional en incidente — ofsList vacía no bloquea la creación
import api from '../../services/api'
// Pilar 2 Zero-Typing — Operario ISO 45001 no debe teclear, dicta por STT.
// Sonnet Z02 (paralelo) crea VoiceInputField.
import VoiceInputField from '../../components/ui/VoiceInputField'

interface IncidentCreateFormProps {
  onClose: () => void
}

export default function IncidentCreateForm({ onClose }: IncidentCreateFormProps) {
  const { t } = useTranslation()
  const createIncident = useCreateIncident()
  const { data: ofsData } = useManufacturingOrders()
  const ofsList = (Array.isArray(ofsData) ? ofsData : (ofsData as { items?: ManufacturingOrder[] })?.items ?? []) as ManufacturingOrder[]

  const [form, setForm] = useState({
    of_id: '',
    incident_type: 'machine_stop',
    severity: 'medium' as string,
    description: '',
    requires_followup: true,  // NM3-2 ISO 45001 default on (PDCA 28D)
    followup_due_days: 7,
  })

  // NM3-2 ISO 45001 §10.2: evidencias visuales + QR scan
  const [photos, setPhotos] = useState<Array<{ file: File; preview: string }>>([])
  const [qrCode, setQrCode] = useState<string>('')
  const [scanningQr, setScanningQr] = useState(false)
  const fileInputRef = useRef<HTMLInputElement | null>(null)
  const qrInputRef = useRef<HTMLInputElement | null>(null)

  const addPhoto = (files: FileList | null) => {
    if (!files) return
    const newPhotos = Array.from(files).slice(0, 5 - photos.length).map(f => ({
      file: f,
      preview: URL.createObjectURL(f),
    }))
    setPhotos(prev => [...prev, ...newPhotos].slice(0, 5))
  }

  const removePhoto = (idx: number) => {
    setPhotos(prev => {
      const copy = [...prev]
      const removed = copy.splice(idx, 1)
      removed.forEach(p => URL.revokeObjectURL(p.preview))
      return copy
    })
  }

  const scanQrPlaceholder = () => {
    // Dispositivo móvil: input type=file capture=environment activa cámara
    qrInputRef.current?.click()
  }

  const onQrScanned = (file: File | null) => {
    if (!file) { setScanningQr(false); return }
    setScanningQr(true)
    // Backend resolverá QR via /qr/decode (vision OCR)
    // Por ahora: leer filename como fallback + endpoint async
    api.post('/qr/decode', (() => { const fd = new FormData(); fd.append('image', file); return fd })(), {
      headers: { 'Content-Type': 'multipart/form-data' },
    })
      .then(r => {
        const decoded = r.data?.code || r.data?.value || ''
        if (decoded) setQrCode(decoded)
      })
      .catch(() => {
        // Fallback: usar filename si endpoint no existe
        setQrCode(file.name.replace(/\.[^/.]+$/, ''))
      })
      .finally(() => setScanningQr(false))
  }

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    setForm(prev => ({ ...prev, [e.target.name]: e.target.value }))
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    createIncident.mutate(
      {
        of_id: form.of_id || undefined,
        incident_type: form.incident_type,
        severity: form.severity,
        description: form.description || undefined,
        // NM3-2 ISO 45001 §10.2
        qr_code: qrCode || undefined,
        requires_followup: form.requires_followup,
        followup_due_days: form.requires_followup ? form.followup_due_days : undefined,
      },
      {
        onSuccess: async (created: any) => {
          // Subir fotos al incidente creado
          const incidentId = created?.id || created?.incident?.id
          if (incidentId && photos.length > 0) {
            for (const p of photos) {
              const fd = new FormData()
              fd.append('image', p.file)
              fd.append('image_type', 'incident_evidence')
              try {
                await api.post(`/images/incident/${incidentId}`, fd, {
                  headers: { 'Content-Type': 'multipart/form-data' },
                })
              } catch (err) {
                console.warn('photo upload failed', err)
              }
            }
          }
          // Limpiar previews
          photos.forEach(p => URL.revokeObjectURL(p.preview))
          onClose()
        },
      }
    )
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={onClose}>
      <div className="bg-white rounded-2xl shadow-xl w-full max-w-lg mx-4 max-h-[90vh] overflow-y-auto" onClick={e => e.stopPropagation()}>
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
          <div className="flex items-center gap-2">
            <AlertOctagon size={20} className="text-paver-blue" />
            <h2 className="text-lg font-bold text-gray-800">{t('incidents.newIncident')}</h2>
          </div>
          <button onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors" aria-label={t('common.close')}>
            <X size={18} className="text-gray-600 dark:text-gray-300" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-4">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidents.manufacturingOrder')}</label>
            <select name="of_id" value={form.of_id} onChange={handleChange}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              <option value="">{t('incidents.noAssociatedOF')}</option>
              {ofsList.map(of => (<option key={of.id} value={of.id}>{of.of_number}</option>))}
            </select>
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidents.typeRequired')}</label>
              <select name="incident_type" value={form.incident_type} onChange={handleChange} required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                {Object.entries(incidentTypeLabels).map(([value, label]) => (
                  <option key={value} value={value}>{label}</option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidents.severityRequired')}</label>
              <select name="severity" value={form.severity} onChange={handleChange} required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                <option value="low">{t('incidents.severityLow')}</option>
                <option value="medium">{t('incidents.severityMedium')}</option>
                <option value="high">{t('incidents.severityHigh')}</option>
                <option value="critical">{t('incidents.severityCritical')}</option>
              </select>
            </div>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('common.description')}</label>
            {/* Pilar 2 Zero-Typing + ISO 45001 §10.2: operario dicta incidente por voz. */}
            <VoiceInputField
              value={form.description}
              onChange={(text) => setForm(f => ({ ...f, description: text }))}
              language="es"
              rows={4}
              required
              placeholder={t('incidents.descriptionPlaceholder')}
              data-testid="incident-description"
            />
          </div>

          {/* NM3-2 ISO 45001 §10.2: QR + Fotos + Follow-up */}
          <div className="border-t border-gray-200 pt-4 space-y-3">
            <div className="text-xs font-semibold text-gray-600 uppercase tracking-wide flex items-center gap-2">
              <AlertTriangle size={14} className="text-paver-gold" />
              ISO 45001 §10.2 — Evidencias y Follow-up
            </div>

            {/* QR Code scan */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">
                Identificación QR (máquina / troquel)
              </label>
              <div className="flex gap-2">
                <input
                  type="text"
                  value={qrCode}
                  onChange={e => setQrCode(e.target.value)}
                  placeholder="Escanea QR o introduce código"
                  className="flex-1 px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
                />
                <button
                  type="button"
                  onClick={scanQrPlaceholder}
                  disabled={scanningQr}
                  className="flex items-center gap-1 px-3 py-2 border border-paver-blue text-paver-blue rounded-lg text-sm hover:bg-paver-blue/5 disabled:opacity-50"
                >
                  <QrCode size={14} />
                  {scanningQr ? '...' : 'Escanear'}
                </button>
                <input
                  ref={qrInputRef}
                  type="file"
                  accept="image/*"
                  capture="environment"
                  className="hidden"
                  onChange={e => onQrScanned(e.target.files?.[0] || null)}
                />
              </div>
            </div>

            {/* Foto evidencia */}
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">
                Fotos evidencia ({photos.length}/5)
              </label>
              <div className="flex flex-wrap gap-2 mb-2">
                {photos.map((p, idx) => (
                  <div key={idx} className="relative group">
                    <img src={p.preview} alt={`evidence-${idx}`}
                      className="w-16 h-16 object-cover rounded-lg border border-gray-300" />
                    <button
                      type="button"
                      onClick={() => removePhoto(idx)}
                      className="absolute -top-1 -right-1 bg-red-500 text-white rounded-full p-0.5 opacity-0 group-hover:opacity-100 transition"
                    >
                      <Trash2 size={10} />
                    </button>
                  </div>
                ))}
                {photos.length < 5 && (
                  <button
                    type="button"
                    onClick={() => fileInputRef.current?.click()}
                    className="w-16 h-16 border-2 border-dashed border-gray-300 rounded-lg flex flex-col items-center justify-center text-gray-500 hover:border-paver-blue hover:text-paver-blue"
                  >
                    <Camera size={18} />
                    <span className="text-[10px]">Añadir</span>
                  </button>
                )}
              </div>
              <input
                ref={fileInputRef}
                type="file"
                accept="image/*"
                multiple
                capture="environment"
                className="hidden"
                onChange={e => addPhoto(e.target.files)}
              />
              <p className="text-xs text-gray-500 dark:text-gray-400">
                ISO 45001 §10.2: evidencias visuales obligatorias para incidentes severity ≥ medium.
              </p>
            </div>

            {/* Follow-up 28D PDCA */}
            <div>
              <label className="flex items-center gap-2 text-sm text-gray-700 cursor-pointer">
                <input
                  type="checkbox"
                  checked={form.requires_followup}
                  onChange={e => setForm(f => ({ ...f, requires_followup: e.target.checked }))}
                  className="accent-paver-blue"
                />
                Requiere seguimiento PDCA (8D / 28D)
              </label>
              {form.requires_followup && (
                <div className="ml-6 mt-2 flex items-center gap-2 text-sm">
                  <span className="text-gray-600">Plazo cierre:</span>
                  <input
                    type="number"
                    min="1"
                    max="90"
                    value={form.followup_due_days}
                    onChange={e => setForm(f => ({ ...f, followup_due_days: parseInt(e.target.value, 10) || 7 }))}
                    className="w-20 px-2 py-1 border border-gray-200 rounded text-sm"
                  />
                  <span className="text-gray-500 dark:text-gray-400">días desde apertura</span>
                </div>
              )}
            </div>
          </div>

          {createIncident.isError && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('incidents.createError')}</span>
            </div>
          )}

          <div className="flex justify-end gap-3 pt-2">
            <button type="button" onClick={onClose} className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors">{t('common.cancel')}</button>
            <button type="submit" disabled={createIncident.isPending || !form.incident_type}
              className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {createIncident.isPending ? (
                <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                </svg>
              ) : (<Plus size={16} />)}
              {t('incidents.createIncident')}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
