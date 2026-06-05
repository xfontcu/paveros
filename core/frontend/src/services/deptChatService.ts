/**
 * deptChatService.ts — Cliente frontend para chat departamental
 *
 * Consume los endpoints `/chat` expuestos por el backend para cada
 * caja-IA departamental. La pantalla `DeptChatPage` usa este servicio
 * para alternar entre la IA de Ingenieria y la Security AI defensiva.
 *
 *  - POST /api/v1/ingenieria-chat/chat  -> RAG corpus Ingenieria (Caja 15)
 *  - POST /api/v1/security-ai/chat       -> IA defensiva Security AI (Caja 40)
 *  - GET  /api/v1/<dept>/health          -> health probe rapido
 *
 * Diseño:
 *  - Reutiliza axiosInstance compartido (httpOnly cookies, interceptores).
 *  - Timeout 120s por defecto (LLM locales pueden tardar en respuestas largas).
 *  - Adapta snake_case -> camelCase para no exponer snake al UI.
 *  - Mensajes de error user-friendly via classifyDeptChatError().
 *
 * NOTA: este modulo es paralelo a llmService.ts. llmService.ts apunta a los
 * legacy /query; este apunta a los nuevos /chat (que estan siendo
 * implementados por otro Sonnet en backend). Convivencia controlada.
 *
 * Referencias:
 *  - Constitución PaverOS §16 Caja 15 + §40 Caja Ciberseguridad
 *  - ADR-025 Enjambre Hub-Cajas (IAs locales por dept)
 *  - feedback_ias_locales_bajo_ingenieria.md
 */
import { axiosInstance as api, getErrorMessage } from './api/core'

// ─── Identidad de la caja-IA destino ──────────────────────────────────────

export type DeptChannel = 'ingenieria' | 'security'

const ENDPOINT_BY_CHANNEL: Record<DeptChannel, string> = {
  ingenieria: '/ingenieria-chat/chat',
  security: '/security-ai/chat',
}

const HEALTH_ENDPOINT_BY_CHANNEL: Record<DeptChannel, string> = {
  ingenieria: '/ingenieria-chat/health',
  security: '/security-ai/health',
}

// ─── Tipos publicos (camelCase) ───────────────────────────────────────────

export interface ChatHistoryMessage {
  role: 'user' | 'assistant'
  content: string
}

export interface DeptChatRequest {
  message: string
  /** Optional conversation history (last N turns). Backend may truncate. */
  history?: ChatHistoryMessage[]
  /** Optional analyst-supplied context (IoC, ADR id, log fragment...). */
  context?: string
  /** Number of corpus chunks for RAG retrieval (ingenieria channel only). */
  topK?: number
}

export interface DeptChatSource {
  sourcePath: string
  chunkIdx: number
  similarity: number
}

export interface DeptChatResponse {
  answer: string
  sources: DeptChatSource[]
  model: string
  msTotal: number
  /** Defensive-AI metadata (security channel only). */
  safetyChecked?: boolean
  classification?: string
  adrReferences?: string[]
}

export interface DeptChatHealth {
  ok: boolean
  model: string | null
  modelLoaded: boolean
  lastError: string | null
  msResponseAvg: number | null
}

// ─── Snake-case raw shapes (backend) ──────────────────────────────────────

interface RawSource {
  source_path: string
  chunk_idx: number
  similarity: number
}

interface RawChatResponse {
  answer?: string
  response?: string  // security channel uses 'response'
  sources?: RawSource[]
  model: string
  ms_total: number
  safety_checked?: boolean
  classification?: string
  adr_references?: string[]
}

interface RawHealth {
  ok: boolean
  model: string | null
  model_loaded: boolean
  last_error: string | null
  ms_response_avg: number | null
}

// ─── Adapters ─────────────────────────────────────────────────────────────

function toResponse(raw: RawChatResponse): DeptChatResponse {
  return {
    answer: raw.answer ?? raw.response ?? '',
    sources: (raw.sources ?? []).map((s) => ({
      sourcePath: s.source_path,
      chunkIdx: s.chunk_idx,
      similarity: s.similarity,
    })),
    model: raw.model,
    msTotal: raw.ms_total,
    safetyChecked: raw.safety_checked,
    classification: raw.classification,
    adrReferences: raw.adr_references,
  }
}

function toHealth(raw: RawHealth): DeptChatHealth {
  return {
    ok: raw.ok,
    model: raw.model,
    modelLoaded: raw.model_loaded,
    lastError: raw.last_error,
    msResponseAvg: raw.ms_response_avg,
  }
}

const FALLBACK_HEALTH: DeptChatHealth = {
  ok: false,
  model: null,
  modelLoaded: false,
  lastError: 'unreachable',
  msResponseAvg: null,
}

// ─── Timeouts ─────────────────────────────────────────────────────────────

const LLM_TIMEOUT_MS = 120_000
const HEALTH_TIMEOUT_MS = 5_000

// ─── API publica ──────────────────────────────────────────────────────────

export const deptChatService = {
  /**
   * Envia un mensaje a la caja-IA seleccionada.
   * @param channel  'ingenieria' | 'security'
   * @param payload  Cuerpo de la peticion (message + history + context + topK)
   * @throws AxiosError si el backend no esta accesible o devuelve != 2xx
   */
  sendMessage: async (
    channel: DeptChannel,
    payload: DeptChatRequest,
  ): Promise<DeptChatResponse> => {
    const endpoint = ENDPOINT_BY_CHANNEL[channel]
    const body: Record<string, unknown> = { message: payload.message }
    if (payload.history && payload.history.length > 0) {
      body.history = payload.history.map((h) => ({ role: h.role, content: h.content }))
    }
    if (payload.context) body.context = payload.context
    if (payload.topK !== undefined) body.top_k = payload.topK

    const res = await api.post<RawChatResponse>(endpoint, body, {
      timeout: LLM_TIMEOUT_MS,
    })
    return toResponse(res.data)
  },

  /**
   * Comprueba salud de la caja-IA. No falla — devuelve fallback si la caja
   * no responde para que la UI muestre estado offline sin reventar.
   */
  getHealth: async (channel: DeptChannel): Promise<DeptChatHealth> => {
    try {
      const res = await api.get<RawHealth>(HEALTH_ENDPOINT_BY_CHANNEL[channel], {
        timeout: HEALTH_TIMEOUT_MS,
      })
      return toHealth(res.data)
    } catch {
      return FALLBACK_HEALTH
    }
  },
}

// ─── Clasificador de errores user-friendly ────────────────────────────────

export interface DeptChatErrorInfo {
  status: number | null
  message: string
  /** i18n key relative to deptChat.errors.* — UI renders translated string. */
  i18nKey: string
}

export function classifyDeptChatError(err: unknown): DeptChatErrorInfo {
  const e = err as {
    response?: { status?: number }
    code?: string
  }
  const status = e?.response?.status ?? null
  const message = getErrorMessage(err)

  let i18nKey = 'deptChat.errors.generic'
  if (e?.code === 'ECONNABORTED') {
    i18nKey = 'deptChat.errors.timeout'
  } else if (status === 401) {
    i18nKey = 'deptChat.errors.unauthorized'
  } else if (status === 403) {
    i18nKey = 'deptChat.errors.forbidden'
  } else if (status === 404) {
    i18nKey = 'deptChat.errors.notFound'
  } else if (status === 429) {
    i18nKey = 'deptChat.errors.rateLimit'
  } else if (status === 503) {
    i18nKey = 'deptChat.errors.modelLoading'
  } else if (status && status >= 500) {
    i18nKey = 'deptChat.errors.server'
  } else if (status == null) {
    i18nKey = 'deptChat.errors.network'
  }

  return { status, message, i18nKey }
}
