/**
 * BiometricFingerprintInput.tsx - Sprint 3 UI Login3Capas
 *
 * Wrapper React sobre navigator.credentials.create() (WebAuthn / FIDO2)
 * para capturar prueba biometrica del Director (paso 3 escalada GRUPO).
 *
 * - Detecta soporte WebAuthn (PublicKeyCredential disponible).
 * - Si NO disponible: fallback graceful con mensaje + boton mock dev.
 * - Output: BiometricProof serializable que el backend valida en sp_escalate_grupo.
 *
 * Constraint ADR-043: este componente NO persiste el credential ID en localStorage.
 * El credential ID viene del staff (registrado en endpoint enrollment), aqui solo
 * obtenemos la assertion en vivo para la escalada momentanea.
 */
import { useCallback, useEffect, useState } from 'react'
import { Fingerprint, AlertCircle, CheckCircle2 } from 'lucide-react'
import { useTranslation } from 'react-i18next'
import type { BiometricProof } from '../pages/Login3Capas/types/login3capas.types'

interface BiometricFingerprintInputProps {
  /** Callback con la prueba serializada (o null si reset). */
  onCapture: (proof: BiometricProof | null) => void
  /** Modo dev: permite mock sin hardware (sandbox / IMPLEMENTACION). Default false. */
  allowDevMock?: boolean
  /** data-testid para Cypress. */
  testId?: string
}

// Encoder ArrayBuffer -> base64url (estandar WebAuthn)
function b64urlEncode(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer)
  let binary = ''
  bytes.forEach(b => (binary += String.fromCharCode(b)))
  return btoa(binary)
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '')
}

export default function BiometricFingerprintInput({
  onCapture,
  allowDevMock = false,
  testId = 'biometric-input',
}: BiometricFingerprintInputProps) {
  const { t } = useTranslation()
  const [supported, setSupported] = useState<boolean | null>(null)
  const [loading, setLoading] = useState(false)
  const [captured, setCaptured] = useState(false)
  const [error, setError] = useState<string | null>(null)

  // Detectar soporte WebAuthn al montar
  useEffect(() => {
    const hasWebAuthn =
      typeof window !== 'undefined' &&
      typeof window.PublicKeyCredential !== 'undefined' &&
      typeof navigator !== 'undefined' &&
      typeof navigator.credentials?.get === 'function'
    setSupported(Boolean(hasWebAuthn))
  }, [])

  const handleCapture = useCallback(async () => {
    setError(null)
    setLoading(true)
    try {
      // Challenge aleatorio cliente-side (el backend revalida con su propio challenge en sp_escalate_grupo).
      // Para una implementacion completa, el flujo es:
      //  1) frontend solicita challenge al backend (/auth/biometric-challenge)
      //  2) navigator.credentials.get() firma con la clave privada del autenticador
      //  3) backend valida la firma contra public key registrada
      // Aqui generamos challenge local porque el endpoint backend de challenge
      // forma parte del Sprint 2.B (auth backend) y el wizard solo coordina UI.
      const challenge = new Uint8Array(32)
      crypto.getRandomValues(challenge)

      const requestOptions: PublicKeyCredentialRequestOptions = {
        challenge: challenge.buffer as ArrayBuffer,
        timeout: 60_000,
        userVerification: 'required',
        // allowCredentials vacio = autenticador elige credential disponible
        // (mas amigable para Director ROL47 que ya tiene huella registrada)
        allowCredentials: [],
      }

      const credential = (await navigator.credentials.get({
        publicKey: requestOptions,
      })) as PublicKeyCredential | null

      if (!credential) {
        throw new Error(t('auth.login3capas.biometric.no_credential'))
      }

      const assertion = credential.response as AuthenticatorAssertionResponse

      const proof: BiometricProof = {
        method: 'webauthn',
        credential_id: b64urlEncode(credential.rawId),
        assertion: {
          clientDataJSON: b64urlEncode(assertion.clientDataJSON),
          authenticatorData: b64urlEncode(assertion.authenticatorData),
          signature: b64urlEncode(assertion.signature),
          userHandle: assertion.userHandle ? b64urlEncode(assertion.userHandle) : null,
        },
        captured_at: Date.now(),
      }

      setCaptured(true)
      onCapture(proof)
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err)
      setError(msg)
      setCaptured(false)
      onCapture(null)
    } finally {
      setLoading(false)
    }
  }, [onCapture, t])

  const handleDevMock = useCallback(() => {
    // Solo dev/sandbox: prueba mock para Cypress E2E + IMPLEMENTACION mode.
    const proof: BiometricProof = {
      method: 'fallback-mock',
      captured_at: Date.now(),
    }
    setCaptured(true)
    setError(null)
    onCapture(proof)
  }, [onCapture])

  const handleReset = useCallback(() => {
    setCaptured(false)
    setError(null)
    onCapture(null)
  }, [onCapture])

  // ---- Render ----

  if (supported === null) {
    return (
      <div className="text-xs text-gray-500" data-testid={`${testId}-loading`}>
        {t('auth.login3capas.biometric.detecting')}
      </div>
    )
  }

  // No soportado: mensaje graceful (puede mostrarse mock si allowDevMock)
  if (!supported) {
    return (
      <div
        className="flex flex-col gap-2 bg-amber-500/10 border border-amber-500/20 rounded-lg px-4 py-3"
        data-testid={`${testId}-unsupported`}
      >
        <div className="flex items-center gap-2 text-sm text-amber-400">
          <AlertCircle size={16} />
          <span>{t('auth.login3capas.biometric.unsupported')}</span>
        </div>
        {allowDevMock && (
          <button
            type="button"
            onClick={handleDevMock}
            data-testid={`${testId}-dev-mock`}
            className="text-xs text-amber-300 underline hover:text-amber-200 text-left"
          >
            {t('auth.login3capas.biometric.use_dev_mock')}
          </button>
        )}
      </div>
    )
  }

  // Capturado: confirmacion + boton reset
  if (captured) {
    return (
      <div
        className="flex items-center justify-between gap-2 bg-green-500/10 border border-green-500/20 rounded-lg px-4 py-3"
        data-testid={`${testId}-captured`}
      >
        <div className="flex items-center gap-2 text-sm text-green-400">
          <CheckCircle2 size={16} />
          <span>{t('auth.login3capas.biometric.captured')}</span>
        </div>
        <button
          type="button"
          onClick={handleReset}
          className="text-xs text-gray-400 underline hover:text-gray-200"
          data-testid={`${testId}-reset`}
        >
          {t('auth.login3capas.biometric.recapture')}
        </button>
      </div>
    )
  }

  // Estado por defecto: boton de captura
  return (
    <div className="flex flex-col gap-2" data-testid={testId}>
      <button
        type="button"
        onClick={handleCapture}
        disabled={loading}
        data-testid={`${testId}-capture`}
        className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-blue/20 border border-paver-blue/30 px-4 py-3 text-sm font-medium text-paver-blue hover:bg-paver-blue/30 transition-all focus:outline-none focus:ring-2 focus:ring-paver-blue/50 disabled:opacity-50 disabled:cursor-not-allowed"
      >
        {loading ? (
          <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
            <circle
              className="opacity-25"
              cx="12"
              cy="12"
              r="10"
              stroke="currentColor"
              strokeWidth="4"
              fill="none"
            />
            <path
              className="opacity-75"
              fill="currentColor"
              d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z"
            />
          </svg>
        ) : (
          <Fingerprint size={16} />
        )}
        <span>
          {loading
            ? t('auth.login3capas.biometric.capturing')
            : t('auth.login3capas.biometric.tap_to_capture')}
        </span>
      </button>
      {error && (
        <div
          className="flex items-center gap-2 text-xs text-red-400"
          data-testid={`${testId}-error`}
        >
          <AlertCircle size={12} />
          <span>{error}</span>
        </div>
      )}
      {allowDevMock && (
        <button
          type="button"
          onClick={handleDevMock}
          data-testid={`${testId}-dev-mock`}
          className="text-xs text-gray-500 underline hover:text-gray-300 text-left"
        >
          {t('auth.login3capas.biometric.use_dev_mock')}
        </button>
      )}
    </div>
  )
}
