/**
 * GDPRConsentPanel.tsx — Sprint 4
 * Panel de gestión de consentimientos GDPR para el operario.
 * Permite ver, otorgar, revocar consentimientos y solicitar borrado de datos.
 */
import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Shield, Plus, XCircle, Trash2, CheckCircle, AlertTriangle, Loader2 } from 'lucide-react'
import { gdprApi } from '../services/api'
import { getErrorMessage } from '../services/api'

type ConsentType = 'BIOMETRIC' | 'HEALTH' | 'LOCATION' | 'EMAIL_MARKETING' | 'ANALYTICS' | 'GENERAL'

const CONSENT_LABELS: Record<ConsentType, { label: string; desc: string; color: string }> = {
  BIOMETRIC:       { label: 'Biometría',        desc: 'Uso de datos biométricos para autenticación FIDO2', color: 'indigo' },
  HEALTH:          { label: 'Salud',             desc: 'Datos de salud y vigilancia médica laboral',        color: 'rose' },
  LOCATION:        { label: 'Localización',      desc: 'Seguimiento de ubicación dentro de instalaciones', color: 'amber' },
  EMAIL_MARKETING: { label: 'Email comercial',   desc: 'Comunicaciones comerciales por correo electrónico',color: 'blue' },
  ANALYTICS:       { label: 'Analítica',         desc: 'Análisis de uso y comportamiento en el sistema',   color: 'purple' },
  GENERAL:         { label: 'General',           desc: 'Tratamiento general de datos personales laborales',color: 'gray' },
}

interface Props {
  staffId: string
}

export default function GDPRConsentPanel({ staffId }: Props) {
  const queryClient = useQueryClient()
  const [grantingType, setGrantingType] = useState<ConsentType | null>(null)
  const [erasureReason, setErasureReason] = useState('')
  const [showErasureModal, setShowErasureModal] = useState(false)
  const [toast, setToast] = useState<{ msg: string; type: 'ok' | 'err' } | null>(null)

  const showToast = (msg: string, type: 'ok' | 'err' = 'ok') => {
    setToast({ msg, type })
    setTimeout(() => setToast(null), 3500)
  }

  // Cargar consentimientos
  const { data, isLoading } = useQuery({
    queryKey: ['gdpr-consents', staffId],
    queryFn: () => gdprApi.listConsents(staffId),
    enabled: !!staffId,
  })

  const consents: GDPRConsent[] = data?.consents ?? []

  // Otorgar consentimiento
  const grantMutation = useMutation({
    mutationFn: (type: ConsentType) =>
      gdprApi.consentGrant({ staff_id: staffId, consent_type: type }),
    onSuccess: (_, type) => {
      queryClient.invalidateQueries({ queryKey: ['gdpr-consents', staffId] })
      setGrantingType(null)
      showToast(`Consentimiento '${CONSENT_LABELS[type].label}' registrado correctamente`)
    },
    onError: (err) => showToast(getErrorMessage(err), 'err'),
  })

  // Revocar consentimiento
  const revokeMutation = useMutation({
    mutationFn: (consentId: number) =>
      gdprApi.consentRevoke(consentId, { revocation_reason: 'Revocación por voluntad del interesado' }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['gdpr-consents', staffId] })
      showToast('Consentimiento revocado correctamente')
    },
    onError: (err) => showToast(getErrorMessage(err), 'err'),
  })

  // Solicitar borrado
  const erasureMutation = useMutation({
    mutationFn: (reason: string) =>
      gdprApi.createErasureRequest({ staff_id: staffId, reason, requested_by_staff: true }),
    onSuccess: () => {
      setShowErasureModal(false)
      setErasureReason('')
      showToast('Solicitud de borrado de datos registrada. Plazo legal: 30 días.')
    },
    onError: (err) => showToast(getErrorMessage(err), 'err'),
  })

  const activeConsents = new Set(
    consents.filter(c => c.is_active).map(c => c.consent_type as ConsentType)
  )

  if (isLoading) return <GDPRSkeleton />

  return (
    <div className="space-y-6">
      {/* Toast */}
      {toast && (
        <div className={`fixed top-4 right-4 z-50 flex items-center gap-2 px-4 py-3 rounded-xl shadow-lg text-sm font-medium transition-all ${
          toast.type === 'ok' ? 'bg-green-600 text-white' : 'bg-red-600 text-white'
        }`}>
          {toast.type === 'ok' ? <CheckCircle size={16} /> : <AlertTriangle size={16} />}
          {toast.msg}
        </div>
      )}

      {/* Cabecera */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="p-2 bg-indigo-100 rounded-xl">
            <Shield size={22} className="text-indigo-600" />
          </div>
          <div>
            <h2 className="text-lg font-bold text-gray-900">Consentimientos GDPR</h2>
            <p className="text-xs text-gray-600 dark:text-gray-300">Gestión de permisos de datos personales (RGPD)</p>
          </div>
        </div>
        <button
          onClick={() => setShowErasureModal(true)}
          className="flex items-center gap-1.5 px-3 py-2 text-xs text-red-600 border border-red-200 rounded-lg hover:bg-red-50 transition"
        >
          <Trash2 size={14} />
          Solicitar borrado de mis datos
        </button>
      </div>

      {/* Grid de tipos de consentimiento */}
      <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
        {(Object.keys(CONSENT_LABELS) as ConsentType[]).map(type => {
          const cfg = CONSENT_LABELS[type]
          const isActive = activeConsents.has(type)
          const consent = consents.find(c => c.consent_type === type && c.is_active)

          return (
            <div
              key={type}
              className={`rounded-xl border p-4 transition-all ${
                isActive
                  ? 'bg-green-50 border-green-200'
                  : 'bg-gray-50 border-gray-200'
              }`}
            >
              <div className="flex items-start justify-between gap-2">
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 mb-1">
                    {isActive ? (
                      <CheckCircle size={14} className="text-green-500 flex-shrink-0" />
                    ) : (
                      <XCircle size={14} className="text-gray-300 flex-shrink-0" />
                    )}
                    <span className="font-semibold text-sm text-gray-800">{cfg.label}</span>
                    {isActive && (
                      <span className="text-[10px] bg-green-100 text-green-700 px-1.5 py-0.5 rounded-full font-medium">
                        Activo
                      </span>
                    )}
                  </div>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{cfg.desc}</p>
                  {consent?.fecha_otorgamiento && (
                    <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-1">
                      Otorgado: {new Date(consent.fecha_otorgamiento).toLocaleDateString('es-ES')}
                    </p>
                  )}
                </div>
                <div className="flex-shrink-0">
                  {isActive && consent ? (
                    <button
                      onClick={() => revokeMutation.mutate(consent.id)}
                      disabled={revokeMutation.isPending}
                      className="px-2.5 py-1.5 text-[11px] text-red-600 border border-red-200 rounded-lg hover:bg-red-50 disabled:opacity-50 transition"
                    >
                      {revokeMutation.isPending ? <Loader2 size={12} className="animate-spin" /> : 'Revocar'}
                    </button>
                  ) : (
                    <button
                      onClick={() => {
                        setGrantingType(type)
                        grantMutation.mutate(type)
                      }}
                      disabled={grantMutation.isPending && grantingType === type}
                      className="px-2.5 py-1.5 text-[11px] text-indigo-600 border border-indigo-200 rounded-lg hover:bg-indigo-50 disabled:opacity-50 transition flex items-center gap-1"
                    >
                      {grantMutation.isPending && grantingType === type ? (
                        <Loader2 size={12} className="animate-spin" />
                      ) : (
                        <Plus size={12} />
                      )}
                      Otorgar
                    </button>
                  )}
                </div>
              </div>
            </div>
          )
        })}
      </div>

      {/* Historial de consentimientos revocados */}
      {consents.filter(c => !c.is_active).length > 0 && (
        <div>
          <h3 className="text-sm font-semibold text-gray-600 dark:text-gray-300 mb-2">Historial revocados</h3>
          <div className="space-y-1">
            {consents.filter(c => !c.is_active).map(c => (
              <div key={c.id} className="flex items-center gap-3 px-3 py-2 bg-gray-50 rounded-lg text-xs text-gray-600 dark:text-gray-300">
                <XCircle size={13} className="text-red-300" />
                <span className="font-medium">{CONSENT_LABELS[c.consent_type as ConsentType]?.label ?? c.consent_type}</span>
                <span className="ml-auto">
                  Revocado: {c.fecha_revocacion ? new Date(c.fecha_revocacion).toLocaleDateString('es-ES') : '—'}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Modal: solicitar borrado */}
      {showErasureModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 backdrop-blur-sm p-4">
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-md p-6">
            <div className="flex items-center gap-3 mb-4">
              <div className="p-2 bg-red-100 rounded-xl">
                <Trash2 size={20} className="text-red-600" />
              </div>
              <div>
                <h3 className="font-bold text-gray-900">Solicitar borrado de mis datos</h3>
                <p className="text-xs text-gray-600 dark:text-gray-300">Derecho al olvido — RGPD Art. 17</p>
              </div>
            </div>
            <p className="text-sm text-gray-600 mb-4">
              Esta solicitud eliminará permanentemente tus datos personales del sistema.
              El proceso puede tardar hasta <strong>30 días</strong> conforme al RGPD.
              Algunos datos pueden conservarse por obligaciones legales.
            </p>
            <textarea
              value={erasureReason}
              onChange={e => setErasureReason(e.target.value)}
              placeholder="Motivo de la solicitud de borrado (mínimo 10 caracteres)..."
              rows={3}
              className="w-full text-sm border border-gray-200 rounded-lg px-3 py-2.5 focus:outline-none focus:border-red-400 resize-none mb-4"
            />
            <div className="flex gap-3">
              <button
                onClick={() => { setShowErasureModal(false); setErasureReason('') }}
                className="flex-1 px-4 py-2.5 text-sm text-gray-600 border border-gray-200 rounded-lg hover:bg-gray-50"
              >
                Cancelar
              </button>
              <button
                onClick={() => erasureMutation.mutate(erasureReason)}
                disabled={erasureReason.length < 10 || erasureMutation.isPending}
                className="flex-1 px-4 py-2.5 text-sm font-semibold text-white bg-red-600 rounded-lg hover:bg-red-700 disabled:opacity-50 flex items-center justify-center gap-2"
              >
                {erasureMutation.isPending ? <Loader2 size={16} className="animate-spin" /> : <Trash2 size={16} />}
                Enviar solicitud
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

interface GDPRConsent {
  id: number
  consent_type: string
  fecha_otorgamiento: string | null
  fecha_revocacion: string | null
  is_active: boolean
}

function GDPRSkeleton() {
  return (
    <div className="space-y-4 animate-pulse">
      <div className="h-10 bg-gray-200 rounded-xl w-2/3" />
      <div className="grid grid-cols-2 gap-3">
        {[1,2,3,4,5,6].map(i => <div key={i} className="h-24 bg-gray-100 rounded-xl" />)}
      </div>
    </div>
  )
}
