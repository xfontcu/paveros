/**
 * ChangePassword — Página de cambio de password
 * PaverBD
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { Lock, Eye, EyeOff, CheckCircle2, AlertTriangle, Check, X } from 'lucide-react'
import { useChangePassword } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'
import { PageHeader } from '../components/ui/PageHeader'

export default function ChangePassword() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const mutation = useChangePassword()

  const [currentPassword, setCurrentPassword] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [showCurrent, setShowCurrent] = useState(false)
  const [showNew, setShowNew] = useState(false)
  const [success, setSuccess] = useState(false)
  const [error, setError] = useState('')

  // Reglas exigidas por el backend (auth.py _validate_password_strength)
  const rules = {
    minLength: newPassword.length >= 12,
    hasUpper: /[A-Z]/.test(newPassword),
    hasLower: /[a-z]/.test(newPassword),
    hasDigit: /[0-9]/.test(newPassword),
    hasSpecial: /[^A-Za-z0-9]/.test(newPassword),
    matches: newPassword.length > 0 && newPassword === confirmPassword,
  }
  const allRulesOk = Object.values(rules).every(Boolean)
  const isValid = currentPassword.length > 0 && allRulesOk

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError('')
    setSuccess(false)

    if (!rules.minLength) {
      setError('La nueva contraseña debe tener al menos 12 caracteres')
      return
    }
    if (!rules.hasUpper || !rules.hasLower || !rules.hasDigit || !rules.hasSpecial) {
      setError('La contraseña debe incluir mayúscula, minúscula, número y carácter especial')
      return
    }
    if (!rules.matches) {
      setError('Las contraseñas no coinciden')
      return
    }

    try {
      await mutation.mutateAsync({
        current_password: currentPassword,
        new_password: newPassword,
      })
      setSuccess(true)
      setCurrentPassword('')
      setNewPassword('')
      setConfirmPassword('')
    } catch (err: unknown) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(msg || 'Error al cambiar la password')
    }
  }

  // Password strength indicator (basado en las 5 reglas obligatorias)
  const getStrength = (): { label: string; color: string; width: string } => {
    if (newPassword.length === 0) return { label: '', color: 'bg-gray-200', width: '0%' }
    const okCount = [rules.minLength, rules.hasUpper, rules.hasLower, rules.hasDigit, rules.hasSpecial].filter(Boolean).length
    if (okCount <= 1) return { label: 'Muy débil', color: 'bg-red-500', width: '20%' }
    if (okCount === 2) return { label: 'Débil', color: 'bg-orange-500', width: '40%' }
    if (okCount === 3) return { label: 'Media', color: 'bg-yellow-500', width: '60%' }
    if (okCount === 4) return { label: 'Fuerte', color: 'bg-green-500', width: '80%' }
    return { label: 'Muy fuerte', color: 'bg-green-600', width: '100%' }
  }

  const strength = getStrength()

  return (
    <div className="max-w-lg mx-auto space-y-6">
      {/* Header */}
      <PageHeader
        onBack={() => navigate(-1)}
        title={t('changePassword.title')}
        subtitle={user?.email}
      />

      {/* Success */}
      {success && (
        <div className="flex items-center gap-3 p-4 bg-green-50 border border-green-200 rounded-xl">
          <CheckCircle2 size={20} className="text-green-600 flex-shrink-0" />
          <p className="text-sm text-green-800">{t('changePassword.success')}</p>
        </div>
      )}

      {/* Error */}
      {error && (
        <div className="flex items-center gap-3 p-4 bg-red-50 border border-red-200 rounded-xl">
          <AlertTriangle size={20} className="text-red-600 flex-shrink-0" />
          <p className="text-sm text-red-800">{error}</p>
        </div>
      )}

      {/* Form */}
      <form onSubmit={handleSubmit} className="bg-white rounded-xl border border-gray-200 p-6 space-y-5">
        {/* Current password */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1.5">{t('changePassword.currentPassword')}</label>
          <div className="relative">
            <input
              type={showCurrent ? 'text' : 'password'}
              value={currentPassword}
              onChange={e => setCurrentPassword(e.target.value)}
              className="w-full px-4 py-2.5 border border-gray-300 rounded-lg focus:ring-2 focus:ring-paver-blue focus:border-paver-blue pr-10"
              placeholder={t('changePassword.currentPasswordPlaceholder')}
              autoComplete="current-password"
            />
            <button
              type="button"
              onClick={() => setShowCurrent(!showCurrent)}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400 hover:text-gray-600"
            >
              {showCurrent ? <EyeOff size={18} /> : <Eye size={18} />}
            </button>
          </div>
        </div>

        {/* New password */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1.5">{t('changePassword.newPassword')}</label>
          <div className="relative">
            <input
              type={showNew ? 'text' : 'password'}
              value={newPassword}
              onChange={e => setNewPassword(e.target.value)}
              className="w-full px-4 py-2.5 border border-gray-300 rounded-lg focus:ring-2 focus:ring-paver-blue focus:border-paver-blue pr-10"
              placeholder={t('changePassword.minCharsPlaceholder')}
              autoComplete="new-password"
            />
            <button
              type="button"
              onClick={() => setShowNew(!showNew)}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400 hover:text-gray-600"
            >
              {showNew ? <EyeOff size={18} /> : <Eye size={18} />}
            </button>
          </div>
          {/* Strength bar */}
          {newPassword.length > 0 && (
            <div className="mt-2">
              <div className="h-1.5 bg-gray-100 rounded-full overflow-hidden">
                <div
                  className={`h-full rounded-full transition-all ${strength.color}`}
                  style={{ width: strength.width }}
                />
              </div>
              <p className={`text-xs mt-1 ${
                strength.label === 'Muy corta' || strength.label === 'Débil' ? 'text-red-500' :
                strength.label === 'Media' ? 'text-yellow-600' : 'text-green-600'
              }`}>
                {strength.label}
              </p>
            </div>
          )}
        </div>

        {/* Confirm password */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1.5">{t('changePassword.confirmPassword')}</label>
          <input
            type="password"
            value={confirmPassword}
            onChange={e => setConfirmPassword(e.target.value)}
            className={`w-full px-4 py-2.5 border rounded-lg focus:ring-2 focus:ring-paver-blue focus:border-paver-blue ${
              confirmPassword.length > 0 && confirmPassword !== newPassword
                ? 'border-red-300 bg-red-50'
                : 'border-gray-300'
            }`}
            placeholder={t('changePassword.repiteLaNuevaPassword')}
            autoComplete="new-password"
          />
          {confirmPassword.length > 0 && confirmPassword !== newPassword && (
            <p className="text-xs text-red-500 mt-1">{t('changePassword.passwordsNotMatch')}</p>
          )}
        </div>

        {/* Submit */}
        <button
          type="submit"
          disabled={!isValid || mutation.isPending}
          className="w-full flex items-center justify-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg font-medium hover:bg-paver-blue/90 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
        >
          <Lock size={16} />
          {mutation.isPending ? 'Cambiando...' : 'Cambiar Password'}
        </button>

        {/* Condiciones de la contraseña (live validation) */}
        <div className="rounded-lg border border-gray-200 bg-gray-50 p-4">
          <p className="text-xs font-semibold text-gray-700 mb-2 uppercase tracking-wide">
            Requisitos de la contraseña
          </p>
          <ul className="space-y-1.5 text-sm">
            {[
              { ok: rules.minLength, label: 'Mínimo 12 caracteres' },
              { ok: rules.hasUpper, label: 'Al menos una letra MAYÚSCULA (A-Z)' },
              { ok: rules.hasLower, label: 'Al menos una letra minúscula (a-z)' },
              { ok: rules.hasDigit, label: 'Al menos un número (0-9)' },
              { ok: rules.hasSpecial, label: 'Al menos un carácter especial (!@#$%^&*...)' },
              { ok: rules.matches, label: 'Las dos contraseñas coinciden' },
            ].map((r, i) => (
              <li key={i} className={`flex items-center gap-2 ${r.ok ? 'text-green-700' : 'text-gray-500'}`}>
                {r.ok ? (
                  <Check size={16} className="text-green-600 flex-shrink-0" />
                ) : (
                  <X size={16} className="text-gray-400 flex-shrink-0" />
                )}
                <span className={r.ok ? 'line-through opacity-70' : ''}>{r.label}</span>
              </li>
            ))}
          </ul>
          <p className="text-xs text-gray-500 mt-3 italic">
            Evita patrones predecibles (paver2026, 12345678, qwerty...). El servidor rechaza contraseñas demasiado comunes aunque cumplan los requisitos visibles.
          </p>
        </div>
      </form>
    </div>
  )
}
