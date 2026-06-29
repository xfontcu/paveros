/**
 * HTTP Client - PaverBD API Foundation
 *
 * Axios configurado con:
 * - withCredentials: true → envía cookie httpOnly con cada petición
 * - Interceptor RESPONSE: dispatch auth:expired en 401 (token expirado/invalido)
 * - ADR-010/ADR-014: Optimistic locking con ETag + If-Match
 *
 * SEGURIDAD: El JWT NUNCA se almacena en localStorage.
 * Se transmite exclusivamente como cookie httpOnly gestionada por el backend.
 */
import axios from 'axios'
import { logger } from '../../utils/logger'

// En dev el proxy de Vite redirige /api/v1 al backend; en Producción nginx hace lo mismo
const API_BASE = import.meta.env.VITE_API_BASE || '/api/v1'

export const api = axios.create({
  baseURL: API_BASE,
  headers: { 'Content-Type': 'application/json' },
  withCredentials: true,
})

// ---- CSRF Token Management ----
// Inicializa el token CSRF al startup. El middleware lo genera automáticamente
// en una cookie httpOnly, pero el frontend necesita acceso para enviarlo en el header.
export async function initializeCsrfToken(): Promise<void> {
  try {
    // Si el token ya está en el meta tag, no necesitamos inicializar
    const existingMeta = document.querySelector('meta[name="csrf-token"]')
    if (existingMeta?.getAttribute('content')) {
      logger.dev.debug('[CSRF] Token ya disponible en meta tag')
      return
    }

    // Llamar al endpoint que devuelve el token
    const response = await api.get<{ token: string }>('/auth/csrf')
    const token = response.data?.token

    if (token) {
      // Guardar en meta tag para que el request interceptor lo pueda usar
      if (!existingMeta) {
        const meta = document.createElement('meta')
        meta.name = 'csrf-token'
        meta.content = token
        document.head.appendChild(meta)
      } else {
        existingMeta.setAttribute('content', token)
      }
      logger.dev.debug('[CSRF] Token inicializado correctamente')
    } else {
      logger.warn('[CSRF] Respuesta vacía del endpoint /auth/csrf')
    }
  } catch (e) {
    logger.error('[CSRF] Error inicializando token:', e)
    // No bloquear la app si falla CSRF — el error se reportará en 403 en la primera mutación
  }
}

// ---- Auth restoration guard ----
// AuthContext activa este flag durante restore() para evitar que 401 tempranos
// causen logout antes de que la cookie se haya verificado.
let _authRestoring = true
let _auth401Count = 0
let _auth401Timer: ReturnType<typeof setTimeout> | null = null

export function setAuthRestoring(v: boolean): void {
  _authRestoring = v
  if (!v) _auth401Count = 0
}

// ---- ADR-010/ADR-014: Optimistic locking ETag cache ----
// Almacena ETags por clave: URL_BASE:ID (independiente del HTTP method).
// Diseno: GET cachea, PUT/PATCH lee. Mismo recurso = misma key.
const _etagCache = new Map<string, string>()

function _etagKey(urlBase: string, id: string): string {
  return `${urlBase}:${id}`
}

export function getEtagCache(urlBase: string, id?: string): string | undefined {
  if (!id) return undefined
  return _etagCache.get(_etagKey(urlBase, id))
}

export function setEtagCache(urlBase: string, id: string, etag: string): void {
  _etagCache.set(_etagKey(urlBase, id), etag)
}

export function clearEtagCache(urlBase: string, id?: string): void {
  if (!id) {
    // Limpiar todas las entradas que comiencen con urlBase
    for (const key of _etagCache.keys()) {
      if (key.startsWith(urlBase + ':')) {
        _etagCache.delete(key)
      }
    }
  } else {
    _etagCache.delete(_etagKey(urlBase, id))
  }
}

// ---- Response interceptor: maneja errores, 401 y ETag caching ----
api.interceptors.response.use(
  (response) => {
    // Cualquier respuesta OK resetea el counter y cancela el timer
    _auth401Count = 0
    if (_auth401Timer) {
      clearTimeout(_auth401Timer)
      _auth401Timer = null
    }

    // ADR-010/ADR-014: Cache ETag de respuestas GET
    if (response.status === 200 && response.config.method === 'get') {
      const etag = response.headers['etag']
      const url = response.config.url || ''

      if (etag && url) {
        // Extraer ID:
        //   1) UUID al final del path (PaverOS estandar uniqueidentifier)
        //   2) Fallback: response.data.id si el body lo trae
        const uuidMatch = url.match(/\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})(?:\?|$)/i)
        let id: string | undefined
        let urlBase: string | undefined
        if (uuidMatch) {
          id = uuidMatch[1]
          urlBase = url.substring(0, url.indexOf(id))
        } else if (response.data && typeof response.data === 'object' && typeof response.data.id === 'string') {
          id = response.data.id
          // Asume URL es ya el base del recurso (sin ID en path)
          urlBase = url.split('?')[0].replace(/\/$/, '') + '/'
        }
        if (id && urlBase) {
          setEtagCache(urlBase, id, etag)
        }
      }
    }

    return response
  },
  (error) => {
    const status = error.response?.status

    // ADR-010/ADR-014: Detectar 409 y emitir evento global
    if (status === 409) {
      const detail = error.response?.data
      window.dispatchEvent(
        new CustomEvent('optimistic-locking-conflict', {
          detail: {
            message: detail?.detail || 'Conflict',
            currentToken: detail?.current_token,
            table: detail?.table,
            id: detail?.id,
          },
        })
      )
    }

    if (status === 401) {
      // NO disparar auth:expired si:
      // 1. Estamos en la página de login
      // 2. AuthContext aún está restaurando la sesión
      if (!window.location.pathname.includes('/login') && !_authRestoring) {
        _auth401Count++

        // Solo disparar después de 3+ 401s consecutivos con debounce de 2s
        // Esto evita logout por race conditions al navegar rápido por el sidebar
        if (_auth401Count >= 3 && !_auth401Timer) {
          _auth401Timer = setTimeout(() => {
            // Verificar que seguimos con 401s (no se resolvió solo)
            if (_auth401Count >= 3) {
              logger.warn('[API 401] auth:expired dispatched after', _auth401Count, '401s')
              window.dispatchEvent(new Event('auth:expired'))
            }
            _auth401Timer = null
          }, 2000)
        }
      }
    }

    // No loguear 404 (rutas que no existen aún) ni 401 en login
    if (status !== 404 && (status !== 401 || !window.location.pathname.includes('/login'))) {
      logger.error('API Error:', status, error.config?.url, error.response?.data?.detail || error.message)
    }

    return Promise.reject(error)
  }
)

// ---- Request interceptor: agrega If-Match header para optimistic locking + CSRF token ----
api.interceptors.request.use((config) => {
  const method = (config.method || 'get').toLowerCase()

  // Agregar If-Match para PUT/PATCH si hay ETag en cache
  if ((method === 'put' || method === 'patch') && config.url) {
    const url = config.url
    // Extraer UUID del path (mismo regex que en GET cache)
    const uuidMatch = url.match(/\/([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})(?:\?|$)/i)
    if (uuidMatch) {
      const id = uuidMatch[1]
      const urlBase = url.substring(0, url.indexOf(id))
      const etag = getEtagCache(urlBase, id)
      if (etag) {
        config.headers['If-Match'] = etag
      }
    }
  }

  // Agregar CSRF token en header para mutaciones (POST/PUT/DELETE/PATCH)
  // El token se obtiene del meta tag o de la cookie (será lo mismo)
  if (['post', 'put', 'delete', 'patch'].includes(method)) {
    const csrfMeta = document.querySelector('meta[name="csrf-token"]')
    const csrfToken = csrfMeta?.getAttribute('content')
    if (csrfToken) {
      config.headers['X-CSRF-Token'] = csrfToken
    }
  }

  return config
})
