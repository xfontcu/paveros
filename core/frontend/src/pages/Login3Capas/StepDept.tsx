/**
 * StepDept.tsx - Sprint 3 UI Login3Capas
 *
 * Paso 1 (OBLIGATORIO): email + password + departamento.
 * Zero-Typing en campo departamento (Select desde maestro
 * /auth/departments-available?email=...).
 *
 * Tras login OK: setea dept_token + user en state padre; muestra botones de
 * escalada EMPRESA/GRUPO si security_level del usuario lo permite.
 */
import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { LogIn, AlertCircle, ArrowUpRight } from 'lucide-react'
import { login3capasApi } from './services/login3capas'
import {
  SECURITY_LEVEL_EMPRESA,
  SECURITY_LEVEL_GRUPO,
  type DepartmentOption,
  type Login3CapasUser,
} from './types/login3capas.types'

interface StepDeptProps {
  email: string
  password: string
  department_id: string
  user: Login3CapasUser | null
  onEmailChange: (v: string) => void
  onPasswordChange: (v: string) => void
  onDepartmentChange: (v: string) => void
  onDeptSuccess: (user: Login3CapasUser, deptToken: string) => void
  onGoToEmpresa: () => void
  onGoToGrupo: () => void
  onCompleteLoginNormal: () => void
}

export default function StepDept({
  email,
  password,
  department_id,
  user,
  onEmailChange,
  onPasswordChange,
  onDepartmentChange,
  onDeptSuccess,
  onGoToEmpresa,
  onGoToGrupo,
  onCompleteLoginNormal,
}: StepDeptProps) {
  const { t } = useTranslation()

  const [departments, setDepartments] = useState<DepartmentOption[]>([])
  const [loadingDepts, setLoadingDepts] = useState(false)
  const [loadingLogin, setLoadingLogin] = useState(false)
  const [error, setError] = useState<string | null>(null)

  // Auto-cargar departamentos cuando el email es valido (debounce 400ms)
  useEffect(() => {
    if (!email || !email.includes('@')) {
      setDepartments([])
      return
    }
    const handle = setTimeout(async () => {
      setLoadingDepts(true)
      try {
        const data = await login3capasApi.departmentsAvailable(email)
        setDepartments(data.departments)
        // Pre-seleccionar primary si solo hay uno o si hay primary
        const primary = data.departments.find(d => d.is_primary)
        if (primary && !department_id) {
          onDepartmentChange(primary.id)
        }
      } catch {
        // 404 / 422 = email desconocido: dropdown vacio (operario teclea otro).
        setDepartments([])
      } finally {
        setLoadingDepts(false)
      }
    }, 400)
    return () => clearTimeout(handle)
  }, [email, department_id, onDepartmentChange])

  const handleLogin = useCallback(
    async (e: React.FormEvent) => {
      e.preventDefault()
      setError(null)
      if (!email || !password || !department_id) {
        setError(t('auth.login3capas.error.missing_fields'))
        return
      }
      setLoadingLogin(true)
      try {
        const resp = await login3capasApi.loginDept({
          email,
          password,
          department_id,
        })
        onDeptSuccess(resp.user, resp.dept_token)
      } catch (err: unknown) {
        const msg =
          (err as { response?: { data?: { detail?: string } } })?.response?.data
            ?.detail || t('auth.login3capas.error.login_failed')
        setError(msg)
      } finally {
        setLoadingLogin(false)
      }
    },
    [email, password, department_id, onDeptSuccess, t],
  )

  const canShowEmpresa =
    user && user.security_level >= SECURITY_LEVEL_EMPRESA
  const canShowGrupo = user && user.security_level >= SECURITY_LEVEL_GRUPO

  return (
    <form onSubmit={handleLogin} className="space-y-5" data-testid="step-dept">
      <div className="text-xs text-gray-500 uppercase tracking-wider mb-2">
        {t('auth.login3capas.step_dept')}
      </div>

      {error && (
        <div
          className="flex items-center gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3"
          data-testid="step-dept-error"
        >
          <AlertCircle size={16} className="flex-shrink-0" />
          <span>{error}</span>
        </div>
      )}

      {/* Email */}
      <div className="space-y-1.5">
        <label className="block text-sm font-medium text-gray-300">
          {t('auth.login3capas.field_email')}
        </label>
        <input
          type="email"
          value={email}
          onChange={e => onEmailChange(e.target.value)}
          required
          autoFocus
          autoComplete="email"
          placeholder="usuario@paver.es"
          data-testid="email"
          disabled={!!user}
          className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-60"
        />
      </div>

      {/* Password */}
      <div className="space-y-1.5">
        <label className="block text-sm font-medium text-gray-300">
          {t('auth.login3capas.field_password')}
        </label>
        <input
          type="password"
          value={password}
          onChange={e => onPasswordChange(e.target.value)}
          required
          autoComplete="current-password"
          placeholder="••••••••"
          data-testid="password"
          disabled={!!user}
          className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-60"
        />
      </div>

      {/* Departamento (Zero-Typing: select desde maestro) */}
      <div className="space-y-1.5">
        <label className="block text-sm font-medium text-gray-300">
          {t('auth.login3capas.field_dept')}
        </label>
        <select
          value={department_id}
          onChange={e => onDepartmentChange(e.target.value)}
          required
          disabled={!!user || loadingDepts || departments.length === 0}
          data-testid="department"
          className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-60"
        >
          <option value="" disabled>
            {loadingDepts
              ? t('auth.login3capas.loading_depts')
              : departments.length === 0
                ? t('auth.login3capas.no_depts')
                : t('auth.login3capas.select_dept')}
          </option>
          {departments.map(d => (
            <option key={d.id} value={d.id}>
              {d.name}
              {d.is_primary ? ' (★)' : ''}
            </option>
          ))}
        </select>
      </div>

      {/* Boton Entrar */}
      {!user && (
        <button
          type="submit"
          disabled={loadingLogin || !email || !password || !department_id}
          data-testid="btn-dept"
          className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-gold px-4 py-2.5 text-sm font-semibold text-paver-dark transition-all hover:bg-paver-gold/90 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {loadingLogin ? (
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
            <LogIn size={16} />
          )}
          {loadingLogin
            ? t('auth.login3capas.signing_in')
            : t('auth.login3capas.btn_dept')}
        </button>
      )}

      {/* Tras login OK: continuar al dashboard o escalar */}
      {user && (
        <div className="space-y-2 pt-2 border-t border-white/10" data-testid="dept-success-actions">
          <div className="text-xs text-gray-400">
            {t('auth.login3capas.signed_in_as')}{' '}
            <span className="text-paver-gold font-medium">{user.full_name}</span>
            {user.department_name && (
              <>
                {' '}
                ·{' '}
                <span className="text-gray-300">{user.department_name}</span>
              </>
            )}
          </div>

          <button
            type="button"
            onClick={onCompleteLoginNormal}
            data-testid="btn-continue-dept"
            className="w-full rounded-lg bg-green-500/20 border border-green-500/30 px-4 py-2.5 text-sm font-medium text-green-300 hover:bg-green-500/30 transition-all"
          >
            {t('auth.login3capas.btn_continue_dept')}
          </button>

          {canShowEmpresa && (
            <button
              type="button"
              onClick={onGoToEmpresa}
              data-testid="btn-empresa"
              className="w-full flex items-center justify-center gap-2 rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm font-medium text-gray-300 hover:bg-white/10 transition-all"
            >
              <ArrowUpRight size={14} />
              {t('auth.login3capas.btn_empresa')}
            </button>
          )}

          {canShowGrupo && (
            <button
              type="button"
              onClick={onGoToGrupo}
              data-testid="btn-grupo-from-dept"
              className="w-full flex items-center justify-center gap-2 rounded-lg border border-red-500/20 bg-red-500/5 px-4 py-2.5 text-sm font-medium text-red-300 hover:bg-red-500/10 transition-all"
            >
              <ArrowUpRight size={14} />
              {t('auth.login3capas.btn_grupo')}
            </button>
          )}
        </div>
      )}
    </form>
  )
}
