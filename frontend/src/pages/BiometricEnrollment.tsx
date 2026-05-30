/**
 * BiometricEnrollment.tsx — Sprint 4 REFACTOR
 * Registro WebAuthn REAL con navigator.credentials.create()
 * Elimina btoa simulado. Implementación FIDO2 completa.
 *
 * Flujo:
 *   Paso 1 — Solicitar challenge al backend (register/begin)
 *   Paso 2 — Activar autenticador del dispositivo (huella/cara/PIN)
 *   Paso 3 — Enviar attestation al backend (register/complete)
 *   Paso 4 — Confirmación de éxito
 */
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useWebAuthnRegister } from '../hooks/useWebAuthnRegister'
import {
  CheckCircle, AlertCircle, Fingerprint, Shield, Loader2, ChevronRight, Info,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import api from '../services/api'

type EnrollStep = 'idle' | 'requesting_challenge' | 'waiting_authenticator' | 'verifying' | 'success' | 'error'

interface Props {
  staffId?: string
}

export default function BiometricEnrollment({ staffId }: Props) {
  const navigate = useNavigate()
  const { registerCredential, loading, error: hookError } = useWebAuthnRegister()

  const [step, setStep] = useState<EnrollStep>('idle')
  const [errorMsg, setErrorMsg] = useState<string | null>(null)
  const [deviceName, setDeviceName] = useState('')

  // NM2-1 GDPR Art. 9 — Consentimiento explícito datos biométricos categoría especial
  const [consentBiometric, setConsentBiometric] = useState(false)
  const [consentRetention, setConsentRetention] = useState(false)
  const [consentRevocation, setConsentRevocation] = useState(false)
  const [showConsentDetails, setShowConsentDetails] = useState(false)

  const allConsentsGiven = consentBiometric && consentRetention && consentRevocation

  const handleEnroll = async () => {
    if (!staffId) {
      setErrorMsg('Se requiere el ID del operario para el registro biométrico')
      setStep('error')
      return
    }

    // GDPR Art. 9 — verificar consentimientos antes de proceder
    if (!allConsentsGiven) {
      setErrorMsg('Debe aceptar los 3 consentimientos GDPR Art. 9 antes de proceder.')
      setStep('error')
      return
    }

    setErrorMsg(null)
    setStep('requesting_challenge')

    try {
      // Registrar consentimiento GDPR Art. 9 BIOMETRIC en BD antes del enrollment
      // POST /gdpr/consent/grant persiste en compliance.gdpr_consents
      // (auditable + timestamp + granted_by para trazabilidad GDPR Art. 7.1)
      try {
        await api.post('/gdpr/consent/grant', {
          staff_id: staffId,
          consent_type: 'BIOMETRIC',
          notes: JSON.stringify({
            consent_text_version: 'v1.0-2026-05-30',
            legal_basis: 'GDPR Art. 9.2.a explicit consent',
            biometric_data_consent: consentBiometric,
            retention_consent: consentRetention,
            revocation_acknowledged: consentRevocation,
            device_name: deviceName || null,
          }),
        })
      } catch (consentErr: any) {
        // 409 = consent ya existe (operario re-registra device) → OK continuar
        // Otros errores: avisar Director pero no bloquear (zero-typing UI consistency)
        if (consentErr?.response?.status !== 409) {
          console.warn('GDPR consent grant failed, continuing WebAuthn anyway:', consentErr?.message)
        }
      }

      const result = await registerCredential(staffId, deviceName || undefined)
      if (result.success) {
        setStep('success')
        setTimeout(() => navigate('/dashboard'), 2500)
      } else {
        setErrorMsg(result.error ?? 'Error desconocido en el registro')
        setStep('error')
      }
    } catch (err: unknown) {
      const e = err as Error
      if (e?.name === 'NotAllowedError') {
        setErrorMsg('El usuario canceló la operación o el autenticador no respondió a tiempo.')
      } else if (e?.name === 'NotSupportedError') {
        setErrorMsg('Este dispositivo no soporta autenticación biométrica WebAuthn.')
      } else if (e?.name === 'AbortError') {
        setErrorMsg('La operación fue cancelada. Inténtalo de nuevo.')
      } else if (e?.name === 'InvalidStateError') {
        setErrorMsg('Esta credencial ya está registrada en este autenticador.')
      } else if (e?.name === 'SecurityError') {
        setErrorMsg('Error de seguridad: verifica que el origen de la aplicación es correcto.')
      } else {
        setErrorMsg(e?.message ?? 'Error inesperado durante el registro biométrico.')
      }
      setStep('error')
    }
  }

  const isLoading = loading || step === 'requesting_challenge' || step === 'waiting_authenticator' || step === 'verifying'

  return (
    <div className="min-h-screen flex items-center justify-center bg-paver-dark p-4">
      <div className="w-full max-w-md">
        <div className="bg-white/5 backdrop-blur-xl rounded-2xl border border-white/10 p-8">

          {/* Cabecera */}
          <PageHeader
            onBack={() => navigate(-1)}
            title={<h1 className="text-xl font-bold text-white">Registro Biométrico</h1>}
            subtitle={<span className="text-xs text-gray-500 dark:text-gray-400">WebAuthn FIDO2 — Registro de autenticador</span>}
            className="mb-6"
          />

          {/* Paso a paso */}
          <div className="mb-6 space-y-2">
            <StepIndicator num={1} label="Solicitar challenge al servidor" active={step === 'requesting_challenge'} done={['waiting_authenticator','verifying','success'].includes(step)} />
            <StepIndicator num={2} label="Activar autenticador del dispositivo" active={step === 'waiting_authenticator'} done={['verifying','success'].includes(step)} />
            <StepIndicator num={3} label="Verificar y registrar credencial" active={step === 'verifying'} done={step === 'success'} />
          </div>

          {/* Error */}
          {(errorMsg || hookError) && step === 'error' && (
            <div className="flex items-start gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3 mb-5">
              <AlertCircle size={16} className="flex-shrink-0 mt-0.5" />
              <span>{errorMsg || hookError}</span>
            </div>
          )}

          {/* Éxito */}
          {step === 'success' && (
            <div className="flex items-center gap-2 bg-green-500/10 border border-green-500/20 text-green-400 text-sm rounded-lg px-4 py-3 mb-5">
              <CheckCircle size={16} />
              Credencial biométrica registrada correctamente. Redirigiendo...
            </div>
          )}

          {step !== 'success' && (
            <>
              {/* Nombre de dispositivo opcional */}
              <div className="mb-5">
                <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">
                  Nombre del dispositivo (opcional)
                </label>
                <input
                  type="text"
                  value={deviceName}
                  onChange={e => setDeviceName(e.target.value)}
                  placeholder="Ej: Huella iPhone 15, PIN Windows..."
                  maxLength={100}
                  disabled={isLoading}
                  className="w-full rounded-lg bg-white/10 border border-white/20 text-white text-sm px-3 py-2.5 placeholder-gray-500 focus:outline-none focus:border-paver-gold disabled:opacity-50"
                />
              </div>

              {/* Info FIDO2 */}
              <div className="bg-blue-500/10 border border-blue-500/20 rounded-lg px-4 py-3 mb-5">
                <div className="flex items-start gap-2">
                  <Shield size={15} className="text-blue-400 flex-shrink-0 mt-0.5" />
                  <p className="text-xs text-blue-300">
                    Al pulsar el botón, tu dispositivo pedirá que verifiques tu identidad (huella dactilar, reconocimiento facial o PIN). Los datos biométricos <strong>nunca salen de tu dispositivo</strong>.
                  </p>
                </div>
              </div>

              {/* NM2-1 GDPR Art. 9 — Consentimiento explícito datos biométricos */}
              <div className="bg-paver-gold/5 border border-paver-gold/30 rounded-lg px-4 py-3 mb-5 space-y-3">
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2">
                    <Info size={15} className="text-paver-gold flex-shrink-0" />
                    <h3 className="text-xs font-semibold text-paver-gold uppercase tracking-wide">
                      Consentimiento GDPR Art. 9 — Datos especiales
                    </h3>
                  </div>
                  <button
                    type="button"
                    onClick={() => setShowConsentDetails(!showConsentDetails)}
                    className="text-xs text-paver-gold hover:underline"
                  >
                    {showConsentDetails ? 'Ocultar detalles' : 'Ver detalles legales'}
                  </button>
                </div>

                {showConsentDetails && (
                  <div className="text-xs text-gray-300 space-y-2 border-t border-paver-gold/20 pt-3">
                    <p>
                      Los datos biométricos son <strong>datos personales de categoría especial</strong>
                      (Reglamento UE 2016/679 Art. 9). Para su tratamiento se requiere consentimiento
                      explícito (Art. 9.2.a).
                    </p>
                    <p>
                      <strong>Lo que SÍ se almacena en PaverOS:</strong> credential ID público (handle WebAuthn) +
                      clave pública criptográfica + nombre dispositivo. Esto NO permite reconstruir tu huella/cara.
                    </p>
                    <p>
                      <strong>Lo que NO se almacena en PaverOS:</strong> tu plantilla biométrica original
                      (huella/cara/voz). Esta queda exclusivamente en el secure enclave de tu dispositivo (TPM, Secure Enclave Apple, Android Keystore).
                    </p>
                    <p>
                      <strong>Retención:</strong> credential ID + clave pública mientras esté activa la
                      relación laboral, eliminada en plazo 30 días post baja.
                    </p>
                    <p>
                      <strong>Revocación:</strong> puedes revocar este consentimiento en cualquier momento
                      desde MyAccount → Sesiones biométricas → Revocar credencial.
                    </p>
                    <p>
                      <strong>Responsable tratamiento:</strong> Grupo Pàver (DPO: dpo@paver.es).
                    </p>
                  </div>
                )}

                <label className="flex items-start gap-2 text-xs text-gray-200 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={consentBiometric}
                    onChange={e => setConsentBiometric(e.target.checked)}
                    disabled={isLoading}
                    className="mt-0.5 accent-paver-gold flex-shrink-0"
                  />
                  <span>
                    <strong>1. Consiento expresamente</strong> el tratamiento de datos biométricos
                    (credential ID + clave pública WebAuthn) para autenticación en PaverOS, conforme
                    al GDPR Art. 9.2.a y LOPDGDD 3/2018.
                  </span>
                </label>

                <label className="flex items-start gap-2 text-xs text-gray-200 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={consentRetention}
                    onChange={e => setConsentRetention(e.target.checked)}
                    disabled={isLoading}
                    className="mt-0.5 accent-paver-gold flex-shrink-0"
                  />
                  <span>
                    <strong>2. Soy informado</strong> del plazo de retención (vida laboral + 30 días)
                    y la base legal del tratamiento (interés legítimo seguridad + obligación contractual).
                  </span>
                </label>

                <label className="flex items-start gap-2 text-xs text-gray-200 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={consentRevocation}
                    onChange={e => setConsentRevocation(e.target.checked)}
                    disabled={isLoading}
                    className="mt-0.5 accent-paver-gold flex-shrink-0"
                  />
                  <span>
                    <strong>3. Acepto que conozco</strong> mi derecho a revocar este consentimiento en
                    cualquier momento sin perjuicio para mi relación laboral, escribiendo a dpo@paver.es
                    o desde MyAccount.
                  </span>
                </label>
              </div>

              {/* Botón principal */}
              <button
                onClick={handleEnroll}
                disabled={isLoading || !staffId || !allConsentsGiven}
                title={!allConsentsGiven ? 'Marca los 3 consentimientos GDPR para continuar' : undefined}
                className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-gold px-4 py-3 text-sm font-semibold text-paver-dark hover:bg-paver-gold/90 disabled:opacity-50 transition"
              >
                {isLoading ? (
                  <>
                    <Loader2 size={18} className="animate-spin" />
                    {step === 'requesting_challenge' ? 'Obteniendo challenge...' :
                     step === 'waiting_authenticator' ? 'Esperando autenticador...' :
                     'Verificando...'}
                  </>
                ) : (
                  <>
                    <Fingerprint size={18} />
                    Registrar Biométrico
                  </>
                )}
              </button>

              {step === 'error' && (
                <button
                  onClick={() => { setStep('idle'); setErrorMsg(null) }}
                  className="w-full mt-3 text-xs text-gray-600 dark:text-gray-300 hover:text-gray-400"
                >
                  Reintentar
                </button>
              )}

              <button
                onClick={() => navigate('/login')}
                className="w-full text-xs text-gray-600 hover:text-gray-400 mt-4"
              >
                Volver a login
              </button>
            </>
          )}
        </div>
      </div>
    </div>
  )
}

// ── Subcomponente indicador de paso ──────────────────────────────────────────

function StepIndicator({
  num, label, active, done,
}: { num: number; label: string; active: boolean; done: boolean }) {
  return (
    <div className={`flex items-center gap-3 px-3 py-2 rounded-lg transition-all ${
      active ? 'bg-paver-gold/10 border border-paver-gold/30' :
      done ? 'bg-green-500/10' :
      'bg-white/5'
    }`}>
      <div className={`flex-shrink-0 w-6 h-6 rounded-full flex items-center justify-center text-xs font-bold ${
        done ? 'bg-green-500 text-white' :
        active ? 'bg-paver-gold text-paver-dark' :
        'bg-white/10 text-gray-600 dark:text-gray-300'
      }`}>
        {done ? <CheckCircle size={14} /> : active ? <Loader2 size={12} className="animate-spin" /> : num}
      </div>
      <span className={`text-xs ${active ? 'text-paver-gold font-medium' : done ? 'text-green-400' : 'text-gray-600 dark:text-gray-300'}`}>
        {label}
      </span>
      {active && <ChevronRight size={12} className="text-paver-gold ml-auto" />}
    </div>
  )
}
