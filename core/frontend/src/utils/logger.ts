/**
 * logger.ts — Wrapper centralizado de logging PaverOS
 *
 * Captura las referencias nativas de console al tiempo de importación del módulo
 * (antes de que security.ts las sobreescriba con noop en PROD).
 *
 * API pública:
 *   logger.dev.log(...)   — solo en DEV (import.meta.env.DEV). Silenciado en PROD.
 *   logger.dev.warn(...)  — solo en DEV. Silenciado en PROD.
 *   logger.dev.debug(...) — solo en DEV. Silenciado en PROD.
 *   logger.warn(...)      — siempre visible. Usar para advertencias operativas relevantes en PROD.
 *   logger.error(...)     — siempre visible. Usar para errores genuinos que necesitan diagnóstico.
 *
 * Convención:
 *   - console.log   → logger.dev.log   (si es debug) o eliminar si es ruido puro
 *   - console.debug → logger.dev.debug
 *   - console.warn  → logger.warn      (si es operativo/seguridad) o logger.dev.warn (si es solo debug)
 *   - console.error → logger.error     (siempre es error genuino)
 */

// Capturamos referencias nativas ANTES de que security.ts las machaque con noop en PROD
const _nativeLog   = console.log.bind(console)
const _nativeWarn  = console.warn.bind(console)
const _nativeError = console.error.bind(console)
const _nativeDebug = console.debug.bind(console)

const isDev = import.meta.env.DEV

/** Métodos disponibles solo en DEV — silenciados en PROD */
const dev = {
  log:   isDev ? _nativeLog   : () => {},
  warn:  isDev ? _nativeWarn  : () => {},
  debug: isDev ? _nativeDebug : () => {},
}

/**
 * logger — objeto principal exportado.
 *
 * logger.dev.*  → solo en desarrollo
 * logger.warn   → siempre (advertencias operativas / seguridad)
 * logger.error  → siempre (errores genuinos)
 */
export const logger = {
  dev,
  /** Advertencia operativa visible en PROD (seguridad, API fallback, RLS drift…) */
  warn:  _nativeWarn,
  /** Error genuino visible en PROD (fallo de operación, excepción inesperada…) */
  error: _nativeError,
}

export default logger
