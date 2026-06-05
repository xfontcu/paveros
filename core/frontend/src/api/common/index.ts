/**
 * Common API Utilities - Export Index
 */

export { api, setAuthRestoring } from './httpClient'
export {
  getErrorMessage,
  extractItems,
  isHttpError,
  getErrorStatus,
  isErrorStatus,
  type ApiErrorDetail,
  type ApiErrorResponse,
} from './errorHandling'
export {
  API_BASE,
  REQUEST_TIMEOUTS,
  QUERY_KEYS,
  HTTP_STATUS,
  DEFAULT_HEADERS,
  RETRY_CONFIG,
} from './requestConfig'
