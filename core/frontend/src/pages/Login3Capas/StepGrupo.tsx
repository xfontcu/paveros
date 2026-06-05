/**
 * StepGrupo.tsx - Sprint 3 UI Login3Capas
 *
 * Paso 3 (OPCIONAL, security_level >= 7 = Director ROL47): escalada cross-empresa.
 * Requiere empresa_token + TOTP + biometric_proof.
 *
 * Resultado: grupo_token TTL 30 min (memoria React, NUNCA persistido).
 * Cada escalada queda en audit_ledger + activa nivel maximo SESSION_CONTEXT.
 */
import { useCallback, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ShieldAlert, AlertCircle, Crown } from 'lucide-react'
import BiometricFingerprintInput from '../../components/BiometricFingerprintInput'
import { login3capasApi } from './services/login3capas'
import type { BiometricProof } from './types/login3capas.types'

interface StepGrupoProps {
  empresaToken: string
  onGrupoSuccess: (grupoToken: string) => void
  onBack: () => void
  onComplete: () => void
  /** Activa fallback mock biometrico (modo dev / sandbox). */
  allowDevMock?: boolean
}

export default function StepGrupo({
  empresaToken,
  onGrupoSuccess,
  onBack,
  onComplete,
  allowDevMock = false,
}: StepGrupoProps) {
  const { t } = useTranslation()

  const [totp, setTotp] = useState('')
  const [biometric, setBiometric] = useState<BiometricProof | null>(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [escalated, setEscalated] = useState(false)

  const handleTotpChange = useCallback((v: string) => {
    const cleaned = v.replace(/\D/g, '').slice(0, 6)
    setTotp(cleaned)
  }, [])

  const handleEscalate = useCallback(
    async (e: React.FormEvent) => {
      e.preventDefault()
      setError(null)
      if (totp.length !== 6) {
        setError(t('auth.login3capas.error.totp_invalid'))
        return
      }
      if (!biometric) {
        setError(t('auth.login3capas.error.biometric_missing'))
        return
      }
      setLoading(true)
      try {
        const resp = await login3capasApi.escalateGrupo({
          empresa_token: empresaToken,
          totp_code: totp,
          biometric_proof: biometric,
        })
        onGrupoSuccess(resp.grupo_token)
        setEscalated(true)
      } catch (err: unknown) {
        const msg =
          (err as { response?: { data?: { detail?: string } } })?.response?.data
            ?.detail || t('auth.login3capas.error.escalate_grupo_failed')
        setError(msg)
      } finally {
        setLoading(false)
      }
    },
    [totp, biometric, empresaToken, onGrupoSuccess, t],
  )

  const canSubmit = totp.length === 6 && biometric !== null && !loading

  return (
    <form onSubmit={handleEscalate} className="space-y-5" data-testid="step-grupo">
      <div className="text-xs text-gray-500 uppercase tracking-wider mb-2">
        {t('auth.login3capas.step_grupo')}
      </div>

      {/* Warning critico Director */}
      <div
        className="flex gap-2 bg-red-500/10 border border-red-500/20 rounded-lg px-4 py-3"
        data-testid="warn-grupo"
      >
        <ShieldAlert size={18} className="text-red-400 flex-shrink-0 mt-0.5" />
        <div className="text-xs text-red-300 leading-relaxed">
          {t('auth.login3capas.warn_grupo')}
        </div>
      </div>

      {error && (
        <div
          className="flex items-center gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3"
          data-testid="step-grupo-error"
        >
          <AlertCircle size={16} className="flex-shrink-0" />
          <span>{error}</span>
        </div>
      )}

      {escalated && (
        <div
          className="flex items-center gap-2 bg-green-500/10 border border-green-500/20 text-green-300 text-sm rounded-lg px-4 py-3"
          data-testid="grupo-escalated-banner"
        >
          <Crown size={16} />
          <span>{t('auth.login3capas.grupo_escalated_ok')}</span>
        </div>
      )}

      {/* TOTP input */}
      <div className="space-y-1.5">
        <label className="block text-sm font-medium text-gray-300">
          {t('auth.login3capas.field_totp')}
        </label>
        <input
          type="text"
          inputMode="numeric"
          pattern="[0-9]{6}"
          value={totp}
          onChange={e => handleTotpChange(e.target.value)}
          required
          autoFocus
          maxLength={6}
          autoComplete="one-time-code"
          placeholder="000000"
          disabled={escalated}
          data-testid="totp-grupo"
          className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-60 font-mono tracking-widest text-center text-lg"
        />
      </div>

      {/* Biometric */}
      <div className="space-y-1.5">
        <label className="block text-sm font-medium text-gray-300">
          {t('auth.login3capas.field_biometric')}
        </label>
        {!escalated && (
          <BiometricFingerprintInput
            onCapture={setBiometric}
            allowDevMock={allowDevMock}
            testId="biometric-grupo"
          />
        )}
      </div>

      {!escalated ? (
        <button
          type="submit"
          disabled={!canSubmit}
          data-testid="btn-confirm-grupo"
          className="w-full flex items-center justify-center gap-2 rounded-lg bg-red-500 px-4 py-2.5 text-sm font-semibold text-white transition-all hover:bg-red-400 focus:outline-none focus:ring-2 focus:ring-red-500/50 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {loading ? (
            <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          ) : (
            <Crown size={16} />
          )}
          {loading
            ? t('auth.login3capas.confirming')
            : t('auth.login3capas.btn_confirm_grupo')}
        </button>
      ) : (
        <button
          type="button"
          onClick={onComplete}
          data-testid="btn-continue-grupo"
          className="w-full rounded-lg bg-green-500/20 border border-green-500/30 px-4 py-2.5 text-sm font-medium text-green-300 hover:bg-green-500/30 transition-all"
        >
          {t('auth.login3capas.btn_continue_grupo')}
        </button>
      )}

      <button
        type="button"
        onClick={onBack}
        data-testid="btn-back-grupo"
        className="w-full text-xs text-gray-500 hover:text-gray-300 transition-colors"
      >
        {t('auth.login3capas.btn_back')}
      </button>
    </form>
  )
}
