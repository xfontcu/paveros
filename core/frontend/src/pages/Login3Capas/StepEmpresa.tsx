/**
 * StepEmpresa.tsx - Sprint 3 UI Login3Capas
 *
 * Paso 2 (OPCIONAL, security_level >= 5): escalada cross-dept misma empresa.
 * Requiere dept_token + TOTP de 6 digitos.
 *
 * Resultado: empresa_token TTL 30 min (memoria React, NUNCA persistido).
 * Cada escalada queda en audit_ledger.
 */
import { useCallback, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { AlertTriangle, ShieldCheck, ArrowUpRight, AlertCircle } from 'lucide-react'
import { login3capasApi } from './services/login3capas'
import {
  SECURITY_LEVEL_GRUPO,
  type Login3CapasUser,
} from './types/login3capas.types'

interface StepEmpresaProps {
  deptToken: string
  user: Login3CapasUser
  onEmpresaSuccess: (empresaToken: string) => void
  onGoToGrupo: () => void
  onBack: () => void
  onComplete: () => void
}

export default function StepEmpresa({
  deptToken,
  user,
  onEmpresaSuccess,
  onGoToGrupo,
  onBack,
  onComplete,
}: StepEmpresaProps) {
  const { t } = useTranslation()

  const [totp, setTotp] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [escalated, setEscalated] = useState(false)

  // TOTP: solo 6 digitos numericos (Zero-Typing relax: codigo desde authenticator app)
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
      setLoading(true)
      try {
        const resp = await login3capasApi.escalateEmpresa({
          dept_token: deptToken,
          totp_code: totp,
        })
        onEmpresaSuccess(resp.empresa_token)
        setEscalated(true)
      } catch (err: unknown) {
        const msg =
          (err as { response?: { data?: { detail?: string } } })?.response?.data
            ?.detail || t('auth.login3capas.error.escalate_empresa_failed')
        setError(msg)
      } finally {
        setLoading(false)
      }
    },
    [totp, deptToken, onEmpresaSuccess, t],
  )

  const canShowGrupo = user.security_level >= SECURITY_LEVEL_GRUPO

  return (
    <form onSubmit={handleEscalate} className="space-y-5" data-testid="step-empresa">
      <div className="text-xs text-gray-500 uppercase tracking-wider mb-2">
        {t('auth.login3capas.step_empresa')}
      </div>

      {/* Warning consent */}
      <div
        className="flex gap-2 bg-amber-500/10 border border-amber-500/20 rounded-lg px-4 py-3"
        data-testid="warn-empresa"
      >
        <AlertTriangle size={18} className="text-amber-400 flex-shrink-0 mt-0.5" />
        <div className="text-xs text-amber-300 leading-relaxed">
          {t('auth.login3capas.warn_empresa', {
            company_name: user.company_name,
          })}
        </div>
      </div>

      {error && (
        <div
          className="flex items-center gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3"
          data-testid="step-empresa-error"
        >
          <AlertCircle size={16} className="flex-shrink-0" />
          <span>{error}</span>
        </div>
      )}

      {escalated && (
        <div
          className="flex items-center gap-2 bg-green-500/10 border border-green-500/20 text-green-300 text-sm rounded-lg px-4 py-3"
          data-testid="empresa-escalated-banner"
        >
          <ShieldCheck size={16} />
          <span>{t('auth.login3capas.empresa_escalated_ok')}</span>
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
          data-testid="totp-empresa"
          className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-60 font-mono tracking-widest text-center text-lg"
        />
        <p className="text-xs text-gray-500">
          {t('auth.login3capas.totp_hint')}
        </p>
      </div>

      {!escalated ? (
        <button
          type="submit"
          disabled={loading || totp.length !== 6}
          data-testid="btn-confirm-empresa"
          className="w-full flex items-center justify-center gap-2 rounded-lg bg-amber-500 px-4 py-2.5 text-sm font-semibold text-paver-dark transition-all hover:bg-amber-400 focus:outline-none focus:ring-2 focus:ring-amber-500/50 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {loading ? (
            <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          ) : (
            <ShieldCheck size={16} />
          )}
          {loading
            ? t('auth.login3capas.confirming')
            : t('auth.login3capas.btn_confirm_empresa')}
        </button>
      ) : (
        <div className="space-y-2">
          <button
            type="button"
            onClick={onComplete}
            data-testid="btn-continue-empresa"
            className="w-full rounded-lg bg-green-500/20 border border-green-500/30 px-4 py-2.5 text-sm font-medium text-green-300 hover:bg-green-500/30 transition-all"
          >
            {t('auth.login3capas.btn_continue_empresa')}
          </button>
          {canShowGrupo && (
            <button
              type="button"
              onClick={onGoToGrupo}
              data-testid="btn-grupo"
              className="w-full flex items-center justify-center gap-2 rounded-lg border border-red-500/20 bg-red-500/5 px-4 py-2.5 text-sm font-medium text-red-300 hover:bg-red-500/10 transition-all"
            >
              <ArrowUpRight size={14} />
              {t('auth.login3capas.btn_grupo')}
            </button>
          )}
        </div>
      )}

      <button
        type="button"
        onClick={onBack}
        data-testid="btn-back-empresa"
        className="w-full text-xs text-gray-500 hover:text-gray-300 transition-colors"
      >
        {t('auth.login3capas.btn_back')}
      </button>
    </form>
  )
}
