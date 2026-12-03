/**
 * AuthContext - Gestión centralizada de autenticación JWT
 * PaverBD
 *
 * El JWT se envía SOLO como cookie httpOnly (gestionada por el backend).
 * En localStorage solo se guarda datos de display del usuario (no sensibles).
 * Al montar, se valida la sesión llamando a /auth/me.
 */
import { createContext, useContext, useState, useEffect, useCallback, useRef, type ReactNode } from 'react'
import api, { setAuthRestoring } from '../services/api'
import { setLanguageFromToken } from '../i18n'
import { useBehavioralTracking } from '../hooks/useBehavioralTracking'

// ---------- Tipos ----------
export interface AuthUser {
  staff_id: string
  email: string
  company_id: number
  full_name: string
  nickname: string | null
  employee_code: string
  // Cúpula Cuántica (dome_iam)
  role_code: string
  role_name: string
  security_level: number
  permissions: string[]
  // Cadena departamento -> Nexus Box -> Cúpula (Mig 080)
  department_id: string | null
  department_code: string | null
  department_name: string | null
  box_id: string | null
  box_code: string | null
  cupula_scope_id: string | null
  cupula_scope: string | null
}

/** Resultado de login: sesión iniciada, segundo factor requerido o enrolamiento obligatorio (ADR-040). */
export type LoginOutcome =
  | { status: 'ok' }
  | { status: 'mfa_required'; mfaToken: string }
  | { status: 'enrollment_required'; enrollToken: string; message: string }

interface AuthState {
  user: AuthUser | null
  token: string | null
  isAuthenticated: boolean
  isLoading: boolean
  showTimeoutWarning: boolean
  login: (email: string, password: string) => Promise<LoginOutcome>
  completeMfa: (mfaToken: string, code: string) => Promise<void>
  devLogin: () => Promise<void>
  logout: () => void
  dismissTimeoutWarning: () => void
}

// ---------- Constantes ----------
const USER_KEY = 'paver_user'
const INACTIVITY_TIMEOUT_MS = 30 * 60 * 1000   // 30 minutos
const WARNING_BEFORE_MS = 5 * 60 * 1000         // Aviso a los 25 minutos (5 min antes)

// ---------- Context ----------
const AuthContext = createContext<AuthState | undefined>(undefined)

// ---------- Provider ----------
export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<AuthUser | null>(null)
  // token se mantiene en memoria (nunca en localStorage); se usa como flag de sesión activa
  const [token, setToken] = useState<string | null>(null)
  const [isLoading, setIsLoading] = useState(true)
  const [showTimeoutWarning, setShowTimeoutWarning] = useState(false)

  const logoutTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null)
  const warningTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null)

  // Behavioral tracking: activado solo si usuario autenticado
  useBehavioralTracking(!!user && !!token)

  // Restaurar sesión al montar: validar cookie httpOnly llamando a /auth/me
  useEffect(() => {
    const restore = async () => {
      setAuthRestoring(true)  // Bloquear auth:expired durante restore
      try {
        const res = await api.get('/auth/me')
        const userData = res.data.user ?? res.data
        setUser(userData as AuthUser)
        setToken('cookie')
        localStorage.setItem(USER_KEY, JSON.stringify(userData))
        if (userData.language) {
          setLanguageFromToken(userData.language)
        }
      } catch {
        localStorage.removeItem(USER_KEY)
      }
      setIsLoading(false)
      // Delay para que React Query no dispare 401 antes de que el estado se propague
      setTimeout(() => setAuthRestoring(false), 500)
    }
    restore()
  }, [])

  // Aplica una sesión emitida por el backend (cookie httpOnly + datos de display)
  const applySession = useCallback((data: { access_token?: string; user: unknown }) => {
    const { access_token, user: userData } = data

    // El backend setea la cookie httpOnly; solo guardamos datos de display
    localStorage.setItem(USER_KEY, JSON.stringify(userData))

    setToken(access_token || 'cookie')  // mantener en memoria, no en localStorage
    setUser(userData as AuthUser)

    // Aplicar idioma del usuario desde el token recibido
    try {
      if (access_token) {
        const parts = access_token.split('.')
        if (parts.length === 3) {
          const payload = JSON.parse(atob(parts[1]))
          setLanguageFromToken(payload.language)
        }
      }
    } catch { /* silent */ }
  }, [])

  // Login: el backend puede responder con sesión, con challenge MFA o con enrolamiento obligatorio
  const login = useCallback(async (email: string, password: string): Promise<LoginOutcome> => {
    try {
      const res = await api.post('/auth/login', { email, password })
      if (res.data?.mfa_required) {
        return { status: 'mfa_required', mfaToken: res.data.mfa_token }
      }
      applySession(res.data)
      return { status: 'ok' }
    } catch (err) {
      const resp = (err as { response?: { status?: number; data?: Record<string, unknown> } }).response
      if (resp?.status === 403 && resp.data?.code === 'mfa_enrollment_required' && typeof resp.data.enroll_token === 'string') {
        return {
          status: 'enrollment_required',
          enrollToken: resp.data.enroll_token,
          message: typeof resp.data.detail === 'string' ? resp.data.detail : '',
        }
      }
      throw err
    }
  }, [applySession])

  // Segundo factor: canjea el código TOTP por sesión
  const completeMfa = useCallback(async (mfaToken: string, code: string) => {
    const res = await api.post('/auth/mfa/verify', { mfa_token: mfaToken, code })
    applySession(res.data)
  }, [applySession])

  // Dev login: modo IMPLEMENTACIÓN, sin email/password
  const devLogin = useCallback(async () => {
    const res = await api.post('/auth/dev-login')
    const { access_token, user: userData } = res.data
    localStorage.setItem(USER_KEY, JSON.stringify(userData))
    setToken(access_token || 'cookie')
    setUser(userData as AuthUser)
  }, [])

  // Logout: borra cookie httpOnly en backend + limpia localStorage de datos de display.
  // ADR-010 A3.1: esperamos la respuesta backend antes de limpiar estado local.
  // Si backend falla, dejamos la sesion local en pie (no falso cierre de sesion).
  // El usuario puede reintentar; si la cookie quedo huerfana en el backend, el
  // siguiente request fallara con 401 y el listener auth:expired forzara logout limpio.
  const logout = useCallback(async () => {
    try {
      await api.post('/auth/logout')
    } catch {
      // Backend no respondio; cookie puede haber quedado. Continuamos cleanup
      // local pero marcamos para que la proxima request reintente o 401-redirija.
    }
    localStorage.removeItem(USER_KEY)
    setToken(null)
    setUser(null)
    setShowTimeoutWarning(false)
  }, [])

  const dismissTimeoutWarning = useCallback(() => {
    setShowTimeoutWarning(false)
  }, [])

  // ---------- Listen for auth:expired from API interceptor ----------
  useEffect(() => {
    const handleAuthExpired = () => logout()
    window.addEventListener('auth:expired', handleAuthExpired)
    return () => window.removeEventListener('auth:expired', handleAuthExpired)
  }, [logout])

  // ---------- Listen for auth:refresh (after dev-login) ----------
  useEffect(() => {
    const handleAuthRefresh = async () => {
      try {
        const res = await api.get('/auth/me')
        const userData = res.data.user ?? res.data
        setUser(userData as AuthUser)
        setToken('cookie')
        localStorage.setItem(USER_KEY, JSON.stringify(userData))
      } catch { /* silent */ }
    }
    window.addEventListener('auth:refresh', handleAuthRefresh)
    return () => window.removeEventListener('auth:refresh', handleAuthRefresh)
  }, [])

  // ---------- Inactivity timer ----------
  const resetInactivityTimer = useCallback(() => {
    if (logoutTimerRef.current) clearTimeout(logoutTimerRef.current)
    if (warningTimerRef.current) clearTimeout(warningTimerRef.current)
    setShowTimeoutWarning(false)

    warningTimerRef.current = setTimeout(() => {
      setShowTimeoutWarning(true)
    }, INACTIVITY_TIMEOUT_MS - WARNING_BEFORE_MS)

    logoutTimerRef.current = setTimeout(() => {
      logout()
    }, INACTIVITY_TIMEOUT_MS)
  }, [logout])

  useEffect(() => {
    if (!token || !user) {
      // No hay sesión activa, limpiar timers
      if (logoutTimerRef.current) clearTimeout(logoutTimerRef.current)
      if (warningTimerRef.current) clearTimeout(warningTimerRef.current)
      return
    }

    const events = ['mousemove', 'keydown', 'click', 'scroll', 'touchstart'] as const
    const handleActivity = () => resetInactivityTimer()

    // Iniciar timer
    resetInactivityTimer()

    for (const evt of events) {
      window.addEventListener(evt, handleActivity, { passive: true })
    }

    return () => {
      for (const evt of events) {
        window.removeEventListener(evt, handleActivity)
      }
      if (logoutTimerRef.current) clearTimeout(logoutTimerRef.current)
      if (warningTimerRef.current) clearTimeout(warningTimerRef.current)
    }
  }, [token, user, resetInactivityTimer])

  return (
    <AuthContext.Provider value={{
      user,
      token,
      isAuthenticated: !!token && !!user,
      isLoading,
      showTimeoutWarning,
      login,
      completeMfa,
      devLogin,
      logout,
      dismissTimeoutWarning,
    }}>
      {children}
    </AuthContext.Provider>
  )
}

// ---------- Hook ----------
export function useAuth(): AuthState {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth debe usarse dentro de <AuthProvider>')
  return ctx
}

// USER_KEY exportado por si algún componente necesita leer datos de display
export { USER_KEY }
