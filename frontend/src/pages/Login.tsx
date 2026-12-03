/**
 * Página de Login - PaverOS
 * Modo IMPLEMENTACION: acceso directo con botón único.
 * Modo REAL: formulario email + password.
 */
import { useState, useEffect, type FormEvent } from 'react'
import { useNavigate, useLocation } from 'react-router-dom'
import { useAuth } from '../contexts/AuthContext'
import { LogIn, AlertCircle, Zap, Key, Fingerprint, Eye } from 'lucide-react'
import api from '../services/api'
import MfaChallenge from '../components/MfaChallenge'
import { useTranslation } from 'react-i18next'

export default function Login() {
  const { t } = useTranslation()
  const { login, completeMfa } = useAuth()
  const navigate = useNavigate()
  const location = useLocation()

  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)
  // Segundo paso MFA (ADR-040): null = formulario de credenciales
  const [mfaStep, setMfaStep] = useState<null | { mode: 'verify' | 'enroll'; token: string; message?: string }>(null)
  const [devMode, setDevMode] = useState(false) // Default: modo seguro (fail closed)

  // Frontend gate: el botón dev-login SOLO se muestra en builds dev de Vite.
  // import.meta.env.DEV === true ↔ npm run dev. En production build (npm run build) es false
  // y el botón nunca aparece aunque el backend devuelva mode='IMPLEMENTACION'.
  const isViteDev = import.meta.env.DEV

  const from = (location.state as { from?: { pathname: string } })?.from?.pathname || '/'

  // Detectar modo del sistema (solo en dev)
  useEffect(() => {
    if (!isViteDev) return
    api.get('/auth/system-mode').then(res => {
      setDevMode(res.data?.mode === 'IMPLEMENTACION')
    }).catch(() => {
      setDevMode(false) // Si falla, fail closed (modo seguro)
    })
  }, [isViteDev])

  // Dev login directo (modo IMPLEMENTACION)
  async function handleDevLogin() {
    setError('')
    setLoading(true)
    try {
      // 1. Login: backend setea cookie httpOnly
      await api.post('/auth/dev-login')
      // 2. Verificar que la cookie funcióna
      const me = await api.get('/auth/me')
      const userData = me.data.user ?? me.data
      // 3. Guardar datos display
      localStorage.setItem('paver_user', JSON.stringify(userData))
      // 4. Full page reload (la cookie ya esta, AuthContext.restore() la leera)
      window.location.replace(from || '/')
    } catch (err: unknown) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(msg || 'Error de conexión con el servidor.')
      setLoading(false)
    }
  }

  // Login normal con email/password
  async function handleSubmit(e: FormEvent) {
    e.preventDefault()
    setError('')
    setLoading(true)
    try {
      const outcome = await login(email, password)
      if (outcome.status === 'ok') {
        navigate(from, { replace: true })
      } else if (outcome.status === 'mfa_required') {
        setMfaStep({ mode: 'verify', token: outcome.mfaToken })
      } else {
        setMfaStep({ mode: 'enroll', token: outcome.enrollToken, message: outcome.message })
      }
    } catch (err: unknown) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(msg || 'Error de conexión. Verifique el servidor.')
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center bg-paver-dark relative overflow-hidden">
      {/* Fondo decorativo */}
      <div className="absolute inset-0">
        <div className="absolute top-0 left-0 w-96 h-96 bg-paver-blue/20 rounded-full -translate-x-1/2 -translate-y-1/2 blur-3xl" />
        <div className="absolute bottom-0 right-0 w-96 h-96 bg-paver-gold/10 rounded-full translate-x-1/2 translate-y-1/2 blur-3xl" />
      </div>

      {/* Card de login */}
      <div className="relative z-10 w-full max-w-md mx-4">
        <div className="bg-white/5 backdrop-blur-xl rounded-2xl border border-white/10 p-8 shadow-2xl">

          {/* Logo y branding */}
          <div className="text-center mb-8">
            <img src="/logo-paver.jpg" alt="Paver" className="w-20 h-20 mx-auto rounded-2xl object-contain bg-white/90 p-1.5 mb-4 shadow-lg" />
            <h1 className="text-2xl font-bold text-white">{t('login.title')}</h1>
            <p className="text-sm text-gray-500 dark:text-gray-400 mt-1"></p>
          </div>

          {/* Error */}
          {error && (
            <div className="flex items-center gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3 mb-5">
              <AlertCircle size={16} className="flex-shrink-0" />
              <span>{error}</span>
            </div>
          )}

          {devMode ? (
            /* ---- MODO IMPLEMENTACION: Botón directo ---- */
            <div className="space-y-5">
              <div className="bg-amber-500/10 border border-amber-500/20 rounded-lg px-4 py-3 text-center">
                <span className="text-xs font-medium text-amber-400">MODO IMPLEMENTACIÓN</span>
              </div>

              <button
                onClick={handleDevLogin}
                disabled={loading}
                className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-gold px-4 py-3 text-sm font-semibold text-paver-dark transition-all hover:bg-paver-gold/90 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-50 disabled:cursor-not-allowed"
              >
                {loading ? (
                  <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                    <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                    <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                  </svg>
                ) : (
                  <Zap size={18} />
                )}
                {loading ? 'Entrando...' : 'Entrar a PaverOS'}
              </button>

              <button
                onClick={() => setDevMode(false)}
                className="w-full text-xs text-gray-600 dark:text-gray-300 hover:text-gray-400 transition-colors"
              >
                Usar login con credenciales
              </button>
            </div>
          ) : (
            /* ---- MODO REAL: Formulario email/password (+ segundo paso MFA) ---- */
            mfaStep ? (
              <MfaChallenge
                mode={mfaStep.mode}
                token={mfaStep.token}
                message={mfaStep.message}
                onVerify={code => completeMfa(mfaStep.token, code)}
                onDone={() => {
                  if (mfaStep.mode === 'verify') {
                    navigate(from, { replace: true })
                  } else {
                    setMfaStep(null)
                    setPassword('')
                  }
                }}
                onCancel={() => { setMfaStep(null); setPassword(''); setError('') }}
              />
            ) : (
            <form onSubmit={handleSubmit} className="space-y-5">
              <div className="space-y-1.5">
                <label className="block text-sm font-medium text-gray-300">{t('login.emailLabel')}</label>
                <input
                  type="email"
                  value={email}
                  onChange={e => setEmail(e.target.value)}
                  required
                  autoFocus
                  autoComplete="email"
                  placeholder="usuario@paver.com"
                  className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 transition-colors focus:outline-none focus:ring-2 focus:ring-paver-gold/50 focus:border-paver-gold/50"
                />
              </div>

              <div className="space-y-1.5">
                <label className="block text-sm font-medium text-gray-300">{t('login.passwordLabel')}</label>
                <input
                  type="password"
                  value={password}
                  onChange={e => setPassword(e.target.value)}
                  required
                  autoComplete="current-password"
                  placeholder="••••••••"
                  className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 transition-colors focus:outline-none focus:ring-2 focus:ring-paver-gold/50 focus:border-paver-gold/50"
                />
              </div>

              <button
                type="submit"
                disabled={loading}
                className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-gold px-4 py-2.5 text-sm font-semibold text-paver-dark transition-all hover:bg-paver-gold/90 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-50 disabled:cursor-not-allowed"
              >
                {loading ? (
                  <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                    <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                    <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                  </svg>
                ) : (
                  <LogIn size={16} />
                )}
                {loading ? 'Iniciando sesión...' : 'Iniciar Sesión'}
              </button>

              <button
                type="button"
                onClick={() => setDevMode(true)}
                className="w-full text-xs text-gray-600 dark:text-gray-300 hover:text-gray-400 transition-colors"
              >
                Acceso rápido (modo implementación)
              </button>

              {/* Divider */}
              <div className="relative flex items-center my-6">
                <div className="flex-grow border-t border-white/10" />
                <span className="flex-shrink-0 px-2 text-xs text-gray-600 dark:text-gray-300">O autenticación biométrica</span>
                <div className="flex-grow border-t border-white/10" />
              </div>

              {/* FIDO2 Biometric Buttons */}
              <div className="space-y-2">
                <button
                  type="button"
                  onClick={() => navigate('/auth/passwordless-login')}
                  className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-blue/20 border border-paver-blue/30 px-4 py-2.5 text-sm font-medium text-paver-blue hover:bg-paver-blue/30 transition-all focus:outline-none focus:ring-2 focus:ring-paver-blue/50"
                >
                  <Key size={16} />
                  🔐 Login sin Contraseña
                </button>

                <button
                  type="button"
                  onClick={() => navigate('/auth/biometric-enrollment')}
                  className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-blue/20 border border-paver-blue/30 px-4 py-2.5 text-sm font-medium text-paver-blue hover:bg-paver-blue/30 transition-all focus:outline-none focus:ring-2 focus:ring-paver-blue/50"
                >
                  <Fingerprint size={16} />
                  📱 Registrar Biométrico
                </button>

                <button
                  type="button"
                  onClick={() => navigate('/auth/biometric-verify')}
                  className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-blue/20 border border-paver-blue/30 px-4 py-2.5 text-sm font-medium text-paver-blue hover:bg-paver-blue/30 transition-all focus:outline-none focus:ring-2 focus:ring-paver-blue/50"
                >
                  <Eye size={16} />
                  ✓ Verificar Biométrico
                </button>
              </div>
            </form>
            )
          )}

          {/* Footer */}
          <div className="mt-6 pt-6 border-t border-white/5 text-center text-xs text-gray-600 dark:text-gray-300">
            by Fontcu
          </div>
        </div>
      </div>
    </div>
  )
}
