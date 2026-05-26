/**
 * ChangePassword — Página de cambio de password
 * PaverBD
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { Lock, Eye, EyeOff, CheckCircle2, AlertTriangle, ArrowLeft } from 'lucide-react'
import { useChangePassword } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'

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

  const isValid = currentPassword.length > 0 && newPassword.length >= 8 && newPassword === confirmPassword

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError('')
    setSuccess(false)

    if (newPassword.length < 8) {
      setError('La nueva password debe tener al menos 8 caracteres')
      return
    }
    if (newPassword !== confirmPassword) {
      setError('Las passwords no coinciden')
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

  // Password strength indicator
  const getStrength = (pw: string): { label: string; color: string; width: string } => {
    if (pw.length === 0) return { label: '', color: 'bg-gray-200', width: '0%' }
    if (pw.length < 8) return { label: 'Muy corta', color: 'bg-red-500', width: '20%' }
    let score = 0
    if (pw.length >= 8) score++
    if (pw.length >= 12) score++
    if (/[A-Z]/.test(pw)) score++
    if (/[0-9]/.test(pw)) score++
    if (/[^A-Za-z0-9]/.test(pw)) score++
    if (score <= 2) return { label: 'Débil', color: 'bg-orange-500', width: '40%' }
    if (score <= 3) return { label: 'Media', color: 'bg-yellow-500', width: '60%' }
    if (score <= 4) return { label: 'Fuerte', color: 'bg-green-500', width: '80%' }
    return { label: 'Muy fuerte', color: 'bg-green-600', width: '100%' }
  }

  const strength = getStrength(newPassword)

  return (
    <div className="max-w-lg mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate(-1)} className="p-2 hover:bg-gray-100 rounded-lg">
          <ArrowLeft size={20} />
        </button>
        <Lock size={24} className="text-paver-blue" />
        <h1 className="text-2xl font-bold text-gray-900">{t('changePassword.title')}</h1>
      </div>

      {/* User info */}
      <div className="bg-gray-50 rounded-xl p-4 flex items-center gap-3">
        <div className="w-10 h-10 bg-paver-blue rounded-full flex items-center justify-center text-white text-sm font-bold">
          {user?.full_name?.split(' ').map(n => n[0]).join('').toUpperCase().slice(0, 2) || 'PV'}
        </div>
        <div>
          <p className="font-medium text-gray-900">{user?.full_name}</p>
          <p className="text-sm text-gray-500">{user?.email}</p>
        </div>
      </div>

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
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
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
              className="absolute right-3 top-1/2 -translate-y-1/2 text-gray-400 hover:text-gray-600"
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

        <p className="text-xs text-gray-400 text-center">
          La password debe tener al menos 8 caracteres. Se recomienda usar mayúsculas, Números y símbolos.
        </p>
      </form>
    </div>
  )
}
