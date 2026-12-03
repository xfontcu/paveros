/**
 * MfaChallenge — segundo paso del login con TOTP (ADR-040).
 *
 * mode="verify":  el usuario ya tiene TOTP activo; pide el código de 6 dígitos.
 * mode="enroll":  el rol exige MFA y aún no tiene TOTP; muestra el secreto,
 *                 pide un código de confirmación y termina sin sesión
 *                 (el usuario debe volver a iniciar sesión).
 */
import { useEffect, useState, type FormEvent } from 'react'
import api from '../services/api'

interface Props {
  mode: 'verify' | 'enroll'
  token: string
  /** Solo verify: canjea el código por sesión (AuthContext.completeMfa). */
  onVerify?: (code: string) => Promise<void>
  /** Enroll: enrolamiento confirmado. Verify: sesión iniciada (lo gestiona el padre). */
  onDone: () => void
  onCancel: () => void
  message?: string
}

interface EnrollStart {
  secret: string
  otpauth_uri: string
}

function errorDetail(err: unknown, fallback: string): string {
  const detail = (err as { response?: { data?: { detail?: unknown } } })?.response?.data?.detail
  return typeof detail === 'string' ? detail : fallback
}

const inputClass =
  'w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-center text-lg tracking-[0.4em] text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 focus:border-paver-gold/50'

export default function MfaChallenge({ mode, token, onVerify, onDone, onCancel, message }: Props) {
  const [code, setCode] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const [enroll, setEnroll] = useState<EnrollStart | null>(null)
  const [enrolled, setEnrolled] = useState(false)
  const [loadError, setLoadError] = useState('')

  // Enrolamiento: pedir el secreto al entrar.
  useEffect(() => {
    if (mode !== 'enroll') return
    let cancelled = false
    api
      .post<EnrollStart>('/auth/mfa/enroll/start', { mfa_token: token })
      .then(res => { if (!cancelled) setEnroll(res.data) })
      .catch(err => { if (!cancelled) setLoadError(errorDetail(err, 'No se pudo iniciar el enrolamiento MFA')) })
    return () => { cancelled = true }
  }, [mode, token])

  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (code.length !== 6) {
      setError('Introduce el código de 6 dígitos')
      return
    }
    setBusy(true)
    setError('')
    try {
      if (mode === 'verify') {
        await onVerify?.(code)
        onDone()
      } else {
        await api.post('/auth/mfa/enroll/confirm', { code, mfa_token: token })
        setEnrolled(true)
      }
    } catch (err) {
      setError(errorDetail(err, 'Código no válido'))
      setCode('')
    } finally {
      setBusy(false)
    }
  }

  if (mode === 'enroll' && enrolled) {
    return (
      <div className="space-y-4 text-center">
        <p className="text-sm text-green-300">MFA activado correctamente.</p>
        <p className="text-xs text-gray-400">Inicia sesión de nuevo; a partir de ahora se pedirá el código de tu app.</p>
        <button type="button" onClick={onDone} className="w-full rounded-lg bg-paver-gold px-4 py-2.5 text-sm font-semibold text-paver-dark">
          Volver al inicio de sesión
        </button>
      </div>
    )
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-5">
      {mode === 'verify' ? (
        <div className="space-y-1">
          <p className="text-sm font-medium text-gray-200">Verificación en dos pasos</p>
          <p className="text-xs text-gray-400">Introduce el código de 6 dígitos de tu aplicación de autenticación.</p>
        </div>
      ) : (
        <div className="space-y-2">
          <p className="text-sm font-medium text-amber-300">Tu rol exige verificación en dos pasos</p>
          <p className="text-xs text-gray-400">{message || 'Configura tu aplicación de autenticación para continuar.'}</p>
          {loadError && <p className="text-xs text-red-400">{loadError}</p>}
          {enroll && (
            <div className="space-y-2 rounded-lg border border-white/10 bg-white/5 p-3">
              <p className="text-xs text-gray-300">Añade esta clave en tu app (Google Authenticator, Microsoft Authenticator…):</p>
              <code className="block break-all text-sm text-paver-gold">{enroll.secret}</code>
              <a href={enroll.otpauth_uri} className="text-xs text-blue-300 underline">Abrir en la app de autenticación</a>
            </div>
          )}
        </div>
      )}

      {(mode === 'verify' || enroll) && (
        <>
          <input
            inputMode="numeric"
            autoComplete="one-time-code"
            maxLength={6}
            value={code}
            onChange={e => setCode(e.target.value.replace(/\D/g, ''))}
            placeholder="••••••"
            aria-label="Código de verificación"
            autoFocus
            className={inputClass}
          />
          {error && <p role="alert" className="text-xs text-red-400">{error}</p>}
          <button
            type="submit"
            disabled={busy || code.length !== 6}
            className="w-full rounded-lg bg-paver-gold px-4 py-2.5 text-sm font-semibold text-paver-dark disabled:opacity-50"
          >
            {busy ? 'Verificando…' : mode === 'verify' ? 'Verificar' : 'Confirmar y activar MFA'}
          </button>
        </>
      )}

      <button type="button" onClick={onCancel} className="w-full text-xs text-gray-400 hover:text-gray-200">
        Volver
      </button>
    </form>
  )
}
