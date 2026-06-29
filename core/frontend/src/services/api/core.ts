/**
 * api/core.ts — Cliente axios base + helpers + interceptors de sesion
 *
 * Este modulo es el unico que importa axios directamente.
 * Se incluye en el chunk pre-login (vendor-runtime) para que AuthContext
 * solo arrastre ~50 LOC en lugar de las 1600+ del barrel completo.
 *
 * SEGURIDAD: El JWT NUNCA se almacena en localStorage.
 * Se transmite exclusivamente como cookie httpOnly gestionada por el backend.
 */
import axios from 'axios'
import { installOptimisticLock } from '../optimisticLock'
import { logger } from '../../utils/logger'

// En dev el proxy de Vite redirige /api/v1 al backend; en Produccion nginx hace lo mismo
const API_BASE = import.meta.env.VITE_API_BASE || '/api/v1'

export const axiosInstance = axios.create({
  baseURL: API_BASE,
  headers: { 'Content-Type': 'application/json' },
  withCredentials: true,
  // ADR-011 / sesion 2026-05-20: sin timeout default, una respuesta colgada del
  // Vite proxy (ECONNRESET tras restart backend) dejaba AuthContext en
  // "Verificando sesion..." infinito. 30s es generoso para queries normales;
  // endpoints largos (e.g. AI chat) overridean este timeout.
  timeout: 30000,
})

// ---- Helper: extraer mensaje de error legible de cualquier error Axios/API ----
export function getErrorMessage(err: unknown, fallback = 'Error inesperado'): string {
  if (!err || typeof err !== 'object') return fallback
  const e = err as {
    response?: { data?: { detail?: string | { msg: string; loc?: unknown[] }[] }; status?: number }
    message?: string
  }
  const detail = e.response?.data?.detail
  if (typeof detail === 'string') return detail
  if (Array.isArray(detail) && detail.length > 0) {
    return detail
      .map(d => {
        const field = Array.isArray(d.loc) ? d.loc.slice(1).join(' > ') : ''
        return field ? `${field}: ${d.msg}` : d.msg
      })
      .join(' | ')
  }
  if (e.message) return e.message
  return fallback
}

/**
 * Extract an array from an API response that may be:
 *  - a plain array
 *  - an object with { items: T[] }
 *  - an object with a custom key containing T[]
 */
export function extractItems<T>(data: unknown, key: string = 'items'): T[] {
  if (Array.isArray(data)) return data as T[]
  if (data && typeof data === 'object' && key in data) {
    const val = (data as Record<string, unknown>)[key]
    if (Array.isArray(val)) return val as T[]
  }
  return []
}

// ---- Guard: evitar auth:expired mientras se restaura la sesion ----
let _authRestoring = true
let _auth401Count = 0
let _auth401Timer: ReturnType<typeof setTimeout> | null = null

export function setAuthRestoring(v: boolean) {
  _authRestoring = v
  if (!v) _auth401Count = 0
}

// ---- Rate limiting: protección contra brute force ----
const RATE_LIMIT_MAX_REQUESTS = 10
const RATE_LIMIT_WINDOW_MS = 10000 // 10 segundos
const requestTimestamps: { [key: string]: number[] } = {}

function getRateLimitKey(config: any): string {
  // Rate limit por método + path
  return `${config.method?.toUpperCase() || 'GET'}:${config.url || ''}`
}

function checkRateLimit(config: any): { allowed: boolean; message?: string } {
  const key = getRateLimitKey(config)
  const now = Date.now()

  if (!requestTimestamps[key]) {
    requestTimestamps[key] = [now]
    return { allowed: true }
  }

  // Limpiar timestamps antiguos
  requestTimestamps[key] = requestTimestamps[key].filter(ts => now - ts < RATE_LIMIT_WINDOW_MS)

  if (requestTimestamps[key].length >= RATE_LIMIT_MAX_REQUESTS) {
    const oldestTimestamp = requestTimestamps[key][0]
    const waitTime = Math.ceil((RATE_LIMIT_WINDOW_MS - (now - oldestTimestamp)) / 1000)
    return {
      allowed: false,
      message: `Too many requests. Please wait ${waitTime} seconds.`
    }
  }

  requestTimestamps[key].push(now)
  return { allowed: true }
}

// ---- Optimistic locking interceptors ----
installOptimisticLock(axiosInstance)

// ---- REQUEST interceptor: rate limiting ----
axiosInstance.interceptors.request.use(
  (config) => {
    const rateCheck = checkRateLimit(config)
    if (!rateCheck.allowed) {
      // Rechazar request bloqueado por rate limit
      const error: any = new Error(rateCheck.message)
      error.config = config
      error.isRateLimited = true
      return Promise.reject(error)
    }
    return config
  },
  (err) => Promise.reject(err)
)

// ---- RESPONSE interceptor: maneja errores y 401 ----
axiosInstance.interceptors.response.use(
  (r) => {
    _auth401Count = 0
    if (_auth401Timer) {
      clearTimeout(_auth401Timer)
      _auth401Timer = null
    }
    return r
  },
  (err) => {
    const status = err.response?.status
    if (status === 401) {
      if (!window.location.pathname.includes('/login') && !_authRestoring) {
        _auth401Count++
        if (_auth401Count >= 3 && !_auth401Timer) {
          _auth401Timer = setTimeout(() => {
            if (_auth401Count >= 3) {
              logger.warn('[API 401] auth:expired dispatched after', _auth401Count, '401s')
              window.dispatchEvent(new Event('auth:expired'))
            }
            _auth401Timer = null
          }, 2000)
        }
      }
    }
    if (
      status !== 404 &&
      (status !== 401 || !window.location.pathname.includes('/login'))
    ) {
      logger.error(
        'API Error:',
        status,
        err.config?.url,
        err.response?.data?.detail || err.message,
      )
    }
    return Promise.reject(err)
  },
)

// Exportacion default para compatibilidad con importaciones existentes de `api` (instancia axios)
export default axiosInstance
