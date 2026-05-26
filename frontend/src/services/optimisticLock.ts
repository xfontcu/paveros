/**
 * optimisticLock.ts — Cache de ETag + headers If-Match (ADR-010/ADR-014)
 *
 * Comportamiento transparente:
 *   - Captura ETag de cada GET response y lo cachea por URL canonica
 *   - En cada PUT/PATCH/DELETE, inyecta If-Match si hay ETag cacheado para esa URL
 *   - En 409 (Conflict) y 428 (Precondition Required), emite evento
 *     'optimistic-locking-conflict' (consumido por useConflictHandler + ConflictDialog).
 *     En 428 limpia la cache para esa URL (forzando GET previo al proximo intento).
 *
 * No requiere modificar call sites existentes.
 */
import type { AxiosInstance, AxiosResponse, InternalAxiosRequestConfig } from 'axios'

// ── Cache ETag por URL canonica ─────────────────────────────────────────────
// Key: URL completa sin baseURL (ej. '/work-orders/abc-123')
// Value: ETag string (base64 del token BINARY(8))
const etagCache = new Map<string, string>()

function canonicalUrl(url: string | undefined, baseURL: string | undefined): string {
  if (!url) return ''
  if (baseURL && url.startsWith(baseURL)) {
    return url.slice(baseURL.length)
  }
  return url
}

export function getCachedETag(url: string): string | undefined {
  return etagCache.get(url)
}

export function clearETagCache(url?: string): void {
  if (url) etagCache.delete(url)
  else etagCache.clear()
}

// ── Interceptor RESPONSE: captura ETag de GET ───────────────────────────────
function captureETag(response: AxiosResponse): AxiosResponse {
  const etag = response.headers?.etag || response.headers?.ETag
  const method = (response.config?.method || '').toLowerCase()
  if (etag && method === 'get') {
    const key = canonicalUrl(response.config?.url, response.config?.baseURL)
    if (key) etagCache.set(key, etag)
  }
  return response
}

// ── Interceptor REQUEST: inyecta If-Match en escrituras ─────────────────────
function injectIfMatch(config: InternalAxiosRequestConfig): InternalAxiosRequestConfig {
  const method = (config.method || '').toLowerCase()
  if (method !== 'put' && method !== 'patch' && method !== 'delete') {
    return config
  }
  const key = canonicalUrl(config.url, config.baseURL)
  const etag = etagCache.get(key)
  if (etag && !config.headers.has('If-Match')) {
    config.headers.set('If-Match', etag)
  }
  return config
}

// ── Error handler: 409 (Conflict) y 428 (Precondition Required) ─────────────
interface ConflictPayload {
  message: string
  currentToken?: string
  table?: string
  id?: string
}

interface BackendErrorBody {
  detail?:
    | string
    | {
        detail?: string
        current_token?: string
        table?: string
        id?: string
        hint?: string
      }
}

function emitConflict(eventName: string, body: BackendErrorBody | undefined, url: string): void {
  const detailField = body?.detail
  let payload: ConflictPayload
  if (detailField && typeof detailField === 'object') {
    payload = {
      message: detailField.detail || 'Conflict',
      currentToken: detailField.current_token,
      table: detailField.table,
      id: detailField.id,
    }
  } else if (typeof detailField === 'string') {
    payload = { message: detailField }
  } else {
    payload = { message: 'Conflict' }
  }

  // Refrescar cache local con el current_token si vino (deja al usuario
  // reintentar inmediatamente sin GET adicional).
  if (payload.currentToken && url) {
    etagCache.set(url, payload.currentToken)
  } else if (url) {
    etagCache.delete(url)
  }

  window.dispatchEvent(new CustomEvent(eventName, { detail: payload }))
}

// ── Instalacion en axios instance ───────────────────────────────────────────
export function installOptimisticLock(api: AxiosInstance): void {
  api.interceptors.request.use(injectIfMatch)
  api.interceptors.response.use(captureETag, (err) => {
    const status = err?.response?.status
    const url = canonicalUrl(err?.config?.url, err?.config?.baseURL)
    if (status === 409 || status === 428) {
      if (status === 428 && url) etagCache.delete(url)
      emitConflict('optimistic-locking-conflict', err.response?.data, url)
    }
    return Promise.reject(err)
  })
}
