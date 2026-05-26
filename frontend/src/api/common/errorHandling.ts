/**
 * Error Handling Utilities - PaverBD API
 */

export interface ApiErrorDetail {
  msg: string
  loc?: unknown[]
}

export interface ApiErrorResponse {
  response?: {
    data?: {
      detail?: string | ApiErrorDetail[]
    }
    status?: number
  }
  message?: string
}

/**
 * Extract readable error message from Axios or API error
 * Handles Pydantic v2 validation errors, detail strings, and generic messages
 */
export function getErrorMessage(err: unknown, fallback = 'Error inesperado'): string {
  if (!err || typeof err !== 'object') return fallback

  const e = err as ApiErrorResponse
  const detail = e.response?.data?.detail

  // Pydantic validation error array
  if (Array.isArray(detail) && detail.length > 0) {
    return detail
      .map((d) => {
        const field = Array.isArray(d.loc) ? d.loc.slice(1).join(' > ') : ''
        return field ? `${field}: ${d.msg}` : d.msg
      })
      .join(' | ')
  }

  // Simple detail string
  if (typeof detail === 'string') return detail

  // Generic error message
  if (e.message) return e.message

  return fallback
}

/**
 * Extract array from API response (flexible format handling)
 * Handles: plain array, {items: []}, or custom key
 */
export function extractItems<T>(data: unknown, key: string = 'items'): T[] {
  if (Array.isArray(data)) return data as T[]

  if (data && typeof data === 'object' && key in data) {
    const val = (data as Record<string, unknown>)[key]
    if (Array.isArray(val)) return val as T[]
  }

  return []
}

/**
 * Type guard: check if error is HTTP error
 */
export function isHttpError(err: unknown): err is ApiErrorResponse {
  return err !== null && typeof err === 'object' && 'response' in err
}

/**
 * Get HTTP status code from error
 */
export function getErrorStatus(err: unknown): number | undefined {
  if (isHttpError(err)) {
    return err.response?.status
  }
  return undefined
}

/**
 * Check if error is specific HTTP status
 */
export function isErrorStatus(err: unknown, status: number): boolean {
  return getErrorStatus(err) === status
}
